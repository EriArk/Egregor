# SPDX-License-Identifier: GPL-3.0-or-later
"""Opt-in real Godot / secure-channel / transient Postgres rehearsal.
The loopback adapter stands in for the shell's SDK socket and account binding.
"""
import json
import os
from pathlib import Path
import socketserver
import subprocess
import threading
import time

import pytest

from test_accounts import account, login
from trainer_backend.accounts.routes import wire
from trainer_backend.world_sessions import WorldVisit
from trainer_backend.world_sessions import update


class Host(socketserver.StreamRequestHandler):
    def handle(self):
        for line in self.rfile:
            message = json.loads(line)
            if message['method'] == 'hello':
                result = dict(capabilities={'world.visit': 1})
            else:
                assert message['method'] == 'world.visit'
                body = WorldVisit(**message['params'])
                result = wire(update(self.server.service, self.server.token, body))
            self.wfile.write((json.dumps(dict(id=message['id'], result=result))+'\n').encode())


@pytest.mark.parametrize("abrupt", [False, True])
def test_world_peers(account, tmp_path, abrupt):
    peers, hosts = [], []
    def wait_for(indices, word):
        until = time.monotonic()+35
        while True:
            logs = [(tmp_path/f'{i}.log').read_text() for i in indices]
            if all(word in log for log in logs):
                return logs
            assert time.monotonic()<until and all(peers[i].poll() is None for i in indices), logs
            time.sleep(.1)
    try:
        for i in range(3):
            account.provider.subject = str(910000+i)
            server = socketserver.ThreadingTCPServer(('127.0.0.1',0),Host)
            hosts.append(server)
            server.token = login(account)['access_token']
            server.service = account
            threading.Thread(target=server.serve_forever,daemon=True).start()
            endpoint = tmp_path/f'{i}.json'
            endpoint.write_text(json.dumps(dict(protocol=1,host='127.0.0.1',port=server.server_address[1],token='local')))
            env = dict(os.environ,TRAINEROS_SDK_ENDPOINT=str(endpoint),WORLD_SEAT=str(i),
                       TRAINEROS_ISLAND_NEARBY='127.0.0.1',WORLD_STOP=str(tmp_path/f'stop{i}'))
            with (tmp_path/f'{i}.log').open('w') as output:
                peers.append(subprocess.Popen([os.environ['GODOT'],'--headless','--max-fps','60',
                    '--path',str(Path(__file__).resolve().parents[3]/'experiences/ship-home'),
                    '--script','res://tests/world_peer.gd'],env=env,stdout=output,stderr=subprocess.STDOUT))
            if i==0:
                wait_for([0], 'Hosting')
        wait_for(range(3),'ALL_JOINED')
        if abrupt:
            peers[0].terminate()
            peers[0].wait(timeout=4)
        else:
            (tmp_path/'stop0').touch()
            assert peers[0].wait(timeout=4)==0
        logs = wait_for([1,2], 'TRANSFERRED')
        assert sum('TRANSFERRED true' in log for log in logs)==1
        for i in (1,2):
            (tmp_path/f'stop{i}').touch()
        assert all(p.wait(timeout=4)==0 for p in peers[1:])
        for i in range(3):
            data=(tmp_path/f'{i}.log').read_text()
            assert 'ERROR:' not in data and 'Unicode parsing error' not in data, data
    finally:
        for p in peers:
            if p.poll() is None:
                p.terminate()
                p.wait(timeout=5)
        for server in hosts:
            server.shutdown()
            server.server_close()


def test_region_clients(account, tmp_path):
    project = Path(__file__).resolve().parents[3]/'experiences/ship-home'
    run_scene(account, tmp_path, project, 'world_region', ['IN_FLIGHT','ON_FOOT'])


def test_crown_elements(account, tmp_path):
    project = Path(__file__).resolve().parents[3]/'experiences/ship-home'
    run_scene(account, tmp_path, project, 'world_elements',
              ['READY_CROWN', 'TRACE growth', 'TRACE pollen', 'TRACE cinders'])


def test_crown_bloom(account, tmp_path):
    project = Path(__file__).resolve().parents[3]/'experiences/ship-home'
    run_scene(account, tmp_path, project, 'world_bloom', ['READY_CROWN', 'BUD ', 'OPENED '])
    reports = [[line for line in (tmp_path/f'{i}.log').read_text().splitlines()
                if line.startswith('OPENED ')] for i in range(2)]
    assert len(reports[0]) == 1 and reports[0] == reports[1]


@pytest.mark.parametrize("venue", ["festival", "mika-island"])
def test_bazaar_clients(account, postgres, tmp_path, monkeypatch, venue):
    import psycopg
    from test_bazaar import prepared, create
    from trainer_backend.bazaar import policy
    monkeypatch.setattr(policy, 'PAYMENTS_AVAILABLE', True)
    shop, owner, _ = prepared(account, postgres)
    bid = create(shop, owner['access_token'])['bazaar']['id']
    with psycopg.connect(postgres[0]) as conn:
        conn.execute("INSERT INTO trainer_backend.bazaar_worlds VALUES (%s,%s)", (venue, bid))
    run_scene(account, tmp_path, Path(os.environ['BAZAAR_PROJECT']), 'world_square', ['SQUARE_CONNECTED'], island=venue == 'mika-island')


def test_crew_clients(account, tmp_path):
    from uuid import uuid4
    players = []
    for i in range(4):
        account.provider.subject = str(920000+i)
        players.append(login(account))
    def directory(i, action, **params):
        req = WorldVisit(visit=str(uuid4()), protocol=1, world='egregore.0', visibility='public',
                         signal=dict(kind='crew',subject=str(920000+i),action=action,**params))
        return update(account,players[i]['access_token'],req)
    for i in range(1,4):
        directory(0, 'invite', friend=str(920000+i))
        ticket=directory(i, 'list')['tickets'][0]['ticket']
        directory(i, 'accept', ticket=str(ticket))
    project = Path(__file__).resolve().parents[3]/'experiences/ship-home'
    run_scene(account,tmp_path,project,'world_crew',['CONTROL','HANDOVER','RETURNED'],players=players)


def run_scene(account, tmp_path, project, script, steps, island=False, players=None):
    peers, hosts = [], []
    try:
        for i in range(len(players) if players else 2):
            account.provider.subject = str(920000+i)
            player = players[i] if players else login(account)
            server = socketserver.ThreadingTCPServer(('127.0.0.1',0),Host)
            hosts.append(server)
            server.service, server.token = account, player['access_token']
            threading.Thread(target=server.serve_forever,daemon=True).start()
            endpoint = tmp_path/f'{i}.json'
            endpoint.write_text(json.dumps(dict(protocol=1,host='127.0.0.1',port=server.server_address[1],token='local')))
            env = dict(os.environ,TRAINEROS_SDK_ENDPOINT=str(tmp_path/'absent'),WORLD_SEAT=str(i),
                       WORLD_ENDPOINT=str(endpoint), WORLD_PLAYER=str(player['player_id']),
                       XDG_DATA_HOME=str(tmp_path/f'data-{i}'), WORLD_LAND=str(tmp_path/'surface'),
                       TRAINEROS_ISLAND_NEARBY='127.0.0.1',WORLD_STOP=str(tmp_path/'stop'))
            with (tmp_path/f'{i}.log').open('w') as output:
                peers.append(subprocess.Popen([os.environ['GODOT'],'--headless','--max-fps','45',
                    '--path',str(project),'--script',f'res://tests/{script}.gd',
                    *(['--', '--world=island'] if island else [])],env=env,
                    stdout=output,stderr=subprocess.STDOUT))
            if not i:
                time.sleep(2)
        for step in steps:
            until=time.monotonic()+(95 if players else 40)
            while True:
                logs=[(tmp_path/f'{i}.log').read_text() for i in range(len(peers))]
                if all(step in log for log in logs):
                    break
                assert time.monotonic()<until and all(p.poll() is None for p in peers), [s[:1800] for s in logs]
                time.sleep(.15)
            (tmp_path/'surface').touch()
        (tmp_path/'stop').touch()
        for i,p in enumerate(peers):
            result=p.wait(timeout=10)
            log=(tmp_path/f'{i}.log').read_text()
            assert result==0 and 'SOLO' in log and 'ERROR:' not in log and 'Unicode parsing error' not in log, log[:1800]
    finally:
        for p in peers:
            if p.poll() is None:
                p.terminate()
                p.wait(timeout=5)
        for server in hosts:
            server.shutdown()
            server.server_close()
