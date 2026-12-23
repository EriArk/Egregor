#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Run with python3 -B windows/test_stage.py. No Wine, SDK or network needed."""
from pathlib import Path
import struct
import tempfile
import unittest

from stage import verify_pc_inputs


class DesktopInputs(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        root = Path(work.name)
        self.engine = root/'windows_release_x86_64.exe'
        self.pack = root/'godot.pck'
        self.version = root/'version.txt'
        self.version.write_text('4.7.2.stable\n')
        self.pack.write_bytes(struct.pack('<4sIIII', b'GDPC', 4, 4, 7, 2))
        self.engine.write_bytes(b'MZ' + bytes(58) + struct.pack('<I4sH', 64, b'PE\0\0', 0x8664))

    def test_matching_export(self):
        verify_pc_inputs(self.engine, self.pack)

    def test_editor_and_debug_template(self):
        for name in ('Godot_v4.7.2-stable_win64.exe', 'windows_debug_x86_64.exe'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                verify_pc_inputs(self.engine.with_name(name), self.pack)

    def test_incompatible_engine(self):
        for data in (b'', b'ELF', self.engine.read_bytes()[:-2] + b'\x4c\x01'):
            self.engine.write_bytes(data)
            with self.subTest(data=data), self.assertRaises(ValueError):
                verify_pc_inputs(self.engine, self.pack)

    def test_missing_or_incompatible_pack(self):
        for data in (b'', b'GDPC', bytes(20), struct.pack('<4sIIII', b'GDPC', 4, 4, 7, 1)):
            self.pack.write_bytes(data)
            with self.subTest(data=data), self.assertRaises(ValueError):
                verify_pc_inputs(self.engine, self.pack)


if __name__ == '__main__':
    unittest.main()
