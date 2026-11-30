// SPDX-License-Identifier: MIT
//! A moving pickup consumes the same prepaid station contract as warehouse freight.
use super::*;
use sim_core::economy::contracts::ContractStatus;

pub(super) fn goods_value(good: &str, units: i64) -> Result<i64, Failure> {
    Ok(Commodity::parse(good)
        .ok_or_else(|| conflict("Unknown consignment"))?
        .base_price() as i64
        * units)
}
pub(super) async fn reserve(
    tx: &mut Transaction<'_, Sqlite>,
    store: &AgentStore,
    lot: &str,
    q: &Offer,
    captain: &str,
    tick: u64,
) -> Result<(), Failure> {
    let c = store
        .contracts
        .get(lot)
        .ok_or_else(|| conflict("Station order unavailable"))?;
    if c.status != ContractStatus::Posted
        || c.mission_category.as_deref() != Some(crate::regional_freight::STATION_SUPPLY)
        || c.commodity.as_str() != q.good
        || i64::from(c.quantity) != q.units
        || c.destination_location != q.dest
        || c.initial_payment != q.fee + goods_value(&q.good, q.units)?
    {
        return Err(conflict("Station order changed"));
    }
    let taken: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM captain_freight WHERE captain=? AND stage<3)",
    )
    .bind(captain)
    .fetch_one(&mut **tx)
    .await
    .map_err(storage)?;
    if taken {
        return Err(conflict("Your freight pallet is already booked"));
    }
    let changed=sqlx::query("UPDATE contracts SET status='accepted',fulfiller_id=?,fulfiller_type='ship',accepted_at_tick=? WHERE id=? AND status='posted'")
        .bind(captain).bind(tick as i64).bind(lot).execute(&mut **tx).await.map_err(storage)?;
    if changed.rows_affected() != 1 {
        return Err(conflict("Station order already claimed"));
    }
    Ok(())
}
pub(super) async fn advance(
    tx: &mut Transaction<'_, Sqlite>,
    lot: &str,
    job: i64,
    from: &str,
    to: &str,
) -> Result<(), Failure> {
    let changed=sqlx::query("UPDATE contracts SET status=?1,fulfiller_id=CASE WHEN ?1='posted' THEN NULL ELSE fulfiller_id END,
        fulfiller_type=CASE WHEN ?1='posted' THEN NULL ELSE fulfiller_type END,accepted_at_tick=CASE WHEN ?1='posted' THEN NULL ELSE accepted_at_tick END
        WHERE id=?2 AND status=?3 AND fulfiller_id=(SELECT captain FROM captain_services WHERE id=?4 AND lot=?2)")
        .bind(to).bind(lot).bind(from).bind(job).execute(&mut **tx).await.map_err(storage)?;
    if changed.rows_affected() != 1 {
        return Err(conflict("Station order changed hands"));
    }
    Ok(())
}
