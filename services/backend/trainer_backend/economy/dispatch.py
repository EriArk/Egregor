# SPDX-License-Identifier: GPL-3.0-or-later
"""Authenticated freight boundary to the private native Egregore process."""
import hashlib
import hmac
import http.client
import json
import os
from typing import Annotated, Literal

from fastapi import APIRouter, Request
from pydantic import Field
from ..accounts.provider import AuthError
from ..accounts.routes import StrictBody, bearer
from .routes import service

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


def forward(request, route, order=None):
    api = service(request)
    with api.db.transaction() as conn:
        session = api.accounts.authenticate(conn, bearer(request))
        player = str(session.player_id)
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
            return {**data, 'player_id': player}
        finally:
            conn.close()
    except (OSError, http.client.HTTPException, ValueError):
        raise AuthError('dispatch_unavailable', 503) from None


@router.get('/v1/me/dispatch')
def manifest(request: Request):
    return forward(request, 'freight')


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
