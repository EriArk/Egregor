// SPDX-License-Identifier: MIT
//! Flight coordinates are metres local to a sector. The shared clock advances the current cruise leg.
use crate::{
    app_state::AppState,
    berth::Berth,
    captain::{conflict, identity, storage, Failure, Reply},
};
use axum::{extract::State, http::HeaderMap, Json};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use sim_core::world::travel::transit_progress;

use std::time::{SystemTime, UNIX_EPOCH};

pub fn helm(headers: &HeaderMap) -> &str {
    headers
        .get("x-octofox-helm")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("")
}

pub fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as i64
}
type Point = [f64; 3];
fn distance(a: Point, b: Point) -> f64 {
    (0..3).map(|i| (a[i] - b[i]).powi(2)).sum::<f64>().sqrt()
}
#[derive(Debug, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Waypoint {
    sector: String,
    position: Point,
    engaged: bool,
    kind: WaypointKind,
}

#[derive(Debug, Deserialize, Serialize)]
#[serde(rename_all = "lowercase")]
enum WaypointKind {
    Mark,
    Survey,
}

#[derive(Debug, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Frame {
    sector: String,
    position: Point,
    velocity: Point,
    rotation: [f64; 4],
    #[serde(default)]
    throttle: f64,
    #[serde(default)]
    cruise: bool,
    pilot: bool,
    // A private checkpoint still supports helm handover and service proximity.
    #[serde(default)]
    session_only: bool,
    cruise_to: Option<Point>,
    // The captain's private destination outlives an individual horizontal cruise leg.
    #[serde(skip_serializing_if = "Option::is_none")]
    waypoint: Option<Waypoint>,
}
impl Frame {
    fn valid(&self, state: &AppState) -> bool {
        let valid_point = |p: Point| distance(p, [0.; 3]) <= 41000.;
        state.registry.systems.contains_key(&self.sector)
            && (-0.321..=1.).contains(&self.throttle)
            && valid_point(self.position)
            && distance(self.velocity, [0.; 3]) <= 165.
            && (self.rotation.iter().map(|x| x * x).sum::<f64>() - 1.).abs() < 0.01
            && self.waypoint.as_ref().is_none_or(|mark| {
                !self.pilot
                    && state.registry.systems.contains_key(&mark.sector)
                    && distance(mark.position, [0.; 3]) <= 39000.
            })
            && self.cruise_to.is_none_or(|p| {
                valid_point(p)
                    && (self.pilot
                        || self.waypoint.as_ref().is_some_and(|mark| {
                            mark.engaged
                                && mark.sector == self.sector
                                && (self.position[1] - p[1]).abs() < 2.
                                && (mark.position[0] - p[0]).abs() < 0.1
                                && (mark.position[2] - p[2]).abs() < 0.1
                        }))
            })
    }
    fn duration(&self) -> i64 {
        self.cruise_to.map_or(0, |p| {
            (distance(p, self.position) / 155. * 1000.).ceil() as i64
        })
    }
    fn advance(&mut self, start: i64, now: i64) {
        if let Some(end) = self.cruise_to {
            let finish = start + self.duration();
            let fraction = f64::from(transit_progress(now as u64, start as u64, finish as u64));
            for (index, coord) in end.iter().enumerate() {
                self.position[index] += (coord - self.position[index]) * fraction
            }
            if now >= finish {
                self.velocity = [0.; 3];
                self.throttle = 0.;
                self.cruise = false;
                self.cruise_to = None
            }
        }
    }
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Sample {
    revision: i64,
    sequence: i64,
    frame: Frame,
}

pub async fn sample(
    State(s): State<AppState>,
    headers: HeaderMap,
    Json(data): Json<Sample>,
) -> Reply {
    let captain = identity(&headers)?;
    let writer = helm(&headers);
    if !captain.starts_with("player-")
        || writer.is_empty()
        || data.sequence < 1
        || !data.frame.valid(&s)
    {
        return Err(conflict("Invalid flight sample"));
    }
    let now = now_ms();
    let affected = sqlx::query(
        "UPDATE captain_flights SET sequence=?,sector=?,frame=?,sampled=?,expires=?
         WHERE captain=? AND helm=? AND sequence<? AND EXISTS(
            SELECT 1 FROM captain_berths WHERE captain=? AND departed IS NOT NULL AND revision=?)",
    )
    .bind(data.sequence)
    .bind(&data.frame.sector)
    .bind(json!(&data.frame).to_string())
    .bind(now)
    .bind(now + data.frame.duration() + 12000)
    .bind(&captain)
    .bind(writer)
    .bind(data.sequence)
    .bind(&captain)
    .bind(data.revision)
    .execute(&*s.db_pool)
    .await
    .map_err(storage)?
    .rows_affected();
    if affected != 1 {
        return Err(conflict("Flight control changed"));
    }
    Ok(Json(json!({"sequence":data.sequence})))
}

pub async fn picture(
    state: &AppState,
    captain: &str,
    writer: &str,
    berth: &Berth,
    priority_ship: Option<&str>,
) -> Result<Value, Failure> {
    let mut tx = state.db_pool.begin().await.map_err(storage)?;
    let revision: i64 = sqlx::query_scalar("SELECT revision FROM captain_berths WHERE captain=?")
        .bind(captain)
        .fetch_one(&mut *tx)
        .await
        .map_err(storage)?;
    if revision != berth.revision {
        return Err(conflict("Ship position changed"));
    }
    let row: Option<(String, i64, Option<String>, i64)> =
        sqlx::query_as("SELECT helm,sequence,frame,sampled FROM captain_flights WHERE captain=?")
            .bind(captain)
            .fetch_optional(&mut *tx)
            .await
            .map_err(storage)?;
    let now = now_ms();
    let mut frame = None;
    let mut control = "free";
    let mut sequence = 0;
    if let Some((session, number, stored, stamp)) = row {
        control = if session == writer { "mine" } else { "remote" };
        sequence = number;
        if let Some(raw) = stored {
            let mut sample: Frame =
                serde_json::from_str(&raw).map_err(|_| conflict("Unreadable flight record"))?;
            sample.advance(stamp, now);
            frame = Some(sample);
        }
    }
    let sector = match &frame {
        Some(f) => Some(f.sector.clone()),
        None => sqlx::query_scalar(
            "SELECT s.name FROM locations l JOIN celestial_bodies b ON b.id=l.celestial_body_id
             JOIN star_systems s ON s.id=b.star_system_id WHERE l.name=?",
        )
        .bind(format!("port-{}", berth.port))
        .fetch_optional(&mut *tx)
        .await
        .map_err(storage)?,
    };
    let nearby: Vec<(String, String, i64)> = sqlx::query_as(
        "SELECT captain,frame,sampled FROM captain_flights WHERE sector=? AND captain<>?
         AND expires>? AND json_extract(frame,'$.session_only') IS NOT 1
         ORDER BY sampled DESC LIMIT 64",
    )
    .bind(&sector)
    .bind(captain)
    .bind(now)
    .fetch_all(&mut *tx)
    .await
    .map_err(storage)?;
    tx.commit().await.map_err(storage)?;
    let mut contacts = Vec::with_capacity(nearby.len());
    for (id, raw, stamp) in nearby {
        let mut f: Frame =
            serde_json::from_str(&raw).map_err(|_| conflict("Unreadable traffic record"))?;
        f.advance(stamp, now);
        let tag = format!("{:x}", Sha256::digest(id.as_bytes()));
        // A private cruise leg has the same horizontal coordinates as the captain's fix.
        // Other pilots can extrapolate short-term movement from the public velocity.
        let public_leg = if f.waypoint.is_some() {
            None
        } else {
            f.cruise_to
        };
        contacts.push(json!({
            "id": &tag[..16], "sector": f.sector, "position": f.position,
            "velocity": f.velocity, "rotation": f.rotation, "cruise_to": public_leg,
        }));
    }
    let origin = frame
        .as_ref()
        .map(|f| f.position)
        .or_else(|| crate::service::port_point(&format!("port-{}", berth.port)));
    let traffic = crate::traffic::picture(
        state,
        sector.as_deref().unwrap_or(""),
        origin,
        priority_ship,
    )
    .await?;
    Ok(
        json!({"session_only":true,"waypoints":true,"control":control,"sequence":sequence,"frame":frame,"contacts":contacts,"traffic":traffic}),
    )
}
