// SPDX-License-Identifier: MIT
//! Request small native delivery lots for unmet market demand on local flight lanes.
use bevy_ecs::prelude::World;
use sim_core::{
    agents::{
        facility::{FacilityIdentity, FacilityLifecycle, FacilityOperations},
        market::{MarketIdentity, MarketPricing},
    },
    economy::{
        commodities::Commodity,
        contracts::{ContractStatus, ContractType},
    },
    simulation::spawner::AgentStore,
    world::registry::WorldRegistry,
};
use std::collections::{HashMap, HashSet};

pub fn replenish(world: &mut World, store: &mut AgentStore, registry: &WorldRegistry, tick: u64) {
    let mut occupied = HashSet::new();
    let mut promised = HashMap::new();
    for c in store.contracts.iter().filter(|c| {
        c.contract_type == ContractType::Delivery
            && matches!(
                c.status,
                ContractStatus::Posted | ContractStatus::Accepted | ContractStatus::PickedUp
            )
    }) {
        occupied.insert(c.destination_location.clone());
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
        if occupied.contains(&location) {
            continue;
        }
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
            if demand < 1.0 || stock >= demand * 2.0 {
                continue;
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
            store.contracts.post_delivery_for(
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
            let mut ops = world.get_mut::<FacilityOperations>(facility).unwrap();
            ops.credits -= payment;
            ops.dirty = true;
            *promised.entry((source, good)).or_default() += qty;
        }
    }
}
