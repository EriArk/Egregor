# SPDX-License-Identifier: GPL-3.0-or-later
"""Short-lived signalling for authenticated player-hosted worlds.

Only admission, an epoch and single-recipient rendezvous offers touch the DB.
The untrusted progress counter ranks backups. It never awards an item or XP.
"""
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Request
from pydantic import Field

from .accounts.routes import StrictBody, bearer, wire
from .accounts.provider import AuthError
from .bazaar import trading
from . import field_links

router = APIRouter()
CAPACITY = 4
LEASE = 18


class VisitOffer(StrictBody):
    guest: str = Field(pattern=r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$')
    code: str = Field(pattern=r'^([0-9]{1,16}(-[a-z]{1,14}){8}|near:[0-9]{1,5}:[0-9a-f]{64}:[0-9a-f]{32})$',max_length=160)


class WorldVisit(StrictBody):
    visit: str = Field(pattern=r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$')
    leave: bool = False
    signal: field_links.Signal | None = None
    join: str = Field(default='', pattern=field_links.UUID_RE)
    offers: list[VisitOffer] = Field(default_factory=list, max_length=CAPACITY-1)
    protocol: Literal[1]
    world: str = Field(pattern=r'^(bazaar\.(festival|mika-island)|egregore\.[0-3]|(?:crew|clan)\.[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})$')
    visibility: Literal['public','friends']
    generation: str = Field(default='', pattern=r'^([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})?$')
    checkpoint: int = Field(default=0, ge=0, le=2147483647)
    priority: int = Field(default=0, ge=0, le=3)
    friends: list[str] = Field(default_factory=list, max_length=512)


@router.post('/v1/world-sessions/visit')
def world_visit(body: WorldVisit, request: Request):
    if any(not f.isascii() or not f.isdigit() or len(f)>32 for f in body.friends):
        raise AuthError('invalid_request', 422)
    accounts = request.app.state.accounts
    if accounts is None:
        raise AuthError('provider_not_configured', 503)
    return wire(update(accounts, bearer(request), body))


def _friends(conn, instance, subjects):
    if not subjects:
        return []
    return [r['player_id'] for r in conn.execute('''
        SELECT player_id FROM trainer_backend.external_identities
        WHERE provider='fluxer' AND instance=%s AND subject=ANY(%s) ORDER BY player_id
    ''', (instance, subjects))]


def _select_room(conn, world, visibility, player, allowed):
    # Called only on admission. Every participant must independently allow
    # every other participant. Even the host cannot admit a friend's stranger.
    row = conn.execute('''
        SELECT instance_id
        FROM trainer_backend.world_visits WHERE world=%s AND visibility=%s
        GROUP BY instance_id HAVING count(*) < %s AND
            (%s OR bool_and(player_id=ANY(%s::uuid[]) AND %s=ANY(allowed)))
        ORDER BY count(*) DESC, min(arrived), instance_id LIMIT 1
    ''', (world, visibility, CAPACITY, visibility == 'public', allowed, player)).fetchone()
    return row


def _elect(conn, room):
    # Prefer the newest successfully applied snapshot, then spare host capacity.
    rows = conn.execute('''
        SELECT visit, host_visit, generation FROM trainer_backend.world_visits
        WHERE instance_id=%s ORDER BY checkpoint DESC, priority DESC, arrived, visit
    ''', (room,)).fetchall()
    if not rows:
        return None, None
    host, generation = rows[0]['host_visit'], rows[0]['generation']
    if not any(r['visit'] == host for r in rows):
        host, generation = rows[0]['visit'], uuid4()
        conn.execute('''UPDATE trainer_backend.world_visits
            SET host_visit=%s,generation=%s,code=NULL,checkpoint=0 WHERE instance_id=%s''',
                     (host, generation, room))
    return host, generation


def update(accounts, token, request):
    world, visibility = request.world, request.visibility
    visit = UUID(request.visit)
    with accounts.db.transaction() as conn:
        actor = accounts.authenticate(conn, token)
        player = actor.player_id
        if request.signal:
            return field_links.directory(conn, accounts.provider.instance, actor, request)
        # Serialize admission and elections for this region only. Never wait on
        # a peer, a mailbox or a network provider inside the transaction.
        conn.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s,0))", ('world/v1/'+world,))
        conn.execute("""DELETE FROM trainer_backend.world_visits
            WHERE world=%s AND seen < clock_timestamp()-make_interval(secs=>%s)""", (world, LEASE))
        current = conn.execute('''SELECT * FROM trainer_backend.world_visits
            WHERE world=%s AND player_id=%s''', (world, player)).fetchone()
        if request.leave:
            if current and current['visit'] == visit and current['device'] == actor.session_id:
                conn.execute('DELETE FROM trainer_backend.world_visits WHERE visit=%s', (visit,))
                _elect(conn, current['instance_id'])
            return {'player_id': player, 'left': True}
        if world.startswith('crew.'):
            field_links.crew_access(conn, player, world, visibility)
        elif world.startswith('clan.'):
            if not conn.execute('''SELECT 1 FROM trainer_backend.clan_members WHERE
                    clan_id=%s AND player_id=%s FOR SHARE''',(UUID(world[5:]),player)).fetchone():
                raise AuthError('clan_forbidden',403)
        elif world.startswith('bazaar.'):
            venue = conn.execute('SELECT bazaar_id FROM trainer_backend.bazaar_worlds WHERE world_key=%s',
                                 (world.split('.')[1],)).fetchone()
            if not venue:
                raise AuthError('world_not_configured', 409)
            trading.access(conn, actor, venue['bazaar_id'])
            conn.execute('''DELETE FROM trainer_backend.world_visits WHERE world=%s AND
                player_id IN (SELECT player_id FROM trainer_backend.bazaar_blocks WHERE bazaar_id=%s)''',
                         (world, venue['bazaar_id']))
        allowed = _friends(conn, accounts.provider.instance, request.friends) if visibility == 'friends' else []
        target = field_links.destination(conn, player, request, allowed, CAPACITY) if request.join else None
        if current:
            if current['visit'] != visit or current['device'] != actor.session_id:
                raise AuthError('visit_in_use', 409)
            # A change in policy must be applied before returning any more peer data.
            if current['visibility'] != visibility or current['allowed'] != allowed or (target and current['instance_id'] != target):
                conn.execute('DELETE FROM trainer_backend.world_visits WHERE visit=%s', (visit,))
                _elect(conn, current['instance_id'])
                current = None
        if not current:
            chosen = {'instance_id':target} if target else _select_room(conn, world, visibility, player, allowed)
            room = chosen['instance_id'] if chosen else uuid4()
            # Elect before re-adding a timed-out host, even if it reconnects with
            # the same visit UUID. Its old epoch and its offers must stay dead.
            leader, epoch = _elect(conn, room) if chosen else (visit, uuid4())
            inserted = conn.execute('''INSERT INTO trainer_backend.world_visits
                (world, player_id, device, visit, instance_id, generation, host_visit, visibility, allowed, priority)
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s) ON CONFLICT DO NOTHING RETURNING visit''',
                (world, player, actor.session_id, visit, room, epoch, leader, visibility, allowed, request.priority)).fetchone()
            if not inserted:
                raise AuthError('visit_in_use', 409)
        else:
            room = current['instance_id']
            conn.execute('''UPDATE trainer_backend.world_visits SET seen=clock_timestamp(),priority=%s,
                checkpoint=CASE WHEN generation::text=%s THEN %s ELSE checkpoint END WHERE visit=%s''',
                (request.priority, request.generation, request.checkpoint, visit))
        host, generation = _elect(conn, room)
        if visit == host and request.generation == str(generation):
            for offer in request.offers:
                guest = UUID(offer.guest)
                if guest != host:
                    conn.execute('''UPDATE trainer_backend.world_visits SET code=%s
                        WHERE instance_id=%s AND visit=%s AND code IS DISTINCT FROM %s''',
                        (offer.code, room, guest, offer.code))
        members = conn.execute('''SELECT v.visit AS visit_id, p.display_name,
                    CASE WHEN v.visit=%s THEN v.code END AS code
                FROM trainer_backend.world_visits v
                JOIN trainer_backend.public_profiles p USING(player_id)
                WHERE v.instance_id=%s ORDER BY v.arrived, v.visit''', (visit, room)).fetchall()
        code = next((m['code'] for m in members if m['visit_id'] == visit), None)
        for member in members:
            del member['code']
        return {'player_id': player, 'instance': room, 'host': host, 'generation': generation,
                'members': members, 'code': code, 'lease': LEASE, 'capacity': CAPACITY, **({'joined': True} if target else {})}
