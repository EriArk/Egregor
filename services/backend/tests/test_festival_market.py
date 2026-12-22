# SPDX-License-Identifier: GPL-3.0-or-later
"""Production switch, with no development payment override."""
import json
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from test_accounts import account, CONFIG, Provider, login
from test_bazaar import prepared, buy
from trainer_backend.accounts.provider import AuthError
from trainer_backend.app import create_app
from trainer_backend.bazaar import policy, registry, rentals, trading, festival
from trainer_backend.config import Settings


def test_official_park_only(account, postgres, monkeypatch, tmp_path):
    owner = login(account)
    manifest = tmp_path / 'world.json'
    manifest.write_text(json.dumps(dict(world_key='festival', owner_id=str(owner['player_id']),
                                        expected_fluxer_subject=account.provider.subject, name='Park')))
    bid = registry.register(postgres[0], manifest)
    account.provider.subject = '552352'
    shop, user, service = prepared(account, postgres)
    token = user['access_token']
    monkeypatch.setenv('OCTOFOX_FESTIVAL_MARKET', '1')
    assert not policy.PAYMENTS_AVAILABLE
    with pytest.raises(AuthError):
        buy(shop, token)
    with service.db.transaction() as conn:
        assert not policy.venue_open(conn, uuid4())
    park = trading.world(service, token, 'festival')
    assert park['payments_available'] and len(park['places']) == 12
    place = park['places'][0]
    active = rentals.price(service, owner['access_token'], bid, place['id'], 1, 150)['place']
    assert registry.set_initial_rent(postgres[0], 200)==11
    assert registry.set_initial_rent(postgres[0], 250)==0
    lease = rentals.rent(service, token, uuid4(), bid, place['id'], active['revision'], 150)['receipt']
    trading.hire(service, token, lease['id'], uuid4(), 'Frog', 1, 100)
    assert trading.listings(service, token, place['id'])['payments_available']
    monkeypatch.delenv('OCTOFOX_FESTIVAL_MARKET')
    assert not trading.world(service, token, 'festival')['payments_available']


def test_store_and_festival_from_host(account, postgres, monkeypatch):
    shop, user, _ = prepared(account, postgres)
    token = user['access_token']
    auth = {'Authorization': 'Bearer ' + token}
    store = '/v1/bazaar-worlds/festival/store'
    workshop = '/v1/me/workshop'
    app = create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())
    with TestClient(app, headers=auth) as client:
        def order(key, price):
            return dict(offer=key, price=price, player_id=str(user['player_id']),
                        operation_id=str(uuid4()), revision=client.get(store).json()['revision'])

        def stock():
            return {row['id']: row for row in client.get(store).json()['items']}

        initial = shop.progression.snapshot(token)['balance']
        assert not client.get(store).json()['payments_available']
        monkeypatch.setenv('OCTOFOX_FESTIVAL_MARKET', '1')
        assert client.get(store).json()['payments_available']
        items = stock()
        assert sum(row['kind']=='garment' for row in items.values()) == 30
        assert sum(row['kind']=='food' for row in items.values()) == 8
        key = 'costume.captain'
        assert not items[key]['owned']
        assert client.post(store, json=order(key, 1)).json()['code']=='offer_changed'
        purchase = order(key, 50)
        receipt = client.post(store, json=purchase).json()
        assert receipt['operation_id'] == purchase['operation_id']
        garments = client.get(workshop+'/garments').json()['items']
        assert {row['sku'] for row in garments} == set(items[key]['contents'])
        assert len(garments)==4 and stock()[key]['owned']
        for sku in [key, 'captain.hat']:
            assert client.post(store, json=order(sku, items[sku]['price'])).json()['code']=='already_owned'
        assert client.post(store, json=order('cap',35)).status_code==200
        assert stock()['costume.merchant']['pieces_owned']==1
        portion = client.post(store, json=order('meal.steak',10)).json()
        eat = dict(player_id=str(user['player_id']), operation_id=str(uuid4()), revision=portion['revision'], item=portion['item_id'], eat='steak')
        assert client.post(workshop+'/collect', json=eat).json()['effects']=={'health':35}
        for game in festival.LIMIT:
            path = '/v1/me/festival/'+game
            quote = client.get(path).json()
            assert quote['payments_available'] and quote['price']==10
            entry = dict(operation_id=str(uuid4()), expected_price=quote['price'])
            ticket = client.post(path, json=entry).json()['round']
            assert client.post(path, json=entry).json()['round']==ticket
            for index in range(festival.LIMIT[game]):
                result = client.post(path+'/'+ticket['id']+'/attempt', json=dict(index=index,x=0,y=0)).json()
            assert result['round']['complete']
        monkeypatch.delenv('OCTOFOX_FESTIVAL_MARKET')
        assert client.post(store, json=purchase).json()['item_id']==receipt['item_id']
        assert shop.progression.snapshot(token)['balance']==initial-50-35-10-40
