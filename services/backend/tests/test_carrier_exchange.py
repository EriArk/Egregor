# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
import json

from fastapi.testclient import TestClient

from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.economy import dispatch
from test_accounts import account, login, CONFIG, Provider


def test_carrier_exchange(postgres, account, monkeypatch):
    # Only the native simulator is stubbed. Real account, routes, runtime
    # privileges, progression transactions and concurrent HTTP requests.
    user = login(account)
    auth = {'Authorization': 'Bearer ' + user['access_token']}
    report = {'balance': 275, 'berth': {'port': 10, 'departed': None}}
    path = '/v1/me/dispatch'
    order = {'cursor': 0, 'lots': 2, 'policy': 'carrier-v1'}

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
