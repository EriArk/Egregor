// SPDX-License-Identifier: MIT
//! Project native ship legs onto Ship Home's named ports. The ECS owns route progress.
use crate::{
    app_state::AppState,
    captain::{storage, Failure, Reply},
};
use axum::{
    extract::{Path, State},
    Json,
};
use serde_json::{json, Value};
use std::{collections::HashSet, sync::atomic::Ordering};

pub async fn regional_traffic(State(s): State<AppState>, Path(sector): Path<String>) -> Reply {
    Ok(Json(picture(&s, &sector).await?))
}

pub async fn picture(s: &AppState, sector: &str) -> Result<Value, Failure> {
    let ports: HashSet<String> = sqlx::query_scalar(
        "SELECT l.name FROM locations l JOIN celestial_bodies b ON b.id=l.celestial_body_id
         JOIN star_systems s ON s.id=b.star_system_id WHERE s.name=?",
    )
    .bind(sector)
    .fetch_all(&*s.db_pool)
    .await
    .map_err(storage)?
    .into_iter()
    .collect();
    let tick = s.tick.load(Ordering::Relaxed);
    let tick_ms = s.interval_ms.load(Ordering::Relaxed);
    let running = s.running.load(Ordering::Relaxed);
    let mut ships = Vec::new();
    for ship in s.snapshots.ships.iter() {
        let (from, to, fraction, remaining_ms) = if let Some(leg) = &ship.transit {
            if !ports.contains(&leg.from) || !ports.contains(&leg.to) {
                continue;
            }
            let progress = if leg.distance_total > 0.0 {
                (leg.distance_travelled / leg.distance_total).clamp(0.0, 1.0)
            } else {
                0.0
            };
            let remaining = if running {
                leg.arrival_tick
                    .saturating_sub(tick)
                    .saturating_mul(tick_ms)
            } else {
                0
            };
            (&leg.from, &leg.to, progress, remaining)
        } else if let Some(port) = ship.location_name.as_ref().filter(|p| ports.contains(*p)) {
            (port, port, 1.0, 0)
        } else {
            continue;
        };
        ships.push(
            json!({"radio":true,"service_signal":crate::service::signal(&s.snapshots,&ship),"id":ship.id,"name":ship.name,"class":ship.class,"from":from,"to":to,
                          "docked":ship.docked,"progress":fraction,"remaining_ms":remaining_ms}),
        );
    }
    ships.sort_by(|a, b| a["id"].as_str().cmp(&b["id"].as_str()));
    ships.truncate(64);
    Ok(json!({"sector":sector,"ships":ships}))
}
