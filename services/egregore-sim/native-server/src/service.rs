// SPDX-License-Identifier: MIT
//! Flight service orders use an actual NPC leg, its budget, and port fuel stock.
use crate::{
    app_state::AppState,
    captain::{checkpoint, conflict, identity, storage, Failure, Reply},
    control::ControlCommand,
    flight::{helm, now_ms},
    snapshot::SnapshotCache,
};
use axum::{extract::State, http::HeaderMap, Json};
use bevy_ecs::prelude::{Entity, World};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sim_core::{
    agents::{
        facility::{FacilityIdentity, FacilityOperations},
        market::{MarketIdentity, MarketPricing},
        ship::{ShipEconomy, ShipFuel, ShipIdentity, ShipSnapshot},
    },
    economy::{commodities::Commodity, missions},
    simulation::spawner::AgentStore,
};
use sim_db::persistence::DbWrite;
use sqlx::{Sqlite, SqlitePool, Transaction};
use std::{collections::HashMap, sync::OnceLock};
use tokio::sync::{mpsc, oneshot};

mod rendezvous;
mod station;
pub use rendezvous::restore_crew;

const FORMATION: f64 = 650.;
const REFUEL_RANGE: f64 = 250.;
#[derive(Deserialize)]
struct Anchor {
    sector: String,
    point: [f64; 3],
}
static PORTS: OnceLock<HashMap<String, Anchor>> = OnceLock::new();
pub(crate) fn port_point(port: &str) -> Option<[f64; 3]> {
    Some(PORTS.get()?.get(port)?.point)
}
pub(crate) fn port_sector(port: &str) -> Option<&'static str> {
    Some(PORTS.get()?.get(port)?.sector.as_str())
}

pub async fn init(pool: &SqlitePool, seed: &std::path::Path) -> anyhow::Result<()> {
    let path = seed.join("flight-ports.json");
    let ports = if path.exists() {
        serde_json::from_slice(&std::fs::read(path)?)?
    } else {
        serde_json::from_str(include_str!("flight-ports.json"))?
    };
    let _ = PORTS.set(ports);
    sqlx::raw_sql("CREATE TABLE IF NOT EXISTS captain_services(
        id INTEGER PRIMARY KEY,captain TEXT NOT NULL,ship TEXT NOT NULL,name TEXT NOT NULL,kind TEXT NOT NULL,
        origin TEXT NOT NULL,dest TEXT NOT NULL,leg INTEGER NOT NULL,started INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',fee INTEGER NOT NULL,joined REAL NOT NULL,
        progress REAL NOT NULL,covered REAL NOT NULL DEFAULT 0,nearby INTEGER NOT NULL DEFAULT 1,
        observed INTEGER NOT NULL,local_fix TEXT,stamp INTEGER NOT NULL DEFAULT 0);
        CREATE UNIQUE INDEX IF NOT EXISTS service_slot ON captain_services(captain) WHERE status='active';
        CREATE UNIQUE INDEX IF NOT EXISTS service_vessel ON captain_services(ship) WHERE status='active';
        CREATE UNIQUE INDEX IF NOT EXISTS escort_leg ON captain_services(ship,leg) WHERE kind='escort' AND status IN ('active','completed');
        CREATE INDEX IF NOT EXISTS service_history ON captain_services(captain,id DESC);").execute(pool).await?;
    rendezvous::migrate(pool).await?;
    Ok(())
}

#[derive(Serialize, sqlx::FromRow)]
struct Job {
    id: i64,
    ship: String,
    name: String,
    kind: String,
    origin: String,
    dest: String,
    leg: i64,
    status: String,
    fee: i64,
    joined: f64,
    progress: f64,
    covered: f64,
    nearby: bool,
    phase: String,
    lot: Option<String>,
    #[serde(skip_serializing)]
    supply_cost: i64,
    good: String,
    units: i64,
}
async fn latest_job<'e>(
    db: impl sqlx::Executor<'e, Database = Sqlite>,
    captain: &str,
) -> Result<Option<Job>, Failure> {
    sqlx::query_as("SELECT * FROM captain_services WHERE captain=? ORDER BY id DESC LIMIT 1")
        .bind(captain)
        .fetch_optional(db)
        .await
        .map_err(storage)
}
pub async fn latest<'e>(
    db: impl sqlx::Executor<'e, Database = Sqlite>,
    captain: &str,
) -> Result<Value, Failure> {
    Ok(json!(latest_job(db, captain).await?))
}
#[derive(Serialize)]
struct Offer {
    kind: &'static str,
    lot: Option<String>,
    good: String,
    origin: String,
    dest: String,
    leg: i64,
    fee: i64,
    units: i64,
}
fn fraction(ship: &ShipSnapshot) -> f64 {
    ship.transit
        .as_ref()
        .filter(|t| t.distance_total > 0.)
        .map_or(0., |t| {
            (t.distance_travelled / t.distance_total).clamp(0., 1.) as f64
        })
}
fn proposal(cache: &SnapshotCache, ship: &ShipSnapshot) -> Option<Offer> {
    let ports = PORTS.get()?;
    let q = if let Some(t) = &ship.transit {
        let a = ports.get(&t.from)?;
        let b = ports.get(&t.to)?;
        if a.sector == b.sector && distance(a.point, b.point) >= 2000. && fraction(ship) < 0.85 {
            if let Some(q) = rendezvous::proposal(cache, ship) {
                return Some(q);
            }
        }
        if a.sector != b.sector
            || distance(a.point, b.point) < 2000.
            || fraction(ship) > 0.30
            || (ship.active_contract_id.is_none() && !ship.cargo.values().any(|n| *n > 0))
        {
            return None;
        }
        let fee = missions::get("vip_escort")?.base_payment;
        Offer {
            kind: "escort",
            lot: None,
            good: String::new(),
            origin: t.from.clone(),
            dest: t.to.clone(),
            leg: t.departure_tick as i64,
            fee,
            units: 0,
        }
    } else {
        let port = ship.location_name.as_ref()?;
        if !ports.contains_key(port)
            || ship.fuel_capacity <= 0.
            || ship.fuel > ship.fuel_capacity * 0.20
        {
            return None;
        }
        let units = (ship.fuel_capacity * 0.55 - ship.fuel).ceil() as i64;
        let market = cache.markets.get(&format!("market-{port}"))?;
        let price = market
            .prices
            .get("fuel")
            .copied()
            .unwrap_or(Commodity::Fuel.base_price());
        if units <= 0
            || market.supply.get("fuel").copied().unwrap_or(0.) < units as f32
            || ship.credits < 200 + (units as f32 * price).ceil() as i64
        {
            return None;
        }
        Offer {
            kind: "refuel",
            lot: None,
            good: "fuel".into(),
            origin: port.clone(),
            dest: port.clone(),
            leg: 0,
            fee: 200,
            units,
        }
    };
    (ship.credits >= q.fee).then_some(q)
}
pub fn signal(cache: &SnapshotCache, ship: &ShipSnapshot) -> Option<&'static str> {
    proposal(cache, ship).map(|quote| quote.kind)
}

async fn fuel_call(pool: &SqlitePool, ship: &str) -> Result<i64, Failure> {
    sqlx::query_scalar(
        "SELECT COALESCE(MAX(leg),0)+1 FROM captain_services WHERE kind='refuel' AND ship=?",
    )
    .bind(ship)
    .fetch_one(pool)
    .await
    .map_err(storage)
}
pub async fn offer(s: &AppState, id: &str, captain: &str) -> Result<Value, Failure> {
    let q = s
        .snapshots
        .ships
        .get(id)
        .and_then(|ship| proposal(&s.snapshots, &ship));
    let Some(mut q) = q else {
        return Ok(Value::Null);
    };
    if q.kind == "refuel" {
        q.leg = fuel_call(&s.db_pool, id).await?;
    }
    let unavailable:bool=sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM captain_services WHERE
       (status='active' AND (captain=? OR ship=?)) OR (ship=? AND kind<>'refuel' AND kind=? AND leg=? AND (status IN ('active','completed') OR captain=?)))")
        .bind(captain).bind(id).bind(id).bind(q.kind).bind(q.leg).bind(captain).fetch_one(&*s.db_pool).await.map_err(storage)?;
    Ok(if unavailable { Value::Null } else { json!(q) })
}
pub(crate) fn local_lane(from: &str, to: &str) -> Option<f64> {
    let ports = PORTS.get()?;
    let a = ports.get(from)?;
    let b = ports.get(to)?;
    (a.sector == b.sector).then(|| distance(a.point, b.point))
}
fn distance(a: [f64; 3], b: [f64; 3]) -> f64 {
    a.iter()
        .zip(b)
        .map(|(x, y)| (x - y).powi(2))
        .sum::<f64>()
        .sqrt()
}
#[derive(Serialize, Deserialize, Debug)]
pub struct Fix {
    sector: String,
    position: [f64; 3],
}
fn in_range(fix: Option<&Fix>, from: &str, to: &str, f: f64, radius: f64) -> bool {
    let Some(ports) = PORTS.get() else {
        return false;
    };
    let (Some(a), Some(b), Some(p)) = (ports.get(from), ports.get(to), fix) else {
        return false;
    };
    let target = std::array::from_fn(|i| a.point[i] + (b.point[i] - a.point[i]) * f);
    a.sector == b.sector && p.sector == a.sector && distance(target, p.position) <= radius
}
#[derive(Debug, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Action {
    Accept,
    Cancel,
    Position,
    Collect,
    Deliver,
    Return,
}
#[derive(Debug, Deserialize)]
pub struct Request {
    action: Action,
    ship: String,
    kind: String,
    leg: i64,
    origin: String,
    job: Option<i64>,
    lot: Option<String>,
    fee: Option<i64>,
    site: Option<u32>,
    good: Option<String>,
    units: Option<i64>,
    fix: Option<Fix>,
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
    let (reply, rx) = oneshot::channel();
    s.control_tx
        .send(ControlCommand::Service(Command {
            captain,
            helm: helm(&headers).into(),
            req,
            reply,
        }))
        .await
        .map_err(|_| conflict("Regional service unavailable"))?;
    rx.await
        .map_err(|_| conflict("Regional service unavailable"))?
}

// Read the same fresh helm sample that drives the public traffic picture.
// Standalone universes receive the pilot's fix with their local credential.
async fn pilot(tx: &mut Transaction<'_, Sqlite>, cmd: &Command) -> Result<Option<Fix>, Failure> {
    if !cmd.captain.starts_with("player-") {
        return Ok(cmd.req.fix.as_ref().map(|f| Fix {
            sector: f.sector.clone(),
            position: f.position,
        }));
    }
    let raw: Option<String> = sqlx::query_scalar(
        "SELECT frame FROM captain_flights f JOIN captain_berths b USING(captain)
        WHERE captain=? AND helm=? AND departed IS NOT NULL AND sampled>=? AND frame IS NOT NULL",
    )
    .bind(&cmd.captain)
    .bind(&cmd.helm)
    .bind(now_ms() - 6000)
    .fetch_optional(&mut **tx)
    .await
    .map_err(storage)?;
    Ok(raw.and_then(|s| serde_json::from_str(&s).ok()))
}

pub struct Tracker<'a> {
    pool: &'a SqlitePool,
    writes: &'a mpsc::Sender<DbWrite>,
    flush: &'a mpsc::Sender<oneshot::Sender<()>>,
    convoys: HashMap<String, (u64, f32)>,
    samples: HashMap<i64, Progress>,
}
#[derive(Clone, Copy)]
struct Progress {
    tick: i64,
    fraction: f64,
    covered: f64,
    near: bool,
}
impl Progress {
    fn sample(self, tick: i64, fraction: f64, near: bool) -> Self {
        let fraction = fraction.max(self.fraction);
        let gain = if self.near && near && tick == self.tick + 1 {
            fraction - self.fraction
        } else {
            0.
        };
        Self {
            tick,
            fraction,
            covered: self.covered + gain,
            near,
        }
    }
    fn earned(self, joined: f64) -> bool {
        self.near && self.covered >= 0.75 * (1. - joined)
    }
}
impl<'a> Tracker<'a> {
    pub fn new(
        pool: &'a SqlitePool,
        writes: &'a mpsc::Sender<DbWrite>,
        flush: &'a mpsc::Sender<oneshot::Sender<()>>,
    ) -> Self {
        Self {
            pool,
            writes,
            flush,
            convoys: HashMap::new(),
            samples: HashMap::new(),
        }
    }
    // Pace only the escorted leg, in cockpit metres per second. Restore the
    // fitting after the native movement pass so its stats and AI remain intact.
    pub fn pace_convoys(
        &self,
        w: &mut World,
        store: &AgentStore,
        world_speed: f32,
        tick_scale: f32,
    ) -> Vec<(Entity, f32)> {
        use sim_core::agents::ship::{ShipTransit, SHIP_BASE_VELOCITY};
        let mut saved = Vec::new();
        for (id, (departure, speed)) in &self.convoys {
            let Some(&e) = store.ship_by_id.get(id) else {
                continue;
            };
            let Some(t) = w
                .get::<ShipTransit>(e)
                .and_then(|motion| motion.transit.as_ref())
                .filter(|t| t.departure_tick == *departure)
            else {
                continue;
            };
            let ports = PORTS.get().unwrap();
            let (Some(a), Some(b)) = (ports.get(&t.from), ports.get(&t.to)) else {
                continue;
            };
            let metres = distance(a.point, b.point) as f32;
            let native_length = if t.distance_total > 0. {
                t.distance_total
            } else {
                metres / 10000.
            };
            // The cockpit route is relative to the destination port. Carry its
            // orbital drift while closing the remaining distance under power.
            // Otherwise a convoy at formation speed can chase a fast orbit forever.
            let drift = store
                .market_at_location
                .get(&t.to)
                .and_then(|m| w.get::<MarketIdentity>(*m))
                .and_then(|m| w.get::<FacilityIdentity>(m.facility))
                .and_then(|f| store.body_by_id.get(&f.body_id))
                .and_then(|e| w.get::<sim_core::agents::celestial_body::BodyOrbit>(*e))
                .filter(|orbit| orbit.orbit_period > 0)
                .map(|orbit| {
                    let (x, y) = orbit.position();
                    let previous = (orbit.current_angle
                        - 360. * tick_scale / orbit.orbit_period as f32)
                        .to_radians();
                    (
                        x - orbit.orbit_radius * previous.cos(),
                        y - orbit.orbit_radius * previous.sin(),
                    )
                });
            if let Some((dx, dy)) = drift {
                let mut pos = w
                    .get_mut::<sim_core::agents::ship::ShipPosition>(e)
                    .unwrap();
                pos.position.0 += dx;
                pos.position.1 += dy;
            }
            let limit =
                speed * native_length / (metres * SHIP_BASE_VELOCITY * world_speed.max(0.00001));
            if let Some(mut fuel) = w.get_mut::<ShipFuel>(e) {
                if limit < fuel.speed_modifier {
                    saved.push((e, fuel.speed_modifier));
                    fuel.speed_modifier = limit;
                }
            }
        }
        saved
    }
    pub async fn apply(
        &self,
        cmd: &Command,
        w: &mut World,
        store: &mut AgentStore,
        cache: &SnapshotCache,
        tick: u64,
    ) -> Reply {
        let req = &cmd.req;
        if matches!(req.action, Action::Position) {
            if cmd.captain.starts_with("player-") || req.fix.is_none() {
                return Err(conflict("Use the current helm"));
            }
            sqlx::query("UPDATE captain_services SET local_fix=?,stamp=? WHERE id=? AND captain=? AND status='active'")
                .bind(json!(req.fix).to_string()).bind(now_ms()).bind(req.job).bind(&cmd.captain).execute(self.pool).await.map_err(storage)?;
            return Ok(Json(json!({"sampled":true})));
        }
        let last = latest_job(self.pool, &cmd.captain).await?;
        if matches!(
            req.action,
            Action::Collect | Action::Deliver | Action::Return
        ) {
            let job = last
                .filter(|j| {
                    Some(j.id) == req.job
                        && j.ship == req.ship
                        && j.leg == req.leg
                        && j.kind == req.kind
                        && j.origin == req.origin
                })
                .ok_or_else(|| conflict("Service order changed"))?;
            return self.transfer(cmd, w, store, tick, &job).await;
        }
        if matches!(req.action, Action::Cancel) {
            let job = last
                .filter(|j| Some(j.id) == req.job)
                .ok_or_else(|| conflict("Service order changed"))?;
            if job.status == "active" {
                if rendezvous::carrying(&job) {
                    return Err(conflict("Deliver or return the transfer first"));
                }
                self.finish(w, store, tick, &job, "cancelled", None).await?;
            }
            return Ok(Json(latest(self.pool, &cmd.captain).await?));
        }
        if let Some(job) = last {
            if job.ship == req.ship
                && job.kind == req.kind
                && job.leg == req.leg
                && job.origin == req.origin
                && job.lot == req.lot
            {
                return Ok(Json(json!(job)));
            }
            if job.status == "active" {
                return Err(conflict("Finish your current service order"));
            }
        }
        let e = *store
            .ship_by_id
            .get(&req.ship)
            .ok_or_else(|| conflict("Contact lost"))?;
        let (mut q, progress, name) = {
            let ship = cache
                .ships
                .get(&req.ship)
                .ok_or_else(|| conflict("Contact lost"))?;
            let q = proposal(cache, &ship)
                .ok_or_else(|| conflict("Vessel no longer needs this service"))?;
            (q, fraction(&ship), ship.name.clone())
        };
        if q.kind == "refuel" {
            q.leg = fuel_call(self.pool, &req.ship).await?;
        }
        if rendezvous::is_kind(q.kind)
            && (req.good.as_deref() != Some(&q.good) || req.units != Some(q.units))
        {
            return Err(conflict("Load changed; hail again for a fresh offer"));
        }
        if q.kind != req.kind || q.origin != req.origin || q.leg != req.leg {
            return Err(conflict("Vessel has changed plans"));
        }
        if q.lot != req.lot || (q.lot.is_some() && req.fee != Some(q.fee)) {
            return Err(conflict("Station order changed; refresh the quote"));
        }
        let market = store
            .market_by_id
            .get(&format!("market-{}", q.origin))
            .copied();
        let mut sale = None;
        let mut bill = 0;
        if q.kind == "refuel" {
            let m = market.ok_or_else(|| conflict("Fuel unavailable"))?;
            let pricing = w.get::<MarketPricing>(m).unwrap();
            let free = pricing.supply.get(&Commodity::Fuel).copied().unwrap_or(0.) - q.units as f32;
            let tank = w.get::<ShipFuel>(e).unwrap();
            if free < 0. || tank.fuel > tank.fuel_capacity * 0.20 {
                return Err(conflict("Fuel request changed"));
            }
            bill = (pricing.price(Commodity::Fuel) * q.units as f32).ceil() as i64;
            let facility = w.get::<MarketIdentity>(m).unwrap().facility;
            sale = Some((
                m,
                free,
                facility,
                w.get::<FacilityOperations>(facility).unwrap().credits + bill,
                (tank.fuel + q.units as f32).min(tank.fuel_capacity),
            ));
        }
        let funds = w.get::<ShipEconomy>(e).unwrap().credits
            - bill
            - if q.lot.is_some() { 0 } else { q.fee };
        if funds < 0 {
            return Err(conflict("Vessel cannot fund this service"));
        }
        checkpoint(w, store, tick, self.pool, self.writes, self.flush).await?;
        let mut tx = self.pool.begin().await.map_err(storage)?;
        let fix = pilot(&mut tx, cmd).await?;
        if let Some(lot) = &q.lot {
            station::reserve(&mut tx, store, lot, &q, &cmd.captain, tick).await?;
        }
        if rendezvous::is_kind(q.kind) {
            let sector = &PORTS.get().unwrap()[&q.origin].sector;
            let mut on_board = false;
            if q.lot.is_some()
                && req.site.is_some_and(|site| {
                    format!("port-{site}") == q.dest || format!("port-{site}") == q.origin
                })
            {
                on_board = if cmd.captain.starts_with("player-") {
                    sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM captain_berths WHERE captain=? AND departed IS NULL AND port=?)").bind(&cmd.captain).bind(req.site).fetch_one(&mut *tx).await.map_err(storage)?
                } else {
                    true
                };
            }
            if !on_board && !fix.as_ref().is_some_and(|p| &p.sector == sector) {
                return Err(conflict("Take the helm in this sector"));
            }
        } else if !in_range(
            fix.as_ref(),
            &q.origin,
            &q.dest,
            progress,
            if sale.is_some() {
                REFUEL_RANGE
            } else {
                FORMATION
            },
        ) {
            return Err(conflict(if sale.is_some() {
                "Fly within 250 m to transfer fuel"
            } else {
                "Join the vessel within 650 m"
            }));
        }
        let inserted=sqlx::query("INSERT OR IGNORE INTO captain_services(captain,ship,name,kind,origin,dest,leg,started,fee,joined,progress,observed,local_fix,stamp)
          VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)").bind(&cmd.captain).bind(&req.ship).bind(name).bind(q.kind).bind(&q.origin).bind(&q.dest).bind(q.leg)
          .bind(tick as i64).bind(q.fee).bind(progress).bind(progress).bind(tick as i64).bind(json!(fix).to_string()).bind(now_ms())
          .execute(&mut *tx).await.map_err(storage)?;
        if inserted.rows_affected() != 1 {
            return Err(conflict("Service already claimed"));
        }
        if rendezvous::is_kind(q.kind) {
            let stage = if q.kind == "tanker" { "supply" } else { "meet" };
            sqlx::query("UPDATE captain_services SET phase=?,good=?,units=?,lot=? WHERE id=?")
                .bind(stage)
                .bind(&q.good)
                .bind(q.units)
                .bind(&q.lot)
                .bind(inserted.last_insert_rowid())
                .execute(&mut *tx)
                .await
                .map_err(storage)?;
        }
        let dbid = w.get::<ShipIdentity>(e).unwrap().db_id;
        sqlx::query("UPDATE ships SET credits=?,fuel=COALESCE(?,fuel) WHERE id=?")
            .bind(funds)
            .bind(sale.map(|s| s.4))
            .bind(dbid)
            .execute(&mut *tx)
            .await
            .map_err(storage)?;
        if let Some((m, free, facility, balance, _)) = sale {
            sqlx::query("UPDATE markets SET supply=json_set(supply,'$.fuel',?) WHERE id=?")
                .bind(free)
                .bind(w.get::<MarketIdentity>(m).unwrap().db_id)
                .execute(&mut *tx)
                .await
                .map_err(storage)?;
            sqlx::query("UPDATE facilities SET credits=? WHERE id=?")
                .bind(balance)
                .bind(w.get::<FacilityIdentity>(facility).unwrap().db_id)
                .execute(&mut *tx)
                .await
                .map_err(storage)?;
        }
        tx.commit().await.map_err(storage)?;
        if let Some(lot) = &q.lot {
            store.contracts.accept(lot, cmd.captain.clone(), tick);
        }
        w.get_mut::<ShipEconomy>(e).unwrap().credits = funds;
        if let Some((m, free, facility, balance, fuel)) = sale {
            w.get_mut::<MarketPricing>(m)
                .unwrap()
                .supply
                .insert(Commodity::Fuel, free);
            w.get_mut::<FacilityOperations>(facility).unwrap().credits = balance;
            w.get_mut::<ShipFuel>(e).unwrap().fuel = fuel;
        }
        Ok(Json(latest(self.pool, &cmd.captain).await?))
    }

    async fn finish(
        &self,
        w: &mut World,
        store: &mut AgentStore,
        tick: u64,
        job: &Job,
        status: &str,
        measure: Option<Progress>,
    ) -> Result<(), Failure> {
        // Commit the actual arrival/departure checkpoint before settling or refunding escrow.
        checkpoint(w, store, tick, self.pool, self.writes, self.flush).await?;
        let mut tx = self.pool.begin().await.map_err(storage)?;
        let done=sqlx::query("UPDATE captain_services SET status=?,progress=COALESCE(?,progress),
            covered=COALESCE(?,covered),nearby=COALESCE(?,nearby),observed=? WHERE id=? AND status='active'")
            .bind(status).bind(measure.map(|s|s.fraction)).bind(measure.map(|s|s.covered)).bind(measure.map(|s|s.near))
            .bind(tick as i64).bind(job.id).execute(&mut *tx).await.map_err(storage)?;
        if let Some(lot) = &job.lot {
            station::advance(&mut tx, lot, job.id, "accepted", "posted").await?;
        }
        let refund =
            store.ship_by_id.get(&job.ship).copied().filter(|_| {
                job.lot.is_none() && status != "completed" && done.rows_affected() == 1
            });
        let fee = job.fee;
        if let Some(e) = refund {
            sqlx::query("UPDATE ships SET credits=? WHERE id=?")
                .bind(w.get::<ShipEconomy>(e).unwrap().credits + fee)
                .bind(w.get::<ShipIdentity>(e).unwrap().db_id)
                .execute(&mut *tx)
                .await
                .map_err(storage)?;
        }
        tx.commit().await.map_err(storage)?;
        if let Some(lot) = &job.lot {
            store.contracts.release(lot, None);
        }
        if let Some(e) = refund {
            w.get_mut::<ShipEconomy>(e).unwrap().credits += fee;
        }
        Ok(())
    }
    pub async fn observe(
        &mut self,
        w: &mut World,
        store: &mut AgentStore,
        cache: &SnapshotCache,
        tick: u64,
    ) -> Result<bool, Failure> {
        #[derive(sqlx::FromRow)]
        struct Watch {
            #[sqlx(flatten)]
            job: Job,
            observed: i64,
            started: i64,
            fix: Option<String>,
        }
        let rows:Vec<Watch>=sqlx::query_as("SELECT j.*,CASE WHEN j.captain LIKE 'player-%' THEN
            (SELECT f.frame FROM captain_flights f JOIN captain_berths b USING(captain) WHERE f.captain=j.captain AND b.departed IS NOT NULL AND f.sampled>=?1)
            WHEN j.stamp>=?1 THEN j.local_fix END AS fix FROM captain_services j WHERE status='active'")
            .bind(now_ms()-6000).fetch_all(self.pool).await.map_err(storage)?;
        self.convoys.clear();
        let mut new_samples = HashMap::new();
        let mut active = false;
        for row in rows {
            let j = row.job;
            let mut result = None;
            let mut observation = None;
            let mut terminal_measure = None;
            if rendezvous::is_kind(&j.kind) {
                let same = cache.ships.get(&j.ship).is_some_and(|s| {
                    s.transit.as_ref().is_some_and(|t| {
                        t.departure_tick as i64 == j.leg && t.from == j.origin && t.to == j.dest
                    })
                });
                if j.phase == "deliver" || j.phase == "return" {
                    // No live vessel observation is needed until the captain acts.
                    continue;
                } else if same {
                    self.convoys.insert(j.ship.clone(), (j.leg as u64, 20.));
                } else if rendezvous::carrying(&j) {
                    sqlx::query(
                        "UPDATE captain_services SET phase='return' WHERE id=? AND status='active'",
                    )
                    .bind(j.id)
                    .execute(self.pool)
                    .await
                    .map_err(storage)?;
                } else {
                    result = Some("lost");
                }
            } else if let Some(ship) = cache.ships.get(&j.ship) {
                if j.kind == "refuel" {
                    if ship
                        .transit
                        .as_ref()
                        .is_some_and(|t| t.from == j.origin && t.distance_travelled > 0.)
                    {
                        result = Some("completed")
                    } else if tick.saturating_sub(row.started as u64) > 2400 {
                        result = Some("expired")
                    }
                } else {
                    let same = ship.transit.as_ref().is_some_and(|t| {
                        t.departure_tick as i64 == j.leg && t.from == j.origin && t.to == j.dest
                    });
                    let arrived = ship.location_name.as_deref() == Some(&j.dest);
                    let f = if same {
                        fraction(&ship).max(j.progress)
                    } else {
                        1.
                    };
                    let fix = row.fix.and_then(|s| serde_json::from_str(&s).ok());
                    let near = in_range(fix.as_ref(), &j.origin, &j.dest, f, FORMATION);
                    let previous = self.samples.get(&j.id).copied().unwrap_or(Progress {
                        tick: row.observed,
                        fraction: j.progress,
                        covered: j.covered,
                        near: j.nearby,
                    });
                    let sample = previous.sample(tick as i64, f, near);
                    if !same {
                        terminal_measure = Some(sample);
                        result = Some(if arrived && sample.earned(j.joined) {
                            "completed"
                        } else {
                            "lost"
                        });
                    } else {
                        self.convoys.insert(j.ship.clone(), (j.leg as u64, 120.));
                        new_samples.insert(j.id, sample);
                        if tick.is_multiple_of(8) || near != previous.near {
                            observation = Some((sample.fraction, sample.covered, near));
                        }
                    }
                }
            } else {
                result = Some("lost")
            }
            if let Some(status) = result {
                self.finish(w, store, tick, &j, status, terminal_measure)
                    .await?;
            } else {
                active = true;
                if let Some((f, covered, near)) = observation {
                    sqlx::query("UPDATE captain_services SET progress=?,covered=?,nearby=?,observed=? WHERE id=? AND status='active'")
                        .bind(f).bind(covered).bind(near).bind(tick as i64).bind(j.id).execute(self.pool).await.map_err(storage)?;
                }
            }
        }
        self.samples = new_samples;
        Ok(active)
    }
}

#[cfg(test)]
mod tests {
    use super::Progress;
    #[test]
    fn formation_requires_continuous_observations_and_presence_at_arrival() {
        let start = Progress {
            tick: 2,
            fraction: 0.2,
            covered: 0.,
            near: true,
        };
        let detached = start.sample(3, 0.3, false).sample(4, 0.5, true);
        assert_eq!(detached.covered, 0.);
        assert!(!detached.sample(5, 1., true).earned(0.2));
        let recovered = start.sample(90, 0.95, true);
        assert!(!recovered.sample(91, 1., true).earned(0.2));
        let present = start.sample(3, 0.9, true);
        assert!(present.sample(4, 1., true).earned(0.2));
        assert!(!present.sample(4, 1., false).earned(0.2));
        assert_eq!(present.sample(4, 0.1, true).covered, present.covered);
    }
}
