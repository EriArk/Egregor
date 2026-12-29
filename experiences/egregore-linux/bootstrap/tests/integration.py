#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Run the Linux engine probe against an isolated, signed, loopback-only HTTPS origin."""
import argparse
import base64
import hashlib
import http.server
import json
import os
from pathlib import Path
import shutil
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pack  # noqa: E402
import build  # noqa: E402
from test_pack import elf  # noqa: E402

BASE = "/downloads/egregore/v2/linux-x86_64/"
TARGET = pack.LINUX


def openssl(*args):
    subprocess.run(["openssl", *args], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, check=True)


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def handle(self):
        try:
            super().handle()
        except (BrokenPipeError, ConnectionResetError):
            # A paused client can close a keep-alive connection between requests.
            pass

    def do_GET(self):
        server = self.server
        case = server.case
        try:
            base = getattr(server, "base", BASE)
            if not self.path.startswith(base):
                return self.send_error(404)
            path = self.path[len(base):]
            case.requests.append(path)
            if case.mode == "offline":
                return self.send_error(503)
            if case.mode == "redirect":
                self.send_response(302)
                self.send_header("Location", base + "bad-redirect")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            if path == "index.json":
                if case.mode == "slow-index":
                    time.sleep(14)  # Beyond both desktop deadlines, within Armada's idle limit.
                elif case.mode == "stall":
                    time.sleep(34 if TARGET == pack.ARMADA else 14)
                data = case.envelope
            elif path.startswith("objects/") and len(path) == 72 and path[8:].isalnum():
                data = (case.release / path).read_bytes()
                if case.mode == "corrupt":
                    data = b"!" + data[1:]
                if case.mode == "oversized":
                    data += b"!"
                if case.mode == "pause" and len(data) < pack.CHUNK:
                    time.sleep(0.75)
                if case.mode == "break" and len(data) < pack.CHUNK:
                    return self.send_error(503)
            else:
                return self.send_error(404)
            self.send_response(200)
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
            pass  # Intentional cancellations close in-flight connections.


class Installer(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        cls.folder = d = Path(cls.tmp.name)
        cls.key, cls.pub = d / "test.key", d / "test.pub"
        cls.cert = d / "server.crt"
        openssl("genpkey", "-algorithm", "ED25519", "-out", cls.key)
        openssl("pkey", "-in", cls.key, "-pubout", "-out", cls.pub)
        openssl("req", "-newkey", "rsa:2048", "-nodes", "-x509", "-days", "1",
                "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
                "-keyout", d / "server.key", "-out", cls.cert)
        cls.src = src = d / "source"
        src.mkdir()
        for name in ("egregore", "godot"):
            if TARGET == pack.ARMADA:
                (src / name).write_bytes(elf(183))
            else:
                shutil.copy2("/bin/true", src / name)
        (src / "godot.pck").write_bytes(b"GDPC" + b"A" * (pack.CHUNK - 4) +
                                        b"B" * pack.CHUNK + b"C" * 512_000)
        (src / "LICENSE").write_text("Example test payload\n")
        records = src / "records"
        modules = records / "lib/python3.13/site-packages"
        modules.mkdir(parents=True)
        shutil.copy2(src / "godot", records / "python3")
        (records / "python3").chmod(0o755)
        for helper in (records / "secure-channel", records / "field_voice",
                       modules / "voice_audio", modules / "voice_presence"):
            helper.with_suffix(".pyc").write_bytes(b"fixture")
        (src / "licenses").mkdir()
        (src / "licenses/License notes.txt").write_bytes(b"")
        for n in range(40):
            (src / f"licenses/{n}.txt").write_bytes(bytes([n]) * 32768)
        cls.first = d / "first"
        cls.second = d / "second"
        pack.build(src, cls.first, 64, cls.key, TARGET)
        if TARGET == pack.ARMADA:
            cls.seed = d / "installer"
            cls.pin = build.offline_game(src, cls.seed, 64)
        with (src / "godot.pck").open("r+b") as f:
            f.seek(pack.CHUNK + 1024)
            f.write(b"changed")
        pack.build(src, cls.second, 65, cls.key, TARGET)
        cls.server = srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(cls.cert, d / "server.key")
        srv.socket = tls.wrap_socket(srv.socket, server_side=True)
        cls.origin = f"https://127.0.0.1:{srv.server_port}{BASE}"
        cls.thread = threading.Thread(target=srv.serve_forever, daemon=True)
        cls.thread.start()
        cls.addClassCleanup(srv.server_close)
        cls.addClassCleanup(srv.shutdown)

    def setUp(self):
        self.server.case = self
        self.mode = ""
        self.requests = []
        self.release = self.first
        self.envelope = (self.release / "index.json").read_bytes()
        self.root = self.folder / self.id().split(".")[-1] / "Выбор игры"
        self.runtime = self.root / "runtime"

    def signed(self, doc, key=None):
        raw = pack.encode(doc)
        sig = pack.sign(raw, key or self.key, self.folder)
        self.envelope = pack.encode(dict(payload=base64.b64encode(raw).decode("ascii"),
                                         signature=base64.b64encode(sig).decode("ascii")))

    def launch(self, *args):
        self.requests.clear()
        env = dict(os.environ, HOME=str(self.folder), XDG_DATA_HOME=str(self.folder / "data"),
                   XDG_CONFIG_HOME=str(self.folder / "config"), XDG_CACHE_HOME=str(self.folder / "cache"))
        result = subprocess.run([PROBE, self.root, self.pub, self.cert, self.origin, *args], env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=45)
        self.assertEqual(result.returncode, 0, (result.stdout, result.stderr))
        self.assertNotIn("runtime error:", result.stderr)
        self.assertNotIn("AddressSanitizer", result.stderr)
        if result.stderr:
            sys.stderr.write(result.stderr)
        return [json.loads(line) for line in result.stdout.splitlines()]

    def expect(self, command="install", state="Ready", code=""):
        result, = self.launch(command)
        self.assertEqual((result["state"], result["code"]), (state, code), result)
        return result

    def newer(self):
        self.release = self.second
        self.envelope = (self.release / "index.json").read_bytes()

    def test_desktop_key_rotation(self):
        if TARGET == pack.ARMADA:
            self.skipTest("Desktop migration")
        original = self.expect()
        slot = Path(original["directory"]).parent / "index.json"
        latest = self.runtime / "latest.json"
        previous = self.folder / "previous.key"
        openssl("genpkey", "-algorithm", "ED25519", "-out", previous)
        openssl("pkey", "-in", previous, "-pubout", "-out", self.root / "previous.pub")
        doc = json.loads(base64.b64decode(json.loads(self.envelope)["payload"]))
        self.mode = "offline"
        for build_number in (62, 63):
            self.signed(dict(doc, build=build_number), previous)
            latest.write_bytes(self.envelope)
            slot.write_bytes(self.envelope)
            local = self.expect("check", "Offline")
            self.assertTrue(local["playable"])
            self.assertEqual(local["installed"], build_number)

        old = self.envelope
        self.signed(doc, previous)
        slot.write_bytes(self.envelope)
        # A 64 signed with the retired key must not start, and the old
        # latest.json alone must not authorize repair.
        self.assertFalse(self.expect("check", "Error", "network")["playable"])
        slot.write_bytes(old)
        self.mode = ""
        for refused in (self.envelope, old):
            self.envelope = refused
            self.assertTrue(self.expect("repair", "Error", "signature")["playable"])
            self.assertEqual(self.requests, ["index.json"])
            self.assertEqual(latest.read_bytes(), old)
        self.signed(dict(doc, build=63))
        self.expect("check", "Error", "rollback")
        self.newer()
        updated = json.loads(base64.b64decode(json.loads(self.envelope)["payload"]))
        self.signed(dict(updated, build=64))
        offer = self.expect("check", "Available")
        self.assertEqual((offer["installed"], offer["offered"], offer["download"]), (63, 64, pack.CHUNK))
        self.assertEqual(self.expect("repair")["installed"], 64)
        self.assertEqual(len(self.requests), 2)
        self.assertEqual(slot.read_bytes(), old)
        self.mode = "offline"
        self.assertEqual(self.expect("check", "Offline")["installed"], 64)
        self.expect("uninstall", "Idle")
        self.assertFalse(self.runtime.exists())

    def test_install_current_restart_offline(self):
        checked, ok, current, busy = self.launch("check", "double", "check", "contender")
        self.assertEqual(checked["state"], "Available")
        self.assertFalse(checked["playable"])
        self.assertGreater(checked["needed"], checked["total"])
        self.assertEqual(checked["download"], sum(p.stat().st_size for p in (self.first / "objects").iterdir()))
        self.assertEqual(ok["state"], "Ready", ok)
        self.assertEqual(current["state"], "Current")
        self.assertEqual((current["installed"], current["offered"]), (64, 64))
        self.assertEqual(current["download"], 0)
        self.assertEqual(busy["code"], "busy")
        self.assertLess(len(self.requests), 10)  # No separate request per tiny dependency.
        self.assertEqual(self.requests.count("index.json"), 3)
        if TARGET == pack.LINUX:
            subprocess.run([current["executable"]], cwd=current["directory"], check=True)
        self.assertEqual((Path(current["directory"]) / "licenses/License notes.txt").read_bytes(), b"")
        self.assertTrue(Path(ok["executable"]).stat().st_mode & 0o100)
        self.mode = "offline"
        offline = self.expect("check", "Offline")
        self.assertEqual(offline["executable"], current["executable"])
        self.assertTrue(offline["playable"])
        self.assertEqual(self.requests, ["index.json"])

    def embed(self):
        if TARGET != pack.ARMADA:
            self.skipTest("Armada offline installer")
        shutil.copytree(self.seed, self.root / "launcher")
        (self.root / "test.pub").write_text(self.pin[0])
        (self.root / "test.sha").write_text(self.pin[1])
        return self.root / "launcher/offline"

    def test_embedded_install_resume_repair_then_signed_upgrade(self):
        self.embed()
        self.mode = "offline"
        self.assertEqual(self.expect("check", "Available")["download"], 0)
        self.assertFalse(self.expect("pause-write", "Paused")["playable"])
        self.assertFalse((self.runtime / "current").exists())
        ok = self.expect("repair")
        self.assertEqual(self.requests, [])
        self.assertTrue(ok["playable"])
        self.assertEqual(ok["installed"], 64)
        self.assertTrue(self.expect("check", "Offline")["playable"])
        pack_file = Path(ok["directory"]) / "godot.pck"
        pack_file.write_bytes(b"damaged")
        self.assertTrue(self.expect("repair")["playable"])
        self.assertEqual(self.requests, [])
        self.newer()
        self.mode = ""
        self.assertEqual(self.expect("check", "Available")["download"], pack.CHUNK)
        updated = self.expect("install")
        self.assertEqual(updated["installed"], 65)
        self.assertEqual(len(self.requests), 2)
        self.mode = "offline"
        self.assertEqual(self.expect("repair", "Offline")["installed"], 65)
        (Path(updated["directory"]) / "godot.pck").write_bytes(b"damaged")
        self.assertFalse(self.expect("repair", "Error", "network")["playable"])
        self.assertEqual(self.expect("uninstall", "Idle")["installed"], 0)

    def test_embedded_catalog_is_never_a_network_key(self):
        seed = self.embed()
        ok = self.expect("repair")
        self.envelope = (seed / "index.json").read_bytes()
        rejected = self.expect("check", "Error", "signature")
        self.assertEqual(rejected["directory"], ok["directory"])
        self.assertTrue(rejected["playable"])
        doc = json.loads(base64.b64decode(json.loads(self.envelope)["payload"]))
        self.signed(dict(doc, target=pack.LINUX))
        self.expect("check", "Error", "manifest")

    def test_replaced_bundle_or_pin_does_not_activate(self):
        seed = self.embed()
        block = next((seed / "objects").iterdir())
        original = block.read_bytes()
        block.write_bytes(b"!" + original[1:])
        self.expect("repair", "Error", "corrupt")
        self.assertEqual(self.requests, [])
        self.assertFalse((self.runtime / "current").exists())
        block.write_bytes(original)
        disk = seed / "index.json"
        signed = disk.read_bytes()
        disk.write_bytes(signed + b" ")
        self.expect("install", "Error", "corrupt")
        disk.write_bytes(signed)
        (self.root / "test.pub").write_bytes(self.pub.read_bytes())
        self.expect("install", "Error", "signature")
        self.assertFalse((self.runtime / "current").exists())
        (self.root / "test.pub").write_text(self.pin[0])
        self.assertTrue(self.expect("install")["playable"])

    def test_auto_start_repair_first_install_then_update(self):
        self.mode = "offline"
        self.assertFalse(self.expect("repair", "Error", "network")["playable"])
        self.mode = ""
        first = self.expect("repair")
        self.assertTrue(first["playable"])
        self.assertEqual(first["installed"], 64)
        self.assertEqual(self.expect("repair")["directory"], first["directory"])
        self.assertEqual(self.requests, ["index.json"])
        self.newer()
        upgraded = self.expect("repair")
        self.assertEqual(upgraded["installed"], 65)
        self.assertEqual(len(self.requests), 2)
        self.mode = "offline"
        self.assertTrue(self.expect("repair", "Offline")["playable"])

    def test_update_only_changed_block_and_rollback_protection(self):
        previous = self.expect()
        self.newer()
        check = self.expect("check", "Available")
        self.assertEqual(check["download"], pack.CHUNK)
        self.assertTrue(check["playable"])
        new = self.expect()
        self.assertEqual(new["installed"], 65)
        self.assertEqual(len(self.requests), 2, self.requests)
        self.assertTrue(Path(previous["executable"]).is_file())
        self.assertNotEqual(new["directory"], previous["directory"])
        for src in self.src.rglob("*"):
            if src.is_file():
                self.assertEqual(src.read_bytes(), (Path(new["directory"]) / src.relative_to(self.src)).read_bytes())
        self.envelope = (self.first / "index.json").read_bytes()
        refused = self.expect("install", "Error", "rollback")
        self.assertEqual(refused["directory"], new["directory"])
        self.assertTrue(refused["playable"])
        doc = json.loads(base64.b64decode(json.loads(self.envelope)["payload"]))
        doc["build"] = 65
        self.signed(doc)
        self.expect("repair", "Error", "rollback")
        self.assertEqual(self.requests, ["index.json"])

    def test_repair_one_corrupt_chunk(self):
        installed = self.expect()
        app = Path(installed["directory"])
        with (app / "godot.pck").open("r+b") as f:
            f.seek(pack.CHUNK + 128)
            f.write(b"bad")
        self.mode = "offline"
        self.assertFalse(self.expect("check", "Error", "network")["playable"])
        self.mode = ""
        check = self.expect("check", "Available")
        self.assertFalse(check["playable"])
        self.assertEqual(check["download"], pack.CHUNK)
        self.expect("repair")
        self.assertEqual(self.requests, ["index.json", "objects/" + hashlib.sha256(b"B" * pack.CHUNK).hexdigest()])

    def test_partial_download_resumes_after_process_restart(self):
        self.mode = "pause"
        self.expect("pause", "Paused")
        cached = {p.name for p in (self.runtime / "objects").iterdir()}
        self.assertTrue(cached)
        self.assertFalse((self.runtime / "current").exists())
        self.mode = ""
        self.expect()
        self.assertFalse(cached & {q[8:] for q in self.requests})
        self.assertEqual(list((self.runtime / "objects").iterdir()), [])

    def test_pause_during_assembly_preserves_previous(self):
        existing = self.expect()
        self.newer()
        paused = self.expect("pause-write", "Paused")
        self.assertEqual(paused["directory"], existing["directory"])
        self.assertEqual(paused["installed"], 64)
        self.assertTrue(paused["playable"])
        self.expect()
        self.assertEqual(self.requests, ["index.json"])

    def test_destroy_during_network_activity(self):
        self.mode = "pause"
        self.assertEqual(self.launch("close"), [])
        self.mode = ""
        self.expect()

    def test_bad_or_oversized_block_preserves_previous(self):
        current = self.expect()
        self.newer()
        for mode in ["corrupt", "oversized"]:
            self.mode = mode
            failed = self.expect("repair", "Error", "corrupt")
            self.assertEqual(failed["directory"], current["directory"])
            self.assertTrue(failed["playable"])
        self.mode = ""
        self.expect()

    def test_bad_indices_and_redirects(self):
        self.mode = "redirect"
        self.expect("check", "Error", "network")
        self.assertEqual(self.requests, ["index.json"])
        self.mode = ""
        env = json.loads(self.envelope)
        doc = json.loads(base64.b64decode(env["payload"]))
        self.envelope = pack.encode(dict(env, signature=base64.b64encode(bytes(64)).decode()))
        self.expect("install", "Error", "signature")
        for bad in ("../test", "/tmp/file", "a\\b", "C:/Windows/a", "LPT1.txt",
                    "dir/aux.exe", "con .txt", "nested/NUL", "nested/..", "a. ", "file:bad",
                    "lib/one.txt.", ".hidden", "egregore/child", "EGREGORE"):
            with self.subTest(path=bad):
                extra = dict(doc["files"][-1], name=bad)
                self.signed(dict(doc, files=doc["files"] + [extra]))
                self.expect("install", "Error", "manifest")
                self.assertEqual(self.requests, ["index.json"])
        for bad in (dict(target="windows-x86_64"), dict(app="other"), dict(files=[]),
                    dict(groups={"0" * 64: ["0" * 64, "1" * 64]})):
            self.signed(dict(doc, **bad))
            self.expect("install", "Error", "manifest")
        self.assertFalse((self.runtime / "current").exists())

    def test_links_and_preexisting_user_files(self):
        self.root.mkdir(parents=True)
        elsewhere = self.root / "untouched"
        elsewhere.mkdir()
        (elsewhere / "save").write_text("mine")
        self.runtime.symlink_to(elsewhere, target_is_directory=True)
        self.expect("install", "Error", "folder")
        self.runtime.unlink()
        self.runtime.mkdir()
        (self.runtime / "keep").write_text("mine")
        self.expect("install", "Error", "folder")
        self.assertEqual((self.runtime / "keep").read_text(), "mine")
        (self.runtime / "keep").unlink()
        installed = self.expect()
        app = Path(installed["directory"])
        (app / "godot.pck").unlink()
        (app / "godot.pck").symlink_to(elsewhere / "save")
        self.expect("check", "Error", "folder")
        self.expect("uninstall", "Error", "folder")
        self.assertEqual((elsewhere / "save").read_text(), "mine")

    def test_uninstall_only_managed_files(self):
        self.expect()
        own = self.root / "personal-save"
        own.write_text("mine")
        self.expect("uninstall", "Idle")
        self.assertFalse(self.runtime.exists())
        self.assertEqual(own.read_text(), "mine")

    def test_rollback_after_newer_catalog_seen(self):
        self.expect()
        self.newer()
        self.expect("check", "Available")
        self.envelope = (self.first / "index.json").read_bytes()
        self.assertTrue(self.expect("install", "Error", "rollback")["playable"])

    def test_interrupted_http_and_tampered_cache(self):
        self.mode = "pause"
        self.expect("pause", "Paused")
        partial = list((self.runtime / "objects").iterdir())
        self.assertTrue(partial)
        bad = partial[0]
        bad.write_bytes(b"tampered")
        self.mode = ""
        self.expect()
        self.assertIn("objects/" + bad.name, self.requests)

    def test_existing_cache_symlink(self):
        self.expect("check", "Available")
        elsewhere = self.root / "userdata"
        elsewhere.write_bytes(b"unchanged")
        sha = next((self.release / "objects").iterdir()).name
        (self.runtime / "objects" / sha).symlink_to(elsewhere)
        self.expect("install", "Error", "folder")
        self.assertEqual(elsewhere.read_bytes(), b"unchanged")

    def test_damaged_local_index_and_current_pointer(self):
        first = self.expect()
        root = Path(first["directory"])
        (root.parent / "index.json").write_bytes(b"damaged")
        self.assertFalse(self.expect("check", "Available")["playable"])
        self.assertEqual(self.expect("repair")["directory"], first["directory"])
        self.assertEqual(self.requests, ["index.json"])
        (self.runtime / "current").write_bytes(b"../not-an-id")
        self.assertFalse(self.expect("check", "Available")["playable"])
        self.assertEqual(self.expect("install")["directory"], first["directory"])
        self.assertEqual(self.requests, ["index.json"])
        self.expect("uninstall", "Idle")
        self.assertFalse(self.runtime.exists())

    def test_no_signing_key_or_transport_bypass(self):
        badpub = self.folder / "invalid.pub"
        badpub.write_text("broken")
        self.pub = badpub
        self.expect("check", "Error", "signature")
        self.assertEqual(self.requests, ["index.json"])
        self.cert = badpub
        self.expect("check", "Error", "network")
        self.assertEqual(self.requests, [])

    def test_network_break_retry(self):
        self.mode = "break"
        self.expect("install", "Error", "network")
        self.assertFalse((self.runtime / "current").exists())
        self.mode = ""
        self.expect("install")

    def test_armada_slow_index_without_installation(self):
        if TARGET != pack.ARMADA:
            self.skipTest("Armada cold connection")
        self.mode = "slow-index"
        self.assertEqual(self.expect("check", "Available")["offered"], 64)
        self.assertEqual(self.requests, ["index.json"])

    def test_timeout_without_installation(self):
        self.mode = "stall"
        self.expect("check", "Error", "timeout")
        self.assertEqual(self.requests, ["index.json"])

    def test_unknown_plugin_disables_play(self):
        installed = self.expect()
        plugin = Path(installed["directory"]) / "unknown.so"
        plugin.write_text("unrecognized")
        checked = self.expect("check", "Available")
        self.assertFalse(checked["playable"])
        self.assertEqual(checked["download"], 0)
        self.expect("repair")
        self.assertEqual(self.requests, ["index.json"])
        self.assertEqual(plugin.read_text(), "unrecognized")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("probe", type=Path)
    parser.add_argument("--armada", action="store_true")
    args, tests = parser.parse_known_args()
    if args.armada:
        TARGET = pack.ARMADA
        BASE = "/downloads/egregore/v1/armada-aarch64/"
    PROBE = args.probe.resolve(strict=True)
    unittest.main(argv=[sys.argv[0], *tests], verbosity=2)
