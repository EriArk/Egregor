# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.economy import corridor, dispatch, workshop
from test_accounts import account, login, CONFIG, Provider

PATH = '/v1/me/dispatch/corridor'


@pytest.fixture
def pilots(account, postgres, monkeypatch):
    a = login(account)
    account.provider.subject = '2234567890123456789'
    b = login(account)
    auth = [{'Authorization': 'Bearer ' + u['access_token']} for u in (a, b)]
    pos = [{'port': 15, 'revision': 1, 'departed': None}, {'port': 19, 'revision': 1, 'departed': None}]

    def position(request, route):
        assert route == 'freight'
        i = int(request.headers.get('authorization') == auth[1]['Authorization'])
        return {'player_id': str([a,b][i]['player_id']), 'berth': pos[i]}

    monkeypatch.setattr(dispatch, 'forward', position)
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        def send(i, action='read', key='', expected=200, **extra):
            payload = dict(project=corridor.PROJECT, action=action, key=key, revision=pos[i]['revision'])
            response = client.post(PATH, headers=auth[i], json={**payload, **extra})
            assert response.status_code == expected, response.text
            return response.json()
        yield send, pos, client, auth, a['player_id']


def test_works(pilots, db):
    send, pos, client, auth, owner = pilots
    assert client.post(PATH, json={'project': corridor.PROJECT, 'action': 'read'}).status_code == 401
    assert send(0)['left'] == 0
    send(0, 'take', 'steel', 422, player_id=str(owner))
    send(0, 'take', 'steel', 409, revision=0)
    send(0, 'take', 'steel')
    send(0, 'deliver', 'steel', 409)
    send(1, 'deliver', 'steel', 409)
    send(1, 'take', 'gangway', 409)
    with db.transaction() as conn:
        workshop.write(conn, owner, 'material', {'sku':'Steel','units':2})
    with ThreadPoolExecutor(3) as pool:
        replies = list(pool.map(lambda _: send(0, 'deliver', 'steel'), range(3)))
    assert all(r['done']=={'steel':'you'} for r in replies)
    with db.transaction() as conn:
        assert workshop.stored(conn, owner, 'material', 'Steel')['payload']['units']==1
    assert send(1)['done']=={'steel':'crew'}
    send(1, 'take', 'inward')
    send(1, 'deliver', 'inward', 409)
    pos[1].update(port=15)
    send(1, 'deliver', 'inward', 409)
    pos[1].update(revision=3)
    send(1, 'deliver', 'inward')
    send(0, 'vote', 'mail', 409)
    with db.transaction() as conn:
        conn.execute("""UPDATE trainer_backend.transit_projects SET ledger=jsonb_set(ledger,'{shift}',
                     to_jsonb(extract(epoch FROM now())::bigint-6*21600))""")
    state = send(0)
    assert state['phase']=='ballot' and len(state['done'])==8 and state['done']['trial']=='npc'
    send(0, 'vote', 'mail')
    send(0, 'vote', 'local')
    send(0, 'vote', 'research')
    assert send(1, 'vote', 'research')['options']=={'research':2,'local':0,'mail':0}
    with db.transaction() as conn:
        conn.execute("""UPDATE trainer_backend.transit_projects SET ledger=jsonb_set(ledger,'{closes}','1')""")
    assert send(1)['winner']==send(0)['winner']=='research'
    send(0, 'vote', 'local', 409)


def test_provisions(pilots, db):
    send, pos, client, auth, owner = pilots
    pos[0].update(port=1)
    def fish():
        reply = client.post('/v1/me/workshop/fish', headers=auth[0],
                            json={'id':str(uuid4()), 'species':'loach', 'site':1})
        assert reply.status_code == 200, reply.text
    fish()
    send(0,'take','catch')
    send(0,'deliver','catch',409)
    fish()
    send(0,'deliver','catch')
    pos[0].update(port=19)
    send(0,'take','galley')
    send(0,'deliver','galley',409)
    with db.transaction() as conn:
        workshop.write(conn, owner, 'food', {'sku':'fried_rice'})
    send(0,'deliver','galley')
    with db.transaction() as conn:
        assert not workshop.stored(conn, owner, 'food','fried_rice')


@pytest.mark.parametrize('votes,winner,reason', [
    ([], 'local', 'council'), (['mail'], 'local', 'council'),
    (['research','mail'], 'research', 'tie'), (['mail','mail'], 'mail', 'plurality'),
    (['local','research'], 'local', 'tie')])
def test_empty_shifts_and_rules(votes, winner, reason):
    book = dict(work={}, shift=10, votes={})
    corridor.advance(book, 10+7*corridor.SHIFT)
    assert len(book['work'])==8 and 'winner' not in book
    book['votes']=dict(enumerate(votes))
    corridor.advance(book, book['closes'])
    assert (book['winner'],book['reason']) == (winner,reason)
    corridor.advance(book, 10**10)
    assert book['winner']==winner


def test_two_crews_finish_without_npc_shifts(pilots, db):
    send, pos, client, auth, owner = pilots
    with db.transaction() as conn:
        for sku in ('Steel', 'Aluminium'):
            workshop.write(conn, owner, 'material', {'sku': sku, 'units': 1})
        workshop.write(conn, owner, 'food', {'sku': 'fried_rice'})

    send(0, 'take', 'steel')
    send(0, 'take', 'outward', 409)
    send(0, 'withdraw', 'steel')
    send(0, 'take', 'steel')
    send(0, 'deliver', 'steel')
    send(0, 'take', 'outward')
    send(1, 'take', 'inward')
    pos[0].update(port=19, revision=3)
    pos[1].update(port=15, revision=3)
    send(1, 'deliver', 'inward')
    send(0, 'deliver', 'outward')
    send(1, 'take', 'trial', 409)
    for key in ('fittings', 'galley'):
        send(0, 'take', key)
        send(0, 'deliver', key)
    send(0, 'take', 'gangway')
    send(0, 'deliver', 'gangway', 409)
    with db.transaction() as conn:
        conn.execute("""UPDATE trainer_backend.transit_projects SET ledger=jsonb_set(ledger,
                    '{work,gangway,start}',to_jsonb(extract(epoch FROM now())::bigint-91))""")
    send(0, 'deliver', 'gangway')
    send(1, 'take', 'trial')
    pos[0].update(port=1, revision=5)
    send(0, 'take', 'catch')
    assert client.post('/v1/me/workshop/fish', headers=auth[0],
                       json={'id': str(uuid4()), 'species': 'loach', 'site': 1}).status_code == 200
    send(0, 'deliver', 'catch')
    pos[1].update(port=19, revision=5)
    state = send(1, 'deliver', 'trial')
    assert state['phase']=='ballot' and set(state['done'].values())=={'you','crew'}
    assert 86395 <= state['left'] <= 86400
    send(1, 'vote', 'mail')
    assert send(0, 'vote', 'mail')['options']['mail']==2


def test_shift_respects_active_reservation_and_late_read():
    lease = {'player':'p','start':30,'until':30+corridor.LEASE}
    book = dict(work={'outward':lease}, shift=90, votes={})
    corridor.advance(book, 90)
    assert book['work']['outward']==lease and book['work']['inward']=={'done':90}
    corridor.advance(book, 1000000)
    assert book['winner']=='local' and book['reason']=='council'
    assert book['work']['outward']=={'done':90+corridor.SHIFT}
