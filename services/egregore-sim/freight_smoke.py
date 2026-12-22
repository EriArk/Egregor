"""Verify real shared freight against the tick loop, including lost replies and abrupt stops."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import secrets
import socket
import sqlite3
import subprocess
import tempfile
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from smoke import wait_for


def exercise(binary, seed, directory):
    db = directory / "world.sqlite"
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    base = f"http://127.0.0.1:{port}/api/"
    owners = [secrets.token_hex(32), secrets.token_hex(32)]

    def api(route, payload=None, owner=None):
        headers = {"Content-Type": "application/json"}
        if owner:
            headers["Authorization"] = "Bearer " + owner
        req = Request(base + route, headers=headers, data=json.dumps(payload).encode() if payload is not None else None)
        try:
            with urlopen(req, timeout=8) as response:
                return response.status, json.load(response)
        except HTTPError as error:
            return error.code, json.load(error)

    def launch():
        return subprocess.Popen([binary], env=dict(os.environ, BIND_ADDR=f"127.0.0.1:{port}",
                                DATABASE_PATH=str(db), DATA_DIR=str(seed), WORLD_SPEED="2"))

    def pause(process):
        assert api("sim/pause", {})[0] == 200
        wait_for(process, lambda: not api("health")[1]["running"])
        tick = api("health")[1]["tick"]
        advance = 16 - tick % 16
        assert api("sim/step", {"ticks":advance})[0] == 200
        wait_for(process, lambda: api("health")[1]["tick"] == tick + advance)
        api("captain/freight?site=0", owner=owners[0])  # tick-thread barrier after snapshot publication

    def live_stock(location, good):
        market = next(m for m in api("markets")[1]["data"] if m["facility_location"] == location)
        return market["supply"].get(good, 0)

    def move(owner, action, site, lot):
        return api("captain/freight", dict(action=action, lot=lot["id"], site=site, fee=lot["fee"], attempt=lot.get("attempt",0)), owner)

    def manifest(owner):
        return api("captain/freight", owner=owner)[1]

    def persisted(lot):
        with sqlite3.connect(db) as conn:
            record = conn.execute("SELECT stage,supplier_value,fee FROM captain_freight WHERE lot=?", (lot["id"],)).fetchone()
            def stock(site):
                return json.loads(conn.execute("SELECT supply FROM markets WHERE facility_location=?", (lot[site],)).fetchone()[0]).get(lot["good"], 0)
            seller = conn.execute("SELECT credits FROM facilities WHERE location_name=?", (lot["source"],)).fetchone()[0]
            return record, stock("source"), stock("dest"), seller

    process = launch()
    try:
        wait_for(process, lambda: api("health")[0] == 200)
        assert api("captain/freight")[0] == 401
        def npc_won():
            return next((c for c in api("contracts")[1]["data"] if c["contract_type"] == "delivery"
                         and (c.get("fulfiller_id") or "").startswith("ship-")), None)
        npc = wait_for(process, npc_won)
        pause(process)
        npc_site = int(npc["source_location"].split("-")[1])
        assert move(owners[0], "reserve", npc_site, dict(id=npc["id"], fee=0))[0] == 409
        # A second, still-open order comes from the same board as the NPC's.
        contacts = {int(m["facility_location"].split("-")[1]) for m in api("markets")[1]["data"]}
        lot = next(lot for site in sorted(contacts) for lot in api(f"captain/freight?site={site}", owner=owners[0])[1]["offers"] if "ship" not in lot)
        src, dst = [int(lot[key].split("-")[1]) for key in ("source", "dest")]
        assert move(owners[0], "reserve", src, dict(lot, fee=lot["fee"]+1))[0] == 409
        initial_stock = live_stock(lot["source"], lot["good"])
        reply = move(owners[0], "reserve", src, lot)
        assert reply[0] == 200, reply
        assert persisted(lot)[1] == initial_stock - lot["units"]
        reply = move(owners[0], "release", src, lot)
        assert reply[0] == 200, reply
        assert persisted(lot)[1] == initial_stock
        assert move(owners[0], "reserve", src, lot)[0] == 409
        old = lot
        lot = next(o for o in api(f"captain/freight?site={src}", owner=owners[0])[1]["offers"] if o["id"] == old["id"])
        with ThreadPoolExecutor(max_workers=2) as executor:
            results = list(executor.map(lambda owner: move(owner, "reserve", src, lot)[0], owners))
        assert sorted(results) == [200,409], results
        owner = owners[results.index(200)]
        assert move(owners[0], "release", src, old)[1]["replayed"]
        assert move(owner, "reserve", src, lot)[1]["replayed"]
        assert move(owner, "load", dst, lot)[0] == 409
        assert move(owner, "deliver", dst, lot)[0] == 409
        assert move(owner, "load", src, lot)[0] == 200
        assert move(owner, "load", src, lot)[1]["replayed"]
        assert move(owner, "deliver", src, lot)[0] == 409
        process.kill();process.wait(timeout=8)
        process = launch()
        wait_for(process, lambda: api("health")[0] == 200)
        pause(process)
        assert manifest(owner)["active"]["stage"] == 2
        assert manifest(owners[1-results.index(200)])["active"] is None
        # At a paused tick the durable checkpoint can lag live markets. First
        # delivery checkpoints those markets, then applies the physical transfer.
        initial_dest = live_stock(lot["dest"],lot["good"])
        seller = next(f["credits"] for f in api("facilities")[1]["data"] if f["location"] == lot["source"])
        assert move(owner, "deliver", dst, lot)[0] == 200
        recorded = persisted(lot)
        assert recorded[0][0] == 3 and recorded[0][2] == lot["fee"]
        assert abs(recorded[2] - initial_dest - lot["units"]) < 0.001
        assert recorded[3] == seller + recorded[0][1] and manifest(owner)["balance"] == lot["fee"]
        assert move(owner, "deliver", dst, lot)[1]["replayed"] and persisted(lot) == recorded
        process.kill();process.wait(timeout=8)
        process = launch()
        wait_for(process, lambda: api("health")[0] == 200)
        assert move(owner, "deliver", dst, lot)[1]["replayed"]
        assert manifest(owner) == dict(active=None, service=None, balance=lot["fee"], offers=[])
        print(f"PASS: NPC won {npc['id']}; one of two captains won {lot['id']}; custody and one payout survived two abrupt restarts.")
    finally:
        if process.poll() is None:
            process.terminate();process.wait(timeout=10)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("seed", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="octofox-freight-") as scratch:
        exercise(args.binary.resolve(), args.seed.resolve(), Path(scratch))
