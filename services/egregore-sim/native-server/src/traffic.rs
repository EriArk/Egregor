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
    Ok(Json(picture(&s, &sector, None, None).await?))
}

type Point = [f64; 3];

fn distance_squared(origin: Option<Point>, from: &str, to: &str, fraction: f32) -> f64 {
    let (Some(eye), Some(a), Some(b)) = (
        origin,
        crate::service::port_point(from),
        crate::service::port_point(to),
    ) else {
        return f64::INFINITY;
    };
    (0..3)
        .map(|i| (a[i] + f64::from(fraction) * (b[i] - a[i]) - eye[i]).powi(2))
        .sum()
}

// Keep the visible list deterministic even when the simulation has more than 64 ships.
fn visible(mut candidates: Vec<(u8, f64, Value)>) -> Vec<Value> {
    if candidates.len() > 64 {
        candidates.select_nth_unstable_by(64, |a, b| {
            a.0.cmp(&b.0)
                .then_with(|| a.1.total_cmp(&b.1))
                .then_with(|| a.2["id"].as_str().cmp(&b.2["id"].as_str()))
        });
        candidates.truncate(64);
    }
    let mut ships: Vec<_> = candidates.into_iter().map(|(_, _, ship)| ship).collect();
    ships.sort_by(|a, b| a["id"].as_str().cmp(&b["id"].as_str()));
    ships
}

pub async fn picture(
    s: &AppState,
    sector: &str,
    origin: Option<Point>,
    priority_ship: Option<&str>,
) -> Result<Value, Failure> {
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
        let signal = crate::service::signal(&s.snapshots, &ship);
        let priority = if priority_ship == Some(ship.id.as_str()) {
            0
        } else if matches!(signal, Some("evacuate" | "refuel" | "tanker")) {
            1
        } else {
            2
        };
        ships.push((priority, distance_squared(origin, from, to, fraction),
            json!({"radio":true,"assigned":priority == 0,"service_signal":signal,"id":ship.id,"name":ship.name,"class":ship.class,"from":from,"to":to,
                          "docked":ship.docked,"progress":fraction,"remaining_ms":remaining_ms}),
        ));
    }
    let ships = visible(ships);
    let reports = s.snapshots.port_reports.read().unwrap();
    let local: std::collections::BTreeMap<_, _> = ports
        .iter()
        .filter_map(|id| reports.get(id).map(|r| (id, r)))
        .collect();
    Ok(json!({"sector":sector,"ships":ships,"ports":local}))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn busy_sector_keeps_job_distress_and_nearest_contacts() {
        let mut candidates: Vec<_> = (0..80)
            .map(|n| (2, (80 - n) as f64, json!({"id":format!("{n:03}")})))
            .collect();
        candidates.push((0, 999., json!({"id":"z-escort"})));
        candidates.push((1, 999., json!({"id":"y-sos"})));
        let mut reverse = candidates.clone();
        reverse.reverse();
        let shown = visible(candidates);
        assert_eq!(shown, visible(reverse));
        assert_eq!(shown.len(), 64);
        assert_eq!(shown[0]["id"], "018");
        assert_eq!(shown[62]["id"], "y-sos");
        assert_eq!(shown[63]["id"], "z-escort");
    }
}
