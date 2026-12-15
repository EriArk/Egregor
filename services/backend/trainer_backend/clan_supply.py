# SPDX-License-Identifier: GPL-3.0-or-later
"""Clan-only manufacturing. Donations leave personal inventory permanently."""
from typing import Literal

from psycopg.types.json import Jsonb
from pydantic import Field

from .accounts.provider import AuthError
from .accounts.routes import StrictBody
from .commands import Conflict, Outcome, Principal, run_command
from .economy import workshop
from .play.service import BoundDatabase


INPUTS = {**dict.fromkeys(workshop.ORES, 'ore'), **dict.fromkeys(workshop.BOTANICALS, 'botanical')}
# Output, required workplace, resource used by that workplace.
RECIPES = {'ore': ('frame', 'shop'), 'botanical': ('biogel', 'lab')}
# Unlock, prerequisite, frames, biogel. Keep 1 and 2 for the original projects.
STUDIES = {'freight': (4, 1, 2, 1), 'shifts': (8, 2, 1, 2)}
FACILITIES = {'receiver', 'quarters'}


class Supply(StrictBody):
    operation_id: str = Field(pattern=r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
    mode: Literal['donate', 'process', 'study']
    key: str = Field(min_length=1,max_length=32)
    units: int = Field(ge=1,le=40)
    version: str = Field(pattern=r'^[1-9][0-9]{0,18}$')
    inventory_revision: str = Field(default='',pattern=r'^(0|[1-9][0-9]{0,18})$')


def capacity(projects):
    return 40 if projects & 4 else 20


def revision(conn, player):
    row = conn.execute('SELECT revision FROM trainer_backend.loot_revisions WHERE player_id=%s',
                       (player,)).fetchone()
    return str(row['revision']) if row else '0'


def cargo(conn, player):
    # Private, caller-only summary. Listing a specimen moves it out of 'stored'.
    version = revision(conn, player)
    rows = conn.execute("SELECT kind, payload->>'sku' sku, count(*) n " + workshop.STOCK +
                        " AND kind IN ('ore','botanical') GROUP BY 1,2", (player,))
    return {'revision': version, 'items': {r['sku']: r['n'] for r in rows if INPUTS.get(r['sku'])==r['kind']}}


def donate(conn, player, request, supplies, limit):
    sku = request.key
    if sku not in INPUTS:
        raise AuthError('invalid_resource',422)
    if supplies.get(sku,0)+request.units > limit:
        raise AuthError('storage_full',409)
    workshop.lock_account(conn,player)
    if revision(conn,player)!=request.inventory_revision:
        raise AuthError('inventory_changed',409)
    kind = INPUTS[sku]
    rows = conn.execute('SELECT id,payload '+workshop.STOCK+
                        " AND kind=%s AND payload->>'sku'=%s ORDER BY sequence LIMIT %s FOR UPDATE",
                        (player,kind,sku,request.units)).fetchall()
    if len(rows)!=request.units:
        raise AuthError('resource_unavailable',409)
    for row in rows:
        workshop.write(conn, player, kind, {**row['payload'], 'units':0}, row['id'])
    supplies[sku] = supplies.get(sku,0)+request.units


def transact(conn, player, state, op, seconds, per_unit):
    request = op.supply
    def apply(c, _receipt):
        if str(state['revision'])!=op.revision or str(state['cargo_version'])!=request.version:
            raise AuthError('stock_changed',409)
        facilities = {r[0] for r in state['layout']}
        supplies = state['supplies'].copy()
        projects = state['projects']
        limit = capacity(projects)
        key = request.key
        qty = request.units
        if request.mode=='donate':
            if 'receiver' not in facilities:
                raise AuthError('receiver_required',409)
            donate(c,player,request,supplies,limit)
        elif request.mode=='process':
            if key not in INPUTS:
                raise AuthError('invalid_resource',422)
            output, workplace = RECIPES[INPUTS[key]]
            if workplace not in facilities:
                raise AuthError('workplace_required',409)
            if supplies.get(key,0)<qty or seconds[workplace]<qty*per_unit:
                raise AuthError('insufficient_stock',409)
            if supplies.get(output,0)+qty>limit:
                raise AuthError('storage_full',409)
            supplies[key]-=qty
            supplies[output]=supplies.get(output,0)+qty
            seconds[workplace]-=qty*per_unit
        else:
            if key not in STUDIES or qty!=1:
                raise AuthError('invalid_project',422)
            flag, parent, frames, gel = STUDIES[key]
            if projects&flag or not projects&parent or 'lab' not in facilities:
                raise AuthError('research_locked',409)
            if supplies.get('frame',0)<frames or supplies.get('biogel',0)<gel:
                raise AuthError('insufficient_stock',409)
            supplies['frame']-=frames
            supplies['biogel']-=gel
            projects |= flag
        c.execute("""UPDATE trainer_backend.clans SET supplies=%s,cargo_version=cargo_version+1,
                     projects=%s,shop_seconds=%s,lab_seconds=%s,counted_at=greatest(counted_at,%s)
                     WHERE id=%s""", (Jsonb(supplies),projects,seconds['shop'],seconds['lab'],state['tick'],state['id']))
        return Outcome('completed',state['id'])

    payload = request.model_dump(exclude={'operation_id'})
    payload.update(clan=op.clan,revision=op.revision)
    try:
        run_command(BoundDatabase(conn),Principal(player,'player'),'inventory.clan_supply',
                    request.operation_id,payload,apply)
    except Conflict:
        raise AuthError('operation_payload_conflict',409) from None
