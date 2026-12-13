"""Two real Ship Home processes against disposable PostgreSQL, native ECS and separate OS sessions."""
from concurrent.futures import ThreadPoolExecutor
import json
import math
import os
from pathlib import Path
import secrets
import socket
import socketserver
import sqlite3
import time
import subprocess
import threading
from urllib.request import Request, urlopen

import pytest

from fastapi.testclient import TestClient
from conftest import db, postgres
from smoke import wait_for
from test_accounts import account, CONFIG, login
from trainer_backend.app import create_app
from trainer_backend.config import Settings


def run_ship(api, session, leg, directory):
    # Stand in for the shell socket. Only the shell side sees the OS access token.
    cookie = secrets.token_urlsafe(32)
    player = str(session['player_id'])
    auth = {'Authorization': 'Bearer ' + session['access_token']}
    profile = 'local-' + leg

    class Host(socketserver.StreamRequestHandler):
        def handle(self):
            authenticated = False
            for line in self.rfile:
                packet = json.loads(line)
                method, args = packet['method'], packet['params']
                reply = {'id': packet['id']}
                if method == 'hello' and args.get('token') == cookie:
                    authenticated = True
                    reply['result'] = {'capabilities': {'ship.workshop': 1, 'ship.dispatch': 1, 'ship.flight': 1, 'ship.radio': 1, 'ship.service': 1},
                                       'context': {'profile': profile, 'account': {'state': 'signed_in', 'player_id': player}}}
                elif authenticated and method in ('workshop.service', 'workshop.hail', 'workshop.flight', 'workshop.manifest', 'workshop.berth', 'workshop.freight',
                                                  'workshop.get', 'workshop.garments'):
                    if method in ('workshop.get', 'workshop.garments'):
                        path = '/v1/me/workshop' + ('/garments' if method.endswith('garments') else '')
                        res = api.get(path, headers=auth)
                    else:
                        assert args.pop('expected_player_id') == player
                        if method == 'workshop.manifest':
                            res = api.get('/v1/me/dispatch', headers=auth)
                        else:
                            res = api.post('/v1/me/dispatch/' + method.split('.')[1], headers=auth, json=args)
                    reply['result' if res.is_success else 'error'] = res.json()
                else:
                    reply['error'] = {'code': 'unsupported_method'}
                self.wfile.write(json.dumps(reply).encode() + b'\n')

    with socketserver.ThreadingTCPServer(('127.0.0.1', 0), Host) as host:
        thread = threading.Thread(target=host.serve_forever, daemon=True)
        thread.start()
        try:
            directory.mkdir()
            endpoint = directory / 'endpoint.json'
            endpoint.write_text(json.dumps(dict(host='127.0.0.1', port=host.server_address[1], protocol=1, token=cookie)))
            env = dict(os.environ, TRAINEROS_SDK_ENDPOINT=str(endpoint), XDG_DATA_HOME=str(directory), FREIGHT_LEG=leg)
            env.pop("OCTOFOX_EGREGORE_BRIDGE_KEY", None)
            env.pop("OCTOFOX_EGREGORE_PORT", None)
            runner = env.get('SECOND_SHIP_RUNNER') if leg == 'deliver' else None
            command = [runner] if runner else [env['GODOT_BIN'], '--headless', '--path', env['SHIP_PROJECT'],
                                                '--script', 'res://tests/account_freight.gd']
            subprocess.run(command, env=env, check=True, timeout=540)
        finally:
            host.shutdown()


class Universe:
    def __init__(self, monkeypatch, directory):
        with socket.socket() as listener:
            listener.bind(('127.0.0.1', 0))
            self.port = listener.getsockname()[1]
        monkeypatch.setenv('OCTOFOX_EGREGORE_PORT', str(self.port))
        monkeypatch.setenv('OCTOFOX_EGREGORE_BRIDGE_KEY', secrets.token_hex(32))
        self.env = dict(os.environ, BIND_ADDR=f'127.0.0.1:{self.port}',
                        DATABASE_PATH=str(directory / 'region.sqlite'), DATA_DIR=os.environ['EGREGORE_SEED'])
        self.start()

    def start(self):
        self.process = subprocess.Popen([os.environ['EGREGORE_BIN']], env=self.env, stdout=subprocess.DEVNULL)

    def stop(self):
        self.process.terminate()
        self.process.wait(timeout=10)

    def request(self, route, body=None):
        req = Request(f'http://127.0.0.1:{self.port}/api/{route}', data=body, headers={'Content-Type': 'application/json'})
        with urlopen(req, timeout=5) as response:
            return json.load(response)


def test_account_passage(postgres, account, monkeypatch, tmp_path):
    universe = Universe(monkeypatch, tmp_path)
    native = universe.process
    native_api = universe.request
    try:
        wait_for(native, lambda: native_api('health'))
        desktop, handheld = login(account), login(account)
        assert desktop['player_id'] == handheld['player_id'] and desktop['session_id'] != handheld['session_id']
        with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider)) as api:
            path = '/v1/me/dispatch'
            auth = {'Authorization': 'Bearer ' + desktop['access_token']}
            other = {'Authorization': 'Bearer ' + handheld['access_token']}
            assert api.get(path).status_code == 401
            def outgoing():
                r = api.get(path, headers=auth)
                assert r.status_code == 200, r.text
                return any(o['source'] == 'port-0' for o in r.json()['offers'])
            wait_for(native, outgoing)
            native_api('sim/pause', b'{}')
            account.provider.subject = '777555333111'
            observer = login(account)
            with ThreadPoolExecutor(max_workers=1) as pool:
                watching = pool.submit(run_ship, api, observer, 'observe', tmp_path / 'observer')
                run_ship(api, desktop, 'load', tmp_path / 'pc')
                watching.result()

            manifest = api.get(path, headers=other).json()
            lot = manifest['active']
            assert lot['stage'] == 2 and manifest['flight']['frame']['cruise_to'] is not None
            assert manifest['flight']['control'] == 'remote'
            destination = int(lot['dest'].split('-')[1])
            order = dict(lot=lot['id'], action='deliver', site=destination, fee=lot['fee'],
                         attempt=lot['attempt'], revision=manifest['berth']['revision'])
            assert api.post(path+'/freight', headers=other, json=order).status_code == 409
            # A claimed landing without a corresponding departure and course cannot change custody.
            assert api.post(path+'/berth', headers=other, json=dict(action='dock',site=destination,revision=0)).status_code == 409
            run_ship(api, handheld, 'deliver', tmp_path / 'handheld')
            paid = api.get(path, headers=auth).json()
            assert paid['active'] is None and paid['balance'] == lot['fee'] and paid['berth']['port'] == destination
            assert paid['flight']['control'] == 'free' and paid['flight']['frame'] is None
            observer_auth = {'Authorization': 'Bearer ' + observer['access_token']}
            assert not api.get(path, headers=observer_auth).json()['flight']['contacts']
            assert api.post(path+'/freight', headers=auth, json=order).json()['replayed']
            assert api.get(path, headers=other).json()['balance'] == paid['balance']
            assert api.post(path+'/berth', headers=auth, json=dict(action='depart',site=destination,revision=0)).status_code == 409
            print('PASS: both independent sessions recovered the same consignment and exactly one fee.', flush=True)
    finally:
        universe.stop()

def test_waypoint_passage(postgres, account, monkeypatch, tmp_path):
    universe = Universe(monkeypatch, tmp_path)
    try:
        wait_for(universe.process, lambda: universe.request('health'))
        desktop, handheld = login(account), login(account)
        assert desktop['session_id'] != handheld['session_id']
        with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider)) as api:
            def snapshot(session):
                auth = {'Authorization': 'Bearer ' + session['access_token']}
                return api.get('/v1/me/dispatch', headers=auth).json()
            run_ship(api, desktop, 'mark', tmp_path/'outbound')
            outbound = snapshot(desktop)
            assert outbound['flight']['frame']['waypoint']['engaged']
            assert outbound['flight']['frame']['cruise_to'] is not None
            run_ship(api, handheld, 'resume-mark', tmp_path/'resumed')
            manual = snapshot(handheld)
            assert manual['flight']['frame']['waypoint'] == dict(
                sector='Lantern Reach', position=[8400, 160, -2400], engaged=False, kind='mark')
            assert manual['flight']['frame']['cruise_to'] is None
            assert manual['berth']['port'] == outbound['berth']['port'] == 0
            assert manual['berth']['target'] == outbound['berth']['target']
            assert manual['berth']['departed'] == outbound['berth']['departed']
            assert snapshot(desktop)['flight']['control'] == 'remote'
    finally:
        universe.stop()


def test_saved_flight_and_account_isolation(postgres, account, monkeypatch, tmp_path):
    universe = Universe(monkeypatch, tmp_path)
    try:
        wait_for(universe.process, lambda: universe.request('health'))
        pilot, new_helm = login(account), login(account)
        account.provider.subject = '777555333111'
        stranger = login(account)
        headers = {'Authorization': 'Bearer ' + pilot['access_token']}
        second = {'Authorization': 'Bearer ' + stranger['access_token']}
        path = '/v1/me/dispatch'
        with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider)) as api:
            def maneuver(action, site, revision):
                return api.post(path+'/berth', headers=headers, json=dict(action=action, site=site, revision=revision))
            assert maneuver('depart', 0, 0).status_code == 200
            assert maneuver('plot', 65535, 1).status_code == 409
            # Crossing a paired gate uses the native world topology.
            plotted = maneuver('plot', 2, 1).json()['berth']
            assert plotted['target'] == 2 and plotted['due'] > plotted['departed']
            assert maneuver('dock', 2, 2).status_code == 409
            assert maneuver('dock', 1, 2).status_code == 409
            assert maneuver('take_helm', 0, 2).status_code == 200
            frame = dict(sector='Lantern Reach', position=[0, 350, 0], velocity=[155, 0, 0],
                         rotation=[0, 0, 0, 1], pilot=True, cruise_to=[3000, 350, 0])
            def publish(auth, sequence, revision, **changes):
                return api.post(path+'/flight', headers=auth,
                                json=dict(sequence=sequence, revision=revision, frame={**frame, **changes}))
            def picture(auth):
                result = api.get(path, headers=auth)
                assert result.status_code == 200, result.text
                return result.json()['flight']
            assert publish(headers, 1, 3).status_code == 200
            assert publish(headers, 1, 3).status_code == 409
            assert publish(headers, 2, 3, sector='Unknown').status_code == 409
            assert not picture(headers)['contacts']
            peer = picture(second)['contacts'][0]
            assert set(peer) == {'id', 'sector', 'position', 'velocity', 'rotation', 'cruise_to'}
            time.sleep(0.12)
            assert picture(second)['contacts'][0]['position'][0] > peer['position'][0]
            assert picture(headers)['session_only'] is True
            assert publish(headers, 2, 3, session_only=True).status_code == 200
            assert not picture(second)['contacts']
            replacement = {'Authorization': 'Bearer ' + new_helm['access_token']}
            assert picture(replacement)['frame']['session_only'] is True
            assert picture(replacement)['control'] == 'remote'
            plotted = api.post(path+'/berth', headers=replacement,
                               json=dict(action='take_helm', site=0, revision=3)).json()['berth']
            assert picture(replacement)['control'] == 'mine'
            assert publish(headers, 2, 4).status_code == 409
            assert maneuver('plot', 1, 4).status_code == 409
            assert publish(replacement, 1, 4, sector='Prism Shoal').status_code == 200
            assert not picture(second)['contacts']
            assert picture(replacement)['waypoints']
            mark = dict(sector='Lantern Reach', position=[3000, 55, 0], kind='survey', engaged=True)
            def waypoint(**changes):
                return publish(replacement, 2, 4, pilot=False, waypoint={**mark, **changes})
            assert waypoint(position=[39001, 0, 0]).status_code == 409
            assert waypoint(position=[39000, 0, 0]).status_code == 409  # Wrong end of this leg.
            assert waypoint(sector='Unknown').status_code == 409
            assert waypoint(engaged=False).status_code == 409
            assert waypoint(kind='berth').status_code == 422
            assert publish(replacement, 2, 4, pilot=False, waypoint=mark,
                           cruise_to=[3000, 9000, 0]).status_code == 409
            assert waypoint().status_code == 200
            peer = picture(second)['contacts'][0]
            assert 'waypoint' not in peer and peer['cruise_to'] is None
            # Move only the disposable universe clock fixture past this leg's end and radar TTL.
            with sqlite3.connect(universe.env['DATABASE_PATH']) as fixture:
                fixture.execute("UPDATE captain_flights SET sampled=sampled-60000, expires=0")
            assert not picture(second)['contacts']
            universe.process.kill()
            universe.process.wait(timeout=10)
            universe.start()
            wait_for(universe.process, lambda: universe.request('health'))
            assert api.get(path, headers=headers).json()['berth'] == plotted
            recovered = picture(replacement)['frame']
            assert recovered['position'] == frame['cruise_to'] and recovered['cruise_to'] is None
            assert recovered['velocity'] == [0, 0, 0]
            assert recovered['waypoint'] == mark
            assert publish(replacement, 3, 4, pilot=False, cruise_to=None,
                           waypoint={**mark, 'engaged': False, 'sector': 'Prism Shoal'}).status_code == 200
            assert not picture(replacement)['frame']['waypoint']['engaged']
            assert api.get(path, headers=second).json()['berth']['revision'] == 0
            response = api.post(path+'/berth', headers=second, json=dict(action='dock',site=2,revision=2,player_id=str(pilot['player_id'])))
            assert response.status_code == 422
    finally:
        universe.stop()


def test_ship_radio(postgres, account, monkeypatch, tmp_path):
    universe = Universe(monkeypatch, tmp_path)
    try:
        wait_for(universe.process, lambda: universe.request('health'))
        session, handheld = login(account), login(account)
        auth = {'Authorization': 'Bearer ' + session['access_token']}
        other = {'Authorization': 'Bearer ' + handheld['access_token']}
        path = '/v1/me/dispatch'
        with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider)) as api:
            def find_contact():
                packet = api.get(path, headers=auth).json()
                for ship in packet['flight']['traffic']['ships']:
                    response = api.post(path+'/hail', headers=auth, json={'ship': ship['id']})
                    assert response.is_success, response.text
                    if response.json()['offer']:
                        return response.json()
            wait_for(universe.process, find_contact)
            universe.request('sim/pause', b'{}')
            wait_for(universe.process, lambda: not universe.request('health')['running'])
            report = find_contact()
            assert report and report['name']
            offer = report['offer']
            order = dict(action='reserve', lot=offer['id'], site=offer['site'], fee=offer['fee'],
                         attempt=offer['attempt'], revision=0, relay=report['ship'])
            for patch in [dict(relay='unknown'), dict(site=65000), dict(fee=offer['fee']+1)]:
                assert api.post(path+'/freight', headers=auth, json={**order, **patch}).status_code == 409
            monkeypatch.setenv('TRAFFIC_SHIP', report['ship'])
            run_ship(api, session, 'radio', tmp_path/'radio')
            saved = api.get(path, headers=other).json()
            assert saved['active']['id'] == offer['id'] and saved['active']['stage'] == 1 and saved['balance'] == 0
            assert saved['berth']['departed'] is not None
            revision = saved['berth']['revision']
            assert api.post(path+'/hail', headers=other, json={'ship':report['ship']}).status_code == 409
            assert api.post(path+'/freight', headers=auth, json={**order, 'revision':revision}).json()['replayed']
            for relay in [None, report['ship']]:
                assert api.post(path+'/freight', headers=auth, json={**order, 'action':'load', 'relay':relay,
                                'revision':revision, 'site':int(offer['source'].split('-')[1])}).status_code == 409
            print('PASS: airborne radio reservation survives a second login; only the supplier can load it.')
    finally:
        universe.stop()


def exercise_service(kind, postgres, account, monkeypatch, tmp_path):
    universe = Universe(monkeypatch, tmp_path)
    path = '/v1/me/dispatch'
    try:
        wait_for(universe.process, lambda: universe.request('health'))
        if kind == 'refuel':
            # Prepare an actual low tank in the disposable world before loading the ECS.
            universe.stop()
            with sqlite3.connect(universe.env['DATABASE_PATH']) as fixture:
                fixture.execute("UPDATE ships SET fuel=1, credits=20000")
            universe.start()
            wait_for(universe.process, lambda: universe.request('health'))
        session = login(account)
        auth = {'Authorization': 'Bearer ' + session['access_token']}
        with TestClient(
            create_app(
                Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider
            )
        ) as api:

            def post(route, **args):
                res = api.post(path + '/' + route, headers=auth, json=args)
                assert res.is_success, res.text
                return res.json()

            def manifest():
                response = api.get(path, headers=auth)
                assert response.is_success, response.text
                return response.json()

            def traffic():
                return universe.request('traffic/Lantern%20Reach')['ships']

            def candidate():
                return next(
                    (r for r in traffic() if r.get('service_signal') == kind), None
                )

            if kind == 'escort':
                universe.request('sim/speed', b'{"world_speed":3}')
            for _ in range(5):
                wait_for(universe.process, candidate)
                universe.request('sim/pause', b'{}')
                wait_for(
                    universe.process, lambda: not universe.request('health')['running']
                )
                npc = candidate()
                if npc:
                    break
                universe.request('sim/resume', b'{}')
            assert npc
            q = post('hail', ship=npc['id'])['service']
            cmd = dict(
                action='accept',
                ship=npc['id'],
                kind=kind,
                leg=q['leg'],
                origin=q['origin'],
            )
            assert (
                api.post(path + '/service', headers=auth, json=cmd).status_code == 409
            )  # still docked
            monkeypatch.setenv('TRAFFIC_SHIP', npc['id'])
            run_ship(api, session, kind, tmp_path / kind)
            saved = manifest()
            assert saved['service']['status'] == 'active' and saved['balance'] == 0
            assigned = [ship['id'] for ship in saved['flight']['traffic']['ships'] if ship['assigned']]
            assert assigned == [npc['id']]
            assert not any(ship['assigned'] for ship in traffic())
            assert post('service', **cmd)['id'] == saved['service']['id']
            if kind == 'refuel':
                with sqlite3.connect(universe.env['DATABASE_PATH']) as fixture:
                    fuel, capacity = fixture.execute(
                        'SELECT fuel,fuel_capacity FROM ships WHERE name=?',
                        (npc['name'],),
                    ).fetchone()
                    assert fuel >= capacity * 0.55
            # A simulated pilot follows the real vessel through its leg using regular
            # helm samples. The server alone observes arrival, coverage and payment.
            anchors = json.loads(
                (
                    Path(__file__).parent / 'native-server/src/flight-ports.json'
                ).read_text()
            )
            frame = saved['flight']['frame']
            sequence = saved['flight']['sequence']
            revision = saved['berth']['revision']
            universe.request('sim/speed', b'{"world_speed":3,"ticks_per_second":20}')
            universe.request('sim/resume', b'{}')
            # Active escorts are capped at 120 m/s of wall time, independent of sim
            # speed. A generated 26 km leg cannot finish inside a fixed 180 s.
            budget = 180
            if kind == 'escort':
                metres = math.dist(anchors[npc['from']]['point'], anchors[npc['to']]['point'])
                budget = max(budget, math.ceil(metres / 120 * 1.35) + 30)
            end = time.monotonic() + budget
            read_at = 0
            job = saved["service"]
            while time.monotonic() < end:
                if time.monotonic() >= read_at:
                    job = manifest()["service"]
                    read_at = time.monotonic() + 5
                if job['status'] != 'active':
                    break
                track = next((t for t in traffic() if t['id'] == npc['id']), None)
                if (
                    kind == 'escort'
                    and track
                    and track['from'] in anchors
                    and track['to'] in anchors
                ):
                    a, b = (
                        anchors[track['from']]['point'],
                        anchors[track['to']]['point'],
                    )
                    position = [x + (y - x) * track['progress'] for x, y in zip(a, b)]
                    sequence += 1
                    post(
                        'flight',
                        revision=revision,
                        sequence=sequence,
                        frame={**frame, 'position': position},
                    )
                time.sleep(0.8)
            assert job['status'] == 'completed', job
            assert manifest()['balance'] == q['fee']
            post('service', **{**cmd, 'action': 'cancel', 'job': job['id']})
            assert manifest()['balance'] == q['fee']
            print(
                f"PASS: {kind} confirmed on native vessel {npc['name']}, paid {q['fee']} once",
                flush=True,
            )
    finally:
        universe.stop()


def test_flight_escort(postgres, account, monkeypatch, tmp_path):
    exercise_service('escort', postgres, account, monkeypatch, tmp_path)


def test_fuel_assistance(postgres, account, monkeypatch, tmp_path):
    exercise_service('refuel', postgres, account, monkeypatch, tmp_path)


def prepare_rendezvous(world, kind, vessel, standalone=False):
    db_path = world.env['DATABASE_PATH']
    wait_for(world.process, lambda: world.request('health'))
    world.stop()
    with sqlite3.connect(db_path) as db:
        db.execute(
            """UPDATE ships SET docked_at=NULL, location_name='', transit_from='port-0',
            transit_to='port-15',transit_departure_tick=127,transit_arrival_tick=50000,position_x=-30,position_y=12,
            active_contract_id=NULL, fuel=?,fuel_capacity=100, fuel_consumption_rate=0,
            class='freighter', cargo='{"food":8}',credits=10000 WHERE name='Amber Courier'""",
            ({'evacuate': 4, 'tanker': 15, 'transship': 80}[kind],),
        )
        db.execute("""UPDATE markets SET demand=json_set(demand,'$.food',10000)
            WHERE facility_id=(SELECT id FROM facilities WHERE location_name='port-15')""")
    if standalone:
        world.env.pop('OCTOFOX_EGREGORE_BRIDGE_KEY')
    world.env['WORLD_SPEED'] = '2' if kind == 'transship' else '0.3'
    world.start()

    def track():
        return next(
            (
                s
                for s in world.request('traffic/Lantern%20Reach')['ships']
                if s['id'] == vessel
            ),
            {},
        )

    wait_for(world.process, lambda: track().get('service_signal') == kind, 90)
    world.request('sim/pause', b'{}')
    wait_for(world.process, lambda: not world.request('health')['running'])
    npc = track()
    assert npc['service_signal'] == kind, npc
    return track


def exercise_rendezvous(kind, postgres, account, monkeypatch, tmp_path, missed=False, board=False):
    """Restore a moving vessel in a known condition, then use normal helm and radio controls."""
    world = Universe(monkeypatch, tmp_path)
    db_path = world.env['DATABASE_PATH']
    vessel = 'ship-amber-courier'
    anchors = json.loads(
        (Path(world.env['DATA_DIR']) / 'flight-ports.json').read_text()
    )
    try:
        track = prepare_rendezvous(world, kind, vessel)
        npc = track()
        if board:
            monkeypatch.setenv('STATION_BOARD', '1')
        session = login(account)
        headers = {'Authorization': 'Bearer ' + session['access_token']}
        with TestClient(
            create_app(
                Settings(postgres[1], 'test', oauth=CONFIG), provider=account.provider
            )
        ) as api:
            monkeypatch.setenv('TRAFFIC_SHIP', vessel)
            if kind == 'transship':
                quoted = api.get('/v1/me/dispatch', headers=headers).json()['offers']
                quote = next(row for row in quoted if row.get('ship') == vessel)
                hail = api.post('/v1/me/dispatch/hail', headers=headers, json={'ship': vessel})
                assert hail.json()['service']['lot'] == quote['id']
                with sqlite3.connect(db_path) as db:
                    supplier_before = db.execute("SELECT credits FROM ships WHERE name='Amber Courier'").fetchone()[0]
                    starting_stock = db.execute("""SELECT COALESCE(json_extract(supply,'$.food'),0) FROM markets
                        JOIN facilities ON facilities.id=markets.facility_id WHERE location_name='port-15'""").fetchone()[0]
            run_ship(api, session, kind, tmp_path / 'cockpit')

            def manifest():
                return api.get('/v1/me/dispatch', headers=headers).json()

            m = manifest()
            job = m['service']
            assert job['phase'] == ('meet' if kind == 'tanker' else 'deliver')

            def order(action, expected=200):
                payload = {k: job[k] for k in ['ship', 'origin', 'leg', 'kind']}
                result = api.post(
                    '/v1/me/dispatch/service',
                    json=dict(payload, job=job['id'], action=action),
                    headers=headers,
                )
                assert result.status_code == expected, result.text
                return result.json()

            # Duplicate collection and cancellation while carrying are both harmless.
            assert order('collect')['phase'] == job['phase']
            order('cancel', 409)
            sequence = m['flight']['sequence']

            def move(point):
                nonlocal sequence
                sequence += 1
                result = api.post(
                    '/v1/me/dispatch/flight',
                    headers=headers,
                    json=dict(
                        revision=m['berth']['revision'],
                        sequence=sequence,
                        frame=dict(m['flight']['frame'], position=point),
                    ),
                )
                assert result.is_success, result.text

            move([20000, 0, 20000])
            order('deliver', 409)
            dest = anchors[job['dest']]['point']
            if missed:
                # The vessel finishes the leg while the captain holds its canisters.
                world.stop()
                with sqlite3.connect(db_path) as db:
                    db.execute(
                        "UPDATE ships SET transit_departure_tick=901 WHERE name='Amber Courier'"
                    )
                world.start()
                wait_for(world.process, lambda: world.request('health'))
                wait_for(
                    world.process, lambda: manifest()['service']['phase'] == 'return'
                )
                world.request('sim/pause', b'{}')
                wait_for(world.process, lambda: not world.request('health')['running'])

                def books():
                    ships = world.request('ships')['data']
                    ship = next(s for s in ships if s['id'] == vessel)
                    with sqlite3.connect(db_path) as db:
                        return (
                            ship['credits'],
                            db.execute(
                                'SELECT supply_cost FROM captain_services WHERE id=?',
                                (job['id'],),
                            ).fetchone()[0],
                        )

                funds, price = books()
                assert price > 0
                move(anchors[job['origin']]['point'])
                assert order('return')['status'] == 'cancelled'
                assert order('return')['status'] == 'cancelled'
                assert manifest()['balance'] == 0
                with sqlite3.connect(db_path) as db:
                    assert (
                        db.execute(
                            "SELECT credits FROM ships WHERE name='Amber Courier'"
                        ).fetchone()[0]
                        == funds + price + job['fee']
                    )
                return
            if kind == 'tanker':
                # Establish a fresh helm fix against an actually advancing target.
                world.request('sim/resume', b'{}')
                wait_for(
                    world.process,
                    lambda: track().get('progress', 0) > npc['progress'] + 0.001,
                )
                position = track()['progress']
                start = anchors[job['origin']]['point']
                dest = [a + (b - a) * position for a, b in zip(start, dest)]
            if kind == 'evacuate':
                # Custody and the diminished source complement must survive an engine restart.
                world.stop()
                world.start()
                wait_for(world.process, lambda: world.request('health'))
                crew = next(
                    s['crew']['size']
                    for s in world.request('ships')['data']
                    if s['id'] == vessel
                )
                with sqlite3.connect(db_path) as db:
                    assert (
                        crew
                        == db.execute('SELECT size FROM rescue_complements').fetchone()[
                            0
                        ]
                    )
                assert manifest()['service']['phase'] == 'deliver'

            def stock(db):
                if kind == 'tanker':
                    return db.execute(
                        "SELECT fuel FROM ships WHERE name='Amber Courier'"
                    ).fetchone()[0]
                if kind == 'evacuate':
                    return db.execute(
                        "SELECT json_extract(crew_state,'$.crew_count') FROM facilities WHERE location_name='port-15'"
                    ).fetchone()[0]
                if kind == 'transship':
                    return db.execute("""SELECT COALESCE(json_extract(supply,'$.food'),0) FROM markets
                        JOIN facilities ON facilities.id=markets.facility_id WHERE facilities.location_name='port-15'""").fetchone()[
                        0
                    ]

            with sqlite3.connect(db_path) as db:
                before = stock(db)
                if kind == 'transship':
                    prepaid = db.execute('SELECT initial_payment FROM contracts WHERE id=?', (job['lot'],)).fetchone()[0]
                    assert db.execute("SELECT credits FROM ships WHERE name='Amber Courier'").fetchone()[0] == supplier_before + prepaid - job['fee']
                    assert before == starting_stock and manifest()['balance'] == 0
                    assert job['lot'] == quote['id']
                    assert db.execute('SELECT status FROM contracts WHERE id=?', (job['lot'],)).fetchone() == ('picked_up',)
                    assert (
                        db.execute(
                            "SELECT json_extract(cargo,'$.food') FROM ships WHERE name='Amber Courier'"
                        ).fetchone()[0]
                        == 8 - job['units']
                    )
            move(dest)
            assert order('deliver')['status'] == 'completed'
            assert order('deliver')['status'] == 'completed'
            assert manifest()['balance'] == job['fee']
            if before is not None:
                with sqlite3.connect(db_path) as db:
                    if kind == 'transship':
                        assert db.execute('SELECT status FROM contracts WHERE id=?', (job['lot'],)).fetchone() == ('paid',)
                    assert abs(stock(db) - before - job['units']) < 0.01
            print(
                f"PASS: cockpit {kind}, physical custody, range rejection and single settlement",
                flush=True,
            )
    finally:
        world.stop()


def test_rendezvous_fuel(postgres, account, monkeypatch, tmp_path):
    exercise_rendezvous('tanker', postgres, account, monkeypatch, tmp_path)


def test_rendezvous_freight(postgres, account, monkeypatch, tmp_path):
    exercise_rendezvous('transship', postgres, account, monkeypatch, tmp_path)


def test_rendezvous_rescue(postgres, account, monkeypatch, tmp_path):
    exercise_rendezvous('evacuate', postgres, account, monkeypatch, tmp_path)


def test_rendezvous_return(postgres, account, monkeypatch, tmp_path):
    exercise_rendezvous('tanker', postgres, account, monkeypatch, tmp_path, missed=True)


def test_station_pickup_board(postgres, account, monkeypatch, tmp_path):
    exercise_rendezvous('transship', postgres, account, monkeypatch, tmp_path, board=True)


@pytest.mark.parametrize('missed', [False, True], ids=['released', 'missed'])
def test_station_pickup_warehouse_fallback(monkeypatch, tmp_path, missed):
    world = Universe(monkeypatch, tmp_path)
    vessel = 'ship-amber-courier'
    try:
        prepare_rendezvous(world, 'transship', vessel, standalone=True)
        key = secrets.token_hex(32)

        def request(path, **payload):
            body = json.dumps(payload).encode() if payload else None
            req = Request(f'http://127.0.0.1:{world.port}/api/captain/{path}', data=body,
                          headers={'Content-Type': 'application/json', 'Authorization': 'Bearer ' + key})
            with urlopen(req, timeout=5) as response:
                return json.load(response)

        def board():
            return request('freight?site=15')

        def stock(db, site):
            return db.execute("""SELECT COALESCE(json_extract(supply,'$.food'),0) FROM markets
                JOIN facilities ON facilities.id=markets.facility_id WHERE location_name=?""", (site,)).fetchone()[0]

        offer = next(o for o in board()['offers'] if o.get('ship') == vessel)
        fields = {k: offer[k] for k in ('ship', 'leg', 'origin', 'kind', 'good', 'units', 'lot', 'fee')}
        job = request('service', action='accept', site=15, **fields)
        assert job['status'] == 'active'
        if missed:
            # The original vessel leaves the lane before the captain collects.
            world.stop()
            with sqlite3.connect(world.env['DATABASE_PATH']) as db:
                db.execute("UPDATE ships SET transit_to='port-1' WHERE name='Amber Courier'")
            world.start()
            wait_for(world.process, lambda: board().get('service', {}).get('status') == 'lost')
            world.request('sim/pause', b'{}')
            wait_for(world.process, lambda: not world.request('health')['running'])
        else:
            assert request('service', action='cancel', job=job['id'], **fields)['status'] == 'cancelled'
        choices = [o for o in board()['offers'] if o['id'] == offer['id']]
        assert len(choices) == 1 and 'ship' not in choices[0]
        warehouse = choices[0]
        supplier = int(warehouse['source'].split('-')[1])
        terms = dict(lot=warehouse['id'], fee=warehouse['fee'], attempt=warehouse['attempt'])
        with sqlite3.connect(world.env['DATABASE_PATH']) as db:
            assert db.execute('SELECT status FROM contracts WHERE id=?', (terms['lot'],)).fetchone() == ('posted',)
            starting = stock(db, 'port-15')
            supplied = stock(db, warehouse['source'])
        request('freight', action='reserve', site=15, **terms)
        request('freight', action='load', site=supplier, **terms)
        with sqlite3.connect(world.env['DATABASE_PATH']) as db:
            assert stock(db, 'port-15') == starting
            assert stock(db, warehouse['source']) == supplied - warehouse['units']
        assert board()['balance'] == 0
        request('freight', action='deliver', site=15, **terms)
        assert request('freight', action='deliver', site=15, **terms)['replayed']
        assert board()['balance'] == warehouse['fee']
        with sqlite3.connect(world.env['DATABASE_PATH']) as db:
            assert stock(db, 'port-15') == starting + warehouse['units']
            assert db.execute('SELECT status FROM contracts WHERE id=?', (terms['lot'],)).fetchone() == ('paid',)
    finally:
        world.stop()
