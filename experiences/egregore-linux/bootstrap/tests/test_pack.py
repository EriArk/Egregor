#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Local manifest tests. No production key, game or network is needed."""
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pack  # noqa: E402
import build  # noqa: E402


def elf(machine):
    header = bytearray(64)
    header[:6] = b"\x7fELF\x02\x01"
    struct.pack_into("<H", header, 18, machine)
    return bytes(header)


class Packer(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.game = self.root / "payload"
        self.game.mkdir()
        self.store = self.root / "objects"
        self.store.mkdir()
        for binary in ("egregore", "godot"):
            (self.game / binary).write_bytes(elf(62))
        (self.game / "godot.pck").write_bytes(b"GDPC" + b"x" * pack.CHUNK)
        (self.game / "LICENSE").write_text("License\n")

    def test_release_keys_are_distinct(self):
        keys = [build.verification_key(name) for name in
                ("desktop.pub", "desktop-linux-v2.pub", "desktop-windows-v2.pub", "armada.pub")]
        self.assertEqual(len(set(keys)), len(keys))

    def test_armada_network_launcher_archive(self):
        import tarfile
        with tempfile.TemporaryDirectory() as path:
            directory = Path(path)
            folder = directory / 'launcher'
            folder.mkdir()
            program = folder / 'Install Egregore'
            program.write_bytes(b'launcher')
            (folder / 'launcher.files').write_text('inventory')
            a, b = directory / 'first.tar.gz', directory / 'second.tar.gz'
            build.armada_launcher_archive(folder, a)
            os.utime(program, (1790000000, 1790000000))
            build.armada_launcher_archive(folder, b)
            self.assertEqual(a.read_bytes(), b.read_bytes())
            with tarfile.open(a) as archive:
                self.assertEqual(archive.getnames(), ['Egregore', 'Egregore/Install Egregore',
                                                      'Egregore/launcher.files'])
                self.assertEqual(archive.getmember('Egregore/Install Egregore').mode, 0o755)
                self.assertEqual(archive.getmember('Egregore/launcher.files').mode, 0o644)

    def test_armada_runtime_rejects_absent_linked_or_desktop_library(self):
        source = self.root/'openssl'
        source.mkdir()
        crypto = source/'libcrypto.so.3'
        for invalid in ('missing', 'link', 'desktop'):
            if invalid == 'link':
                crypto.symlink_to(self.game/'egregore')
            elif invalid == 'desktop':
                crypto.unlink()
                crypto.write_bytes(elf(62))
            folder = self.root/invalid
            folder.mkdir()
            with self.assertRaises(ValueError):
                build.armada_runtime(folder, source)
            self.assertFalse((folder/'lib'/crypto.name).exists())

    def test_paths(self):
        for path in ("docs/Examples (EN).txt", "records/lib/_name+0.0@0.js", "lib/libtest.so.2"):
            pack.validate_name(path)
        for path in ("", "/tmp", "C:\\Windows", "a\\..\\b", "a/../../b", "a//b", "NUL",
                     "aux.bin", "com9.cmd", "a/PRN .txt", "CON", "dir/LpT2.zip", ".env",
                     "name. ", "trailing.", "file:stream", ".test", "a/b\n", "a" * 129,
                     "x~1", "a/$directory", "a/" * 16 + "name"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                pack.validate_name(path)

    def test_project_code_and_keys_never_shipped(self):
        for path in ("script.gd", "scene.tscn", "script.cpp", "test.py", "project.godot",
                     "records/field_voice.py", "records/packages/voice_audio.py",
                     "records/packages/autobahn/nvx/test.c", "egregore-launcher.exe", "file.key"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                pack.validate_file(path)
        for prefix in ("records/lib/python3.13/site-packages", "records/packages"):
            for ext in ("_utf8validator.c", "_xormasker.c"):
                pack.validate_file(prefix + "/autobahn/nvx/" + ext)
        (self.game / "example.pem").write_text("-----BEGIN PRIVATE KEY-----\n")
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62)

    def test_link_and_case_collision(self):
        bad = self.game / "fake"
        bad.symlink_to(self.store, target_is_directory=True)
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62)
        bad.unlink()
        (self.game / "A").mkdir()
        (self.game / "a").mkdir()
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62)

    def test_mismatched_platforms_and_old_version(self):
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 61)
        shutil.copyfile(self.game / "egregore", self.game / "egregore.exe")
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62)
        (self.game / "egregore").unlink()
        (self.game / "godot").rename(self.game / "godot.exe")
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62)
        for name in ("egregore.exe", "godot.exe"):
            header = bytearray(128)
            header[0:2] = b"MZ"
            struct.pack_into("<I", header, 60, 64)
            header[64:70] = b"PE\0\0\x64\x86"
            (self.game / name).write_bytes(header)
        doc, _, _ = pack.package(self.game, self.store, 62)
        self.assertEqual(doc["target"], "windows-x86_64")
        self.assertEqual(doc, pack.package(self.game, None, 62, target="windows-x86_64")[0])
        with self.assertRaises(ValueError):
            pack.package(self.game, None, 62, target="armada-aarch64")
        self.assertEqual(sum(file["role"] == "entry" for file in doc["files"]), 1)

    def test_linux_targets_must_match_both_executables(self):
        for host in (62, 183):
            for player in (62, 183):
                (self.game / "egregore").write_bytes(elf(host))
                (self.game / "godot").write_bytes(elf(player))
                for target in (None, "linux-x86_64", "armada-aarch64", "linux-aarch64", "windows-x86_64"):
                    with self.subTest(host=host, player=player, target=target):
                        expected = {None: 62, "linux-x86_64": 62, "armada-aarch64": 183}.get(target)
                        if host == player == expected:
                            doc, _, _ = pack.package(self.game, None, 62, target=target)
                            self.assertEqual(doc["target"], target or "linux-x86_64")
                        else:
                            with self.assertRaises(ValueError):
                                pack.package(self.game, None, 62, target=target)

    def test_armada_rejects_mixed_runtimes_and_sources(self):
        for name in ("egregore", "godot"):
            (self.game / name).write_bytes(elf(183))
        for name, data in (("lib/plugin.so", elf(62)), ("plugins/foreign", b"MZ" + bytes(64)),
                           ("lib/wrong-class", b"\x7fELF\x01" + elf(183)[5:]),
                           ("godot.exe", elf(183)), ("records/python3", elf(183)),
                           ("records/packages/example.py", b""), ("voice/fluxer-voice.py", b""),
                           ("scripts/example.gd", b"")):
            with self.subTest(name=name):
                path = self.game / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
                with self.assertRaises(ValueError):
                    pack.package(self.game, None, 62, target="armada-aarch64")
                path.unlink()

    def test_armada_cli_signs_target_and_roles(self):
        for name in ("egregore", "godot"):
            (self.game / name).write_bytes(elf(183))
        with self.assertRaisesRegex(ValueError, "Incomplete multiplayer runtime"):
            pack.package(self.game, None, 65, target=pack.ARMADA)
        cmd = [sys.executable, "-B", pack.__file__, "--target", "armada-aarch64", "--build", "63", self.game]
        check = subprocess.check_output([*cmd, "--check"], text=True)
        self.assertIn("armada-aarch64 build 63", check)
        key, pub = self.root / "test.key", self.root / "test.pub"
        subprocess.run(["openssl", "genpkey", "-algorithm", "ED25519", "-out", key], check=True)
        subprocess.run(["openssl", "pkey", "-in", key, "-pubout", "-out", pub], check=True)
        output = self.root / "channel"
        subprocess.run([*cmd, output, "--signing-key", key], check=True, stdout=subprocess.PIPE)
        envelope = json.loads((output / "index.json").read_bytes())
        payload, signature = self.root / "manifest", self.root / "signature"
        payload.write_bytes(base64.b64decode(envelope["payload"], validate=True))
        signature.write_bytes(base64.b64decode(envelope["signature"], validate=True))
        subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", pub, "-rawin",
                        "-in", payload, "-sigfile", signature], check=True, stdout=subprocess.PIPE)
        doc = json.loads(payload.read_bytes())
        self.assertEqual((doc["app"], doc["format"], doc["target"], doc["build"]),
                         ("art.abysstail.Egregore", "egregore-desktop-v1", "armada-aarch64", 63))
        self.assertEqual({f["name"]: f["role"] for f in doc["files"]},
                         {"egregore": "entry", "godot": "runtime", "godot.pck": "data", "LICENSE": "notice"})

    def test_signed_armada_bundle(self):
        for name in ("egregore", "godot"):
            (self.game / name).write_bytes(elf(183))
        key, pub = self.root / "test.key", self.root / "test.pub"
        subprocess.run(["openssl", "genpkey", "-algorithm", "ED25519", "-out", key], check=True)
        subprocess.run(["openssl", "pkey", "-in", key, "-pubout", "-out", pub], check=True)
        channel = self.root / "channel"
        pack.build(self.game, channel, 64, key, pack.ARMADA)
        index = channel / "index.json"
        offline = self.root / "offline"
        build.signed_bundle(self.game, offline, 64, index, pub)
        files = lambda root: {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
        self.assertEqual(files(channel), files(offline))
        rejected = self.root / "rejected"
        with self.assertRaises(ValueError):
            build.signed_bundle(self.game, rejected, 65, index, pub)
        with self.assertRaises(subprocess.CalledProcessError):
            build.signed_bundle(self.game, rejected, 64, index, build.here / "armada.pub")
        (self.game / "LICENSE").write_text("changed")
        with self.assertRaises(ValueError):
            build.signed_bundle(self.game, rejected, 64, index, pub)
        self.assertFalse(rejected.exists())

    def test_grouping_and_reproducibility(self):
        small = self.game / "licenses"
        small.mkdir()
        for index in range(2500):
            (small / f"{index}.txt").write_text(f"Egregore fixture {index}\n")
        (small / "empty.txt").touch()
        doc, size, count = pack.package(self.game, self.store, 62)
        self.assertEqual(pack.package(self.game, None, 62), (doc, size, count))
        self.assertEqual(len(doc["files"]), 2505)
        self.assertEqual(count, 2)
        self.assertEqual(size, sum(p.stat().st_size for p in self.store.iterdir()))
        self.assertEqual({p.name for p in self.store.iterdir()},
                         {hashlib.sha256(p.read_bytes()).hexdigest() for p in self.store.iterdir()})
        blocks = {}
        for item in doc["files"]:
            data = (self.game / item["name"]).read_bytes()
            self.assertEqual(hashlib.sha256(data).hexdigest(), item["sha256"])
            self.assertEqual(item["bytes"], len(data))
            for i, chunk in enumerate(item["chunks"]):
                part = data[i * pack.CHUNK:(i + 1) * pack.CHUNK]
                self.assertEqual(hashlib.sha256(part).hexdigest(), chunk)
                blocks[chunk] = part
        for sha, members in doc["groups"].items():
            self.assertEqual((self.store / sha).read_bytes(), b"".join(blocks[k] for k in members))

    def test_staging_order_and_signing_boundary(self):
        with self.assertRaises(ValueError):
            pack.build(self.game, self.store, 62, self.root / "key")
        with self.assertRaises(ValueError):
            pack.build(self.game, self.game / "staging", 62, self.root / "key")
        key = self.game / "key"
        key.write_bytes(b"placeholder")
        with self.assertRaises(ValueError):
            pack.build(self.game, self.root / "staging", 62, key)
        self.assertFalse((self.root / "staging").exists())


if __name__ == "__main__":
    os.umask(0o077)
    unittest.main(verbosity=2)
