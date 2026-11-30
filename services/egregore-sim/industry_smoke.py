"""Move one real shipment through two station recipes and the next port's freight board."""
import argparse
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen

from smoke import wait_for


def exercise(binary, seed, directory):
    # Keep the exported recipes, port coordinates and lanes. Control only initial
    # stock and traffic so unrelated consumers cannot buy the test shipment.
    data = directory / 'seed'
    (data / 'worlds').mkdir(parents=True)
    for name in ('factions.json', 'flight-ports.json', 'production-lines.json'):
        shutil.copyfile(seed / name, data / name)
    world = json.loads((seed / 'worlds/region-0.json').read_text())
    stocks = {'port-1': {'food': 60}, 'port-0': {'medical': 10}, 'port-15': {'food': 10}}
    world['ships'] = []
    world['populations'] = []
    world['facilities'] = [f for f in world['facilities'] if f['location'] in stocks]
    for f in world['facilities']:
        f.update(type='station', reserves={'food': 500, 'fuel': 500, 'tools': 500})
    world['travel_routes'] = [r for r in world['travel_routes'] if r['from'] in stocks and r['to'] in stocks]
    world['markets'] = [m for m in world['markets'] if m['facility_id'] in stocks]
    for m in world['markets']:
        m.update(supply=stocks[m['facility_id']], demand={}, consumption={}, production={})
    (data / 'worlds/region-0.json').write_text(json.dumps(world))
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    env = dict(os.environ, DATA_DIR=str(data), DATABASE_PATH=str(directory / 'world.sqlite'),
               BIND_ADDR=f'127.0.0.1:{port}', WORLD_SPEED='8')
    env.pop('OCTOFOX_EGREGORE_BRIDGE_KEY', None)
    key = secrets.token_hex(32)
    def api(route, payload=None):
        req = Request(f'http://127.0.0.1:{port}/api/{route}',
                      data=json.dumps(payload).encode() if payload is not None else None,
                      headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
        with urlopen(req, timeout=6) as res:
            return json.load(res)
    def board(site):
        return api(f'captain/freight?site={site}')
    def advance():
        start = api('health')['tick']
        api('sim/step', {'ticks': 8})
        wait_for(proc, lambda: api('health')['tick'] >= start + 8)
    def deliver(source, dest, good):
        for _ in range(30):
            quote = next((o for o in board(dest)['offers'] if o['source'] == f'port-{source}'
                          and o['dest'] == f'port-{dest}' and o['good'] == good), None)
            if quote:
                observer = next(i for i in (0, 1, 15) if i not in (source, dest))
                remote = board(observer)
                lead = next(x for x in remote['nearby'] if x['id'] == quote['id'])
                assert lead['pickup_seconds'] > 0 and lead['fee'] == quote['fee']
                assert all(x['id'] != quote['id'] for x in remote['offers'])
                for action, site in [('reserve', source), ('load', source), ('deliver', dest)]:
                    api('captain/freight', dict(action=action, site=site, lot=quote['id'],
                        attempt=quote['attempt'], fee=quote['fee']))
                assert all(x['id'] != quote['id'] for x in board(observer).get('nearby', []))
                return quote
            advance()
        raise AssertionError(f'Missing {source} → {dest} order for {good}: {board(dest)}')
    proc = subprocess.Popen([binary], env=env, stdout=subprocess.DEVNULL)
    try:
        wait_for(proc, lambda: api('health'))
        api('sim/pause', {})
        wait_for(proc, lambda: not api('health')['running'])
        initial = board(0)['industry']
        assert initial['stock'] == 0 and initial['state'] == 'awaiting', initial
        food = deliver(1, 0, 'food')
        loaded = board(0)['industry']
        assert loaded['state'] == 'ready' and loaded['stock'] == 0 and food['units'] >= 2, loaded
        components = deliver(0, 15, 'components')
        assert 0 < components['units'] <= 4 and board(15)['industry']['state'] == 'ready'
        for _ in range(25):
            advance()
            if board(15)['industry']['stock'] > 0:
                break
        lab = board(15)['industry']
        assert lab['stock'] == 4, lab
        print('PASS: delivered food → shipyard batch → warehouse contract → biostation culture samples')
    finally:
        proc.terminate()
        proc.wait(timeout=10)


if __name__ == '__main__':
    args = argparse.ArgumentParser()
    args.add_argument('binary', type=Path)
    args.add_argument('seed', type=Path)
    options = args.parse_args()
    with TemporaryDirectory(prefix='octofox-industry-') as tmp:
        exercise(options.binary.resolve(), options.seed.resolve(), Path(tmp))
