// SPDX-License-Identifier: MIT
//! Local captain commands are serialized with NPC decisions on the simulation tick.
use crate::{app_state::AppState, control::ControlCommand};
use axum::{
    extract::{Query, State},
    http::{HeaderMap, StatusCode},
    Json,
};
use bevy_ecs::prelude::{Entity, World};
use serde::Deserialize;
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use sim_core::{
    agents::{
        facility::{FacilityIdentity, FacilityOperations},
        market::{MarketIdentity, MarketPricing},
        population::{PopEconomy, PopIdentity},
    },
    economy::contracts::{Contract, ContractStatus, ContractType},
    simulation::spawner::AgentStore,
};
use sim_db::persistence::DbWrite;
use sqlx::{Sqlite, SqlitePool, Transaction};
use tokio::sync::{mpsc, oneshot};

pub(crate) type Failure = (StatusCode, Json<Value>);
pub(crate) type Reply = Result<Json<Value>, Failure>;
fn fail(status: StatusCode, msg: &str) -> Failure {
    (status, Json(json!({"error":msg})))
}
pub(crate) fn conflict(msg: &str) -> Failure {
    fail(StatusCode::CONFLICT, msg)
}
pub(crate) fn storage(e: sqlx::Error) -> Failure {
    tracing::error!(%e,"captain freight storage");
    fail(
        StatusCode::SERVICE_UNAVAILABLE,
        "Freight storage unavailable",
    )
}
pub(crate) fn identity(headers: &HeaderMap) -> Result<String, Failure> {
    if let Ok(secret) = std::env::var("OCTOFOX_EGREGORE_BRIDGE_KEY") {
        use hmac::{Hmac, Mac};
        let denied = || fail(StatusCode::UNAUTHORIZED, "OctoFox account required");
        let subject = headers
            .get("x-octofox-player")
            .and_then(|v| v.to_str().ok())
            .and_then(|v| uuid::Uuid::parse_str(v).ok())
            .ok_or_else(denied)?
            .to_string();
        let proof = headers
            .get("authorization")
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .and_then(|v| hex::decode(v).ok())
            .ok_or_else(denied)?;
        let key = hex::decode(secret)
            .ok()
            .filter(|key| key.len() == 32)
            .ok_or_else(denied)?;
        let mut mac = Hmac::<Sha256>::new_from_slice(&key).map_err(|_| denied())?;
        mac.update(format!("egregore-captain-v1/{subject}").as_bytes());
        mac.verify_slice(&proof).map_err(|_| denied())?;
        return Ok(format!("player-{subject}"));
    }
    if headers.contains_key("x-octofox-player") {
        return Err(fail(
            StatusCode::SERVICE_UNAVAILABLE,
            "Account dispatch is not configured",
        ));
    }
    let key = headers
        .get("authorization")
        .and_then(|v| v.to_str().ok())
        .and_then(|s| s.strip_prefix("Bearer "))
        .filter(|s| s.len() == 64 && s.bytes().all(|b| b.is_ascii_hexdigit()))
        .ok_or_else(|| fail(StatusCode::UNAUTHORIZED, "Captain credential required"))?;
    Ok(format!("captain-{:x}", Sha256::digest(key.as_bytes())))
}
pub async fn init(pool: &SqlitePool) -> anyhow::Result<()> {
    sqlx::raw_sql("CREATE TABLE IF NOT EXISTS captain_berths(
      captain TEXT PRIMARY KEY, port INTEGER NOT NULL DEFAULT 0, revision INTEGER NOT NULL DEFAULT 0, departed INTEGER,target INTEGER,due INTEGER);
      CREATE TABLE IF NOT EXISTS captain_flights(captain TEXT PRIMARY KEY,helm TEXT NOT NULL,sequence INTEGER NOT NULL DEFAULT 0,
        sector TEXT,frame TEXT,sampled INTEGER NOT NULL DEFAULT 0,expires INTEGER NOT NULL DEFAULT 0);
      CREATE INDEX IF NOT EXISTS airborne_sector ON captain_flights(sector,sampled DESC);
      CREATE TABLE IF NOT EXISTS captain_freight(
      lot TEXT PRIMARY KEY, captain TEXT NOT NULL, stage INTEGER NOT NULL CHECK(stage BETWEEN 1 AND 3),
      source TEXT NOT NULL, dest TEXT NOT NULL, good TEXT NOT NULL, units INTEGER NOT NULL,
      supplier_value INTEGER NOT NULL, fee INTEGER NOT NULL, paid_tick INTEGER);
      CREATE TABLE IF NOT EXISTS captain_releases(lot TEXT NOT NULL,attempt INTEGER NOT NULL,captain TEXT NOT NULL,PRIMARY KEY(lot,attempt));
      CREATE UNIQUE INDEX IF NOT EXISTS captain_pallet ON captain_freight(captain) WHERE stage<3;
      CREATE INDEX IF NOT EXISTS captain_receipts ON captain_freight(captain,stage,paid_tick);").execute(pool).await?;
    Ok(())
}
#[derive(Deserialize)]
pub struct Location {
    site: Option<u32>,
}
pub async fn manifest(
    State(s): State<AppState>,
    headers: HeaderMap,
    Query(loc): Query<Location>,
) -> Reply {
    let captain = identity(&headers)?;
    let mut ledger = s.db_pool.begin().await.map_err(storage)?;
    let (balance,lot): (i64,Option<String>) = sqlx::query_as(
        "SELECT COALESCE(SUM(fee),0)+(SELECT COALESCE(SUM(fee),0) FROM captain_services WHERE captain=?1 AND status='completed'),
            (SELECT json_object('id',lot,'stage',stage,'source',source,'dest',dest,'good',good,
                                'units',units,'fee',fee,'attempt',(SELECT COUNT(*) FROM captain_releases r WHERE r.lot=captain_freight.lot)) FROM captain_freight WHERE captain=?1 AND stage<3)
         FROM captain_freight WHERE captain=?1 AND stage=3")
        .bind(&captain).fetch_one(&mut *ledger).await.map_err(storage)?;
    let service = crate::service::latest(&mut *ledger, &captain).await?;
    ledger.commit().await.map_err(storage)?;
    let berth = if captain.starts_with("player-") {
        Some(crate::berth::read(&s.db_pool, &captain).await?)
    } else {
        None
    };
    let site = match &berth {
        Some(b) => b.departed.is_none().then_some(b.port),
        None => loc.site,
    };
    let mut board = match site {
        Some(site) => port_offers(&s, site, &captain).await?,
        None => PortBoard::default(),
    };
    if lot.is_some() {
        board.local.clear();
        board.nearby.clear()
    }
    let mut manifest = json!({"balance":balance,"active":lot.and_then(|s|serde_json::from_str::<Value>(&s).ok()),"offers":board.local});
    if !board.nearby.is_empty() {
        manifest["nearby"] = board.nearby.into();
    }
    if !board.industry.is_null() {
        manifest["industry"] = board.industry;
    }
    manifest["service"] = service;
    if let Some(berth) = berth {
        let job = &manifest["service"];
        let priority_ship = job["ship"].as_str().filter(|_| job["status"] == "active");
        manifest["flight"] = crate::flight::picture(
            &s,
            &captain,
            crate::flight::helm(&headers),
            &berth,
            priority_ship,
        )
        .await?;
        manifest["berth"] = json!(berth)
    }
    Ok(Json(manifest))
}
async fn port_offers(s: &AppState, site: u32, captain: &str) -> Result<PortBoard, Failure> {
    let (reply, rx) = oneshot::channel();
    let offline = || {
        fail(
            StatusCode::SERVICE_UNAVAILABLE,
            "Regional dispatch unavailable",
        )
    };
    s.control_tx
        .send(ControlCommand::FreightQuotes { site, reply })
        .await
        .map_err(|_| offline())?;
    let mut board = rx.await.map_err(|_| offline())?;
    let candidates = std::mem::take(&mut board.local);
    // Once this captain has released a rendezvous, show the stocked warehouse
    // route for that same order. Both routes compete for the same native lot.
    let mut offers = Vec::with_capacity(candidates.len());
    let mut seen = std::collections::HashSet::new();
    for row in candidates {
        if let Some(ship) = row["ship"].as_str() {
            let quote = crate::service::offer(s, ship, captain).await?;
            if quote["lot"] != row["id"] || quote["leg"] != row["leg"] {
                continue;
            }
        }
        if seen.insert(row["id"].as_str().unwrap().to_owned()) {
            offers.push(row);
        }
    }
    let ids: Vec<&Value> = offers.iter().map(|offer| &offer["id"]).collect();
    let released: Vec<(String, i64)> = sqlx::query_as(
        "SELECT lot,COUNT(*) FROM captain_releases WHERE lot IN
               (SELECT value FROM json_each(?)) GROUP BY lot",
    )
    .bind(json!(ids).to_string())
    .fetch_all(&*s.db_pool)
    .await
    .map_err(storage)?;
    let attempts: std::collections::HashMap<_, _> = released.into_iter().collect();
    for offer in &mut offers {
        offer["attempt"] = attempts
            .get(offer["id"].as_str().unwrap_or(""))
            .copied()
            .unwrap_or(0)
            .into();
    }
    board
        .nearby
        .retain(|row| !seen.contains(row["id"].as_str().unwrap_or("")));
    board.nearby.truncate(6);
    board.local = offers;
    Ok(board)
}

// A vessel relays its arrival port's dispatch (or its last port on a gate-bound leg).
fn relay_site(from: &str, to: &str) -> Option<u32> {
    [to, from]
        .iter()
        .find_map(|name| name.strip_prefix("port-")?.parse().ok())
}

// Both ends of a visible leg must be in the captain's sector. At sea the sending
// session must also own a live helm sample. Recheck inside the freight transaction.
async fn check_link(
    tx: &mut Transaction<'_, Sqlite>,
    captain: &str,
    helm: &str,
    from: &str,
    to: &str,
) -> Result<(), Failure> {
    let reachable:bool=sqlx::query_scalar("SELECT EXISTS(
        SELECT 1 FROM captain_berths b
        JOIN locations src ON src.name=?2 JOIN celestial_bodies a ON a.id=src.celestial_body_id
        JOIN locations dst ON dst.name=?3 JOIN celestial_bodies z ON z.id=dst.celestial_body_id
        JOIN star_systems region ON region.id=a.star_system_id
        WHERE b.captain=?1 AND a.star_system_id=z.star_system_id AND (
            (b.departed IS NULL AND EXISTS(SELECT 1 FROM locations home JOIN celestial_bodies hb ON hb.id=home.celestial_body_id
                WHERE home.name='port-'||b.port AND hb.star_system_id=region.id))
            OR (b.departed IS NOT NULL AND EXISTS(SELECT 1 FROM captain_flights f WHERE f.captain=b.captain AND f.helm=?4
                AND f.sector=region.name AND f.expires>?5))))")
        .bind(captain).bind(from).bind(to).bind(helm).bind(crate::flight::now_ms())
        .fetch_one(&mut **tx).await.map_err(storage)?;
    if reachable {
        Ok(())
    } else {
        Err(conflict("Contact is outside your current dispatch sector"))
    }
}

#[derive(Deserialize)]
pub struct Hail {
    ship: String,
}

pub async fn hail(State(s): State<AppState>, headers: HeaderMap, Json(req): Json<Hail>) -> Reply {
    let captain = identity(&headers)?;
    let (site, mut report) = {
        let ship = s
            .snapshots
            .ships
            .get(&req.ship)
            .ok_or_else(|| conflict("Contact lost"))?;
        let port = ship.location_name.as_deref().unwrap_or("");
        let (from, to) = ship
            .transit
            .as_ref()
            .map(|t| (t.from.as_str(), t.to.as_str()))
            .unwrap_or((port, port));
        (
            relay_site(from, to),
            json!({"ship":ship.id,"name":ship.name,"from":from,"to":to,"activity":ship.current_goal,
            "cargo":ship.cargo,"assignment":ship.active_contract_id,"offer":null}),
        )
    };
    if captain.starts_with("player-") {
        crate::berth::read(&s.db_pool, &captain).await?;
        let mut tx = s.db_pool.begin().await.map_err(storage)?;
        check_link(
            &mut tx,
            &captain,
            crate::flight::helm(&headers),
            report["from"].as_str().unwrap_or(""),
            report["to"].as_str().unwrap_or(""),
        )
        .await?;
        tx.commit().await.map_err(storage)?;
    }
    let occupied: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM captain_freight WHERE captain=? AND stage<3)",
    )
    .bind(&captain)
    .fetch_one(&*s.db_pool)
    .await
    .map_err(storage)?;
    report["occupied"] = occupied.into();
    if let Some(site) = site.filter(|_| !occupied) {
        let offers: Vec<_> = port_offers(&s, site, &captain)
            .await?
            .local
            .into_iter()
            .filter(|o| o.get("ship").is_none())
            .collect();
        let source = format!("port-{site}");
        if let Some(offer) = offers
            .iter()
            .find(|o| o["source"] == source)
            .or(offers.first())
        {
            report["offer"] = offer.clone();
            report["offer"]["site"] = site.into();
        }
    }
    report["service"] = crate::service::offer(&s, &req.ship, &captain).await?;
    Ok(Json(report))
}
#[derive(Debug, Deserialize, Copy, Clone, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum Action {
    Reserve,
    Load,
    Deliver,
    Release,
}
impl Action {
    fn stage(self) -> i64 {
        match self {
            Self::Reserve => 1,
            Self::Load => 2,
            Self::Deliver => 3,
            Self::Release => 0,
        }
    }
}
#[derive(Debug, Deserialize)]
pub struct Request {
    action: Action,
    lot: String,
    site: u32,
    revision: Option<i64>,
    fee: Option<i64>,
    relay: Option<String>,
    #[serde(default)]
    attempt: i64,
}
#[derive(Debug)]
pub struct Command {
    captain: String,
    helm: String,
    req: Request,
    pub reply: oneshot::Sender<Reply>,
}
pub async fn submit(
    State(s): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<Request>,
) -> Reply {
    let captain = identity(&headers)?;
    if req.lot.len() > 80 || !req.lot.starts_with("contract-") {
        return Err(conflict("Unknown consignment"));
    }
    let (reply, rx) = oneshot::channel();
    let offline = || {
        fail(
            StatusCode::SERVICE_UNAVAILABLE,
            "Regional dispatch unavailable",
        )
    };
    s.control_tx
        .send(ControlCommand::Captain(Command {
            captain,
            helm: crate::flight::helm(&headers).to_owned(),
            req,
            reply,
        }))
        .await
        .map_err(|_| offline())?;
    rx.await.map_err(|_| offline())?
}

// Account entries use absolute balances from the tick-owned ECS. Surplus above the
// originally prepaid facility quote and ordinary population orders need funding at claim.
enum Wallet {
    Facility(Entity),
    Population(Entity),
}
impl Wallet {
    fn balance(&self, w: &World) -> i64 {
        match *self {
            Self::Facility(e) => w.get::<FacilityOperations>(e).unwrap().credits,
            Self::Population(e) => w.get::<PopEconomy>(e).unwrap().total_wealth,
        }
    }
    fn set(&self, w: &mut World, amount: i64) {
        match *self {
            Self::Facility(e) => w.get_mut::<FacilityOperations>(e).unwrap().credits = amount,
            Self::Population(e) => w.get_mut::<PopEconomy>(e).unwrap().total_wealth = amount,
        }
    }
    async fn persist(
        &self,
        w: &World,
        amount: i64,
        tx: &mut Transaction<'_, Sqlite>,
    ) -> Result<(), Failure> {
        let (query, id) = match *self {
            Self::Facility(e) => (
                "UPDATE facilities SET credits=? WHERE id=?",
                w.get::<FacilityIdentity>(e).unwrap().db_id,
            ),
            Self::Population(e) => (
                "UPDATE populations SET total_wealth=? WHERE id=?",
                w.get::<PopIdentity>(e).unwrap().db_id,
            ),
        };
        if sqlx::query(query)
            .bind(amount)
            .bind(id)
            .execute(&mut **tx)
            .await
            .map_err(storage)?
            .rows_affected()
            != 1
        {
            return Err(conflict("Issuer or supplier no longer present"));
        }
        Ok(())
    }
}

fn issuer(store: &AgentStore, c: &Contract) -> Result<(Wallet, i64), Failure> {
    let payer = if let Some(e) = store.facility_by_id.get(&c.requestor_id) {
        (Wallet::Facility(*e), (c.payment - c.initial_payment).max(0))
    } else if let Some(e) = store.population_by_id.get(&c.requestor_id) {
        (Wallet::Population(*e), c.payment)
    } else {
        return Err(conflict("Issuer unavailable"));
    };
    Ok(payer)
}

fn quote(
    w: &World,
    store: &AgentStore,
    c: &Contract,
    source: Entity,
) -> Result<(Wallet, i64, i64, f32), Failure> {
    let market = w.get::<MarketPricing>(source).unwrap();
    let available = market.supply.get(&c.commodity).copied().unwrap_or(0.0);
    if c.quantity == 0 || available < c.quantity as f32 {
        return Err(conflict("Supplier has insufficient free stock"));
    }
    let value = (market.price(c.commodity) as f64 * c.quantity as f64).ceil() as i64;
    if !available.is_finite() || value < 0 || c.payment <= value {
        return Err(conflict("Quote does not cover the goods and carriage"));
    }
    let (payer, needed) = issuer(store, c)?;
    let balance = payer.balance(w);
    if balance < needed {
        return Err(conflict("Issuer cannot fund this lot"));
    }
    Ok((
        payer,
        balance - needed,
        value,
        available - c.quantity as f32,
    ))
}

#[derive(Default, Debug)]
pub struct PortBoard {
    local: Vec<Value>,
    nearby: Vec<Value>,
    industry: Value,
}

pub fn offers(
    w: &World,
    store: &AgentStore,
    site: u32,
    cache: &crate::snapshot::SnapshotCache,
    registry: &sim_core::world::registry::WorldRegistry,
) -> PortBoard {
    let plans = cache.station_pickups.read().unwrap();
    let here = format!("port-{site}");
    let sector = crate::service::port_sector(&here);
    let mut board = PortBoard {
        industry: crate::industry::report(w, store, site),
        ..Default::default()
    };
    for c in store.contracts.posted() {
        if c.contract_type != ContractType::Delivery
            || c.min_reputation > 0
            || c.source_location == c.destination_location
        {
            continue;
        }
        if let Some(a) = plans.values().find(|a| a.lot == c.id) {
            let p = &a.pickup;
            if p.origin == here || p.dest == here {
                board.local.push(json!({"id":c.id,"lot":c.id,"source":p.origin,"origin":p.origin,"dest":p.dest,"good":p.good.as_str(),"units":p.units,
                    "fee":a.fee,"kind":"transship","ship":p.ship,"name":p.name,"leg":p.leg}));
            }
        }
        let local = c.source_location == here || c.destination_location == here;
        let pickup_seconds = if local {
            None
        } else {
            if sector.is_none() || crate::service::port_sector(&c.source_location) != sector {
                continue;
            }
            let Some(seconds) = registry.travel_distance(&here, &c.source_location) else {
                continue;
            };
            Some(seconds)
        };
        let Some(&src) = store
            .market_by_id
            .get(&format!("market-{}", c.source_location))
        else {
            continue;
        };
        if !store
            .market_by_id
            .contains_key(&format!("market-{}", c.destination_location))
        {
            continue;
        }
        if let Ok((_, _, value, _)) = quote(w, store, c, src) {
            let mut row = json!({"id":c.id,"source":c.source_location,"dest":c.destination_location,
                "good":c.commodity.as_str(),"units":c.quantity,"fee":c.payment-value});
            if let Some(seconds) = pickup_seconds {
                row["pickup_seconds"] = seconds.into();
                board.nearby.push(row);
            } else {
                board.local.push(row);
            }
        }
    }
    board
        .local
        .sort_by(|a, b| a["id"].as_str().cmp(&b["id"].as_str()));
    board.nearby.sort_by(|a, b| {
        a["pickup_seconds"]
            .as_u64()
            .cmp(&b["pickup_seconds"].as_u64())
            .then_with(|| b["fee"].as_i64().cmp(&a["fee"].as_i64()))
            .then_with(|| a["id"].as_str().cmp(&b["id"].as_str()))
    });
    board
}

pub async fn apply(
    cmd: &Command,
    w: &mut World,
    store: &mut AgentStore,
    tick: u64,
    pool: &SqlitePool,
    writes: &mpsc::Sender<DbWrite>,
    flush: &mpsc::Sender<oneshot::Sender<()>>,
) -> Reply {
    let Request {
        action,
        lot,
        site,
        fee,
        attempt,
        revision,
        relay,
    } = &cmd.req;
    let captain = &cmd.captain;
    if relay.is_some() && *action != Action::Reserve {
        return Err(conflict("Radio can only reserve a consignment"));
    }
    let generation: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM captain_releases WHERE lot=?")
        .bind(lot)
        .fetch_one(pool)
        .await
        .map_err(storage)?;
    if *attempt != generation {
        let past: Option<String> =
            sqlx::query_scalar("SELECT captain FROM captain_releases WHERE lot=? AND attempt=?")
                .bind(lot)
                .bind(attempt)
                .fetch_optional(pool)
                .await
                .map_err(storage)?;
        if *action == Action::Release && past.as_ref() == Some(captain) {
            return Ok(Json(json!({"stage":0,"replayed":true})));
        }
        return Err(conflict(
            "This reservation was released. Review the current order",
        ));
    }
    let history: Option<(String, i64, i64, i64)> =
        sqlx::query_as("SELECT captain,stage,supplier_value,fee FROM captain_freight WHERE lot=?")
            .bind(lot)
            .fetch_optional(pool)
            .await
            .map_err(storage)?;
    let stage = action.stage();
    if let Some((owner, done, _, _)) = &history {
        if owner != captain {
            return Err(conflict("Another carrier has this consignment"));
        }
        if *action == Action::Release && *done != 1 {
            return Err(conflict("Only uncollected freight can be released"));
        }
        if *action != Action::Release && *done >= stage {
            return Ok(Json(json!({"stage":done,"replayed":true})));
        }
        if *action != Action::Release && *done + 1 != stage {
            return Err(conflict("Collect this consignment first"));
        }
    } else if *action != Action::Reserve {
        return Err(conflict("Reserve this consignment first"));
    }
    let mut relay_leg = None;
    if let Some(ship) = relay {
        use sim_core::agents::ship::{ShipPosition, ShipTransit};
        let e = *store
            .ship_by_id
            .get(ship)
            .ok_or_else(|| conflict("Contact lost"))?;
        let port = w
            .get::<ShipPosition>(e)
            .and_then(|p| p.location_name.as_deref())
            .unwrap_or("");
        let leg = w.get::<ShipTransit>(e).and_then(|t| t.transit.as_ref());
        let (from, to) = leg
            .map(|t| (t.from.as_str(), t.to.as_str()))
            .unwrap_or((port, port));
        relay_leg = Some((from.to_owned(), to.to_owned()));
        if relay_site(from, to) != Some(*site) {
            return Err(conflict("Vessel has changed route. Hail again"));
        }
    } else if captain.starts_with("player-") {
        let berth = crate::berth::read(pool, captain).await?;
        if berth.departed.is_some() || berth.port != *site || Some(berth.revision) != *revision {
            return Err(conflict("Dock at the confirmed freight port"));
        }
    }
    let c = store
        .contracts
        .get(lot)
        .ok_or_else(|| conflict("Order is no longer available"))?
        .clone();
    let here = format!("port-{site}");
    if c.contract_type != ContractType::Delivery
        || c.source_location == c.destination_location
        || c.min_reputation > 0
    {
        return Err(conflict("This order is not public freight"));
    }
    let source = *store
        .market_by_id
        .get(&format!("market-{}", c.source_location))
        .ok_or_else(|| conflict("Supplier unavailable"))?;
    let dest = *store
        .market_by_id
        .get(&format!("market-{}", c.destination_location))
        .ok_or_else(|| conflict("Destination unavailable"))?;
    let expected = match action {
        Action::Reserve => ContractStatus::Posted,
        Action::Load | Action::Release => ContractStatus::Accepted,
        Action::Deliver => ContractStatus::PickedUp,
    };
    if c.status != expected
        || (*action != Action::Reserve && c.fulfiller_id.as_ref() != Some(captain))
    {
        return Err(conflict("Order has changed hands"));
    }
    let mut stock = None;
    let mut funds = None;
    let (supplier_value, fee) = match history {
        Some((_, _, value, fee)) => (value, fee),
        None => {
            if here != c.source_location && here != c.destination_location {
                return Err(conflict("Dock at either freight port"));
            }
            if sqlx::query_scalar::<_, i64>(
                "SELECT (SELECT COUNT(*) FROM captain_freight WHERE captain=?1 AND stage<3)+(SELECT COUNT(*) FROM captain_services WHERE captain=?1 AND lot IS NOT NULL AND status='active')",
            )
            .bind(captain)
            .fetch_one(pool)
            .await
            .map_err(storage)?
                > 0
            {
                return Err(conflict("Your freight pallet is occupied"));
            }
            let (payer, remaining, value, available) = quote(w, store, &c, source)?;
            if *fee != Some(c.payment - value) {
                return Err(conflict("Carrier fee changed; review the new quote"));
            }
            funds = Some((payer, remaining));
            stock = Some((source, available));
            (value, c.payment - value)
        }
    };
    match action {
        Action::Release => {
            let (payer, needed) = issuer(store, &c)?;
            let balance = payer.balance(w);
            funds = Some((payer, balance + needed));
            let free = w
                .get::<MarketPricing>(source)
                .unwrap()
                .supply
                .get(&c.commodity)
                .copied()
                .unwrap_or_default();
            stock = Some((source, free + c.quantity as f32));
        }
        Action::Load if here != c.source_location => {
            return Err(conflict("Dock at the supplier to load"))
        }
        Action::Deliver => {
            if here != c.destination_location {
                return Err(conflict("Dock at the receiving port"));
            }
            let available = w
                .get::<MarketPricing>(dest)
                .unwrap()
                .supply
                .get(&c.commodity)
                .copied()
                .unwrap_or(0.0);
            stock = Some((dest, available + c.quantity as f32));
            let seller = Wallet::Facility(w.get::<MarketIdentity>(source).unwrap().facility);
            let balance = seller.balance(w);
            funds = Some((seller, balance + supplier_value));
        }
        _ => {}
    }
    // Drain older snapshots before the synchronous transfer. No NPC tick can
    // interleave between validation, checkpoint, commit and the ECS transition.
    checkpoint(w, store, tick, pool, writes, flush).await?;
    let mut tx = pool.begin().await.map_err(storage)?;
    if captain.starts_with("player-") {
        let allowed = if let Some((from, to)) = &relay_leg {
            let locked =
                sqlx::query("UPDATE captain_berths SET port=port WHERE captain=? AND revision=?")
                    .bind(captain)
                    .bind(revision)
                    .execute(&mut *tx)
                    .await
                    .map_err(storage)?
                    .rows_affected();
            check_link(&mut tx, captain, &cmd.helm, from, to).await?;
            locked
        } else {
            sqlx::query("UPDATE captain_berths SET port=port WHERE captain=? AND port=? AND revision=? AND departed IS NULL")
            .bind(captain).bind(site).bind(revision).execute(&mut *tx).await.map_err(storage)?.rows_affected()
        };
        if allowed == 0 {
            return Err(conflict(if relay.is_some() {
                "Contact is outside your current dispatch sector"
            } else {
                "Dock at the confirmed freight port"
            }));
        }
    }
    if *action == Action::Release {
        sqlx::query("INSERT INTO captain_releases(lot,attempt,captain) VALUES(?,?,?)")
            .bind(lot)
            .bind(attempt)
            .bind(captain)
            .execute(&mut *tx)
            .await
            .map_err(storage)?;
        sqlx::query("DELETE FROM captain_freight WHERE lot=? AND stage=1")
            .bind(lot)
            .execute(&mut *tx)
            .await
            .map_err(storage)?;
    } else if stage == 1 {
        sqlx::query("INSERT INTO captain_freight(lot,captain,stage,source,dest,good,units,supplier_value,fee) VALUES(?,?,1,?,?,?,?,?,?)")
            .bind(lot).bind(captain).bind(&c.source_location).bind(&c.destination_location).bind(c.commodity.as_str()).bind(c.quantity).bind(supplier_value).bind(fee)
            .execute(&mut *tx).await.map_err(storage)?;
    } else {
        sqlx::query("UPDATE captain_freight SET stage=?,paid_tick=? WHERE lot=?")
            .bind(stage)
            .bind(if stage == 3 { Some(tick as i64) } else { None })
            .bind(lot)
            .execute(&mut *tx)
            .await
            .map_err(storage)?;
    }
    let status = match action {
        Action::Release => "posted",
        Action::Reserve => "accepted",
        Action::Load => "picked_up",
        Action::Deliver => "paid",
    };
    let previous = match action {
        Action::Reserve => "posted",
        Action::Release | Action::Load => "accepted",
        Action::Deliver => "picked_up",
    };
    let affected=sqlx::query("UPDATE contracts SET status=?1,fulfiller_id=?2,fulfiller_type=CASE WHEN ?2 IS NULL THEN NULL ELSE 'ship' END,accepted_at_tick=CASE WHEN ?2 IS NULL THEN NULL ELSE COALESCE(accepted_at_tick,?3) END WHERE id=?4 AND status=?5")
        .bind(status).bind(if *action==Action::Release{None}else{Some(captain)}).bind(tick as i64).bind(lot).bind(previous).execute(&mut *tx).await.map_err(storage)?;
    if affected.rows_affected() != 1 {
        return Err(checkpoint_unavailable());
    }
    if let Some((e, qty)) = stock {
        let id = w.get::<MarketIdentity>(e).unwrap().db_id;
        let result = sqlx::query("UPDATE markets SET supply=json_set(supply,?,?) WHERE id=?")
            .bind(format!("$.{}", c.commodity.as_str()))
            .bind(qty)
            .bind(id)
            .execute(&mut *tx)
            .await
            .map_err(storage)?;
        if result.rows_affected() != 1 {
            return Err(checkpoint_unavailable());
        }
    }
    if let Some((wallet, balance)) = &funds {
        wallet.persist(w, *balance, &mut tx).await?
    }
    tx.commit().await.map_err(storage)?;
    match action {
        Action::Reserve => {
            store.contracts.accept(lot, captain.clone(), tick);
        }
        Action::Release => {
            store.contracts.release(lot, Some(captain));
        }
        Action::Load => {
            store.contracts.mark_picked_up(lot);
        }
        Action::Deliver => {
            store.contracts.mark_delivered(lot);
        }
    }
    if let Some((e, qty)) = stock {
        w.get_mut::<MarketPricing>(e)
            .unwrap()
            .supply
            .insert(c.commodity, qty);
    }
    if let Some((wallet, balance)) = funds {
        wallet.set(w, balance)
    }
    Ok(Json(json!({"stage":stage,"fee":fee})))
}

fn checkpoint_unavailable() -> Failure {
    fail(
        StatusCode::SERVICE_UNAVAILABLE,
        "Unable to checkpoint the region",
    )
}

pub(crate) async fn checkpoint(
    w: &mut World,
    store: &mut AgentStore,
    tick: u64,
    pool: &SqlitePool,
    writes: &mpsc::Sender<DbWrite>,
    flush: &mpsc::Sender<oneshot::Sender<()>>,
) -> Result<(), Failure> {
    crate::engine::persist::emit_persist_writes(w, store, tick, writes, true);
    drop(
        writes
            .reserve_many(writes.max_capacity())
            .await
            .map_err(|_| checkpoint_unavailable())?,
    );
    let (ack, rx) = oneshot::channel();
    flush
        .send(ack)
        .await
        .map_err(|_| checkpoint_unavailable())?;
    rx.await.map_err(|_| checkpoint_unavailable())?;
    if sim_db::persistence::load_tick_counter(pool).await != tick {
        return Err(checkpoint_unavailable());
    }
    Ok(())
}
