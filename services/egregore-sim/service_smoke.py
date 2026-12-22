"""Two standalone captains compete for a native convoy. Camping at arrival earns nothing."""

import json
import os
import secrets
import socket
import sqlite3
import subprocess
import time
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from smoke import wait_for


def run(directory):
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    db = directory / 'region.sqlite'
    env = dict(
        os.environ,
        DATABASE_PATH=str(db),
        DATA_DIR=os.environ['EGREGORE_SEED'],
        BIND_ADDR=f'127.0.0.1:{port}',
        WORLD_SPEED='2',
    )
    env.pop('OCTOFOX_EGREGORE_BRIDGE_KEY', None)
    process = subprocess.Popen([env['EGREGORE_BIN']], env=env)
    first, second = secrets.token_hex(32), secrets.token_hex(32)

    def request(route, args=None, token=first, status=200):
        req = Request(
            f'http://127.0.0.1:{port}/api/' + route,
            headers={
                'Authorization': 'Bearer ' + token,
                'Content-Type': 'application/json',
            },
            data=json.dumps(args).encode() if args is not None else None,
        )
        try:
            with urlopen(req, timeout=5) as response:
                assert status == response.status
                return json.load(response)
        except HTTPError as err:
            if err.code != status:
                raise
            return json.load(err)

    try:
        wait_for(process, lambda: request('health'))

        def candidate():
            return next(
                (
                    s
                    for s in request('traffic/Lantern%20Reach')['ships']
                    if s['service_signal'] == 'escort'
                    and s['to'] in ('port-0', 'port-15')
                ),
                None,
            )

        for _ in range(6):
            wait_for(process, candidate, 90)
            request('sim/pause', {})
            wait_for(process, lambda: not request('health')['running'])
            ship = candidate()
            if ship:
                break
            request('sim/resume', {})
        assert ship
        q = request('captain/hail', {'ship': ship['id']})['service']
        anchors = json.loads(
            (Path(__file__).parent / 'native-server/src/flight-ports.json').read_text()
        )
        a, b = anchors[ship['from']], anchors[ship['to']]
        fix = {
            'sector': a['sector'],
            'position': [
                x + (y - x) * ship['progress'] for x, y in zip(a['point'], b['point'])
            ],
        }
        order = dict(
            action='accept',
            ship=ship['id'],
            origin=q['origin'],
            leg=q['leg'],
            kind='escort',
            fix=fix,
        )

        def funds():
            with sqlite3.connect(db) as conn:
                return conn.execute(
                    'SELECT credits FROM ships WHERE name=?', (ship['name'],)
                ).fetchone()[0]

        request(
            'captain/service',
            {**order, 'fix': {'sector': 'Prism Shoal', 'position': fix['position']}},
            status=409,
        )
        job = request('captain/service', order)
        held = funds()
        assert request('captain/service', order)['id'] == job['id']
        request('captain/service', order, second, status=409)
        request(
            'captain/service',
            {**order, 'action': 'cancel', 'job': job['id']},
            second,
            status=409,
        )
        cancelled = request(
            'captain/service', {**order, 'action': 'cancel', 'job': job['id']}
        )
        assert cancelled['status'] == 'cancelled' and funds() == held + q['fee']
        assert request('captain/service', order)['status'] == 'cancelled'
        second_job = request('captain/service', order, second)
        assert second_job['id'] != job['id'] and funds() == held
        request('sim/resume', {})
        end = time.monotonic() + 240
        while time.monotonic() < end:
            report = request('captain/freight', token=second)
            if report['service']['status'] != 'active':
                break
            request(
                'captain/service',
                {
                    **order,
                    'action': 'position',
                    'job': second_job['id'],
                    'fix': {'sector': a['sector'], 'position': b['point']},
                },
                second,
            )
            time.sleep(1)
        assert report['service']['status'] == 'lost' and report['balance'] == 0, report[
            'service'
        ]
        print(
            'PASS: wrong sector and duplicate claims rejected, cancellation refunded escrow; waiting at destination earned zero.'
        )
    finally:
        process.terminate()
        process.wait(timeout=10)


if __name__ == '__main__':
    with TemporaryDirectory(prefix='octofox-escort-') as scratch:
        run(Path(scratch))
