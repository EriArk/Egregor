# SPDX-License-Identifier: GPL-3.0-or-later
import os
from typing import Annotated, Literal
from uuid import UUID, uuid5
from psycopg.types.json import Jsonb
from fastapi import APIRouter, Request
from pydantic import Field
from ..accounts.provider import AuthError
from ..accounts.routes import StrictBody, bearer, wire
from ..commands import Conflict, Outcome, Principal, run_command
from ..play.service import BoundDatabase
from .routes import service
from . import dispatch, earnings, prizes, workshop

router = APIRouter()
Id = Annotated[str, Field(pattern=r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')]


class Operation(StrictBody):
    operation_id: Id
    revision: str = Field(pattern=r'^(0|[1-9][0-9]{0,18})$')


class Collect(Operation):
    job: Id


class CollectReady(Operation):
    through: Id
    player_id: Id


class Print(Operation):
    hours: int | None = Field(default=None, ge=1, le=24)
    style: Literal['traveller', 'mage', 'merchant', 'captain', 'botanist', 'polar']
    part: Literal['top', 'bottom', 'boots', 'hat']


class SetPrint(Operation):
    player_id: Id
    style: Literal['traveller', 'mage', 'merchant', 'captain', 'botanist', 'polar']
    part: Literal['set']
    hours: int = Field(ge=1, le=24)
    costs: dict[Literal['Cotton', 'Aluminium', 'Plastic', 'Steel', 'Reedhare hide'], int]


Plant = Literal['sunbell', 'tideflower', 'starbloom']


class CasePrint(Operation):
    casing: Literal['empty']
    hours: int


class BotanicalPrint(Operation):
    extra_case: bool = False
    plant: Plant
    hours: int


Ore = Literal['bauxite', 'magnetite']


class OrePrint(Operation):
    extra_case: bool = False
    ore: Ore
    hours: int


class FieldBatch(StrictBody):
    day: int = Field(ge=0, le=4000000)
    player_id: Id


class Harvest(FieldBatch):
    plant: Plant


class HuntBatch(FieldBatch):
    hunt: Literal['reedhare']


class OreBatch(FieldBatch):
    ore: Ore


Dish = Literal['tamagoyaki', 'fried_rice', 'salad', 'ramen', 'pancakes', 'steak', 'tomato_soup', 'miso']


class EatMeal(Operation):
    player_id: Id
    eat: Dish
    item: Id


class Provisions(Operation):
    player_id: Id
    galley: Literal['provisions']
    menu: Dish = 'tamagoyaki'


class GalleyOrder(Operation):
    player_id: Id
    galley: Dish


class Activate(Operation):
    player_id: Id | None = None
    color: str = Field(max_length=32)


class Paint(Activate):
    item: Id
    channel: Literal['primary', 'secondary', 'trim', 'accent']


def revision(conn, player):
    row = conn.execute('SELECT revision FROM trainer_backend.loot_revisions WHERE player_id=%s', (player,)).fetchone()
    return str(row['revision']) if row else '0'


@router.get('/v1/me/workshop')
def overview(request: Request, specimen: UUID | None = None):
    api = service(request)
    with api.db.transaction() as conn:
        conn.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ')
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        return wire({**workshop.snapshot(conn, player, specimen), 'shared_dispatch': dispatch.configured(), 'revision': revision(conn, player)})


@router.get('/v1/me/workshop/garments')
def garments(request: Request, after: UUID | None = None):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        rows = conn.execute('SELECT id,payload ' + workshop.STOCK +
                            " AND kind='garment' AND (%s::uuid IS NULL OR id>%s) ORDER BY id LIMIT 25",
                            (player, after, after)).fetchall()
        return wire({'player_id': player, 'items': [{'id': r['id'], **r['payload']} for r in rows[:24]],
                     'next': str(rows[23]['id']) if len(rows) > 24 else None})


def mutate(request, name, body, apply):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.account(conn, bearer(request)).player_id
        workshop.lock_account(conn, player)

        if getattr(body, 'player_id', None) not in (None, str(player)):
            raise AuthError('identity_changed', 409)
        payload = body.model_dump(mode='json', exclude={'operation_id'}, exclude_none=True)
        if payload.get('extra_case') is False:
            del payload['extra_case']  # Preserve receipt hashes for pre-refinery clients.

        def execute(c, _receipt):
            if revision(c, player) != body.revision:
                raise AuthError('inventory_changed', 409)
            return Outcome('completed', apply(c, player))

        try:
            receipt = run_command(BoundDatabase(conn), Principal(player, 'player'), 'inventory.' + name,
                                  body.operation_id, payload, execute)
        except Conflict:
            raise AuthError('operation_payload_conflict', 409) from None
        key = 'job_id' if name == 'print' and body.hours is not None else 'item_id'
        result = {'player_id': player, key: receipt['resource_id'], 'revision': revision(conn, player)}
        if name == 'eat':
            row = conn.execute('SELECT payload FROM trainer_backend.loot_items WHERE id=%s AND player_id=%s',
                               (receipt['resource_id'], player)).fetchone()
            result['effects'] = row['payload'].get('effects', workshop.MEALS[body.eat][2])
        return wire(result)


@router.post('/v1/me/workshop/print')
def print_part(request: Request, body: Print | SetPrint | BotanicalPrint | OrePrint | CasePrint):
    if isinstance(body, SetPrint):
        def print_set(conn, player):
            if body.costs != workshop.set_costs(body.style):
                raise AuthError('recipe_changed', 409)
            return workshop.print_piece(conn, player, body.style, 'set', body.hours)
        return mutate(request, 'print', body, print_set)
    if isinstance(body, CasePrint):
        return mutate(request, 'print', body, lambda c,p: workshop.print_case(c,p,body.hours))
    if isinstance(body, OrePrint):
        return mutate(request, 'print', body, lambda c, p: workshop.extract(c, p, body.ore, body.hours, body.extra_case))
    if isinstance(body, BotanicalPrint):
        return mutate(request, 'print', body, lambda c, p: workshop.extract(c, p, body.plant, body.hours, body.extra_case))
    return mutate(request, 'print', body, lambda c, p: workshop.print_piece(c, p, body.style, body.part, body.hours))


@router.post('/v1/me/workshop/collect')
def collect(request: Request, body: Collect | CollectReady | Harvest | OreBatch | HuntBatch | GalleyOrder | Provisions | EatMeal):
    if isinstance(body, EatMeal):
        return mutate(request, 'eat', body, lambda c, p: workshop.eat(c, p, body.eat, body.item))
    if isinstance(body, GalleyOrder):
        return mutate(request, 'serve', body, lambda c, p: workshop.prepare_meal(c, p, body.galley))
    if isinstance(body, Provisions):
        api = service(request)
        with api.db.transaction() as conn:
            player = api.account(conn, bearer(request)).player_id
            if str(player) != body.player_id:
                raise AuthError('identity_changed', 409)
            workshop.lock_account(conn, player)
            # The outer operation handles replies lost across midnight. The
            # inner receipt caps different orders on the same server day.
            def claim(c, _receipt):
                daily = run_command(BoundDatabase(c), Principal(player, 'player'), 'inventory.daily_ration',
                                    str(workshop.ration_key(c, player)), {}, lambda db, _: Outcome(
                                        'completed', workshop.provision_galley(db, player, body.menu)))
                return Outcome('completed', daily['resource_id'])
            try:
                order = run_command(BoundDatabase(conn), Principal(player, 'player'), 'inventory.provisions',
                                    body.operation_id, body.model_dump(include={'galley', 'menu'}, exclude_defaults=True), claim)
            except Conflict:
                raise AuthError('operation_payload_conflict', 409) from None
            return wire({'player_id': player, 'item_id': order['resource_id'], 'revision': revision(conn, player)})
    if isinstance(body, CollectReady):
        return mutate(request, 'collect', body, lambda c, p: workshop.collect_ready(c, p, body.through))
    if isinstance(body, FieldBatch):
        if isinstance(body, HuntBatch):
            origin, sku = 'hunting', body.hunt
        elif isinstance(body, OreBatch):
            origin, sku = 'mining', body.ore
        else:
            origin, sku = 'botany', body.plant
        api = service(request)
        with api.db.transaction() as conn:
            player = api.account(conn, bearer(request)).player_id
            if str(player) != body.player_id:
                raise AuthError('identity_changed', 409)
            workshop.lock_account(conn, player)
            key = uuid5(UUID(str(player)), f'octofox.{origin}.{sku}.{body.day}')

            def gather(c, _receipt):
                item = workshop.harvest(c, player, sku, body.day)
                # Offline batches retain their original day. The existing daily key
                # prevents a second payment for the same player, species and day.
                earnings.produced(c, player, origin, item)
                return Outcome('completed', item)

            receipt = run_command(BoundDatabase(conn), Principal(player, 'player'), 'inventory.harvest',
                                  str(key), body.model_dump(), gather)
            return wire({'player_id': player, 'item_id': receipt['resource_id']})
    return mutate(request, 'collect', body, lambda c, p: workshop.collect(c, p, body.job))


class SuppliesOrder(Operation):
    player_id: Id
    offer: str = Field(max_length=32)
    price: int = Field(gt=0)


class FitModule(Operation):
    player_id: Id
    module: Literal['economiser', 'capacitor']


@router.post('/v1/me/workshop/buy')
def buy(request: Request, body: SuppliesOrder):
    return mutate(request, 'buy', body, lambda c, p: workshop.purchase(c, p, body.offer, body.price))


@router.get('/v1/bazaar-worlds/festival/store')
def official_store(request: Request):
    from ..bazaar import policy
    api = service(request)
    with api.db.transaction() as conn:
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        scenes = conn.execute('''SELECT s.id,s.title,s.price,s.revision,s.appearance,s.minimum_level,
               i.offer_id IS NOT NULL AS owned FROM trainer_backend.shop_offers s
               LEFT JOIN trainer_backend.owned_items i ON i.offer_id=s.id AND i.player_id=%s
               WHERE s.available AND s.purpose='profile_scene' ORDER BY s.id LIMIT 100''', (player,)).fetchall()
        return wire({'player_id': player, 'revision': revision(conn, player),
                     'payments_available': policy.festival_open(),
                     'items': workshop.shop_stock(conn, player)
                              + [dict(row,kind='scene') for row in scenes]})


@router.post('/v1/bazaar-worlds/festival/store')
def buy_official(request: Request, body: SuppliesOrder):
    from ..bazaar import policy

    def order(conn, player):
        if not policy.festival_open():
            raise AuthError('bazaar_under_development', 409)
        return workshop.purchase(conn, player, body.offer, body.price, bazaar=True)

    # Receipt recovery precedes fresh-order validation and the trade gate.
    result = mutate(request, 'bazaar_store', body, order)
    return {**result, 'operation_id': body.operation_id, 'offer': body.offer, 'price': body.price}


@router.post('/v1/me/workshop/install')
def install(request: Request, body: FitModule):
    return mutate(request, 'install', body, lambda c, p: workshop.install_module(c, p, body.module))


@router.post('/v1/me/workshop/activate')
def unlock(request: Request, body: Activate):
    return mutate(request, 'activate', body, lambda c, p: workshop.activate(c, p, body.color))


@router.post('/v1/me/workshop/paint')
def paint(request: Request, body: Paint):
    return mutate(request, 'paint', body, lambda c, p: workshop.paint(c, p, body.item, body.channel, body.color))


class ShoreFish(StrictBody):
    id: Id
    species: Literal['glassfin', 'loach', 'ribbon']
    site: Literal[1, 3, 9]


FISH = {
    'glassfin': ('Glassfin', 9, 19, ('#9adcca', '#83badb')),
    'loach': ('Copper loach', 18, 34, ('#c99366', '#d5b57b')),
    'ribbon': ('Ribbon ray', 32, 56, ('#a293d9', '#e39dad')),
}


@router.post('/v1/me/workshop/fish')
def land_fish(request: Request, body: ShoreFish):
    identity = UUID(body.id)
    if identity.version != 4 or (body.species, body.site) in [('loach', 3), ('ribbon', 1)]:
        raise AuthError('invalid_catch', 422)
    api = service(request)
    with api.db.transaction() as conn:
        player = api.account(conn, bearer(request)).player_id
        workshop.lock_account(conn, player)
        payload = {'angler': str(player), 'species': body.species, 'site': body.site}

        def issue(c, _receipt):
            # Offline catches are client-reported. Bound admission per original angler,
            # including fish already sold; only the fixed catalogue crosses this boundary.
            count = c.execute("""SELECT count(*) n FROM trainer_backend.loot_items
                WHERE adapter_id='octofox.fishing' AND payload->>'angler'=%s
                AND received_at>clock_timestamp()-interval '24 hours'""", (str(player),)).fetchone()['n']
            if count >= 24:
                raise AuthError('daily_landing_limit', 429)
            title, low, high, colors = FISH[body.species]
            length = low + int(identity.hex[:4], 16) % (high-low+1)
            shore = {1: 'Echo Orchard', 3: 'Table Isle', 9: 'Reedwater Delta'}[body.site]
            card = {'title': title, 'game': 'OctoFox Ship', 'subtitle': f'{length} cm',
                    'swatch': colors[identity.bytes[2] % 2], 'icon': 'inventory',
                    'facts': [{'label': 'Caught at', 'value': shore}, {'label': 'Length', 'value': f'{length} cm'}]}
            stored = c.execute('SELECT trainer_backend.store_shore_fish(%s,%s,%s,%s) AS ok',
                               (body.id, player, Jsonb(payload), Jsonb(card))).fetchone()
            if not stored['ok']:
                raise AuthError('catch_identity_conflict', 409)
            earnings.produced(c, player, 'fishing', identity)
            return Outcome('completed', identity)

        try:
            receipt = run_command(BoundDatabase(conn), Principal(player, 'player'), 'inventory.landfish',
                                  str(body.id), payload, issue)
        except Conflict:
            raise AuthError('catch_identity_conflict', 409) from None
        return wire({'player_id': player, 'item_id': receipt['resource_id']})


class FishDisplay(StrictBody):
    id: Id
    display: bool


@router.post('/v1/me/workshop/fishdisplay')
def arrange_fish(request: Request, body: FishDisplay):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.account(conn, bearer(request)).player_id
        workshop.lock_account(conn, player)
        row = conn.execute("""SELECT id FROM trainer_backend.loot_items WHERE id=%s AND player_id=%s
            AND adapter_id='octofox.fishing' AND state='stored' FOR UPDATE""", (body.id, player)).fetchone()
        if not row:
            raise AuthError('fish_unavailable', 409)
        if body.display:
            current = conn.execute('SELECT item_id FROM trainer_backend.fish_display WHERE player_id=%s', (player,)).fetchall()
            if len(current) >= 8 and not any(str(r['item_id']) == body.id for r in current):
                raise AuthError('aquarium_full', 409)
            conn.execute('INSERT INTO trainer_backend.fish_display VALUES(%s,%s) ON CONFLICT DO NOTHING', (body.id, player))
        else:
            conn.execute('DELETE FROM trainer_backend.fish_display WHERE player_id=%s AND item_id=%s', (player, body.id))
        return wire({'player_id': player})


@router.get('/v1/me/workshop/fishstock')
def fishstock(request: Request, after: UUID | None = None):
    api = service(request)
    with api.db.transaction() as conn:
        conn.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ')
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        owned = """ FROM trainer_backend.loot_items i LEFT JOIN trainer_backend.fish_display d
                    ON d.item_id=i.id WHERE i.adapter_id='octofox.fishing' AND i.state='stored' AND i.player_id=%s"""
        fields = "SELECT i.id, i.payload->>'species' species, (i.payload->>'site')::int site"
        tank = conn.execute(fields + owned + ' AND d.item_id IS NOT NULL ORDER BY i.id', (player,)).fetchall()
        bag = conn.execute(fields + owned + ' AND d.item_id IS NULL AND (%s::uuid IS NULL OR i.id>%s) ORDER BY i.id LIMIT 25',
                           (player, after, after)).fetchall()
        return wire({'player_id': player, 'tank': tank, 'items': bag[:24],
                     'next': str(bag[23]['id']) if len(bag) > 24 else None})


class PlayPulse(StrictBody):
    session: Id


@router.post('/v1/me/workshop/play')
def play(request: Request, body: PlayPulse):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.account(conn, bearer(request)).player_id
        workshop.lock_account(conn, player)
        # Only server time counts. Switching games or missing two heartbeats restarts the interval.
        row = conn.execute("""INSERT INTO trainer_backend.workshop_play(player_id,session_id) VALUES(%s,%s)
            ON CONFLICT(player_id) DO UPDATE SET session_id=excluded.session_id,last_seen=clock_timestamp(),
            started_at=CASE WHEN workshop_play.session_id=excluded.session_id
              AND workshop_play.last_seen>=clock_timestamp()-interval '150 seconds' THEN workshop_play.started_at
              ELSE clock_timestamp() END RETURNING started_at<=clock_timestamp()-interval '5 minutes' eligible,
              (clock_timestamp() AT TIME ZONE 'UTC')::date AS play_day, clock_timestamp() earned""", (player, body.session)).fetchone()
        event = 'play:' + row['play_day'].isoformat()
        if row['eligible'] and workshop.reward(conn, player, event):
            prizes.grant(conn, player, event, 'workshop', 'Daily play supplies', row['earned'])
        return wire({'player_id': player})


class VoyageCheckpoint(StrictBody):
    course: Literal[2]
    version: int = Field(ge=0, lt=2147483647)
    decision: Literal['later', 'skip', 'started', 'complete']
    chapter: Literal['walk', 'deck', 'booking', 'chart', 'flight', 'approach',
                     'receipt', 'shore', 'scanner', 'sample', 'hold', 'finish']
    step: int = Field(ge=0, le=3)
    field_only: bool


def voyage_state(conn, player):
    saved = conn.execute('''SELECT version,decision,chapter,step,field_only
        FROM trainer_backend.first_voyage WHERE player_id=%s AND course=2''', (player,)).fetchone()
    welcome = 'manual'
    if not saved and os.environ.get('OCTOFOX_FIRST_VOYAGE_INVITES') == '2':
        # Only a newly issued identity with no prior workshop session can auto-start.
        # A returning pilot on a clean installation must still get a choice.
        new = conn.execute('''SELECT created_at > clock_timestamp()-interval '10 minutes'
            AND NOT EXISTS (SELECT 1 FROM trainer_backend.workshop_play WHERE player_id=p.id)
            AS fresh FROM trainer_backend.principals p WHERE p.id=%s''', (player,)).fetchone()
        welcome = 'new' if new['fresh'] else 'returning'
    return wire({'player_id': player, 'course': 2, 'welcome': welcome,
                 **(saved or {'version': 0, 'decision': 'unset'})})


@router.get('/v1/me/workshop/voyage')
def read_voyage(request: Request):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        return voyage_state(conn, player)


@router.post('/v1/me/workshop/voyage')
def save_voyage(request: Request, body: VoyageCheckpoint):
    api = service(request)
    with api.db.transaction() as conn:
        player = api.accounts.authenticate(conn, bearer(request)).player_id
        # A late reply or an offline device cannot rewind another session.
        args = {**body.model_dump(), 'player': player}
        if body.version == 0:
            changed = conn.execute('''INSERT INTO trainer_backend.first_voyage
                (player_id,course,version,decision,chapter,step,field_only)
                VALUES (%(player)s,%(course)s,1,%(decision)s,%(chapter)s,%(step)s,%(field_only)s)
                ON CONFLICT DO NOTHING''', args)
        else:
            changed = conn.execute('''UPDATE trainer_backend.first_voyage
                SET version=version+1, decision=%(decision)s, chapter=%(chapter)s,
                    step=%(step)s, field_only=%(field_only)s
                WHERE player_id=%(player)s AND course=%(course)s AND version=%(version)s''', args)
        if not changed.rowcount:
            raise AuthError('voyage_changed', 409)
        return voyage_state(conn, player)
