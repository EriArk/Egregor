"""Two real Ship Home processes against disposable PostgreSQL, native ECS and separate OS sessions."""
import json
import os
from pathlib import Path
import secrets
import socket
import socketserver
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
                    reply['result'] = {'capabilities': {'ship.workshop': 1, 'ship.dispatch': 1},
                                       'context': {'profile': profile, 'account': {'state': 'signed_in', 'player_id': player}}}
                elif authenticated and method in ('workshop.manifest', 'workshop.berth', 'workshop.freight',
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
            run_ship(api, desktop, 'load', tmp_path / 'pc')
            manifest = api.get(path, headers=other).json()
            lot = manifest['active']
            assert lot['stage'] == 2
            destination = int(lot['dest'].split('-')[1])
            order = dict(lot=lot['id'], action='deliver', site=destination, fee=lot['fee'],
                         attempt=lot['attempt'], revision=manifest['berth']['revision'])
            assert api.post(path+'/freight', headers=other, json=order).status_code == 409
            # A claimed landing without a corresponding departure and course cannot change custody.
            assert api.post(path+'/berth', headers=other, json=dict(action='dock',site=destination,revision=0)).status_code == 409
            run_ship(api, handheld, 'deliver', tmp_path / 'handheld')
            paid = api.get(path, headers=auth).json()
            assert paid['active'] is None and paid['balance'] == lot['fee'] and paid['berth']['port'] == destination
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
        pilot = login(account)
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
            universe.process.kill()
            universe.process.wait(timeout=10)
            universe.start()
            wait_for(universe.process, lambda: universe.request('health'))
            assert api.get(path, headers=headers).json()['berth'] == plotted
            assert api.get(path, headers=second).json()['berth']['revision'] == 0
            response = api.post(path+'/berth', headers=second, json=dict(action='dock',site=2,revision=2,player_id=str(pilot['player_id'])))
            assert response.status_code == 422
    finally:
        universe.stop()
