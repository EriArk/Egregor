// SPDX-License-Identifier: MIT
//! The shared world's mooring ledger. Route distances in the Egregore seed are cruise seconds.
use crate::{
    app_state::AppState,
    captain::{conflict, identity, storage, Failure, Reply},
};
use axum::{extract::State, http::HeaderMap, Json};
use serde::{Deserialize, Serialize};
use sim_core::world::pathfinder::{LegKind, PathfinderCtx};
use sqlx::{FromRow, SqlitePool};
#[derive(FromRow, Serialize)]
pub struct Berth {
    pub port: u32,
    pub revision: i64,
    pub departed: Option<i64>,
    pub target: Option<u32>,
    pub due: Option<i64>,
}

pub async fn read(pool: &SqlitePool, owner: &str) -> Result<Berth, Failure> {
    let select = "SELECT port,revision,departed,target,due FROM captain_berths WHERE captain=?";
    if let Some(current) = sqlx::query_as(select)
        .bind(owner)
        .fetch_optional(pool)
        .await
        .map_err(storage)?
    {
        return Ok(current);
    }
    sqlx::query("INSERT OR IGNORE INTO captain_berths(captain) VALUES(?)")
        .bind(owner)
        .execute(pool)
        .await
        .map_err(storage)?;
    sqlx::query_as(select)
        .bind(owner)
        .fetch_one(pool)
        .await
        .map_err(storage)
}

fn cruise_seconds(state: &AppState, origin: u32, destination: u32) -> Option<i64> {
    let lanes = PathfinderCtx {
        registry: &state.registry,
        gate_pairs: &state.gate_pairs,
    };
    let route = lanes.find_route(&format!("port-{origin}"), &format!("port-{destination}"))?;
    // Normal edges already store cruise seconds. Ship Home's shift transit lasts two seconds.
    Some(
        route
            .iter()
            .map(|leg| match leg.kind {
                LegKind::Gate => 2,
                LegKind::Travel => i64::from(leg.distance),
            })
            .sum::<i64>()
            .max(1),
    )
}

#[derive(Deserialize, Copy, Clone, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum Maneuver {
    TakeHelm,
    Depart,
    Plot,
    Dock,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Order {
    action: Maneuver,
    site: u32,
    revision: i64,
}

pub async fn maneuver(
    State(s): State<AppState>,
    headers: HeaderMap,
    Json(order): Json<Order>,
) -> Reply {
    let owner = identity(&headers)?;
    if !owner.starts_with("player-") {
        return Err(conflict("Account required"));
    }
    let pool = &*s.db_pool;
    let last = read(pool, &owner).await?;
    if last.revision != order.revision {
        return Err(conflict("Ship position changed"));
    }
    let now: i64 = sqlx::query_scalar("SELECT unixepoch()")
        .fetch_one(pool)
        .await
        .map_err(storage)?;
    let (port, departed, target, due) = match order.action {
        Maneuver::TakeHelm
            if last.departed.is_some() && !crate::flight::helm(&headers).is_empty() =>
        {
            (last.port, last.departed, last.target, last.due)
        }
        Maneuver::Depart if last.departed.is_none() && last.port == order.site => {
            (last.port, Some(now), Some(last.port), Some(now + 1))
        }
        Maneuver::Plot if last.departed.is_some() => {
            let duration = cruise_seconds(&s, last.port, order.site)
                .ok_or_else(|| conflict("No flight route"))?;
            (
                last.port,
                last.departed,
                Some(order.site),
                Some(now + duration),
            )
        }
        Maneuver::Dock if last.departed.is_some() && last.target == Some(order.site) => {
            if last.due.is_none_or(|due| now < due) {
                return Err(conflict("Ship still in transit"));
            }
            (order.site, None, None, None)
        }
        _ => return Err(conflict("Ship position changed")),
    };
    let writer = crate::flight::helm(&headers);
    let mut tx = pool.begin().await.map_err(storage)?;
    let berth: Option<Berth> = sqlx::query_as(
        "UPDATE captain_berths SET port=?, departed=?, target=?, due=?, revision=revision+1
        WHERE captain=? AND revision=? AND (? OR NOT EXISTS(SELECT 1 FROM captain_flights f WHERE f.captain=captain_berths.captain AND f.helm<>?)) RETURNING port,departed,target,due,revision",
    )
    .bind(port)
    .bind(departed)
    .bind(target)
    .bind(due)
    .bind(&owner)
    .bind(last.revision).bind(order.action==Maneuver::TakeHelm).bind(writer)
    .fetch_optional(&mut *tx)
    .await
    .map_err(storage)?;
    let berth = berth.ok_or_else(|| conflict("Ship position changed"))?;
    match order.action {
        Maneuver::TakeHelm => {
            sqlx::query("INSERT INTO captain_flights(captain,helm) VALUES(?,?) ON CONFLICT(captain) DO UPDATE SET helm=excluded.helm, sequence=0")
                .bind(&owner).bind(writer).execute(&mut *tx).await.map_err(storage)?;
        }
        Maneuver::Dock => {
            sqlx::query("DELETE FROM captain_flights WHERE captain=?")
                .bind(&owner)
                .execute(&mut *tx)
                .await
                .map_err(storage)?;
        }
        _ => {}
    }
    tx.commit().await.map_err(storage)?;
    Ok(Json(serde_json::json!({"berth":berth})))
}
