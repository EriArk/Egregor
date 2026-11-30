// SPDX-License-Identifier: MIT
//! Request small native delivery lots for unmet market demand on local flight lanes.
use bevy_ecs::prelude::World;
use sim_core::{
    agents::{
        facility::{FacilityIdentity, FacilityLifecycle, FacilityOperations},
        market::{MarketIdentity, MarketPricing},
        ship::{ShipCargo, ShipCrew, ShipEconomy, ShipFuel, ShipIdentity, ShipTransit},
    },
    economy::{
        commodities::Commodity,
        contracts::{ContractStatus, ContractType},
    },
    simulation::spawner::AgentStore,
    world::registry::WorldRegistry,
};
use std::collections::{HashMap, HashSet};

pub const STATION_SUPPLY: &str = "regional_supply";

#[derive(Clone)]
pub struct Pickup {
    pub ship: String,
    pub name: String,
    pub origin: String,
    pub dest: String,
    pub leg: i64,
    pub good: Commodity,
    pub units: u32,
    remaining: f32,
}
#[derive(Clone)]
pub struct Allocation {
    pub pickup: Pickup,
    pub lot: String,
    pub fee: i64,
}
fn inbound(w: &World, store: &AgentStore) -> Vec<Pickup> {
    let mut loads = Vec::new();
    for &e in store.ship_by_id.values() {
        let Some(t) = w.get::<ShipTransit>(e).and_then(|s| s.transit.as_ref()) else {
            continue;
        };
        let Some(length) = crate::service::local_lane(&t.from, &t.to) else {
            continue;
        };
        if length < 2000. {
            continue;
        }
        let progress = if t.distance_total > 0. {
            t.distance_travelled / t.distance_total
        } else {
            0.
        };
        if !(0.0..0.85).contains(&progress) {
            continue;
        }
        let tank = w.get::<ShipFuel>(e).unwrap();
        let crew = w.get::<ShipCrew>(e).unwrap();
        if w.get::<ShipEconomy>(e)
            .unwrap()
            .active_contract_id
            .is_some()
            || tank.fuel <= 0.2 * tank.fuel_capacity
            || (crew.size > 1 && (crew.health < 40. || (crew.hunger >= 80. && crew.fatigue >= 85.)))
        {
            continue;
        }
        let id = w.get::<ShipIdentity>(e).unwrap();
        for (&good, &units) in &w.get::<ShipCargo>(e).unwrap().cargo {
            if units > 0 {
                loads.push(Pickup {
                    ship: id.id.clone(),
                    name: id.name.clone(),
                    origin: t.from.clone(),
                    dest: t.to.clone(),
                    leg: t.departure_tick as i64,
                    good,
                    units: units.min(4),
                    remaining: length as f32 * (1. - progress),
                });
            }
        }
    }
    loads.sort_by(|a, b| {
        a.remaining
            .total_cmp(&b.remaining)
            .then_with(|| a.ship.cmp(&b.ship))
            .then_with(|| a.good.as_str().cmp(b.good.as_str()))
    });
    loads
}

// Match posted, prepaid needs to real uncommitted holds. The station board and
// radio read the same assignment, with one moving pickup per ship and per order.
pub fn allocations(w: &World, store: &AgentStore) -> HashMap<String, Allocation> {
    let loads = inbound(w, store);
    let mut result = HashMap::new();
    let mut posted: Vec<_> = store
        .contracts
        .posted()
        .into_iter()
        .filter(|c| c.mission_category.as_deref() == Some(STATION_SUPPLY))
        .collect();
    posted.sort_by_key(|c| (c.posted_at_tick, &c.id));
    for c in posted {
        let value = c.commodity.base_price() as i64 * i64::from(c.quantity);
        if c.initial_payment <= value {
            continue;
        }
        if let Some(p) = loads.iter().find(|p| {
            p.dest == c.destination_location
                && p.good == c.commodity
                && p.units >= c.quantity
                && !result.contains_key(&p.ship)
        }) {
            let mut pickup = p.clone();
            pickup.units = c.quantity;
            result.insert(
                p.ship.clone(),
                Allocation {
                    pickup,
                    lot: c.id.clone(),
                    fee: c.initial_payment - value,
                },
            );
        }
    }
    result
}

pub fn replenish(world: &mut World, store: &mut AgentStore, registry: &WorldRegistry, tick: u64) {
    let loads = inbound(world, store);
    let mut occupied = HashSet::new();
    let mut promised = HashMap::new();
    for c in store.contracts.iter().filter(|c| {
        c.contract_type == ContractType::Delivery
            && matches!(
                c.status,
                ContractStatus::Posted | ContractStatus::Accepted | ContractStatus::PickedUp
            )
    }) {
        occupied.insert((c.destination_location.clone(), c.commodity));
        if c.status == ContractStatus::Posted {
            *promised
                .entry((c.source_location.clone(), c.commodity))
                .or_insert(0u32) += c.quantity;
        }
    }
    let mut ports: Vec<_> = store.market_by_id.values().copied().collect();
    ports.sort_by_key(|&e| world.get::<MarketIdentity>(e).unwrap().db_id);
    for dest in ports {
        let market = world.get::<MarketIdentity>(dest).unwrap();
        let location = market.facility_location.clone();

        let facility = market.facility;
        if world
            .get::<FacilityLifecycle>(facility)
            .is_some_and(|f| f.abandoned)
        {
            continue;
        }
        let issuer = world.get::<FacilityIdentity>(facility).unwrap();
        let credits = world.get::<FacilityOperations>(facility).unwrap().credits;
        let buyer = world.get::<MarketPricing>(dest).unwrap();
        let mut best = None;
        for &good in Commodity::ALL {
            let demand = buyer.demand.get(&good).copied().unwrap_or_default();
            let stock = buyer.supply.get(&good).copied().unwrap_or_default();
            if occupied.contains(&(location.clone(), good)) || demand < 1.0 || stock >= demand * 2.0
            {
                continue;
            }
            // Keep a usable warehouse as the fallback origin of the same lot.
            // If the inbound hold is the only supply, its departure port remains
            // a valid routing anchor; a warehouse quote still requires free stock.
            if let Some(p) = loads.iter().find(|p| p.dest == location && p.good == good) {
                let qty = p.units.min((demand * 3. - stock).floor() as u32);
                let value = good.base_price() as i64 * i64::from(qty);
                let payment = value + value / 3 + i64::from(qty);
                if qty > 0 && payment <= credits {
                    let source = registry
                        .reachable_from(&location)
                        .iter()
                        .filter_map(|route| {
                            let e = store.market_by_id.get(&format!("market-{}", route.to))?;
                            let m = world.get::<MarketPricing>(*e)?;
                            let free = m.supply.get(&good).copied().unwrap_or_default()
                                - 2. * m.demand.get(&good).copied().unwrap_or_default()
                                - promised
                                    .get(&(route.to.clone(), good))
                                    .copied()
                                    .unwrap_or_default() as f32;
                            (free >= qty as f32
                                && (m.price(good) * qty as f32).ceil() < (payment as f32))
                                .then_some(route)
                        })
                        .min_by_key(|route| (route.distance, &route.to))
                        .map_or_else(|| p.origin.clone(), |r| r.to.clone());
                    let score = (demand - stock / 2.) / demand + 0.05;
                    if best
                        .as_ref()
                        .is_none_or(|&(previous, _, _, _, _)| score > previous)
                    {
                        best = Some((score, good, qty, payment, source));
                    }
                }
            }
            for route in registry.reachable_from(&location) {
                let Some(&source) = store.market_by_id.get(&format!("market-{}", route.to)) else {
                    continue;
                };
                let seller = world.get::<MarketPricing>(source).unwrap();
                let held = promised
                    .get(&(route.to.clone(), good))
                    .copied()
                    .unwrap_or_default();
                let free = seller.supply.get(&good).copied().unwrap_or_default()
                    - seller.demand.get(&good).copied().unwrap_or_default() * 2.0
                    - held as f32;
                let qty = free.min(demand * 3.0 - stock).clamp(0.0, 20.0).floor() as u32;
                if qty == 0 {
                    continue;
                }
                let goods = (seller.price(good) * qty as f32).ceil() as i64;
                let payment = goods + goods / 3 + qty as i64;
                if payment > credits {
                    continue;
                }
                // Prefer the shortest stock coverage, then the cheaper unit haul.
                let score = (demand - stock / 2.0) / demand
                    - seller.price(good) * 0.0001
                    - route.distance as f32 * 0.00001;
                if best
                    .as_ref()
                    .is_none_or(|&(previous, _, _, _, _)| score > previous)
                {
                    best = Some((score, good, qty, payment, route.to.clone()));
                }
            }
        }
        if let Some((_, good, qty, payment, source)) = best {
            let id = store.contracts.post_delivery_for(
                issuer.id.clone(),
                Some(issuer.faction_id.clone()),
                good,
                qty,
                source.clone(),
                location,
                payment,
                tick,
                300,
            );
            store.contracts.get_mut(&id).unwrap().mission_category = Some(STATION_SUPPLY.into());
            let mut ops = world.get_mut::<FacilityOperations>(facility).unwrap();
            ops.credits -= payment;
            ops.dirty = true;
            *promised.entry((source, good)).or_default() += qty;
        }
    }
}
