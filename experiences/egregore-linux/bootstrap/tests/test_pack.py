#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Local manifest tests. No production key, game or network is needed."""
import hashlib
import os
from pathlib import Path
import shutil
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pack  # noqa: E402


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
            shutil.copy2("/bin/true", self.game / binary)
        (self.game / "godot.pck").write_bytes(b"GDPC" + b"x" * pack.CHUNK)
        (self.game / "LICENSE").write_text("License\n")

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
        self.assertEqual(sum(file["role"] == "entry" for file in doc["files"]), 1)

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
