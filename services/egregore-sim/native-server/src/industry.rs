// SPDX-License-Identifier: MIT
//! Regional station workshops use the same sellable stock as freight and NPCs.
use bevy_ecs::prelude::World;
use serde::Deserialize;
use serde_json::{json, Value};
use sim_core::{
    agents::{
        facility::FacilityLifecycle,
        market::{MarketFlow, MarketIdentity, MarketPricing},
    },
    economy::{
        commodities::Commodity,
        recipes::{self, Recipe},
    },
    simulation::spawner::AgentStore,
};
use std::{collections::HashMap, path::Path, sync::OnceLock};

#[derive(Deserialize)]
struct Definition {
    title: String,
    product: String,
    inputs: HashMap<Commodity, u32>,
    output: Commodity,
    quantity: u32,
    capacity: u32,
    cycle: u64,
    legacy_export: Commodity,
}
struct Line {
    def: Definition,
    inputs: Vec<(Commodity, u32)>,
    outputs: [(Commodity, u32); 1],
}
static LINES: OnceLock<HashMap<String, Line>> = OnceLock::new();

pub fn init(seed: &Path) -> anyhow::Result<()> {
    let path = seed.join("production-lines.json");
    let bytes = match std::fs::read(path) {
        Ok(bytes) => bytes,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            include_bytes!("production-lines.json").to_vec()
        }
        Err(e) => return Err(e.into()),
    };
    let mut lines = HashMap::new();
    for (port, def) in serde_json::from_slice::<HashMap<String, Definition>>(&bytes)? {
        anyhow::ensure!(
            def.cycle > 0
                && def.cycle <= 86400
                && def.quantity > 0
                && def.capacity >= def.quantity
                && !def.inputs.is_empty()
                && !def.inputs.contains_key(&def.output)
                && def.inputs.values().all(|n| *n > 0),
            "Invalid station recipe at {port}"
        );
        let mut inputs: Vec<_> = def.inputs.iter().map(|(&g, &n)| (g, n)).collect();
        inputs.sort_by_key(|(g, _)| g.as_str());
        lines.insert(
            port,
            Line {
                outputs: [(def.output, def.quantity)],
                inputs,
                def,
            },
        );
    }
    LINES
        .set(lines)
        .map_err(|_| anyhow::anyhow!("Station recipes already loaded"))
}

impl Line {
    fn room(&self, m: &MarketPricing) -> bool {
        m.supply.get(&self.def.output).copied().unwrap_or_default() + self.def.quantity as f32
            <= self.def.capacity as f32
    }
    fn state(&self, m: &MarketPricing) -> &'static str {
        if !self.room(m) {
            "full"
        } else if self
            .inputs
            .iter()
            .all(|(g, n)| m.supply.get(g).copied().unwrap_or_default() >= *n as f32)
        {
            "ready"
        } else {
            "awaiting"
        }
    }
}

// Older universes have a synthetic export and automatic drain for these
// inputs. Preserve all accumulated stock, mining output and other market flows.
pub fn configure(world: &mut World, store: &AgentStore) {
    for (port, line) in LINES.get().unwrap() {
        let Some(e) = store.market_by_id.get(&format!("market-{port}")) else {
            continue;
        };
        let mut flow = world.get_mut::<MarketFlow>(*e).unwrap();
        if line.def.legacy_export != Commodity::Ore
            && flow.production.get(&line.def.legacy_export) == Some(&3.)
        {
            flow.production.remove(&line.def.legacy_export);
        }
        for &(g, n) in &line.inputs {
            if flow.consumption.get(&g) == Some(&(2. * n as f32)) {
                flow.consumption.remove(&g);
            }
        }
    }
}

pub fn tick(world: &mut World, store: &AgentStore, tick: u64, mult: u32) {
    for (port, line) in LINES.get().unwrap() {
        if !tick.is_multiple_of(line.def.cycle * u64::from(mult.max(1))) {
            continue;
        }
        let Some(e) = store.market_by_id.get(&format!("market-{port}")) else {
            continue;
        };
        let facility = world.get::<MarketIdentity>(*e).unwrap().facility;
        if world
            .get::<FacilityLifecycle>(facility)
            .is_some_and(|f| f.abandoned)
        {
            continue;
        }
        let mut market = world.get_mut::<MarketPricing>(*e).unwrap();
        if line.state(&market) == "ready" {
            let recipe = Recipe {
                id: &line.def.title,
                facility_type: "station",
                inputs: &line.inputs,
                outputs: &line.outputs,
            };
            recipes::execute(&recipe, &mut market.supply, 1., 1, None);
        }
    }
}

pub fn demand(port: &str, good: Commodity, m: &MarketPricing) -> f32 {
    let workshop = LINES
        .get()
        .and_then(|lines| lines.get(port))
        .filter(|l| l.room(m))
        .and_then(|l| l.def.inputs.get(&good))
        .copied()
        .unwrap_or_default() as f32;
    workshop.max(m.demand.get(&good).copied().unwrap_or_default())
}

pub fn report(world: &World, store: &AgentStore, site: u32) -> Value {
    let port = format!("port-{site}");
    let Some(line) = LINES.get().and_then(|l| l.get(&port)) else {
        return Value::Null;
    };
    let Some(&e) = store.market_by_id.get(&format!("market-{port}")) else {
        return Value::Null;
    };
    let market = world.get::<MarketPricing>(e).unwrap();
    let abandoned = world
        .get::<FacilityLifecycle>(world.get::<MarketIdentity>(e).unwrap().facility)
        .is_some_and(|f| f.abandoned);
    let inputs:Vec<_>=line.inputs.iter().map(|(g,n)|json!({"good":g,"required":n,"stock":market.supply.get(g).copied().unwrap_or_default()})).collect();
    json!({"title":line.def.title,"product":line.def.product,"output":line.def.output,"quantity":line.def.quantity,"stock":market.supply.get(&line.def.output).copied().unwrap_or_default(),
        "cycle":line.def.cycle,"capacity":line.def.capacity,"inputs":inputs,"state":if abandoned {"closed"} else {line.state(market)}})
}
