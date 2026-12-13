# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

import psycopg
import pytest
from fastapi.testclient import TestClient

from test_accounts import account, login, CONFIG, Provider
from test_bazaar import create, development_payments, prepared
from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.accounts.provider import AuthError
from trainer_backend.world_sessions import WorldVisit
from trainer_backend.world_sessions import update


@pytest.fixture
def seats(account):
    sessions = []
    for i in range(6):
        account.provider.subject = str(10000+i)
        sessions.append((login(account)['access_token'], str(uuid4())))

    def join(i, world='egregore.0', visibility='public', **options):
        token, visit = sessions[i]
        return update(account, token, WorldVisit(world=world, protocol=1, visibility=visibility,
                      visit=options.pop('visit', visit), **options))
    return join


def test_discovery_offers_and_migration(seats):
    a = seats(0)
    b = seats(1)
    c = seats(2)
    assert a['instance'] == b['instance'] == c['instance']
    epoch = str(a['generation'])
    code = '2-one-two-three-four-five-six-seven-eight'
    guest = b['members'][1]['visit_id']
    offers = [{'guest':str(guest), 'code':code}]
    seats(2, generation=epoch, offers=offers, priority=3, checkpoint=10)
    assert seats(1)['code'] is None
    assert seats(0, generation=epoch, offers=offers)['code'] is None
    assert seats(2)['code'] is None
    assert seats(1, generation=epoch, checkpoint=15)['code'] == code
    seats(0, leave=True)
    result = seats(2)
    assert result['host'] == guest and result['generation'] != a['generation']
    assert seats(1)['code'] is None
    assert seats(0, generation=epoch, offers=offers)['host'] == guest
    assert seats(1)['code'] is None
    with pytest.raises(AuthError, match='visit_in_use'):
        seats(1, visit=str(uuid4()))
    for i in range(3):
        seats(i, leave=True)
    assert seats(0)['instance'] != a['instance']


def test_concurrent_capacity_expiration_and_region(seats, postgres):
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(seats, range(6)))
    states = [seats(i) for i in range(6)]
    assert sorted({len(s['members']) for s in states}) == [2,4]
    assert len({s['instance'] for s in states}) == 2
    assert len(seats(0, 'egregore.1', visit=str(uuid4()))['members']) == 1
    with psycopg.connect(postgres[0]) as conn:
        conn.execute("UPDATE trainer_backend.world_visits SET seen=now()-interval '20 seconds' WHERE visit=%s",
                     (states[0]['host'],))
    assert seats(0)['generation'] != states[0]['generation']


def test_mutual_admission_and_revocation(seats):
    a = seats(0, visibility='friends', friends=['10001'])
    b = seats(1, visibility='friends', friends=['10000'])
    assert a['instance'] == b['instance']
    assert seats(2, visibility='friends', friends=['10000','10001'])['instance'] != a['instance']
    assert seats(3)['instance'] != a['instance']
    assert seats(0, visibility='friends')['instance'] != a['instance']
    assert len(seats(1, visibility='friends', friends=['10000'])['members']) == 1


def test_authenticated_endpoint_and_bazaar(account, postgres):
    shop, owner, _ = prepared(account, postgres)
    token = owner['access_token']
    bid = create(shop, token)['bazaar']['id']
    with psycopg.connect(postgres[0]) as db:
        db.execute("INSERT INTO trainer_backend.bazaar_worlds VALUES ('mika-island',%s)", (bid,))
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG),provider=Provider()),
                    base_url=CONFIG.public_base) as client:
        url = '/v1/world-sessions/visit'
        body = dict(protocol=1, visit=str(uuid4()), world='bazaar.mika-island',visibility='public')
        assert client.post(url, json=body).status_code == 401
        client.headers['Authorization'] = 'Bearer '+token
        assert client.post(url,json=body).json()['host'] == body['visit']
        for bad in [dict(protocol=2),dict(visibility='solo'),dict(world='other'),dict(poses=[0,1]),dict(checkpoint=-1)]:
            assert client.post(url,json=body|bad).status_code == 422
