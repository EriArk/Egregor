// SPDX-License-Identifier: GPL-3.0-or-later
use anyhow::{ensure, Context, Result};
use std::{
    env,
    fs::OpenOptions,
    net::SocketAddr,
    path::{Path, PathBuf},
};

#[tokio::main]
async fn main() -> Result<()> {
    tracing_subscriber::fmt()
        .with_env_filter(tracing_subscriber::EnvFilter::from_default_env())
        .init();
    let bind: SocketAddr = env::var("BIND_ADDR")
        .unwrap_or_else(|_| "127.0.0.1:8786".to_owned())
        .parse()?;
    ensure!(
        bind.ip().is_loopback(),
        "the simulation control API requires a loopback address"
    );
    env::set_var("BIND_ADDR", bind.to_string());
    let data = PathBuf::from(
        env::var_os("DATA_DIR").context("set DATA_DIR to the exported Egregore seed")?,
    );
    ensure!(
        data.join("factions.json").is_file() && data.join("worlds").is_dir(),
        "missing Egregore world export"
    );
    let database = PathBuf::from(
        env::var_os("DATABASE_PATH")
            .context("set DATABASE_PATH to a dedicated Egregore SQLite file")?,
    );
    ensure!(database.is_absolute(), "DATABASE_PATH must be absolute");
    let parent = database.parent().context("missing database directory")?;
    let filename = database
        .file_name()
        .context("missing database filename")?
        .to_string_lossy();
    let lock = OpenOptions::new()
        .create(true)
        .truncate(false)
        .write(true)
        .open(parent.join(format!(".{filename}.lock")))?;
    lock.try_lock()
        .context("another process owns this Egregore universe")?;
    prepare_universe(&database, &data).await?;
    sim_server::runtime::run().await
}

// Upstream's incremental seed is intended for a disposable database. Publish the
// SQLite file only after every region, migration and reference has been loaded.
async fn prepare_universe(database: &Path, seed: &Path) -> Result<()> {
    const APPLICATION_ID: i64 = 0x4f464547; // OFEG
    if database.exists() {
        let options = sqlx::sqlite::SqliteConnectOptions::new()
            .filename(database)
            .read_only(true);
        let pool = sqlx::SqlitePool::connect_with(options).await?;
        let id: i64 = sqlx::query_scalar("PRAGMA application_id")
            .fetch_one(&pool)
            .await?;
        pool.close().await;
        ensure!(
            id == APPLICATION_ID,
            "existing SQLite file is not an OctoFox Egregore universe"
        );
        return Ok(());
    }
    let staging = tempfile::tempdir_in(database.parent().context("missing database directory")?)?;
    let staged = staging.path().join("world.sqlite");
    let pool = sim_db::pool::create_pool(staged.to_str().context("invalid database path")?).await?;
    sim_db::pool::run_migrations(&pool).await?;
    sim_db::seeder::seed_all(&pool, seed).await?;
    stock_new_world(&pool).await?;
    ensure!(
        sim_db::seeder::is_seeded(&pool).await?,
        "no regions in seed"
    );
    sqlx::query(&format!("PRAGMA application_id={APPLICATION_ID}"))
        .execute(&pool)
        .await?;
    sqlx::query("PRAGMA wal_checkpoint(TRUNCATE)")
        .execute(&pool)
        .await?;
    pool.close().await;
    std::fs::hard_link(staged, database).context("cannot publish seeded universe")?;
    Ok(())
}

// Use the same catalogue that the runtime prices and consumes. Seed overrides
// are applied last so an authored shortage or an explicit zero remains intact.
async fn stock_new_world(pool: &sqlx::SqlitePool) -> Result<()> {
    use serde_json::{json, Map};
    use sim_core::economy::{commodities::Commodity, recipes::RECIPES};
    use std::collections::BTreeMap;

    let prices: Map<_, _> = Commodity::ALL
        .iter()
        .map(|good| (good.as_str().to_owned(), json!(good.base_price())))
        .collect();
    sqlx::query("UPDATE markets SET prices=json_patch(?1, prices)")
        .bind(json!(prices).to_string())
        .execute(pool)
        .await?;

    let mut inputs: BTreeMap<&str, BTreeMap<&str, u32>> = BTreeMap::new();
    for recipe in RECIPES {
        let stock = inputs.entry(recipe.facility_type).or_default();
        for &(good, units) in recipe.inputs {
            *stock.entry(good.as_str()).or_default() += 3 * units;
        }
    }
    for (kind, stock) in inputs {
        sqlx::query(
            "UPDATE facilities SET reserves=json_patch(?1, reserves) WHERE facility_type=?2",
        )
        .bind(json!(stock).to_string())
        .bind(kind)
        .execute(pool)
        .await?;
    }
    Ok(())
}
