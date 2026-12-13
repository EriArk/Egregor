//! Snapshot cache — DashMap-backed, lock-free reads for HTTP/WS handlers.
//!
//! The tick loop writes snapshots at the end of each tick (after all agent
//! logic runs). HTTP handlers read from here without touching the live
//! AgentStore. This is the ETS-snapshots equivalent from the Elixir design.

use bevy_ecs::prelude::{Entity, World};
use dashmap::DashMap;
use sim_core::{
    agents::{
        celestial_body::{BodyBiome, BodyIdentity, BodyOrbit, BodySnapshot, BodyTerritory},
        construction::{ConstructionSite, ConstructionSiteSnapshot},
        facility::{
            FacilityIdentity, FacilityLifecycle, FacilityLocation, FacilityOperations,
            FacilitySnapshot, FacilityStorage, GateLink,
        },
        faction::{FactionData, FactionSnapshot},
        market::{MarketHistory, MarketIdentity, MarketPricing, MarketSnapshot},
        population::{
            PopDemographics, PopEconomy, PopIdentity, PopSentiment, PopSnapshot,
        },
        ship::{
            ShipAI, ShipCargo, ShipCrew, ShipCrewSkills, ShipEconomy, ShipFitting, ShipFuel,
            ShipIdentity, ShipLifecycle, ShipPosition, ShipProgression, ShipSnapshot, ShipTransit,
        },
    },
    simulation::spawner::AgentStore,
};
use std::sync::Arc;

/// Flat JSON view of one relation pair, emitted by `/api/factions/relations`
/// and by the ws frame. Keeps the snapshot cache independent of
/// `FactionRelations`' internal types.
#[derive(Clone, serde::Serialize)]
pub struct RelationSnapshot {
    pub a: String,
    pub b: String,
    pub standing: i32,
    pub treaty: &'static str,
    pub since_tick: u64,
    pub last_event_tick: u64,
}

/// A single coherent, regional view. Only public counts, never pilots or their ledgers.
#[derive(Default, serde::Serialize)]
pub struct PortReport {
    capacity: u32,
    occupied: usize,
    waiting: usize,
    short: std::collections::BTreeSet<String>,
    interrupted: bool,
}

type PortReports = std::collections::HashMap<String, PortReport>;

#[derive(Default)]
pub struct SnapshotCache {
    pub port_reports: std::sync::RwLock<PortReports>,
    pub station_pickups: std::sync::RwLock<std::collections::HashMap<String, crate::regional_freight::Allocation>>,
    pub ships: DashMap<String, ShipSnapshot>,
    pub markets: DashMap<String, MarketSnapshot>,
    pub facilities: DashMap<String, FacilitySnapshot>,
    pub populations: DashMap<String, PopSnapshot>,
    pub bodies: DashMap<String, BodySnapshot>,
    pub factions: DashMap<String, FactionSnapshot>,
    /// Bundle A: canonical-pair-keyed matrix of inter-faction
    /// standing and treaty state. Refreshed on the faction snapshot
    /// cadence (16 ticks); relations move slowly enough that anything
    /// faster is wasted work. Key is `"{a}|{b}"` with `a < b` lexically.
    pub relations: DashMap<String, RelationSnapshot>,
    /// Serialized contract board snapshot. Keyed by contract id. Refreshed
    /// at the end of each tick in `update_from`. Stored as `Value` so the
    /// snapshot layer doesn't depend on `ContractBoard`'s internal types.
    pub contracts: DashMap<String, serde_json::Value>,
    /// agent_id → (x, y). Ships + bodies mix here since Godot renders them the same way.
    pub positions: DashMap<String, (f32, f32)>,
    /// Phase 19c: in-flight construction sites, keyed by site id.
    /// Empty when the demand analyzer hasn't triggered any builds
    /// yet. Godot consumes this to render the scaffold entities.
    pub construction_sites: DashMap<String, ConstructionSiteSnapshot>,
}

impl SnapshotCache {
    pub fn new() -> Arc<Self> {
        Arc::new(Self::default())
    }

    /// Write snapshots for every agent by querying the world.
    /// Called at the end of each tick by the engine.
    ///
    /// Bundle (M): slow-changing categories update on a throttle
    /// rather than every tick. Positions for bodies + facilities
    /// are recomputed every tick (bodies orbit, facilities follow
    /// their body) through lightweight helpers that skip the full
    /// snapshot struct construction. The full struct rebuilds
    /// happen at these cadences:
    ///
    /// - Ships, construction sites, body positions, facility
    ///   positions: **every tick** (entities that move).
    /// - Markets, facilities, populations, bodies, contracts:
    ///   **every 4 ticks** (~500ms at WORLD_SPEED=1). Matches the
    ///   WS broadcast cadence for these categories.
    /// - Factions: **every 16 ticks** (factions touch their state
    ///   only on tax / subsidy cycles that are much slower than
    ///   this).
    pub fn update_from(&self, world: &mut World, store: &mut AgentStore, tick: u64) {
        // Hot path — every tick.
        self.update_ships(world, store);
        let pickups = crate::regional_freight::allocations(world, store);
        *self.station_pickups.write().unwrap() = pickups;
        self.update_construction_sites(world, store);
        self.update_body_positions(world, store);
        self.update_facility_positions(world, store);

        // Mid-cadence (4 ticks). Full snapshots rebuild; positions
        // stay fresh via the always-on helpers above.
        if tick % 4 == 0 {
            self.update_bodies(world, store);
            let mut ports = PortReports::new();
            self.update_markets(world, &mut ports);
            self.update_facilities(world, store, &mut ports);
            *self.port_reports.write().unwrap() = ports;
            self.update_populations(world, store);
            self.update_contracts(store);
        }

        // Slow cadence (16 ticks). Factions rarely change outside
        // their tax cycle (every 200 base-ticks) and subsidy cycle
        // (every 30 base-ticks). Same cadence catches the relations
        // matrix (Bundle A) — decay + treaty transitions only run on
        // `RELATIONS_TICK_INTERVAL_BASE` so a 16-tick refresh here
        // is plenty.
        if tick % 16 == 0 {
            self.update_factions(world, store);
            self.update_relations(store);
        }
    }

    /// Bundle A: copy the relations matrix into the lock-free cache.
    /// One entry per canonical pair; key is `"{a}|{b}"` so HTTP reads
    /// can scan in a stable order. Empty matrix = no entries.
    fn update_relations(&self, store: &mut AgentStore) {
        let mut live: std::collections::HashSet<String> = Default::default();
        for (pair, state) in store.relations.iter() {
            let key = format!("{}|{}", pair.0, pair.1);
            live.insert(key.clone());
            self.relations.insert(
                key,
                RelationSnapshot {
                    a: pair.0.clone(),
                    b: pair.1.clone(),
                    standing: state.standing,
                    treaty: state.treaty.as_str(),
                    since_tick: state.since_tick,
                    last_event_tick: state.last_event_tick,
                },
            );
        }
        self.relations.retain(|k, _| live.contains(k));
    }

    /// Bundle (M): lightweight body-position refresh — skips the
    /// full BodySnapshot rebuild. Called every tick so Godot sees
    /// smooth orbits; the full body snapshot (biome, resources,
    /// etc.) rolls over on the 4-tick throttle.
    fn update_body_positions(&self, world: &mut World, _store: &mut AgentStore) {
        use sim_core::agents::celestial_body::{BodyIdentity, BodyOrbit};
        let mut q = world.query::<(&BodyIdentity, &BodyOrbit)>();
        for (id, orbit) in q.iter(&world) {
            self.positions
                .insert(id.body_id.clone(), orbit.universe_position());
        }
    }

    /// Bundle (M): lightweight facility-position refresh. Recomputes
    /// the body-centered position each tick using the latest orbit,
    /// without the `FacilitySnapshot::build` call or the optional-
    /// component queries (crew, fitting, module_stock). The full
    /// facility snapshot rolls over on the 4-tick throttle.
    fn update_facility_positions(&self, world: &mut World, _store: &mut AgentStore) {
        use sim_core::agents::celestial_body::{BodyIdentity, BodyOrbit};
        let mut body_pos: std::collections::HashMap<String, (f32, f32)> =
            std::collections::HashMap::new();
        {
            let mut q = world.query::<(&BodyIdentity, &BodyOrbit)>();
            for (id, orbit) in q.iter(&world) {
                body_pos.insert(id.body_id.clone(), orbit.universe_position());
            }
        }
        let mut q = world.query::<&FacilityIdentity>();
        for id in q.iter(&world) {
            let center = body_pos.get(&id.body_id).copied().unwrap_or((0.0, 0.0));
            let pos = facility_offset_position(center, &id.id);
            self.positions.insert(id.id.clone(), pos);
        }
    }

    /// Phase 19c: refresh the construction-sites cache each tick +
    /// publish their positions so Godot's positions broadcast picks
    /// them up alongside ships / bodies / facilities.
    fn update_construction_sites(&self, world: &mut World, _store: &mut AgentStore) {
        let mut live: std::collections::HashSet<String> = Default::default();
        let mut q = world.query::<&ConstructionSite>();
        for site in q.iter(&world) {
            live.insert(site.id.clone());
            self.construction_sites
                .insert(site.id.clone(), ConstructionSiteSnapshot::from(site));
            self.positions.insert(site.id.clone(), site.position);
        }
        self.construction_sites.retain(|k, _| live.contains(k));
        self.positions
            .retain(|k, _| !k.starts_with("site-") || live.contains(k));
    }

    fn update_contracts(&self, store: &mut AgentStore) {
        // Clear stale entries — contracts that transitioned to Paid /
        // Expired are still in the board but we keep them around for
        // history. If the board removes them entirely, drop here.
        let mut live: std::collections::HashSet<String> = Default::default();
        for c in store.contracts.iter() {
            live.insert(c.id.clone());
            if let Ok(v) = serde_json::to_value(c) {
                self.contracts.insert(c.id.clone(), v);
            }
        }
        self.contracts.retain(|k, _| live.contains(k));
    }

    fn update_ships(&self, world: &mut World, _store: &mut AgentStore) {
        let mut live: std::collections::HashSet<String> = Default::default();
        let mut q = world.query::<(
            Entity,
            &ShipIdentity,
            &ShipPosition,
            &ShipTransit,
            &ShipCargo,
            &ShipFuel,
            &ShipEconomy,
            &ShipAI,
            &ShipLifecycle,
        )>();
        for (e, identity, position, transit, cargo, fuel, economy, ai, lifecycle) in
            q.iter(&world)
        {
            // ShipCrew is optional since we only added it in Phase 8d.
            // ShipCrewSkills came in Phase 11b; also optional on older saves.
            // ShipFitting came in Phase 18a; also optional on older saves.
            let crew = world.get::<ShipCrew>(e);
            let skills = world.get::<ShipCrewSkills>(e);
            let fitting = world.get::<ShipFitting>(e);
            let progression = world.get::<ShipProgression>(e);
            let snap = ShipSnapshot::build(
                identity,
                position,
                transit,
                cargo,
                fuel,
                economy,
                ai,
                lifecycle,
                crew,
                skills,
                fitting,
                progression,
            );
            self.positions.insert(identity.id.clone(), position.position);
            self.ships.insert(identity.id.clone(), snap);
            live.insert(identity.id.clone());
        }
        // Purge snapshots for ships that no longer exist in the world
        // (admin-destroyed or recycled). Without this, /api/ships keeps
        // returning the despawned ship until next restart.
        self.ships.retain(|k, _| live.contains(k));
        // Positions DashMap mixes ships + bodies, so only prune entries
        // with the `ship-` prefix to avoid wiping body positions.
        self.positions.retain(|k, _| !k.starts_with("ship-") || live.contains(k));
    }

    fn update_markets(&self, world: &mut World, ports: &mut PortReports) {
        let mut q = world.query::<(&MarketIdentity, &MarketPricing, &MarketHistory)>();
        for (identity, pricing, history) in q.iter(&world) {
            let snap = MarketSnapshot::build(identity, pricing, history);
            // Use the engine's hysteresis flags so brief supply fluctuations do not spam the bridge.
            let report = ports.entry(identity.facility_location.clone()).or_default();
            for (commodity, active) in &history.crisis_notified {
                if *active {
                    report.short.insert(commodity.as_str().to_owned());
                }
            }
            self.markets.insert(identity.id.clone(), snap);
        }
    }

    fn update_facilities(
        &self,
        world: &mut World,
        _store: &mut AgentStore,
        ports: &mut PortReports,
    ) {
        // Build body_id → universe_position map first so each facility can
        // inherit its body's position without a second world query.
        use sim_core::agents::celestial_body::{BodyIdentity, BodyOrbit};
        let mut body_pos: std::collections::HashMap<String, (f32, f32)> =
            std::collections::HashMap::new();
        {
            let mut q = world.query::<(&BodyIdentity, &BodyOrbit)>();
            for (id, orbit) in q.iter(&world) {
                body_pos.insert(id.body_id.clone(), orbit.universe_position());
            }
        }

        // Build ship_entity → ship_id map so FacilityStorage.docked_ships
        // (Vec<Entity>) can be resolved to the string-id shape Godot reads.
        let ship_id_by_entity: std::collections::HashMap<Entity, String> = {
            let mut q = world.query::<(Entity, &ShipIdentity)>();
            q.iter(&world)
                .map(|(e, id)| (e, id.id.clone()))
                .collect()
        };

        // Snapshot the facility-entity rows up front so we can do nested
        // optional-component reads on `&world` afterwards without
        // holding the QueryState's borrow. The base components are cheap
        // to clone as references, so we collect (Entity, position, docked,
        // queue) tuples plus indexable handles to the components.
        let entities: Vec<Entity> = {
            let mut q = world.query::<(
                Entity,
                &FacilityIdentity,
                &FacilityLocation,
                &FacilityOperations,
                &FacilityStorage,
            )>();
            q.iter(&world).map(|(e, _, _, _, _)| e).collect()
        };

        let mut live: std::collections::HashSet<String> = Default::default();
        for e in entities {
            let Some(identity) = world.get::<FacilityIdentity>(e) else {
                continue;
            };
            let Some(location) = world.get::<FacilityLocation>(e) else {
                continue;
            };
            let Some(ops) = world.get::<FacilityOperations>(e) else {
                continue;
            };
            let Some(storage) = world.get::<FacilityStorage>(e) else {
                continue;
            };
            let body_center = body_pos
                .get(&identity.body_id)
                .copied()
                .unwrap_or((0.0, 0.0));
            // Offset from body center so co-located facilities don't stack
            // on top of the planet or each other. Angle comes from a stable
            // hash of the facility id so the same facility always lands at
            // the same spot around its body. Matches the Elixir sim's
            // `:erlang.phash2(id, 360)` offset pattern at radius 0.15.
            let pos = facility_offset_position(body_center, &identity.id);
            let docked_ship_ids: Vec<String> = storage
                .docked_ships
                .iter()
                .filter_map(|e| ship_id_by_entity.get(e).cloned())
                .collect();
            let dock_queue_ids: Vec<String> = storage
                .dock_queue
                .iter()
                .filter_map(|e| ship_id_by_entity.get(e).cloned())
                .collect();
            let lifecycle = world.get::<FacilityLifecycle>(e);
            let gate = world.get::<GateLink>(e);
            let module_stock = world.get::<sim_core::agents::facility::ModuleStock>(e);
            let fitting = world.get::<sim_core::agents::facility::FacilityFitting>(e);
            let crew = world.get::<sim_core::agents::facility::FacilityCrew>(e);
            let snap = FacilitySnapshot::build(
                &identity,
                &location,
                &ops,
                &storage,
                lifecycle,
                gate,
                module_stock,
                fitting,
                crew,
                sim_core::agents::Position::from(pos),
                docked_ship_ids,
                dock_queue_ids,
            );
            // Also publish the facility's position in the flat cache so
            // Godot's positions broadcast includes it with kind "facility".
            self.positions.insert(identity.id.clone(), pos);
            let report = ports.entry(snap.location_name.clone()).or_default();
            report.capacity += snap.docking_capacity;
            report.occupied += snap.docked_ships.len();
            report.waiting += snap.dock_queue.len();
            report.interrupted |= ops.starving_notified;
            self.facilities.insert(identity.id.clone(), snap);
            live.insert(identity.id.clone());
        }
        // Purge snapshots for facilities that no longer exist (admin
        // destroy, abandonment cleanup). Positions cache entries for
        // facility ids are purged here too.
        self.facilities.retain(|k, _| live.contains(k));
        self.positions.retain(|k, _| !k.starts_with("facility-") || live.contains(k));
    }

    fn update_populations(&self, world: &mut World, _store: &mut AgentStore) {
        let mut q =
            world.query::<(&PopIdentity, &PopDemographics, &PopEconomy, &PopSentiment)>();
        for (identity, demo, econ, sent) in q.iter(&world) {
            let snap = PopSnapshot::build(identity, demo, econ, sent);
            self.populations.insert(identity.id.clone(), snap);
        }
    }

    fn update_bodies(&self, world: &mut World, _store: &mut AgentStore) {
        // Bundle D: BodyTerritory is optional — newly-spawned bodies that
        // haven't been through `derive_territorial_control` yet won't
        // carry one. The snapshot defaults those to `None / not contested`,
        // matching the `BodyTerritory::default()` behaviour at boot.
        let mut q =
            world.query::<(&BodyIdentity, &BodyOrbit, &BodyBiome, Option<&BodyTerritory>)>();
        for (identity, orbit, biome, territory) in q.iter(&world) {
            let snap = BodySnapshot::build(identity, orbit, biome, territory);
            self.positions
                .insert(identity.body_id.clone(), (snap.universe_position.x, snap.universe_position.y));
            self.bodies.insert(identity.body_id.clone(), snap);
        }
    }

    fn update_factions(&self, world: &mut World, _store: &mut AgentStore) {
        let mut q = world.query::<&FactionData>();
        for data in q.iter(&world) {
            self.factions
                .insert(data.id.clone(), FactionSnapshot::build(data));
        }
    }
}

// Facility offset logic moved to sim_core so sim_core::agents::ship can use
// the same function for transit endpoints (ships aim at the station's
// actual offset, not the body center).
use sim_core::agents::facility::facility_offset_position;
