# SPDX-License-Identifier: GPL-3.0-or-later
from contextlib import contextmanager
import hashlib
from importlib.resources import files
import logging

import psycopg
from psycopg import sql as sql_builder
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool


class MigrationError(RuntimeError):
    pass


class _RedactPoolMessage(logging.Filter):
    def filter(self, record):
        # Driver exceptions may contain connection parameters; do not format them.
        record.msg, record.args, record.exc_info = 'backend_database_pool_event', (), None
        return True


pool_log = logging.getLogger('psycopg.pool')
if not any(isinstance(f, _RedactPoolMessage) for f in pool_log.filters):
    pool_log.addFilter(_RedactPoolMessage())


def migrations():
    result = []
    for path in sorted(files('trainer_backend').joinpath('migrations').iterdir(), key=lambda p: p.name):
        if path.name.endswith('.sql'):
            sql = path.read_text(encoding='utf-8').replace('\r\n', '\n')
            result.append((path.name, hashlib.sha256(sql.encode()).hexdigest(), sql))
    return result


def _history_matches(rows, expected, *, complete):
    actual = [(r['version'], r['checksum']) for r in rows]
    wanted = [(version, digest) for version, digest, _ in expected]
    if actual == wanted[:len(actual)] and (not complete or len(actual) == len(wanted)):
        return
    # Before the merge, each published branch had its own signed-off history.
    # Accept exact prefixes of either legacy chain, including the original hashes.
    festival = {'0024_festival_tickets.sql', '0025_island_counter.sql'}
    main_chain = [row for row in wanted if row[0] not in festival and row[0] <= '0031_ship_supplies.sql']
    festival_chain = [row for row in wanted if row[0] < '0024' or row[0] in festival]
    if complete or all(actual != chain[:len(actual)] for chain in (main_chain, festival_chain)):
        raise MigrationError('schema_history_mismatch')


def migrate(database_url):
    """Explicit DDL entry point; never called by HTTP startup or a worker."""
    expected = migrations()
    with psycopg.connect(database_url, connect_timeout=3, row_factory=dict_row,
                         options='-c statement_timeout=30000 -c lock_timeout=10000') as conn:
        conn.execute('SELECT pg_advisory_xact_lock(1414680146)')
        conn.execute('CREATE SCHEMA IF NOT EXISTS trainer_backend')
        conn.execute('''CREATE TABLE IF NOT EXISTS trainer_backend.schema_migrations (
            version text PRIMARY KEY, checksum text NOT NULL CHECK(length(checksum)=64),
            applied_at timestamptz NOT NULL DEFAULT clock_timestamp())''')
        rows = conn.execute('SELECT version,checksum FROM trainer_backend.schema_migrations ORDER BY version').fetchall()
        _history_matches(rows, expected, complete=False)
        applied = {row['version'] for row in rows}
        for version, digest, sql in expected:
            if version in applied:
                continue
            conn.execute(sql, prepare=False)
            conn.execute('INSERT INTO trainer_backend.schema_migrations(version,checksum) VALUES (%s,%s)', (version, digest))
    return len(expected)


def grant_runtime(database_url, role):
    """Grant an existing non-owner role only foundation DML; no passwords/role creation."""
    rights = {
        'game_trophies': 'SELECT', 'trophy_proofs': 'SELECT',
        'schema_migrations': 'SELECT', 'principals': 'SELECT',
        'operation_receipts': 'SELECT,INSERT,UPDATE', 'jobs': 'SELECT,INSERT,UPDATE',
        'event_index': 'SELECT,INSERT', 'outbox': 'SELECT,INSERT',
        'consumer_receipts': 'SELECT,INSERT', 'consumer_watermarks': 'SELECT,INSERT,UPDATE',
        'audit_events': 'SELECT,INSERT',
        'players': 'SELECT,UPDATE', 'external_identities': 'SELECT',
        'public_profiles': 'SELECT,INSERT,UPDATE',
        'profile_sharing': 'SELECT,INSERT,UPDATE',
        'first_voyage': 'SELECT,INSERT,UPDATE',
        'workshop_rewards': 'SELECT,INSERT', 'workshop_palette': 'SELECT,INSERT',
        'workshop_prints': 'SELECT,INSERT,UPDATE(item_id)', 'workshop_play': 'SELECT,INSERT,UPDATE', 'loot_items': 'SELECT', 'loot_revisions': 'SELECT',
        'bazaar_sellers': 'SELECT,INSERT', 'bazaar_listings': 'SELECT,INSERT,UPDATE',
        'bazaar_trades': 'SELECT,INSERT',
        'festival_rounds': 'SELECT,INSERT,UPDATE',
        'world_visits': 'SELECT,INSERT,UPDATE,DELETE',
        'field_members': 'SELECT,INSERT,DELETE', 'field_invites': 'SELECT,INSERT,UPDATE,DELETE',
        'clans': 'SELECT,INSERT,UPDATE,DELETE', 'clan_members': 'SELECT,INSERT,UPDATE,DELETE',
        'clan_invite_limits': 'SELECT,INSERT,UPDATE',
        'bazaar_visitors': 'SELECT,INSERT,UPDATE,DELETE', 'bazaar_peer_offers': 'SELECT,INSERT,UPDATE,DELETE',
        'bazaar_worlds': 'SELECT', 'bazaar_world_places': 'SELECT',
        'progression_accounts': 'SELECT,INSERT,UPDATE',
        'reward_links': 'SELECT,INSERT', 'reward_link_challenges': 'SELECT,INSERT,UPDATE',
        'reward_ledger': 'SELECT,INSERT', 'egregore_income': 'SELECT,INSERT',
        'egregore_starters': 'SELECT',
        'egregore_payments': 'SELECT,INSERT', 'transit_projects': 'SELECT,UPDATE',
        'operator_spark_grants': 'SELECT',
        'support_receipts': 'SELECT,INSERT', 'support_memberships': 'SELECT,INSERT,UPDATE',
        'support_links': 'SELECT,INSERT,UPDATE', 'support_link_attempts': 'SELECT,INSERT,UPDATE',
        'shop_offers': 'SELECT', 'purchases': 'SELECT,INSERT', 'owned_items': 'SELECT,INSERT',
        'profile_appearances': 'SELECT,INSERT,UPDATE',
        'outfits': 'SELECT,INSERT,UPDATE',
        'bazaar_places': 'SELECT', 'bazaar_rentals': 'SELECT,INSERT',
        'bazaars': 'SELECT', 'bazaar_blocks': 'SELECT,INSERT,DELETE',
        'fish_display': 'SELECT,INSERT,DELETE',
        'outfit_slots': 'SELECT,INSERT', 'prize_grants': 'SELECT,INSERT',
        'prize_catalogue': 'SELECT', 'prize_receipts': 'SELECT,INSERT',
        'prize_shelf': 'SELECT,INSERT,DELETE',
        'login_attempts': 'SELECT,INSERT,UPDATE', 'device_sessions': 'SELECT,INSERT,UPDATE',
        'refresh_credentials': 'SELECT,INSERT,UPDATE',
        'game_rulesets': 'SELECT', 'play_grants': 'SELECT,INSERT,UPDATE',
        'matches': 'SELECT,INSERT,UPDATE', 'match_participants': 'SELECT,INSERT',
        'result_submissions': 'SELECT,INSERT,UPDATE', 'result_decisions': 'SELECT,INSERT',
        'result_outcomes': 'SELECT,INSERT', 'board_revisions': 'SELECT,UPDATE',
    }
    with psycopg.connect(database_url, connect_timeout=3) as conn:
        conn.execute(sql_builder.SQL('GRANT USAGE ON SCHEMA trainer_backend TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.write_workshop_item(uuid,uuid,text,jsonb,jsonb,boolean,boolean) TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.store_shore_fish(uuid,uuid,jsonb,jsonb) TO {}').format(sql_builder.Identifier(role)))
        for table, privileges in rights.items():
            conn.execute(sql_builder.SQL('GRANT {} ON TABLE trainer_backend.{} TO {}').format(
                sql_builder.SQL(privileges), sql_builder.Identifier(table), sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('REVOKE INSERT ON trainer_backend.bazaars FROM {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT INSERT(id,owner_id,name,description,listed,access,cover,badge) ON trainer_backend.bazaars TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT UPDATE(loaded) ON trainer_backend.workshop_palette TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT UPDATE(player_id,state) ON trainer_backend.loot_items TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT UPDATE(weekly_price,revision) ON trainer_backend.bazaar_places TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT UPDATE(name,description,listed,access,cover,badge,revision,updated_at) ON trainer_backend.bazaars TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.assert_principal(uuid,text) TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.resolve_fluxer_player(text,text) TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.provision_bazaar_stall(uuid) TO {}').format(sql_builder.Identifier(role)))
        conn.execute(sql_builder.SQL('GRANT EXECUTE ON FUNCTION trainer_backend.lock_shop_offer(text) TO {}').format(sql_builder.Identifier(role)))


class Database:
    def __init__(self, database_url, max_size=4):
        self.pool = ConnectionPool(database_url, min_size=0, max_size=max_size,
            timeout=3, max_waiting=16, open=True, reconnect_timeout=3,
            kwargs={'connect_timeout': 2, 'row_factory': dict_row,
                    'options': '-c statement_timeout=5000 -c lock_timeout=2000 -c idle_in_transaction_session_timeout=10000'})

    @contextmanager
    def transaction(self):
        with self.pool.connection() as conn:
            with conn.transaction():
                yield conn

    def ready(self):
        with self.transaction() as conn:
            rows = conn.execute('SELECT version,checksum FROM trainer_backend.schema_migrations ORDER BY version').fetchall()
            _history_matches(rows, migrations(), complete=True)
        return True

    def close(self):
        self.pool.close(timeout=3)
