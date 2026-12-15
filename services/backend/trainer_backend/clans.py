# SPDX-License-Identifier: GPL-3.0-or-later
"""Private clan spaces. Only members can read plans. Clients never send an owner ID."""
from hashlib import sha256
from secrets import randbelow
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Request
from pydantic import Field
from psycopg.types.json import Jsonb

from .accounts.provider import AuthError
from .accounts.routes import StrictBody, bearer, wire

router = APIRouter()
DIMENSIONS = {
    'hall': (7, 6), 'gallery': (6, 4), 'gate': (4, 1), 'wall': (4, 1),
    'cloth': (4, 3), 'food': (4, 3), 'games': (4, 3), 'table': (4, 2),
    'bench': (3, 1), 'pool': (4, 4), 'tree': (3, 3), 'pine': (3, 3),
    'bed': (3, 1), 'lamp': (1, 1), 'flag': (1, 1),
    'path': (2, 2), 'deck': (4, 4), 'rug': (4, 3),
}
FLOORS = {'path', 'deck', 'rug'}


class Command(StrictBody):
    action: Literal['status','create','invite','join','leave','promote','demote','kick','transfer','save']
    name: str = Field(default='', max_length=32, pattern=r'^[^\x00-\x1f\x7f]*$')
    terrain: Literal['island','station'] = 'island'
    code: str = Field(default='', pattern=r'^[0-9]{9}$')
    clan: str = Field(default='', max_length=36)
    target: str = Field(default='', max_length=36)
    revision: str = Field(default='', pattern=r'^[1-9][0-9]{0,17}$')
    objects: list[list] = Field(default_factory=list, max_length=128)


def validate_layout(objects, terrain):
    placed = []
    for row in objects:
        if (len(row) != 5 or not isinstance(row[0], str) or row[0] not in DIMENSIONS
                or any(type(i) is not int or abs(i)>24 for i in row[1:])
                or not 0 <= row[3] < 4 or not 0 <= row[4] < 5):
            raise AuthError('invalid_piece', 422)
        key, x, z, rotation, _ = row
        w, d = DIMENSIONS[key]
        if rotation % 2:
            w, d = d, w
        floor = key in FLOORS
        if (abs(x)+w/2)**2 + (abs(z)+d/2)**2 > 23.8**2:
            raise AuthError('outside_plot', 422)
        entry = 23 if terrain=='station' else 18
        if not floor and x-w/2-1.5 <= 0 < x+w/2+1.5 and z-d/2-1.5 <= entry < z+d/2+1.5:
            raise AuthError('arrival_blocked', 422)
        if any(other==floor and abs(x-u)*2 < w+a and abs(z-v)*2 < d+b for u,v,a,b,other in placed):
            raise AuthError('piece_overlap', 422)
        placed.append((x,z,w,d,floor))


def roster(conn, actor, clan, code=None):
    result = {'player_id': actor, 'clan': None}
    if clan is None:
        return result
    members = conn.execute("""SELECT m.player_id, m.role, coalesce(p.display_name,'Pilot') AS name
        FROM trainer_backend.clan_members m LEFT JOIN trainer_backend.public_profiles p USING(player_id)
        WHERE m.clan_id=%s ORDER BY m.joined_at,m.player_id""", (clan,)).fetchall()
    role = next((m['role'] for m in members if m['player_id']==actor), None)
    if role is None:
        return result
    space = conn.execute('SELECT id,name,terrain,layout,revision FROM trainer_backend.clans WHERE id=%s',
                         (clan,)).fetchone()
    result.update(clan=space, role=role, members=members)
    if code is not None:
        result['invite'] = code
    return result


def update(accounts, token, op):
    with accounts.db.transaction() as conn:
        player = accounts.authenticate(conn, token).player_id
        act = op.action
        if act in ('create','join'):
            conn.execute('SELECT pg_advisory_xact_lock(hashtextextended(%s,0))', ('joining/'+str(player),))
        membership = conn.execute('SELECT clan_id FROM trainer_backend.clan_members WHERE player_id=%s',
                                  (player,)).fetchone()
        clan = membership['clan_id'] if membership else None
        if act == 'status':
            if clan:
                conn.execute('SELECT id FROM trainer_backend.clans WHERE id=%s FOR SHARE',(clan,))
            return roster(conn, player, clan)
        if act in ('create','join'):
            if clan:
                raise AuthError('already_member',409)
            if act == 'create':
                if not op.name.strip():
                    raise AuthError('name_required',422)
                clan = uuid4()
                conn.execute('INSERT INTO trainer_backend.clans(id,name,terrain) VALUES (%s,%s,%s)',
                             (clan,op.name.strip(),op.terrain))
            else:
                # Failures must commit the attempt, even when a code has expired.
                rate = conn.execute("""INSERT INTO trainer_backend.clan_invite_limits AS l
                    VALUES (%s,now(),1) ON CONFLICT(player_id) DO UPDATE SET
                    attempts=CASE WHEN l.window_start < now()-interval '5 minutes' THEN 1 ELSE l.attempts+1 END,
                    window_start=CASE WHEN l.window_start < now()-interval '5 minutes' THEN now() ELSE l.window_start END
                    RETURNING attempts""",(player,)).fetchone()
                if rate['attempts']>8:
                    return {'error':'invite_cooldown'}
                found = conn.execute("""SELECT id FROM trainer_backend.clans
                    WHERE invite_digest=%s AND expires_at>clock_timestamp() FOR UPDATE""",
                    (sha256(op.code.encode()).digest(),)).fetchone()
                if not found:
                    return {'error':'invite_expired'}
                clan=found['id']
                if conn.execute('SELECT count(*) AS n FROM trainer_backend.clan_members WHERE clan_id=%s',
                                (clan,)).fetchone()['n'] >= 32:
                    raise AuthError('clan_full',409)
                conn.execute('UPDATE trainer_backend.clans SET invite_digest=NULL,expires_at=NULL WHERE id=%s',(clan,))
            conn.execute('INSERT INTO trainer_backend.clan_members(player_id,clan_id,role) VALUES (%s,%s,%s)',
                         (player,clan,'owner' if act=='create' else 'member'))
            return roster(conn,player,clan)
        if not clan or op.clan!=str(clan):
            raise AuthError('clan_changed',409)
        # Check permissions *after* acquiring the same lock used by roster changes.
        state = conn.execute('SELECT revision,terrain FROM trainer_backend.clans WHERE id=%s FOR UPDATE',
                             (clan,)).fetchone()
        roles = {r['player_id']:r['role'] for r in conn.execute(
            'SELECT player_id,role FROM trainer_backend.clan_members WHERE clan_id=%s',(clan,))}
        if player not in roles:
            raise AuthError('clan_changed',409)
        owner=roles[player]=='owner'
        if not owner and act!='leave' and not (roles[player]=='builder' and act=='save'):
            raise AuthError('clan_forbidden',403)
        if act=='save':
            if not op.revision or 'objects' not in op.model_fields_set:
                raise AuthError('layout_required',422)
            if str(state['revision'])!=op.revision:
                raise AuthError('layout_changed',409)
            validate_layout(op.objects,state['terrain'])
            conn.execute('UPDATE trainer_backend.clans SET layout=%s,revision=revision+1 WHERE id=%s',
                         (Jsonb(op.objects),clan))
        elif act=='invite':
            code=f'{randbelow(10**9):09d}'
            conn.execute("""UPDATE trainer_backend.clans SET invite_digest=%s,
                expires_at=now()+interval '15 minutes' WHERE id=%s""",(sha256(code.encode()).digest(),clan))
            return roster(conn,player,clan,code)
        else:
            if act=='leave' and owner:
                raise AuthError('transfer_first',409)
            try:
                target=player if act=='leave' else UUID(op.target)
            except ValueError:
                raise AuthError('invalid_target',422)
            if target not in roles or (target==player and act!='leave'):
                raise AuthError('invalid_target',422)
            if act in ('kick','leave'):
                conn.execute('DELETE FROM trainer_backend.clan_members WHERE clan_id=%s AND player_id=%s',(clan,target))
                conn.execute('DELETE FROM trainer_backend.world_visits WHERE world=%s AND player_id=%s',
                             ('clan.'+str(clan),target))
                if act=='leave':
                    return roster(conn,player,None)
            else:
                if act=='transfer':
                    conn.execute("UPDATE trainer_backend.clan_members SET role='builder' WHERE player_id=%s",(player,))
                    conn.execute('UPDATE trainer_backend.clans SET invite_digest=NULL,expires_at=NULL WHERE id=%s',(clan,))
                role={'promote':'builder','demote':'member','transfer':'owner'}[act]
                conn.execute('UPDATE trainer_backend.clan_members SET role=%s WHERE player_id=%s AND clan_id=%s',
                             (role,target,clan))
        return roster(conn,player,clan)


@router.post('/v1/me/clan')
def command(body: Command, request: Request):
    accounts=request.app.state.accounts
    if accounts is None:
        raise AuthError('provider_not_configured',503)
    result=update(accounts,bearer(request),body)
    if 'error' in result:
        raise AuthError(result['error'],429 if result['error']=='invite_cooldown' else 409)
    return wire(result)
