"""Two real Ship Home processes against disposable PostgreSQL, native ECS and separate OS sessions."""
from concurrent.futures import ThreadPoolExecutor
import json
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
            replacement = {'Authorization': 'Bearer ' + new_helm['access_token']}
            assert picture(replacement)['control'] == 'remote'
            plotted = api.post(path+'/berth', headers=replacement,
                               json=dict(action='take_helm', site=0, revision=3)).json()['berth']
            assert picture(replacement)['control'] == 'mine'
            assert publish(headers, 2, 4).status_code == 409
            assert maneuver('plot', 1, 4).status_code == 409
            assert publish(replacement, 1, 4, sector='Prism Shoal').status_code == 200
            assert not picture(second)['contacts']
            assert publish(replacement, 2, 4).status_code == 200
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
            end = time.monotonic() + 180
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
