#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""End-to-end desktop package rehearsal against ephemeral loopback TLS and keys."""
import argparse
import hashlib
import http.server
import json
import os
from pathlib import Path
import ssl
import subprocess
import tempfile
import threading
import time

from integration import Handler, openssl, pack


class Rehearsal:
    def __init__(self, tmp, probe, source, build, wine):
        self.base = tmp
        self.wine = wine
        self.probe = probe
        self.source = source
        self.build = build
        self.target = "windows-x86_64" if wine else "linux-x86_64"
        self.release = tmp / self.target
        self.root = tmp / "Travel · Эгрегор"
        self.cert, self.pub = tmp / "tls.crt", tmp / "test.pub"
        self.mode = ""
        self.requests = []

    def winpath(self, path):
        return "Z:" + str(path).replace("/", "\\") if self.wine else str(path)

    def run(self, *steps):
        self.requests.clear()
        start = time.monotonic()
        runner = ["wine"] if self.wine else []
        runner += [str(self.probe), self.winpath(self.root), self.winpath(self.pub),
                   self.winpath(self.cert), self.origin, *steps]
        with (self.base / "reply.txt").open("wb") as stdout:
            subprocess.run(runner, stdout=stdout, timeout=600, check=True)
        replies = [json.loads(line) for line in (self.base / "reply.txt").read_bytes().splitlines()]
        assert len(replies) == len(steps), replies
        print(" / ".join(steps), f"{time.monotonic() - start:.1f}s",
              [(v["state"], v["installed"], v["code"]) for v in replies], len(self.requests), "requests",
              flush=True)
        return replies

    def exercise(self):
        offer, = self.run("check")
        assert offer["state"] == "Available" and offer["offered"] == self.build, offer
        assert not offer["playable"] and self.requests == ["index.json"]
        total = sum(f.stat().st_size for f in (self.release / "objects").iterdir())
        assert offer["download"] == total and offer["needed"] >= offer["total"] + total
        installed, = self.run("install")
        assert installed["state"] == "Ready" and installed["playable"], installed
        assert installed["installed"] == self.build
        assert sorted(self.requests) == sorted(["index.json"] + [
            "objects/" + p.name for p in (self.release / "objects").iterdir()])
        runtime = self.root / "runtime"
        slot = (runtime / "current").read_text()
        app = runtime / "versions" / slot / "app"
        for src in self.source.rglob("*"):
            if src.is_file():
                copy = app / src.relative_to(self.source)
                with src.open("rb") as original, copy.open("rb") as artifact:
                    assert hashlib.file_digest(original, "sha256").digest() == \
                        hashlib.file_digest(artifact, "sha256").digest(), src
        print("All staged files match the installation.", flush=True)
        self.mode = "offline"
        cached, = self.run("check")
        assert cached["state"] == "Offline" and cached["executable"] == installed["executable"], cached
        self.mode = ""
        with (app / "godot.pck").open("r+b") as content:
            original = content.read(pack.CHUNK)
            content.seek(10)
            content.write(bytes([original[10] ^ 1]))
        fixed, = self.run("repair")
        assert fixed["state"] == "Ready" and fixed["playable"], fixed
        assert self.requests == ["index.json", "objects/" + hashlib.sha256(original).hexdigest()]
        assert (runtime / "current").read_text() != slot
        assert app.exists()
        removed, = self.run("uninstall")
        assert removed["state"] == "Idle" and not runtime.exists(), removed

    def test(self):
        key = self.base / "test.key"
        openssl("genpkey", "-algorithm", "ED25519", "-out", key)
        openssl("pkey", "-in", key, "-pubout", "-out", self.pub)
        pack.build(self.source, self.release, self.build, key)
        key.unlink()
        self.envelope = (self.release / "index.json").read_bytes()
        tlskey = self.base / "tls.key"
        openssl("req", "-newkey", "rsa:2048", "-nodes", "-x509", "-days", "1",
                "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
                "-keyout", tlskey, "-out", self.cert)
        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler) as srv:
            srv.case = self
            srv.base = "/downloads/egregore/v1/" + self.target + "/"
            self.origin = f"https://127.0.0.1:{srv.server_port}{srv.base}"
            tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            tls.load_cert_chain(self.cert, tlskey)
            tlskey.unlink()
            srv.socket = tls.wrap_socket(srv.socket, server_side=True)
            thread = threading.Thread(target=srv.serve_forever, daemon=True)
            thread.start()
            try:
                self.exercise()
            finally:
                srv.shutdown()
                thread.join()
        print("REHEARSAL PASSED", self.target, self.build, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("probe", type=Path)
    parser.add_argument("payload", type=Path)
    parser.add_argument("--build", type=int, required=True)
    parser.add_argument("--wine", action="store_true")
    args = parser.parse_args()
    if args.wine and not os.environ.get("WINEPREFIX"):
        parser.error("Provide an isolated WINEPREFIX")
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as directory:
        Rehearsal(Path(directory), args.probe.resolve(strict=True), args.payload.resolve(strict=True),
                  args.build, args.wine).test()
