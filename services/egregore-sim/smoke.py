"""Exercise a disposable native universe, including real NPC contracts and restart."""
import argparse
import json
import os
from pathlib import Path
import socket
import sqlite3
import subprocess
from tempfile import TemporaryDirectory
import time
from urllib.error import URLError
from urllib.request import urlopen


def wait_for(process, condition, timeout=45):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError(f"simulation exited with {process.returncode}")
        try:
            value = condition()
            if value:
                return value
        except (URLError, ConnectionError, TimeoutError):
            pass
        time.sleep(0.2)
    raise RuntimeError(f"timed out waiting for {condition.__name__}")


def run(binary, seed, directory):
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    db = directory / "world.sqlite"
    env = dict(os.environ, DATA_DIR=str(seed), DATABASE_PATH=str(db),
               BIND_ADDR=f"127.0.0.1:{port}", WORLD_SPEED="3")
    worlds = [json.loads(path.read_text()) for path in (seed / "worlds").glob("*.json")]
    expected_ports = {m["facility_id"] for w in worlds for m in w["markets"]}
    expected_ships = {s["name"] for w in worlds for s in w["ships"]}

    def api(name):
        with urlopen(f"http://127.0.0.1:{port}/api/{name}", timeout=3) as response:
            return json.load(response)

    def executed_orders():
        return [order for order in api("contracts")["data"]
                if order["status"] == "paid" and order["fulfiller_id"]
                and order["destination_location"] in expected_ports]

    world_seed = previous_tick = None
    for boot in range(2):
        process = subprocess.Popen([binary], env=env)
        try:
            health = wait_for(process, lambda: api("health"))
            if boot:
                assert health["world_seed"] == world_seed and health["tick"] >= previous_tick
            else:
                world_seed = health["world_seed"]
            wait_for(process, lambda: {m["facility_location"] for m in api("markets")["data"]} >= expected_ports)
            assert all(len(m["prices"]) >= 13 for m in api("markets")["data"])
            assert {s["name"] for s in api("ships")["data"]} >= expected_ships
            paid = wait_for(process, executed_orders)
            # The upstream persistence worker checkpoints periodically. Compare with
            # a committed DB tick so we test durable state rather than extrapolate it.
            wait_for(process, lambda: api("health")["tick"] >= (previous_tick or 0) + 96)
        finally:
            process.terminate()
            process.wait(timeout=10)
        with sqlite3.connect(db) as connection:
            assert connection.execute("pragma integrity_check").fetchone() == ("ok",)
            assert connection.execute("select count(*) from star_systems").fetchone()[0] == len(worlds)
            assert connection.execute("select count(*) from contracts").fetchone()[0] > 0
            row = connection.execute("select value from simulation_state where key='tick_counter'").fetchone()
            durable = json.loads(row[0])["current_tick"]
            assert durable > (previous_tick or 0)
            previous_tick = durable
        print(f"Boot {boot+1}: {len(expected_ports)} markets, {len(expected_ships)} original ships, "
              f"NPC settled {paid[0]['contract_type']}, saved cycle {previous_tick}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("seed", type=Path)
    args = parser.parse_args()
    with TemporaryDirectory(prefix="octofox-universe-") as scratch:
        run(args.binary.resolve(), args.seed.resolve(), Path(scratch))
