from uuid import uuid4
from concurrent.futures import ThreadPoolExecutor
import psycopg
import pytest
from fastapi.testclient import TestClient
from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.inventory import read_inventory
from trainer_backend.economy import earnings, workshop
from trainer_backend.accounts.provider import AuthError
from trainer_backend.bazaar import trading, rentals
from test_accounts import account, login, CONFIG, Provider


def test_workshop_loop_through_http(account, postgres):
    user = login(account)
    token = user['access_token']
    player = user['player_id']
    auth = {'Authorization': 'Bearer ' + token}
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        path = '/v1/me/workshop'
        def get():
            return client.get(path, headers=auth).json()
        def operation(**data):
            return dict(operation_id=str(uuid4()), revision=get()['revision'], **data)
        def submit(name, data):
            return client.post(path + '/' + name, headers=auth, json=data)
        assert client.get(path).status_code == 401
        assert get()['stock'] == []
        session = {'session': str(uuid4())}
        assert submit('play', session).status_code == 200
        assert get()['stock'] == []
        with psycopg.connect(postgres[0]) as conn:
            conn.execute("UPDATE trainer_backend.workshop_play SET started_at=clock_timestamp()-interval '6 minutes' WHERE player_id=%s", (player,))
        assert submit('play', session).status_code == 200
        first = get()
        history = client.get('/v1/me/prizes?format=2', headers=auth).json()
        assert history['items'][0]['kind'] == 'workshop'
        assert client.get('/v1/me/prizes', headers=auth).json()['items'][0]['kind'] == 'clothing'
        assert submit('play', session).status_code == 200 and get() == first
        assert min(v for parts in first['print_hours'].values() for v in parts.values()) == 1
        assert max(v for parts in first['print_hours'].values() for v in parts.values()) == 24
        assert submit('print', operation(style='traveller', part='top')).status_code == 409
        body = operation(style='traveller', part='top', hours=6)
        with ThreadPoolExecutor(2) as pool:
            results = list(pool.map(lambda _: submit('print', body), range(2)))
        assert [r.status_code for r in results] == [200, 200]
        assert results[0].json() == results[1].json()
        job = results[0].json()['job_id']
        order = get()['prints']['traveller.top']
        assert order['id'] == job and order['quantity'] == 1 and 21590 <= order['remaining_seconds'] <= 21600
        assert client.get(path + '/garments', headers=auth).json()['items'] == []
        assert submit('collect', operation(job=job)).json()['code'] == 'print_in_progress'
        second_login = login(account)
        auth = {'Authorization': 'Bearer ' + second_login['access_token']}
        assert get()['prints']['traveller.top']['id'] == job
        account.provider.subject = '85315942'
        stranger = login(account)
        other_auth = {'Authorization': 'Bearer ' + stranger['access_token']}
        assert client.get(path, headers=other_auth).json()['prints'] == {}
        forbidden = client.post(path+'/collect', headers=other_auth, json={'revision': '0','operation_id': str(uuid4()),'job': job})
        assert forbidden.status_code == 404
        with psycopg.connect(postgres[0]) as conn:
            conn.execute("UPDATE trainer_backend.workshop_prints SET started_at=started_at-interval '6 hours',ready_at=ready_at-interval '6 hours' WHERE id=%s", (job,))
        assert get()['prints']['traveller.top']['remaining_seconds'] == 0
        claim = operation(job=job)
        with ThreadPoolExecutor(2) as pool:
            claims = list(pool.map(lambda _: submit('collect', claim), range(2)))
        assert all(r.status_code == 200 for r in claims) and claims[0].json() == claims[1].json()
        item = claims[0].json()['item_id']
        assert get()['prints'] == {}
        assert submit('collect', operation(job=job)).json()['item_id'] == item
        assert submit('print', operation(style='traveller', part='top', hours=6)).json()['code'] == 'insufficient_cartridges'
        locked = operation(item=item, channel='primary', color='sea-glass')
        assert submit('paint', locked).json()['code'] == 'load_pigment_cartridge'
        unlock = operation(color='sea-glass')
        assert submit('activate', unlock).status_code == 200
        assert submit('activate', unlock).status_code == 200
        assert submit('paint', locked).json()['code'] == 'inventory_changed'
        assert get()['dye_block'] == ['sea-glass']
        assert submit('paint', operation(player_id=str(stranger['player_id']), item=item, channel='primary',
                                        color='sea-glass')).json()['code'] == 'identity_changed'
        dye = operation(player_id=str(player), item=item, channel='primary', color='sea-glass')
        with ThreadPoolExecutor(2) as pool:
            replies = list(pool.map(lambda _: submit('paint', dye), range(2)))
        assert all(r.status_code == 200 and r.json()['item_id'] == item for r in replies)
        assert get()['dye_block'] == []
        assert submit('paint', operation(item=item, channel='trim', color='sea-glass')).json()['code'] == 'load_pigment_cartridge'
        assert submit('activate', operation(color='sea-glass')).json()['code'] == 'pigment_required'
        with account.db.transaction() as conn:
            workshop.write(conn, player, 'pigment', {'sku': 'sea-glass'})
        load = operation(color='sea-glass', player_id=str(player))
        with ThreadPoolExecutor(2) as pool:
            replies = list(pool.map(lambda _: submit('activate', load), range(2)))
        assert all(r.status_code == 200 for r in replies) and replies[0].json() == replies[1].json()
        assert submit('paint', operation(item=item, channel='primary', color='sea-glass')).status_code == 200
        assert get()['dye_block'] == ['sea-glass']  # No-op keeps the newly loaded cartridge.
        assert submit('paint', operation(item=item, channel='trim', color='sea-glass')).status_code == 200
        assert get()['palette'] == ['sea-glass']
        piece = client.get(path + '/garments', headers=auth).json()['items'][0]
        assert piece['colors'] == {'primary': 'sea-glass', 'trim': 'sea-glass'}
        kinds = sorted(r['kind'] for r in read_inventory(account, token)['items'])
        assert kinds == ['blueprint', 'garment']
        account.provider.subject = '12348765'
        other = login(account)
        auth = {'Authorization': 'Bearer ' + other['access_token']}
        assert get()['palette'] == [] and get()['stock'] == []
        assert submit('paint', operation(item=item, channel='primary', color='original')).status_code == 409


def test_traded_lots_and_painted_garment_keep_identity(account, postgres, monkeypatch):
    from test_bazaar_rentals import setup
    from trainer_backend.bazaar import policy
    monkeypatch.setattr(policy, 'PAYMENTS_AVAILABLE', True)
    _, bazaar, buyer, seller, bid, pid = setup(account, postgres)
    me, them = seller['player_id'], buyer['player_id']
    with account.db.transaction() as conn:
        workshop.reward(conn, me, 'fixture.1')
        workshop.reward(conn, me, 'fixture.2')
        job = workshop.print_piece(conn, me, 'traveller', 'top', 6)
    with psycopg.connect(postgres[0]) as conn:
        conn.execute("UPDATE trainer_backend.workshop_prints SET started_at=started_at-interval '1 day',ready_at=ready_at-interval '1 day' WHERE id=%s", (job,))
    with account.db.transaction() as conn:
        piece = workshop.collect(conn, me, job)
        workshop.activate(conn, me, 'sea-glass')
        workshop.paint(conn, me, piece, 'trim', 'sea-glass')
    rent = rentals.rent(bazaar, seller['access_token'], uuid4(), bid, pid, 1, 100)['receipt']
    trading.hire(bazaar, seller['access_token'], rent['id'], uuid4(), 'Frog', 1, 100)
    rows = read_inventory(account, seller['access_token'])['items']
    assert {r['kind'] for r in rows} == {'blueprint', 'pigment', 'material', 'garment'}
    from test_profiles import RECIPE
    import copy
    outfit = copy.deepcopy(RECIPE)
    outfit['appearance'].update(schema=4, top='traveller.top', bottom='base-shorts', socks='none', shoes='sandals',
        headwear='none', socksColor='#ffffff', shoesColor='#334455', headwearColor='#998877',
        equipment={'top':{'id':str(piece),'colors':{'trim':'sea-glass'}}})
    assert account.profile(seller['access_token'], avatar=outfit)['avatar']==outfit
    with pytest.raises(AuthError, match='garment_equipped'):
        trading.create_listing(bazaar,seller['access_token'],rent['id'],piece,uuid4(),1)
    account.profile(seller['access_token'], avatar=RECIPE)
    blueprints = sum(row['kind'] == 'blueprint' for row in rows)
    for row in rows:
        if row['kind'] == 'blueprint':
            with pytest.raises(AuthError, match='blueprints_not_listable'):
                trading.create_listing(bazaar, seller['access_token'], rent['id'], row['id'], uuid4(), 1)
            continue
        listing = trading.create_listing(bazaar, seller['access_token'], rent['id'], row['id'], uuid4(), 1)['listing']
        if row['kind'] == 'garment':
            with pytest.raises(AuthError, match='garment_unavailable'), account.db.transaction() as conn:
                workshop.paint(conn, me, piece, 'trim', 'original')
        trading.buy(bazaar, buyer['access_token'], listing['id'], uuid4(), 1, 1)
    with account.db.transaction() as conn:
        assert workshop.snapshot(conn, me)['palette'] == ['sea-glass']
        assert workshop.snapshot(conn, them)['palette'] == []
        assert workshop.stored(conn, them, 'garment', 'traveller.top')['payload']['colors'] == {'trim': 'sea-glass'}
        workshop.activate(conn, them, 'rose-gold')
    with pytest.raises(AuthError,match='garment_not_owned'):
        account.profile(seller['access_token'],avatar=outfit)
    assert account.profile(buyer['access_token'],avatar=outfit)['avatar'] == outfit
    assert read_inventory(account, seller['access_token'])['total'] == blueprints


def test_verified_first_achievement_and_replay(account):
    from test_progression import linked, release
    service, user, proof = linked(account)
    token = user['access_token']
    service.sync(token, 'k' * 32, [1])
    before = read_inventory(account, token)
    assert before['total'] > 0
    assert {'blueprint', 'material', 'pigment'} == {r['kind'] for r in before['items']}
    with account.db.transaction() as conn:
        first = conn.execute("SELECT event FROM trainer_backend.workshop_rewards WHERE player_id=%s AND ordinal=1",
                             (user['player_id'],)).fetchone()
    assert first['event'].startswith('ra.achievement:')
    release(account.db)
    service.sync(token, 'k' * 32, [1])
    assert read_inventory(account, token) == before


def test_parallel_prints_keep_each_deadline_and_material_charge(account, postgres):
    player = login(account)['player_id']
    with account.db.transaction() as conn:
        for style in ('merchant', 'mage'):
            workshop.write(conn, player, 'blueprint', {'sku': style})
        for sku, units in [('Cotton', 11), ('Aluminium', 2)]:
            workshop.write(conn, player, 'material', {'sku': sku, 'units': units})
        short = workshop.print_piece(conn, player, 'merchant', 'hat', 1)
        second = workshop.print_piece(conn, player, 'merchant', 'hat', 1)
        long = workshop.print_piece(conn, player, 'mage', 'top', 24)
        jobs = workshop.snapshot(conn, player)['prints']
        assert jobs['merchant.hat']['quantity'] == 2 and jobs['mage.top']['quantity'] == 1
        assert 3590 <= jobs['merchant.hat']['remaining_seconds'] <= 3600
        assert 86390 <= jobs['mage.top']['remaining_seconds'] <= 86400
        assert not workshop.stored(conn, player, 'material', 'Cotton')
    with psycopg.connect(postgres[0]) as conn:
        conn.execute("UPDATE trainer_backend.workshop_prints SET started_at=started_at-interval '1 hour',ready_at=ready_at-interval '1 hour' WHERE id=%s", (short,))
    with account.db.transaction() as conn:
        workshop.collect(conn, player, short)
        jobs = workshop.snapshot(conn, player)['prints']
        assert jobs['merchant.hat']['id'] == second and jobs['merchant.hat']['quantity'] == 1
        assert jobs['mage.top']['id'] == long


def test_set_and_bulk_receipts_survive_disconnect(account, postgres):
    from copy import deepcopy
    from test_profiles import RECIPE
    user = login(account)
    player = str(user['player_id'])
    path = '/v1/me/workshop'
    auth = {'Authorization': 'Bearer ' + user['access_token']}
    costs = {'Cotton': 12, 'Aluminium': 2, 'Plastic': 3, 'Steel': 1}
    with account.db.transaction() as conn:
        workshop.write(conn, player, 'blueprint', {'sku': 'traveller'})
        for material, units in costs.items():
            if material != 'Steel':
                workshop.write(conn, player, 'material', {'sku': material, 'units': units})
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        def snapshot():
            return client.get(path, headers=auth).json()
        def command(**fields):
            return dict(operation_id=str(uuid4()), player_id=player, revision=snapshot()['revision'], **fields)
        def replay(action, body):
            with ThreadPoolExecutor(2) as pool:
                results = list(pool.map(lambda _: client.post(path + '/' + action, headers=auth, json=body), range(2)))
            assert [r.status_code for r in results] == [200, 200], [r.text for r in results]
            assert results[0].json() == results[1].json()
            return results[0].json()
        initial = snapshot()
        assert initial['sets']['traveller'] == {'costs': costs, 'hours': 6}
        body = command(style='traveller', part='set', hours=6, costs=costs)
        assert client.post(path+'/print', headers=auth, json=body).json()['code'] == 'insufficient_cartridges'
        assert snapshot() == initial
        with account.db.transaction() as conn:
            workshop.write(conn, player, 'material', {'sku': 'Steel', 'units': 1})
        body = command(style='traveller', part='set', **initial['sets']['traveller'])
        replay('print', body)
        active = snapshot()
        assert len(active['queue']['running']) == 4 and not active['queue']['ready']
        assert all(x['quantity'] == 1 for x in active['prints'].values())
        assert {r['kind'] for r in active['stock']} == {'blueprint'}
        # Fast-forward the four paid jobs and leave a later, same-SKU job running.
        with psycopg.connect(postgres[0]) as conn:
            conn.execute("""UPDATE trainer_backend.workshop_prints SET started_at=started_at-interval '1 day',
                ready_at=ready_at-interval '1 day' WHERE player_id=%s""", (player,))
            conn.execute("""INSERT INTO trainer_backend.workshop_prints(id,player_id,sku,ready_at)
                VALUES(%s,%s,'traveller.top',statement_timestamp()+interval '6 hours'),
                      (%s,%s,'pigment.saffron',statement_timestamp()+interval '1 hour')""",
                         (uuid4(),player,uuid4(),player))
            conn.execute("""UPDATE trainer_backend.workshop_prints SET started_at=started_at-interval '2 hours',
                ready_at=ready_at-interval '2 hours' WHERE player_id=%s AND sku='pigment.saffron'""", (player,))
        queue = snapshot()['queue']
        assert 'traveller.top' in queue['ready'] and 'traveller.top' in queue['running']
        boundary = queue['through']['fabricator']
        claim = command(through=boundary)
        replay('collect', claim)
        state = snapshot()
        assert set(state['queue']['ready']) == {'pigment.saffron'}
        assert set(state['queue']['running']) == {'traveller.top'}
        assert client.post(path+'/collect', headers=auth, json=command(through=boundary)).status_code == 200
        pieces = client.get(path+'/garments', headers=auth).json()['items']
        assert len(pieces) == 4
        with account.db.transaction() as conn:
            assert earnings.totals(conn, player) == {'fabrication': 80}
        outfit = deepcopy(RECIPE)
        outfit['appearance'].update(schema=4, equipment={}, socks='none', socksColor='#ffffff',
                                    shoesColor='#334455', headwearColor='#998877')
        for row in pieces:
            part = row['sku'].split('.')[1]
            field = {'boots': 'shoes', 'hat': 'headwear'}.get(part, part)
            outfit['appearance'][field] = row['sku']
            outfit['appearance']['equipment'][field] = {'id': row['id'], 'colors': {}}
        assert account.profile(user['access_token'], avatar=outfit)['avatar'] == outfit


def test_galley_provisions_and_service(account, postgres):
    user = login(account)
    player = str(user['player_id'])
    headers = {'Authorization': 'Bearer ' + user['access_token']}
    path = '/v1/me/workshop'
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        def pantry():
            return client.get(path, headers=headers).json()

        def ticket(kind):
            return dict(player_id=player, operation_id=str(uuid4()), revision=pantry()['revision'], galley=kind)

        def send(order):
            return client.post(path + '/collect', headers=headers, json=order)

        assert pantry()['galley']['can_claim']
        assert send(ticket('tamagoyaki')).json()['code'] == 'ingredients_required'
        a, b = ticket('provisions'), ticket('provisions')
        with ThreadPoolExecutor(2) as pool:
            supplies = list(pool.map(send, [a, b]))
        assert all(r.status_code == 200 for r in supplies)
        assert supplies[0].json()['item_id'] == supplies[1].json()['item_id']
        stock = pantry()
        assert not stock['galley']['can_claim']
        assert [(s['sku'], s['units']) for s in stock['stock']] == [('egg', 3), ('salt', 1)]
        serving = ticket('tamagoyaki')
        with ThreadPoolExecutor(2) as pool:
            dishes = list(pool.map(send, [serving, serving]))
        assert all(r.status_code == 200 for r in dishes)
        assert dishes[0].json() == dishes[1].json()
        assert send(a).json()['item_id'] == supplies[0].json()['item_id']
        assert send(ticket('tamagoyaki')).json()['code'] == 'ingredients_required'
        assert pantry()['stock'] == [{'kind': 'food', 'sku': 'tamagoyaki', 'units': 1}]


@pytest.mark.parametrize('sku', workshop.MEALS)
def test_cookbook_ration_and_consumption(account, postgres, sku):
    user = login(account)
    player = str(user['player_id'])
    headers = {'Authorization': 'Bearer ' + user['access_token']}
    path = '/v1/me/workshop'
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        def stock():
            return client.get(path, headers=headers).json()

        def order(**fields):
            return dict(player_id=player, operation_id=str(uuid4()), revision=stock()['revision'], **fields)

        def send(body):
            return client.post(path + '/collect', headers=headers, json=body)

        assert send(order(galley='provisions', menu=sku)).is_success
        # Changing the menu cannot produce a second ration on the same day.
        assert send(order(galley='provisions', menu='miso')).is_success
        before = stock()
        assert {s['sku']: s['units'] for s in before['stock']} == before['galley']['recipes'][sku]
        meal = send(order(galley=sku)).json()['item_id']
        assert stock()['galley']['portions'][sku]['id'] == meal
        eating = order(eat=sku, item=meal)
        assert send(dict(eating, player_id=str(uuid4()))).json()['code'] == 'identity_changed'
        assert send(dict(eating, item=str(uuid4()))).json()['code'] == 'portion_unavailable'
        with ThreadPoolExecutor(2) as pool:
            replies = list(pool.map(send, [eating, eating]))
        assert all(r.is_success and r.json()['effects'] == workshop.MEALS[sku][2] for r in replies)
        assert replies[0].json()['item_id'] == replies[1].json()['item_id'] == meal
        assert send(order(eat=sku, item=meal)).json()['code'] == 'portion_unavailable'
        after = stock()
        assert after['stock'] == [] and after['galley']['portions'] == {}
        assert after['galley']['cooked'] == {sku: 1}


def test_reedhare_hunt_feeds_galley_and_printer(account, postgres):
    user = login(account)
    player = str(user['player_id'])
    auth = {'Authorization': 'Bearer ' + user['access_token']}
    path = '/v1/me/workshop'
    with account.db.transaction() as conn:
        day = conn.execute("SELECT floor(extract(epoch FROM now())/86400)::int AS day").fetchone()['day']
        workshop.write(conn, player, 'blueprint', {'sku': 'merchant'})
        for kind, sku in [('material', 'Steel'), ('ingredient', 'salt')]:
            workshop.write(conn, player, kind, {'sku': sku, 'units': 1})
    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as client:
        def state():
            return client.get(path, headers=auth).json()

        def post(action, **payload):
            return client.post(path+'/'+action, headers=auth, json=payload)

        batch = dict(hunt='reedhare', player_id=player, day=day)
        assert state()['hunting']
        assert post('collect', **{**batch, 'day': day+1}).status_code == 422
        assert post('collect', **{**batch, 'player_id': str(uuid4())}).status_code == 409
        first = post('collect', **batch)
        assert first.status_code == 200
        assert post('collect', **batch).json() == first.json()
        stock = state()['stock']
        for kind, sku in [('material', 'Reedhare hide'), ('ingredient', 'steak')]:
            assert {'kind': kind, 'sku': sku, 'units': 1} in stock
        assert post('collect', operation_id=str(uuid4()), revision=state()['revision'],
                    player_id=player, galley='steak').status_code == 200
        assert post('print', operation_id=str(uuid4()), revision=state()['revision'],
                    style='merchant', part='boots', hours=4).status_code == 200
        assert post('collect', **batch).json() == first.json()
        final = state()
        assert 'merchant.boots' in final['prints'] and 'steak' in final['galley']['portions']
        assert all(r['sku'] != 'Reedhare hide' and r['kind'] != 'ingredient' for r in final['stock'])
