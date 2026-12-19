# SPDX-License-Identifier: GPL-3.0-or-later
"""Authenticated freight boundary to the private native Egregore process."""
import hashlib
import hmac
import http.client
import json
import os
from typing import Annotated, Literal
from uuid import uuid4

from fastapi import APIRouter, Request
from pydantic import Field
from ..accounts.provider import AuthError
from ..accounts.routes import StrictBody, bearer
from .routes import service
from . import earnings, corridor

router = APIRouter()


def configured():
    return bool(os.getenv('OCTOFOX_EGREGORE_PORT') and os.getenv('OCTOFOX_EGREGORE_BRIDGE_KEY'))


class Freight(StrictBody):
    action: Literal['reserve', 'release', 'load', 'deliver']
    relay: str | None = Field(default=None, min_length=1, max_length=100)
    lot: str = Field(pattern=r'^contract-[0-9]+$', max_length=80)
    site: int = Field(ge=0)
    fee: int = Field(ge=0)
    attempt: int = Field(ge=0)
    revision: int = Field(ge=0)


class Hail(StrictBody):
    ship: str = Field(min_length=1, max_length=100)


class FlightService(StrictBody):
    lot: str | None = Field(default=None,pattern=r'^contract-[0-9]+$',max_length=80)
    fee: int | None = Field(default=None,ge=0)
    site: int | None = Field(default=None,ge=0)
    action: Literal['accept', 'cancel', 'collect', 'deliver', 'return']
    ship: str = Field(min_length=1, max_length=100)
    kind: Literal['escort', 'refuel', 'tanker', 'transship', 'evacuate']
    leg: int = Field(ge=0)
    origin: str = Field(min_length=1,max_length=100)
    good: str | None = Field(default=None,min_length=1,max_length=32)
    units: int | None = Field(default=None,ge=1,le=12)
    job: int | None = Field(default=None,ge=1)


class Maneuver(StrictBody):
    action: Literal['depart', 'plot', 'dock', 'take_helm']
    site: int = Field(ge=0)
    revision: int = Field(ge=0)


Point = Annotated[list[float], Field(min_length=3, max_length=3)]


class Waypoint(StrictBody):
    sector: str = Field(min_length=1, max_length=100)
    position: Point
    engaged: bool
    kind: Literal['mark', 'survey']


class FlightFrame(StrictBody):
    sector: str = Field(min_length=1, max_length=100)
    position: Point
    velocity: Point
    rotation: list[float] = Field(min_length=4, max_length=4)
    throttle: float = Field(default=0, ge=-0.321, le=1)
    cruise: bool = False
    pilot: bool
    session_only: bool = False
    cruise_to: Point | None
    waypoint: Waypoint | None = None


class FlightSample(StrictBody):
    revision: int = Field(ge=0)
    sequence: int = Field(ge=1)
    frame: FlightFrame


# This is the contact ID in the native dispatch manifest, not the scene's berth index.
BAZAAR = 10
LOT_COST, LOT_SPARKS, MAX_LOTS = 100, 10, 10


class Exchange(StrictBody):
    cursor: int = Field(ge=0, le=2**63-1)
    lots: int = Field(ge=1, le=MAX_LOTS)
    policy: Literal['carrier-v1']


class Spend(StrictBody):
    cursor: int = Field(ge=0, le=2**63-1)
    operation_id: str = Field(pattern=r'^[0-9a-f]{32}$')
    purpose: Literal['ticket', 'service', 'scanner', 'economiser', 'capacitor', 'outfitting', 'vessel']
    amount: int = Field(ge=1, le=500)


def credit_state(conn, player):
    # Keep the original, monotonic debit cursor across the rollout. A gift
    # never restores old debits or invalidates an existing payment receipt.
    row = conn.execute("""SELECT
        (SELECT COALESCE(SUM(carrier_debit),0) FROM trainer_backend.reward_ledger
         WHERE player_id=%s AND source='egregore.exchange') + COALESCE(SUM(amount),0) AS cursor,
        COALESCE((SELECT credits FROM trainer_backend.egregore_starters WHERE player_id=%s),0) AS grant_total,
        COALESCE(SUM(starter_amount),0) AS gift_used
        FROM trainer_backend.egregore_payments WHERE player_id=%s""", (player, player, player)).fetchone()
    return int(row['cursor']), row['grant_total'], int(row['gift_used'])


def forward(request, route, order=None):
    api = service(request)
    with api.db.transaction() as conn:
        session = api.accounts.authenticate(conn, bearer(request))
        player = str(session.player_id)
        if route == 'freight' and order is None:
            cursor, grant, used = credit_state(conn, player)
            income = earnings.totals(conn, player)
    if not configured():
        raise AuthError('dispatch_unavailable', 503)
    try:
        key = bytes.fromhex(os.environ['OCTOFOX_EGREGORE_BRIDGE_KEY'])
        if len(key) != 32:
            raise ValueError('invalid bridge configuration')
        proof = hmac.new(key, f'egregore-captain-v1/{player}'.encode(), hashlib.sha256).hexdigest()
        helm = hmac.new(key, f'egregore-helm/{session.session_id}'.encode(), hashlib.sha256).hexdigest()
        conn = http.client.HTTPConnection('127.0.0.1', int(os.environ['OCTOFOX_EGREGORE_PORT']), timeout=5)
        try:
            conn.request('GET' if order is None else 'POST', '/api/captain/' + route,
                         body=json.dumps(order.model_dump(exclude_unset=isinstance(order, FlightSample))) if order is not None else None,
                         headers={'Authorization': 'Bearer ' + proof, 'X-OctoFox-Player': player, 'X-OctoFox-Helm': helm,
                                  'Content-Type': 'application/json'})
            response = conn.getresponse()
            data = json.loads(response.read(60001))
            if response.status == 409:
                raise AuthError(data.get('error', 'Dispatch order changed'), 409)
            if response.status != 200:
                raise AuthError('dispatch_unavailable', 503)
            if route == 'freight' and order is None:
                # Only the private dispatcher supplies completed fees. Local
                # saves, cargo quotes and the game never supply this balance.
                if type(data.get('balance')) is not int or data['balance'] < 0:
                    raise AuthError('dispatch_unavailable', 503)
                data['income'] = {**income, 'flight': data['balance']}
                eligible = max(0, sum(data['income'].values()) - (cursor - used))
                data['starter_remaining'] = grant - used
                data['balance'] = eligible + data['starter_remaining']
                data['spending'] = True
                data['outfitting'] = True
                data['vessels'] = True
                data["corridor"] = corridor.PROJECT
                data['exchange'] = {'cursor': cursor, 'cost': LOT_COST, 'sparks': LOT_SPARKS,
                                    'limit': min(MAX_LOTS, eligible // LOT_COST),
                                    'eligible': eligible, 'policy': 'carrier-v1'}
            return {**data, 'player_id': player}
        finally:
            conn.close()
    except (OSError, http.client.HTTPException, ValueError):
        raise AuthError('dispatch_unavailable', 503) from None


@router.get('/v1/me/dispatch')
def manifest(request: Request):
    return forward(request, 'freight')


def lock_wallet(api, conn, request, report):
    # Both routes serialize on the same player, after the private HTTP call.
    player = api.account(conn, bearer(request)).player_id
    if str(player) != report['player_id']:
        raise AuthError('identity_changed', 409)
    wallet = conn.execute('''SELECT balance FROM trainer_backend.progression_accounts
        WHERE player_id=%s FOR UPDATE''', (player,)).fetchone()
    cursor, grant, used = credit_state(conn, player)
    eligible = max(0, sum(report['income'].values()) - (cursor - used))
    return player, wallet, cursor, eligible, grant - used


@router.post('/v1/me/dispatch/spend')
def spend(request: Request, order: Spend):
    # Only debit the shortfall. No transferable goods, XP or Sparks are
    # granted from prices, payments or delivery state in a campaign save.
    report = forward(request, 'freight')
    api = service(request)
    with api.db.transaction() as conn:
        player, _, cursor, eligible, starter = lock_wallet(api, conn, request, report)
        balance = eligible + starter
        prior = conn.execute("""SELECT debit_cursor, purpose, amount FROM trainer_backend.egregore_payments
            WHERE player_id=%s AND operation_id=%s""", (player, order.operation_id)).fetchone()
        if prior:
            if (prior['debit_cursor'], prior['purpose'], prior['amount']) != (order.cursor, order.purpose, order.amount):
                raise AuthError('payment_changed', 409)
        else:
            if order.cursor != cursor:
                raise AuthError('credit_quote_changed', 409)
            if order.amount > balance:
                raise AuthError('insufficient_credits', 409)
            conn.execute("""INSERT INTO trainer_backend.egregore_payments
                (player_id,operation_id,debit_cursor,purpose,amount,starter_amount) VALUES(%s,%s,%s,%s,%s,%s)""",
                (player, order.operation_id, cursor, order.purpose, order.amount, min(starter, order.amount)))
            cursor += order.amount
            balance -= order.amount
        return {'player_id': str(player), 'operation_id': order.operation_id, 'amount': order.amount,
                'cursor': cursor, 'balance': balance}


@router.post('/v1/me/dispatch/exchange')
def exchange(request: Request, order: Exchange):
    # No wallet lock is held during the private HTTP round trip.
    report = forward(request, 'freight')
    berth = report.get('berth')
    if not isinstance(berth, dict) or berth.get('port') != BAZAAR or berth.get('departed', True) is not None:
        raise AuthError('dock_at_bazaar', 409)
    api = service(request)
    debit = order.lots * LOT_COST
    award = order.lots * LOT_SPARKS
    with api.db.transaction() as conn:
        player, wallet, cursor, eligible, starter = lock_wallet(api, conn, request, report)
        balance = wallet['balance']
        if order.cursor != cursor:
            # Retries from another device or a lost reply can read the same
            # receipt but never spend the next lot without a fresh quote.
            prior = conn.execute('''SELECT carrier_debit FROM trainer_backend.reward_ledger
                WHERE player_id=%s AND source='egregore.exchange' AND event_id=%s''',
                (player, str(order.cursor))).fetchone()
            if not prior or prior['carrier_debit'] != debit:
                raise AuthError('exchange_quote_changed', 409)
        else:
            if debit > eligible:
                raise AuthError('insufficient_credits', 409)
            conn.execute('''INSERT INTO trainer_backend.reward_ledger
                (id,player_id,source,event_id,title,xp,sparks,base_sparks,policy,earned_at,carrier_debit)
                VALUES(%s,%s,'egregore.exchange',%s,'Egregore · Credit exchange',0,%s,0,%s,clock_timestamp(),%s)''',
                (uuid4(), player, str(cursor), award, order.policy, debit))
            conn.execute('''UPDATE trainer_backend.progression_accounts SET balance=balance+%s,
                revision=revision+1 WHERE player_id=%s''', (award, player))
            balance += award
            cursor += debit
            eligible -= debit
        return {'player_id': str(player), 'balance': eligible + starter,
                'sparks': balance, 'received': award, 'cursor': cursor}


@router.post('/v1/me/dispatch/service')
def flight_service(request: Request, order: FlightService):
    return forward(request, 'service', order)


@router.post('/v1/me/dispatch/hail')
def hail(request: Request, order: Hail):
    return forward(request, 'hail', order)


@router.post('/v1/me/dispatch/freight')
def freight(request: Request, order: Freight):
    return forward(request, 'freight', order)


@router.post('/v1/me/dispatch/berth')
def berth(request: Request, order: Maneuver):
    return forward(request, 'berth', order)


@router.post('/v1/me/dispatch/flight')
def flight(request: Request, order: FlightSample):
    return forward(request, 'flight', order)


@router.post('/v1/me/dispatch/corridor')
def public_works(request: Request, order: corridor.Order):
    # Only location-bound work needs a fresh private dispatcher snapshot.
    report = forward(request, 'freight') if order.action in ('take', 'deliver') else None
    api = service(request)
    with api.db.transaction() as conn:
        player = str(api.accounts.authenticate(conn, bearer(request)).player_id)
        if report and report['player_id'] != player:
            raise AuthError('identity_changed', 409)
        state = corridor.transact(conn, player, report['berth'] if report else {}, order)
        return dict(player_id=player, **state)
