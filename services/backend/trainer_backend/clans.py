# SPDX-License-Identifier: GPL-3.0-or-later
"""Private clan spaces. Only members can read plans. Clients never send an owner ID."""
from hashlib import sha256
from secrets import randbelow
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Request
from pydantic import Field
from psycopg.types.json import Jsonb

from . import clan_supply
from .accounts.provider import AuthError
from .accounts.routes import StrictBody, bearer, wire

router = APIRouter()
DIMENSIONS = {
    'loft': (12, 10), 'hall': (7, 6), 'gallery': (6, 4), 'gate': (4, 1), 'wall': (4, 1),
    'cloth': (4, 3), 'food': (4, 3), 'games': (4, 3), 'table': (4, 2),
    'bench': (3, 1), 'pool': (4, 4), 'tree': (3, 3), 'pine': (3, 3),
    'bed': (3, 1), 'lamp': (1, 1), 'flag': (1, 1),
    'shop': (5, 4), 'lab': (5, 4), 'quarters': (6, 4), 'receiver': (3, 2),
    'path': (2, 2), 'deck': (4, 4), 'rug': (4, 3),
}
CENTERS = ((0,-1),(1,0),(0,1),(-1,0))
WORKPLACES = ('shop','lab')
PROJECTS = {'transit': (1, 1, 1), 'automation': (2, 4, 3)}
PER_UNIT = 300
STATE = """id, name, terrain, layout, revision, sites, vista, shop_seconds, lab_seconds,
           supplies, cargo_version, projects, counted_at, floor(extract(epoch FROM clock_timestamp()))::bigint AS tick"""
FLOORS = {'path', 'deck', 'rug'}


class Command(StrictBody):
    action: Literal['status','create','invite','join','leave','promote','demote','kick','transfer','save']
    name: str = Field(default='', max_length=32, pattern=r'^[^\x00-\x1f\x7f]*$')
    terrain: Literal['island','station'] = 'island'
    code: str = Field(default='', pattern=r'^[0-9]{9}$')
    clan: str = Field(default='', max_length=36)
    target: str = Field(default='', max_length=36)
    revision: str = Field(default='', pattern=r'^[1-9][0-9]{0,17}$')
    sites: list[int] | None = Field(default=None, min_length=4, max_length=4)
    vista: int = Field(default=0, ge=0, le=2)
    project: Literal['', 'transit', 'automation'] = ''
    facilities: bool = False
    interiors: bool = False
    inventory: bool = False
    supply: clan_supply.Supply | None = None
    objects: list[list] = Field(default_factory=list, max_length=128)


def site_at(x, z, terrain):
    radius = 64 if terrain == 'station' else 80
    for i, (dx,dz) in enumerate(CENTERS):
        u,v = x-radius*dx, z-radius*dz
        if u*u + v*v <= 12**2:
            return i, u, v
    return -1, x, z


FURNITURE = {'table', 'bench', 'rug', 'bed', 'lamp', 'flag', 'pine'}


def interior(row):
    return row[0]=='loft' or len(row)==6


def validate_layout(objects, terrain, sites=(0,0,0,0)):
    if len(sites)!=4 or any(type(i) is not int or not 0 <= i <= 3 for i in sites):
        raise AuthError('invalid_district',422)
    staff = bunks = 0
    placed = []
    rooms, furnishings = [], []
    for row in objects:
        if (len(row) not in (5,6) or not isinstance(row[0], str) or row[0] not in DIMENSIONS
                or any(type(i) is not int or abs(i)>92 for i in row[1:])
                or not 0 <= row[3] < 4 or not 0 <= row[4] < 5):
            raise AuthError('invalid_piece', 422)
        key, x, z, rotation, _ = row[:5]
        w, d = DIMENSIONS[key]
        if rotation % 2:
            w, d = d, w
        # Indoor pieces must be fully inside one building. The inset leaves
        # both stair landings, the lift and the balcony edge unobstructed.
        if len(row)==6:
            if key not in FURNITURE or row[5] not in (0,1):
                raise AuthError('invalid_piece',422)
            furnishings.append((key,x,z,w,d,row[5]))
            continue
        if key in ('loft','hall'):
            rooms.append((key,x,z,rotation))
        floor = key in FLOORS
        slot, local_x, local_z = site_at(x,z,terrain)
        if slot >= 0 and not sites[slot]:
            raise AuthError('outside_plot',422)
        if key in WORKPLACES:
            staff += 1
        if key == 'quarters':
            bunks += 2
        if (abs(local_x)+w/2)**2 + (abs(local_z)+d/2)**2 > (12 if slot>=0 else 23.8)**2:
            raise AuthError('outside_plot', 422)
        entry = 23 if terrain=='station' else 18
        if not floor and x-w/2-1.5 <= 0 < x+w/2+1.5 and z-d/2-1.5 <= entry < z+d/2+1.5:
            raise AuthError('arrival_blocked', 422)
        if any(other==floor and abs(x-u)*2 < w+a and abs(z-v)*2 < d+b for u,v,a,b,other in placed):
            raise AuthError('piece_overlap', 422)
        placed.append((x,z,w,d,floor))
    for key,x,z,w,d,level in furnishings:
        for kind,rx,rz,turn in rooms:
            if level and kind!='loft':
                continue
            a,b=2*abs(x-rx)+w,2*abs(z-rz)+d
            if turn%2:
                a,b=b,a
            if a <= (7 if kind=='loft' else 4) and b <= (6 if kind=='loft' else 4):
                break
        else:
            raise AuthError('room_required',422)
        layer = 2+2*level+int(key in FLOORS)
        if any(other==layer and abs(x-u)*2<w+a and abs(z-v)*2<d+b for u,v,a,b,other in placed):
            raise AuthError('piece_overlap',422)
        placed.append((x,z,w,d,layer))
    if staff > min(16,12+bunks):
        raise AuthError('crew_limit',422)


def industry(state):
    # Settle *previous* assignments before changing staff, even on removal.
    # Peeks never write. Changing the layout can't reset rounding or multiply time.
    elapsed = max(0, state['tick'] - state['counted_at'])
    speed = 2 if state['projects'] & 2 else 1
    if state['projects'] & 8 and any(row[0]=='quarters' for row in state['layout']):
        speed += 1
    workforce = [sum(row[0]==k for row in state['layout']) for k in WORKPLACES]
    return [min(86400, state[k+'_seconds']+elapsed*count*speed)
            for k,count in zip(WORKPLACES, workforce)]


def save_plan(conn, state, op):
    if not op.revision or 'objects' not in op.model_fields_set:
        raise AuthError('layout_required',422)
    if str(state['revision'])!=op.revision:
        raise AuthError('layout_changed',409)
    sites = op.sites
    terrain = state['terrain']
    if sites is None:
        if (any(state['sites']) or state['projects'] or state['vista'] or op.vista or op.project
                or any(row[0] in WORKPLACES for row in state['layout'])):
            raise AuthError('update_required',409)
        sites = [0]*4
    if not op.facilities and any(row[0] in clan_supply.FACILITIES for row in state['layout']):
        raise AuthError('update_required',409)
    validate_layout(op.objects,terrain,sites)
    if not op.facilities and any(row[0] in clan_supply.FACILITIES for row in op.objects):
        raise AuthError('update_required',409)
    if not op.interiors and (any(map(interior,state['layout'])) or any(map(interior,op.objects))):
        raise AuthError('update_required',409)
    for row in state['layout']:
        slot = site_at(row[1],row[2],terrain)[0]
        if slot >= 0 and not sites[slot]:
            raise AuthError('district_occupied',409)
    parts, data = industry(state)
    projects = state['projects']
    if op.project:
        flag, need_parts, need_data = PROJECTS[op.project]
        if projects & flag:
            raise AuthError('already_completed',409)
        if parts < need_parts*PER_UNIT or data < need_data*PER_UNIT:
            raise AuthError('project_not_ready',409)
        parts -= need_parts*PER_UNIT
        data -= need_data*PER_UNIT
        projects |= flag
    conn.execute("""UPDATE trainer_backend.clans SET layout=%s, sites=%s, vista=%s,
        shop_seconds=%s,lab_seconds=%s,projects=%s,counted_at=greatest(counted_at,%s),
        revision=revision+1 WHERE id=%s""",
        (Jsonb(op.objects),sites,op.vista,parts,data,projects,state['tick'],state['id']))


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
    space = conn.execute(f'SELECT {STATE} FROM trainer_backend.clans WHERE id=%s',
                         (clan,)).fetchone()
    seconds = industry(space)
    space['industry'] = dict(zip(WORKPLACES,seconds), per_unit=PER_UNIT, cap=86400)
    for k in ('shop_seconds','lab_seconds','tick','counted_at'):
        space.pop(k)
    # Legacy editors see just their original plaza. Never let them erase districts.
    space['capacity'] = clan_supply.capacity(space['projects'])
    space['cargo_version'] = str(space['cargo_version'])
    objects = space['layout']
    space['layout'], space['annex'], space['facilities'] = [], [], []
    space['interiors'] = []
    staff = 0
    for row in objects:
        if interior(row):
            space['interiors'].append(row)
            continue
        if row[0] in WORKPLACES:
            staff += 1
        # Pre-housing clients reject an entire plan with over 12 staff.
        if row[0] in clan_supply.FACILITIES or (row[0] in WORKPLACES and staff>12):
            space['facilities'].append(row)
            continue
        extended = row[0] in WORKPLACES or site_at(row[1],row[2],space['terrain'])[0]>=0
        space['annex' if extended else 'layout'].append(row)
    result.update(clan=space, role=role, members=members)
    if code is not None:
        result['invite'] = code
    return result


def update(accounts, token, op):
    with accounts.db.transaction() as conn:
        player = accounts.authenticate(conn, token).player_id
        act = op.action
        if op.supply is not None and (act!='save' or op.model_fields_set-{'action','supply','clan','revision'}):
            raise AuthError('invalid_supply_request',422)
        if act in ('create','join'):
            conn.execute('SELECT pg_advisory_xact_lock(hashtextextended(%s,0))', ('joining/'+str(player),))
        membership = conn.execute('SELECT clan_id FROM trainer_backend.clan_members WHERE player_id=%s',
                                  (player,)).fetchone()
        clan = membership['clan_id'] if membership else None
        if act == 'status':
            if clan:
                conn.execute('SELECT id FROM trainer_backend.clans WHERE id=%s FOR SHARE',(clan,))
            info=roster(conn,player,clan)
            if op.inventory and info['clan']:
                info['inventory']=clan_supply.cargo(conn,player)
            return info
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
        state = conn.execute(f'SELECT {STATE} FROM trainer_backend.clans WHERE id=%s FOR UPDATE',
                             (clan,)).fetchone()
        roles = {r['player_id']:r['role'] for r in conn.execute(
            'SELECT player_id,role FROM trainer_backend.clan_members WHERE clan_id=%s',(clan,))}
        if player not in roles:
            raise AuthError('clan_changed',409)
        owner=roles[player]=='owner'
        if op.supply is not None:
            if op.supply.mode!='donate' and not owner and roles[player]!='builder':
                raise AuthError('clan_forbidden',403)
            clan_supply.transact(conn,player,state,op,dict(zip(WORKPLACES,industry(state))),PER_UNIT)
            info=roster(conn,player,clan)
            if op.supply.mode=='donate':
                info['inventory']=clan_supply.cargo(conn,player)
            return info
        if not owner and act!='leave' and not (roles[player]=='builder' and act=='save'):
            raise AuthError('clan_forbidden',403)
        if act=='save':
            save_plan(conn,state,op)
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
