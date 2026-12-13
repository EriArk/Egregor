"""Follow a native ECS ship into port, including its Godot hull, scope and transponder."""
import json
import math
import os
from pathlib import Path
import socket
import subprocess
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen

from smoke import wait_for


def run(directory):
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    def api(path, body=None):
        payload = json.dumps(body).encode() if body is not None else None
        req = Request(f"http://127.0.0.1:{port}/api/{path}", data=payload,
                      headers={"Content-Type": "application/json"})
        with urlopen(req, timeout=4) as reply:
            return json.load(reply)
    env = dict(os.environ, DATA_DIR=os.environ["EGREGORE_SEED"], DATABASE_PATH=str(directory/"world.sqlite"),
               BIND_ADDR=f"127.0.0.1:{port}", WORLD_SPEED="1")
    native = subprocess.Popen([env["EGREGORE_BIN"]], env=env)
    client = None
    try:
        wait_for(native, lambda: api("health"))
        route = "traffic/Lantern%20Reach"
        points_path=Path(env["DATA_DIR"])/"flight-ports.json"
        if not points_path.exists():
            points_path=Path(__file__).parent/"native-server/src/flight-ports.json"
        anchors=json.loads(points_path.read_text())
        def approaching():
            return next((s for s in api(route)["ships"] if s["from"] != s["to"]
                         and s["from"] in anchors and s["to"] in anchors and s["progress"]>0
                         and 160 < (1-s["progress"])*math.dist(anchors[s["from"]]["point"],anchors[s["to"]]["point"]) < 1000), None)
        # Freeze the real tick loop once the hull is in sensor range, allowing for Godot startup.
        for _ in range(6):
            vessel = wait_for(native, approaching)
            api("sim/pause", {})
            wait_for(native, lambda: not api("health")["running"])
            candidate = approaching()
            if candidate and candidate["id"] == vessel["id"]:
                break
            api("sim/resume", {})
        else:
            raise AssertionError("Could not pause during approach")
        ports = api(route)["ports"]
        assert "port-0" in ports and "port-2" not in ports, ports
        for name, report in ports.items():
            if name.startswith("gate-"):
                assert name.startswith("gate-0-"), name
            else:
                assert anchors[name]["sector"] == "Lantern Reach"
            assert set(report) == {"capacity", "occupied", "waiting", "short", "interrupted"}
            assert min(report[k] for k in ("capacity", "occupied", "waiting")) >= 0
            assert isinstance(report["short"], list) and isinstance(report["interrupted"], bool)
        marker = directory/"approach"
        env.update(OCTOFOX_EGREGORE_PORT=str(port), TRAFFIC_SHIP=candidate["id"],
                   TRAFFIC_TO=candidate["to"], TRAFFIC_READY=str(marker), XDG_DATA_HOME=str(directory/"profile"))
        env.pop("TRAINEROS_SDK_ENDPOINT", None)
        client = subprocess.Popen([env["GODOT_BIN"], "--headless", "--path", env["SHIP_PROJECT"],
                                   "--script", "res://tests/regional_traffic.gd"], env=env)
        wait_for(client, marker.exists, timeout=90)
        # A dock visit can be shorter than a network poll. Keep its first tick visible.
        for _ in range(700):
            before = api("health")["tick"]
            api("sim/step", {"ticks":1})
            wait_for(native, lambda: api("health")["tick"] > before)
            port_row = next((s for s in api(route)["ships"] if s["id"] == candidate["id"]), {})
            if port_row.get("docked") and port_row["from"] == candidate["to"]:
                break
        else:
            raise AssertionError("Native ship never docked")
        if client.wait(timeout=70):
            raise AssertionError("Godot traffic check failed")
    finally:
        if client and client.poll() is None:
            client.terminate()
            client.wait(timeout=10)
        native.terminate()
        native.wait(timeout=10)


if __name__ == "__main__":
    with TemporaryDirectory(prefix="octofox-traffic-") as scratch:
        run(Path(scratch))
