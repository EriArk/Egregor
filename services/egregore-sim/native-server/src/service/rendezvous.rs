// SPDX-License-Identifier: MIT
//! Moving handoffs share the native service ledger. A transfer is committed with its
//! custody record before its effects are mirrored into the tick-owned ECS.
use super::*;
use sim_core::agents::facility::{FacilityCrew, FacilityCrewSnapshot};
use sim_core::agents::ship::{ShipCargo, ShipCrew, ShipTransit};

const LINK_RANGE: f64 = 180.;
const PORT_RANGE: f64 = 250.;

pub(super) async fn migrate(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    let old: bool = sqlx::query_scalar(
        "SELECT NOT EXISTS(SELECT 1 FROM pragma_table_info('captain_services') WHERE name='phase')",
    )
    .fetch_one(&mut *tx)
    .await?;
    if old {
        sqlx::raw_sql(
            "ALTER TABLE captain_services ADD COLUMN phase TEXT NOT NULL DEFAULT '';
        ALTER TABLE captain_services ADD COLUMN supply_cost INTEGER NOT NULL DEFAULT 0;
        ALTER TABLE captain_services ADD COLUMN good TEXT NOT NULL DEFAULT '';
        ALTER TABLE captain_services ADD COLUMN units INTEGER NOT NULL DEFAULT 0;",
        )
        .execute(&mut *tx)
        .await?;
    }
    if !sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS(SELECT 1 FROM pragma_table_info('captain_services') WHERE name='lot')",
    )
    .fetch_one(&mut *tx)
    .await?
    {
        sqlx::query("ALTER TABLE captain_services ADD COLUMN lot TEXT")
            .execute(&mut *tx)
            .await?;
    }
    sqlx::raw_sql("CREATE UNIQUE INDEX IF NOT EXISTS rendezvous_leg ON captain_services(ship,leg,kind)
        WHERE kind IN ('tanker','transship','evacuate') AND status IN ('active','completed');
        CREATE TABLE IF NOT EXISTS rescue_complements(ship_id INTEGER PRIMARY KEY REFERENCES ships(id) ON DELETE CASCADE,size INTEGER NOT NULL);")
        .execute(&mut *tx).await?;
    tx.commit().await?;
    Ok(())
}

// Upstream recreates crew complements from the hull class when loading ships.
pub async fn restore_crew(
    pool: &SqlitePool,
    w: &mut World,
    store: &AgentStore,
) -> anyhow::Result<()> {
    let sizes: HashMap<i64, i64> = sqlx::query_as("SELECT ship_id,size FROM rescue_complements")
        .fetch_all(pool)
        .await?
        .into_iter()
        .collect();
    for &e in store.ship_by_id.values() {
        if let Some(size) = w
            .get::<ShipIdentity>(e)
            .and_then(|ship| sizes.get(&ship.db_id))
        {
            w.get_mut::<ShipCrew>(e).unwrap().size = *size as u32;
        }
    }
    Ok(())
}

pub(super) fn is_kind(kind: &str) -> bool {
    matches!(kind, "tanker" | "transship" | "evacuate")
}
pub(super) fn carrying(j: &Job) -> bool {
    j.phase == "deliver" || j.phase == "return" || (j.kind == "tanker" && j.phase == "meet")
}

pub(super) fn proposal(cache: &SnapshotCache, s: &ShipSnapshot) -> Option<Offer> {
    let t = s.transit.as_ref()?;
    let low = s.fuel_capacity > 0. && s.fuel <= s.fuel_capacity * 0.20;
    let (kind, good, units, fee) = if s.crew.size > 1
        && (s.crew.health < 40
            || (low && s.fuel <= s.fuel_capacity * 0.08)
            || (s.crew.hunger >= 80 && s.crew.fatigue >= 85))
    {
        ("evacuate", "crew", 1, 600)
    } else if low {
        let m = cache.markets.get(&format!("market-{}", t.from))?;
        let n = (s.fuel_capacity * 0.55 - s.fuel).ceil().clamp(1., 12.) as i64;
        let price = m
            .prices
            .get("fuel")
            .copied()
            .unwrap_or(Commodity::Fuel.base_price());
        if m.supply.get("fuel").copied().unwrap_or(0.) < n as f32
            || s.credits < 300 + (price * n as f32).ceil() as i64
        {
            return None;
        }
        ("tanker", "fuel", n, 300)
    } else {
        let plans = cache.station_pickups.read().unwrap();
        let plan = plans.get(&s.id)?;
        return Some(Offer {
            kind: "transship",
            lot: Some(plan.lot.clone()),
            good: plan.pickup.good.as_str().into(),
            origin: t.from.clone(),
            dest: t.to.clone(),
            leg: t.departure_tick as i64,
            units: i64::from(plan.pickup.units),
            fee: plan.fee,
        });
    };
    (s.credits >= fee).then(|| Offer {
        kind,
        lot: None,
        good: good.into(),
        origin: t.from.clone(),
        dest: t.to.clone(),
        leg: t.departure_tick as i64,
        fee,
        units,
    })
}

enum Effect {
    Stock(Entity, Commodity, f32),
    Fuel(Entity, f32),
    Wallet(Entity, i64),
    Till(Entity, i64),
    Cargo(Entity, Commodity, u32),
    Crew(Entity, u32),
    PortCrew(Entity, u16),
}
impl Effect {
    async fn persist(&self, w: &World, tx: &mut Transaction<'_, Sqlite>) -> Result<(), Failure> {
        let q=match *self {
            Self::Stock(e,g,n)=>sqlx::query("UPDATE markets SET supply=json_set(supply,?,?) WHERE id=?")
                .bind(format!("$.{}",g.as_str())).bind(n).bind(w.get::<MarketIdentity>(e).unwrap().db_id),
            Self::Fuel(e,n)=>sqlx::query("UPDATE ships SET fuel=? WHERE id=?").bind(n).bind(w.get::<ShipIdentity>(e).unwrap().db_id),
            Self::Wallet(e,n)=>sqlx::query("UPDATE ships SET credits=? WHERE id=?").bind(n).bind(w.get::<ShipIdentity>(e).unwrap().db_id),
            Self::Till(e,n)=>sqlx::query("UPDATE facilities SET credits=? WHERE id=?").bind(n).bind(w.get::<FacilityIdentity>(e).unwrap().db_id),
            Self::Cargo(e,g,n)=>sqlx::query("UPDATE ships SET cargo=CASE WHEN ?=0 THEN json_remove(cargo,?) ELSE json_set(cargo,?,?) END WHERE id=?")
                .bind(n).bind(format!("$.{}",g.as_str())).bind(format!("$.{}",g.as_str())).bind(n).bind(w.get::<ShipIdentity>(e).unwrap().db_id),
            Self::PortCrew(e,n)=>{
                let mut crew=FacilityCrewSnapshot::from(w.get::<FacilityCrew>(e).unwrap());
                crew.crew_count=n;
                sqlx::query("UPDATE facilities SET crew_state=? WHERE id=?").bind(json!(crew).to_string()).bind(w.get::<FacilityIdentity>(e).unwrap().db_id)
            }
            Self::Crew(e,n)=>sqlx::query("INSERT INTO rescue_complements(ship_id,size) VALUES(?,?) ON CONFLICT(ship_id) DO UPDATE SET size=excluded.size")
                .bind(w.get::<ShipIdentity>(e).unwrap().db_id).bind(n),
        };
        if q.execute(&mut **tx).await.map_err(storage)?.rows_affected() != 1 {
            return Err(conflict("Transfer participant changed"));
        }
        Ok(())
    }
    fn apply(self, w: &mut World) {
        match self {
            Self::Stock(e, g, n) => {
                w.get_mut::<MarketPricing>(e).unwrap().supply.insert(g, n);
            }
            Self::Fuel(e, n) => w.get_mut::<ShipFuel>(e).unwrap().fuel = n,
            Self::Wallet(e, n) => w.get_mut::<ShipEconomy>(e).unwrap().credits = n,
            Self::Till(e, n) => w.get_mut::<FacilityOperations>(e).unwrap().credits = n,
            Self::PortCrew(e, n) => {
                let mut crew = w.get_mut::<FacilityCrew>(e).unwrap();
                crew.crew_count = n;
                crew.dirty = true;
            }
            Self::Crew(e, n) => w.get_mut::<ShipCrew>(e).unwrap().size = n,
            Self::Cargo(e, g, n) => {
                let mut hold = w.get_mut::<ShipCargo>(e).unwrap();
                if n == 0 {
                    hold.cargo.remove(&g);
                    hold.cargo_age.remove(&g);
                    hold.cargo_origin.remove(&g);
                } else {
                    hold.cargo.insert(g, n);
                }
            }
        }
    }
}

impl Tracker<'_> {
    pub(super) async fn transfer(
        &self,
        cmd: &Command,
        w: &mut World,
        store: &mut AgentStore,
        tick: u64,
        j: &Job,
    ) -> Reply {
        use Action::{Collect, Deliver, Return};
        if !is_kind(&j.kind) {
            return Err(conflict("This order has no transfer"));
        }
        if j.status != "active" || matches!(cmd.req.action, Collect) && carrying(j) {
            return Ok(Json(json!(j)));
        }
        // Phase and verb are both checked, so a retried pickup cannot deliver its own load.
        let (at_port, phase, status) = match (j.kind.as_str(), j.phase.as_str(), &cmd.req.action) {
            ("tanker", "supply", Collect) => (Some(&j.origin), "meet", "active"),
            ("tanker", "meet", Deliver) => (None, "done", "completed"),
            ("tanker", "meet" | "return", Return) => (Some(&j.origin), "returned", "cancelled"),
            ("transship" | "evacuate", "meet", Collect) => (None, "deliver", "active"),
            ("transship" | "evacuate", "deliver", Deliver) => (Some(&j.dest), "done", "completed"),
            _ => return Err(conflict("Review the current transfer step")),
        };
        let vessel = store.ship_by_id.get(&j.ship).copied();
        checkpoint(w, store, tick, self.pool, self.writes, self.flush).await?;
        let mut tx = self.pool.begin().await.map_err(storage)?;
        let fix = pilot(&mut tx, cmd).await?;
        if let Some(port) = at_port {
            let docked = if cmd.captain.starts_with("player-") {
                sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM captain_berths WHERE captain=? AND departed IS NULL AND 'port-'||port=?)")
                    .bind(&cmd.captain).bind(port).fetch_one(&mut *tx).await.map_err(storage)?
            } else {
                false
            };
            if !docked && !in_range(fix.as_ref(), port, port, 0., PORT_RANGE) {
                return Err(conflict("Approach the marked port within 250 m"));
            }
        }
        let mut effects = vec![];
        let mut supply_cost = j.supply_cost;
        if at_port.is_none() || phase == "meet" {
            let e = vessel.ok_or_else(|| conflict("Vessel has left"))?;
            let motion = w
                .get::<ShipTransit>(e)
                .and_then(|s| s.transit.as_ref())
                .filter(|t| {
                    t.from == j.origin && t.to == j.dest && t.departure_tick as i64 == j.leg
                })
                .ok_or_else(|| conflict("Rendezvous window closed"))?;
            let f = if motion.distance_total > 0. {
                (motion.distance_travelled / motion.distance_total).clamp(0., 1.)
            } else {
                0.
            };
            if at_port.is_none()
                && !in_range(fix.as_ref(), &j.origin, &j.dest, f as f64, LINK_RANGE)
            {
                return Err(conflict("Close within 180 m of the vessel"));
            }
            if at_port.is_none() {
                effects.push(match j.kind.as_str() {
                    "tanker" => {
                        let t = w.get::<ShipFuel>(e).unwrap();
                        if t.fuel_capacity - t.fuel < j.units as f32 {
                            return Err(conflict("Tank full; return fuel to supplier"));
                        }
                        Effect::Fuel(e, t.fuel + j.units as f32)
                    }
                    "evacuate" => {
                        let crew = w.get::<ShipCrew>(e).unwrap();
                        if crew.size <= 1 {
                            return Err(conflict("No crewmate available for transfer"));
                        }
                        Effect::Crew(e, crew.size - 1)
                    }
                    _ => {
                        let g = Commodity::parse(&j.good)
                            .ok_or_else(|| conflict("Unknown consignment"))?;
                        let hold = w.get::<ShipCargo>(e).unwrap();
                        if w.get::<ShipEconomy>(e)
                            .unwrap()
                            .active_contract_id
                            .is_some()
                        {
                            return Err(conflict("Cargo is committed to another contract"));
                        }
                        let n = hold
                            .cargo
                            .get(&g)
                            .copied()
                            .unwrap_or(0)
                            .checked_sub(j.units as u32)
                            .ok_or_else(|| conflict("Freight no longer aboard"))?;
                        Effect::Cargo(e, g, n)
                    }
                });
            }
        }
        if let Some(port) = at_port.filter(|_| j.kind != "evacuate") {
            let g = Commodity::parse(&j.good).ok_or_else(|| conflict("Unknown consignment"))?;
            let m = *store
                .market_by_id
                .get(&format!("market-{port}"))
                .ok_or_else(|| conflict("Port market unavailable"))?;
            let pricing = w.get::<MarketPricing>(m).unwrap();
            let stock = pricing.supply.get(&g).copied().unwrap_or(0.);
            if phase == "meet" {
                let e = vessel.unwrap();
                let cost = (pricing.price(g) * j.units as f32).ceil() as i64;
                let balance = w.get::<ShipEconomy>(e).unwrap().credits - cost;
                if balance < 0 || stock < j.units as f32 {
                    return Err(conflict("Supplier can no longer fill the order"));
                }
                supply_cost = cost;
                effects.extend([
                    Effect::Stock(m, g, stock - j.units as f32),
                    Effect::Wallet(e, balance),
                ]);
            } else {
                effects.push(Effect::Stock(m, g, stock + j.units as f32));
            }
        }
        if j.kind == "evacuate" && phase == "done" {
            let m = *store
                .market_by_id
                .get(&format!("market-{}", j.dest))
                .ok_or_else(|| conflict("Receiving station unavailable"))?;
            let port = w.get::<MarketIdentity>(m).unwrap().facility;
            let count = w
                .get::<FacilityCrew>(port)
                .ok_or_else(|| conflict("Receiving crew unavailable"))?
                .crew_count;
            effects.push(Effect::PortCrew(
                port,
                count
                    .checked_add(1)
                    .ok_or_else(|| conflict("Station crew is full"))?,
            ));
        }
        if j.kind == "tanker" && status == "completed" {
            let m = *store
                .market_by_id
                .get(&format!("market-{}", j.origin))
                .ok_or_else(|| conflict("Supplier unavailable"))?;
            let port = w.get::<MarketIdentity>(m).unwrap().facility;
            effects.push(Effect::Till(
                port,
                w.get::<FacilityOperations>(port).unwrap().credits + supply_cost,
            ));
        }
        if status == "cancelled" {
            if let Some(e) = vessel {
                effects.push(Effect::Wallet(
                    e,
                    w.get::<ShipEconomy>(e).unwrap().credits + j.fee + supply_cost,
                ));
            }
        }
        if let Some(lot) = &j.lot {
            if phase == "deliver" {
                station::advance(&mut tx, lot, j.id, "accepted", "picked_up").await?;
                let e = vessel.unwrap();
                let value = station::goods_value(&j.good, j.units)?;
                effects.push(Effect::Wallet(
                    e,
                    w.get::<ShipEconomy>(e).unwrap().credits + value,
                ));
            } else {
                station::advance(&mut tx, lot, j.id, "picked_up", "paid").await?;
            }
        }
        for effect in &effects {
            effect.persist(w, &mut tx).await?;
        }
        let updated=sqlx::query("UPDATE captain_services SET phase=?,status=?,observed=?,supply_cost=? WHERE id=? AND phase=? AND status='active'")
            .bind(phase).bind(status).bind(tick as i64).bind(if status=="active"{supply_cost}else{0}).bind(j.id).bind(&j.phase).execute(&mut *tx).await.map_err(storage)?;
        if updated.rows_affected() != 1 {
            return Err(conflict("Transfer state changed"));
        }
        let reply = latest(&mut *tx, &cmd.captain).await?;
        tx.commit().await.map_err(storage)?;
        if let Some(lot) = &j.lot {
            if phase == "deliver" {
                store.contracts.mark_picked_up(lot);
            } else {
                store.contracts.mark_delivered(lot);
            }
        }
        for effect in effects {
            effect.apply(w);
        }
        Ok(Json(reply))
    }
}
