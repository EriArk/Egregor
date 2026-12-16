# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
import json
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.economy import dispatch
from test_accounts import account, login, CONFIG, Provider


@pytest.fixture
def exchange_session(postgres, account, monkeypatch):
    # Only the native simulator is stubbed. Real account, routes, runtime
    # privileges, progression transactions and concurrent HTTP requests.
    user = login(account)
    auth = {'Authorization': 'Bearer ' + user['access_token']}
    report = {'balance': 275, 'berth': {'port': 10, 'departed': None}}
    class Dispatcher:
        status = 200

        def __init__(self, host, port, timeout):
            assert host == '127.0.0.1'

        def request(self, method, url, body, headers):
            assert (method, url, body) == ('GET', '/api/captain/freight', None)
            assert headers['X-OctoFox-Player'] == str(user['player_id'])

        def getresponse(self):
            return self

        def read(self, size):
            return json.dumps(report).encode()

        def close(self):
            pass

    monkeypatch.setenv('OCTOFOX_EGREGORE_PORT', '9001')
    monkeypatch.setenv('OCTOFOX_EGREGORE_BRIDGE_KEY', 'ab' * 32)
    monkeypatch.setattr(dispatch.http.client, 'HTTPConnection', Dispatcher)
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        yield client, auth, str(user['player_id']), report


def test_carrier_exchange(account, exchange_session):
    client, auth, player, report = exchange_session
    path = '/v1/me/dispatch'
    order = {'cursor': 0, 'lots': 2, 'policy': 'carrier-v1'}

    def send(**overrides):
        return client.post(path + '/exchange', headers=auth, json={**order, **overrides})

    assert client.post(path + '/exchange', json=order).status_code == 401
    assert client.get(path, headers=auth).json()['exchange']['cursor'] == 0
    for invalid in ({'balance': 10000}, {'sparks': 500}, {'lots': 0}, {'lots': 11},
                    {'lots': True}, {'policy': 'custom'}, {'cursor': -1}):
        assert send(**invalid).status_code == 422
    assert send(lots=3).status_code == 409
    report['berth']['port'] = 1
    assert send().status_code == 409
    report['berth'] = {'port': 10, 'departed': 6}
    assert send().status_code == 409
    report['berth']['departed'] = None
    with ThreadPoolExecutor(4) as pool:
        receipts = list(pool.map(lambda _: send().json(), range(4)))
    assert all(r['sparks'] == 20 and r['balance'] == 75 for r in receipts)
    assert send(lots=1).status_code == 409
    assert send(cursor=200, lots=1).status_code == 409
    assert client.get(path, headers=auth).json()['balance'] == 75
    report['balance'] += 50
    assert send(cursor=200, lots=1).json()['balance'] == 25
    assert send().json()['sparks'] == 30
    report['balance'] = 0
    assert client.get(path, headers=auth).json()['balance'] == 0
    assert send(cursor=300, lots=1).status_code == 409
    wallet = client.get('/v1/me/progression', headers=auth).json()
    assert wallet['balance'] == 30 and sum(entry['xp'] for entry in wallet['history']) == 0
    with account.db.transaction() as conn:
        rows = conn.execute("""SELECT carrier_debit,sparks FROM trainer_backend.reward_ledger
            WHERE source='egregore.exchange' ORDER BY carrier_debit""").fetchall()
        assert [(r['carrier_debit'],r['sparks']) for r in rows] == [(100,10),(200,20)]


def test_income_without_freight_or_automatic_sparks(account, exchange_session):
    client, auth, player, report = exchange_session
    report['balance'] = 0
    path = '/v1/me/dispatch'
    workshop = '/v1/me/workshop'

    def balance():
        return client.get(path, headers=auth).json()

    def sparks():
        return client.get('/v1/me/progression', headers=auth).json()['balance']

    def collect(**fields):
        order = {'player_id': player, **fields}
        if 'galley' in fields:
            order.update(operation_id=str(uuid4()), revision=client.get(workshop, headers=auth).json()['revision'])
        for _ in range(2):
            assert client.post(workshop + '/collect', headers=auth, json=order).status_code == 200

    before = sparks()
    with account.db.transaction() as conn:
        day = conn.execute('SELECT floor(extract(epoch FROM now())/86400)::int AS day').fetchone()['day']
    collect(galley='provisions')
    assert balance()['balance'] == 0
    collect(galley='tamagoyaki')
    collect(day=day, hunt='reedhare')
    collect(day=day, ore='magnetite')
    collect(day=day, ore='bauxite')
    for herb in ('sunbell', 'starbloom', 'tideflower'):
        collect(day=day, plant=herb)
    catch = dict(id=str(uuid4()), species='glassfin', site=1)
    for _ in range(2):
        assert client.post(workshop + '/fish', headers=auth, json=catch).status_code == 200
    assert balance()['income'] == dict(flight=0, cooking=10, hunting=20, mining=30, botany=30, fishing=5)
    assert client.post(workshop + '/fish', headers=auth, json={**catch, 'credits': 1000}).status_code == 422
    assert balance()['balance'] == 95
    order = dict(cursor=0, lots=1, policy='carrier-v1')
    assert client.post(path + '/exchange', headers=auth, json=order).status_code == 409
    catch['id'] = str(uuid4())
    assert client.post(workshop + '/fish', headers=auth, json=catch).status_code == 200
    assert balance()['balance'] == 100 and sparks() == before
    for _ in range(2):
        assert client.post(path + '/exchange', headers=auth, json=order).json()['balance'] == 0
    assert sparks() == before + 10
    assert balance()['balance'] == 0


def test_payments_share_the_exchange_cursor(exchange_session):
    client, auth, _, report = exchange_session
    path = '/v1/me/dispatch'
    order = dict(cursor=0, purpose='scanner', operation_id=uuid4().hex, amount=90)

    def buy(**fields):
        return client.post(path + '/spend', headers=auth, json={**order, **fields})

    assert client.get(path, headers=auth).json()['spending']
    assert client.post(path + '/spend', json=order).status_code == 401
    for invalid in ({'balance': 500}, {'amount': -1}, {'amount': True}, {'purpose': 'sparks'},
                    {'amount': 501}, {'operation_id': 'invalid'}):
        assert buy(**invalid).status_code == 422
    assert buy(amount=276).status_code == 409
    report['berth']['port'] = 1
    with ThreadPoolExecutor(4) as pool:
        results = list(pool.map(lambda _: buy().json(), range(4)))
    assert all(r['balance'] == 185 and r['cursor'] == 90 for r in results)
    assert buy(amount=10).status_code == buy(purpose='ticket').status_code == 409
    assert buy(operation_id=uuid4().hex).status_code == 409
    assert client.get('/v1/me/progression', headers=auth).json()['balance'] == 0
    report['berth']['port'] = 10
    with ThreadPoolExecutor(2) as pool:
        payment = pool.submit(buy, cursor=90, operation_id=uuid4().hex, purpose='ticket', amount=20)
        conversion = pool.submit(client.post, path+'/exchange', headers=auth,
                                 json=dict(cursor=90, lots=1, policy='carrier-v1'))
    assert sorted([payment.result().status_code, conversion.result().status_code]) == [200, 409]
    expected = 165 if payment.result().status_code == 200 else 85
    assert buy().json()['balance'] == client.get(path, headers=auth).json()['balance'] == expected


def test_ship_fitting_is_a_debit_only(exchange_session):
    client, auth, _, _ = exchange_session
    path = '/v1/me/dispatch'
    assert client.get(path, headers=auth).json()['outfitting'] is True
    order = dict(cursor=0, purpose='outfitting', operation_id=uuid4().hex, amount=190)
    for _ in range(2):
        assert client.post(path+'/spend', headers=auth, json=order).json()['balance'] == 85
    assert client.get('/v1/me/progression', headers=auth).json()['balance'] == 0


def test_vessel_shortfall_is_idempotent_and_distinct_from_equipment(exchange_session):
    client, auth, _, _ = exchange_session
    path = '/v1/me/dispatch'
    assert client.get(path, headers=auth).json()['vessels'] is True
    order = dict(cursor=0, purpose='vessel', operation_id=uuid4().hex, amount=260)
    for _ in range(2):
        assert client.post(path+'/spend', headers=auth, json=order).json()['balance'] == 15
    order['purpose'] = 'outfitting'
    assert client.post(path+'/spend', headers=auth, json=order).status_code == 409
    assert client.get(path, headers=auth).json()['balance'] == 15
