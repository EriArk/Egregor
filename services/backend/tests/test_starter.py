# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from uuid import uuid4

import psycopg
import pytest

from trainer_backend.economy.service import Progression
from test_accounts import account, login
from test_carrier_exchange import exchange_session


@pytest.fixture
def rollout(postgres, db):
    script = (Path(__file__).resolve().parents[1] / 'deploy/activate-starter.sql').read_text()

    def activate():
        with psycopg.connect(postgres[0]) as conn:
            result = conn.execute(script, prepare=False)
            while result.nextset():
                pass
            return result.fetchone()[0]

    yield activate
    with psycopg.connect(postgres[0]) as conn:
        conn.execute('DROP TRIGGER IF EXISTS egregore_starter_signup ON trainer_backend.external_identities')


def test_backfill_preserves_spending_and_only_earnings_can_convert(exchange_session, rollout):
    client, auth, _, report = exchange_session
    path = '/v1/me/dispatch'

    def manifest():
        return client.get(path, headers=auth).json()

    def buy(order):
        return client.post(path+'/spend', headers=auth, json=order).json()['balance']

    def convert(cursor, lots):
        return client.post(path+'/exchange', headers=auth,
                           json=dict(cursor=cursor, lots=lots, policy='carrier-v1'))

    old = dict(purpose='ticket', amount=75, operation_id=uuid4().hex, cursor=0)
    assert buy(old) == 200
    assert rollout() == 1 and rollout() == 0
    assert buy(old) == 1200
    state = manifest()
    assert state['starter_remaining'] == 1000 and sum(state['income'].values()) == 275
    assert state['exchange']['eligible'] == 200 and state['exchange']['limit'] == 2
    assert convert(75, 3).status_code == 409
    with ThreadPoolExecutor(3) as pool:
        receipts = list(pool.map(lambda _: convert(75, 2).json(), range(3)))
    assert all(r['balance'] == 1000 and r['sparks'] == 520 for r in receipts)
    assert convert(275, 1).status_code == 409
    assert manifest()['exchange']['limit'] == 0
    ship = dict(purpose='vessel', amount=460, operation_id=uuid4().hex, cursor=275)
    with ThreadPoolExecutor(3) as pool:
        assert list(pool.map(buy, [ship]*3)) == [540]*3
    assert rollout() == 0
    report['balance'] += 100
    assert buy(dict(ship, amount=500, operation_id=uuid4().hex, cursor=735)) == 140
    assert manifest()['exchange']['eligible'] == 100
    assert buy(dict(ship, amount=100, operation_id=uuid4().hex, cursor=1235)) == 40
    state = manifest()
    assert state['starter_remaining'] == 0 and state['exchange']['eligible'] == 40
    assert convert(1335, 1).status_code == 409


def test_new_account_two_devices_no_multiplier_or_runtime_mint(account, rollout):
    assert rollout() == 0
    first, second = login(account), login(account)
    assert first['player_id'] == second['player_id'] and rollout() == 0
    progress = Progression(account.db, account)
    for user in (first, second):
        wallet = progress.snapshot(user['access_token'])
        assert wallet['balance'] == 500 and wallet['mastery']['xp'] == 0
        assert len(wallet['history']) == 1 and wallet['history'][0]['sparks'] == 500
        assert wallet['support_preview']['eligible_rewards'] == 0
    with account.db.transaction() as conn:
        assert conn.execute('SELECT credits FROM trainer_backend.egregore_starters').fetchall() == [{'credits': 1000}]
    with pytest.raises(psycopg.errors.InsufficientPrivilege), account.db.transaction() as conn:
        conn.execute('SELECT trainer_backend.grant_starter(%s)', (first['player_id'],))


def test_activation_rolls_back_trigger_receipt_and_wallet_together(account, postgres, rollout):
    user = login(account)
    with psycopg.connect(postgres[0]) as conn:
        conn.execute('INSERT INTO trainer_backend.progression_accounts(player_id,balance) VALUES(%s,25) '
                     'ON CONFLICT (player_id) DO UPDATE SET balance=25', (user['player_id'],))
        conn.execute("ALTER TABLE trainer_backend.outbox ADD CONSTRAINT test_no_starter "
                     "CHECK (NOT (payload ? 'credits')) NOT VALID")
    with pytest.raises(psycopg.errors.CheckViolation):
        rollout()
    with psycopg.connect(postgres[0]) as conn:
        conn.execute('ALTER TABLE trainer_backend.outbox DROP CONSTRAINT test_no_starter')
        assert conn.execute('SELECT balance FROM trainer_backend.progression_accounts').fetchone() == (25,)
        assert not conn.execute('SELECT 1 FROM trainer_backend.egregore_starters').fetchone()
        assert not conn.execute("SELECT 1 FROM pg_trigger WHERE tgname='egregore_starter_signup'").fetchone()
    assert rollout() == 1
    assert Progression(account.db, account).snapshot(user['access_token'])['balance'] == 525
