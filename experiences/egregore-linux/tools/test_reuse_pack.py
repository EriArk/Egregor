# SPDX-License-Identifier: GPL-3.0-or-later
import hashlib
import struct
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import reuse_pack as pack


def fake(rows):
    payload = bytearray(pack.START)
    index = bytearray(struct.pack('<I', len(rows)))
    for file, data in rows:
        key = file.encode()
        key += b'\0' * (-len(key) % 4)
        index += struct.pack('<I', len(key)) + key
        index += pack.ENTRY.pack(len(payload) - pack.START, len(data),
                                 hashlib.md5(data, usedforsecurity=False).digest(), 0)
        payload += data
        payload += bytes(-len(data) % 16)
    pack.HEADER.pack_into(payload, 0, b'GDPC', 4, 4, 7, 2, 2, pack.START, len(payload))
    return bytes(payload + index)


class TestLayout(unittest.TestCase):
    def setUp(self):
        self.rows = [('art%d' % n, bytes([n + 1]) * 501) for n in range(8)]
        self.after = [('new', b'cave' * 80)] + self.rows
        self.live = fake(self.rows)
        self.fresh = fake(self.after)

    @patch.object(pack, 'BLOCK', 512)
    def test_moving_files_reuses_blocks(self):
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / 'built.pck'
            raw, revised, size = pack.optimize(self.live, self.fresh, target)
            self.assertLess(revised, raw)
            self.assertEqual(size, len(self.fresh))
            data = target.read_bytes()
            self.assertEqual(data, pack.rearrange(self.live, self.fresh))
            _, files = pack.catalogue(data, verify=True)
            self.assertEqual(list(files), [k.encode() for k, _ in self.after])
            self.assertEqual([data[x.start:x.start + x.size] for x in files.values()],
                             [y for _, y in self.after])
            with self.assertRaises(FileExistsError):
                pack.optimize(self.live, self.fresh, target)

    def test_reuse_never_brings_old_contents(self):
        secret = b'obsolete material'
        prior = fake([('discarded', secret * 90), ('same', secret * 2), *self.rows])
        fresh = fake([('new', b'new' * 8), ('same', b'Z' * 36), *self.rows])
        rebuilt = pack.rearrange(prior, fresh)
        self.assertNotIn(secret, rebuilt)
        pack.catalogue(rebuilt, verify=True)
        self.assertEqual(pack.rearrange(rebuilt, fresh), rebuilt)

    def test_fallback_large_gap(self):
        old = fake([('discarded', bytes(pack.MAX_GROWTH + 1)), *self.after])
        self.assertIs(pack.rearrange(old, self.fresh), self.fresh)

    def test_no_benefit_uses_original_file(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'fresh.pck'
            before, after, _ = pack.optimize(self.live, self.fresh, path)
            self.assertEqual(before, after)
            self.assertEqual(path.read_bytes(), self.fresh)

    def test_bad_input(self):
        variants = [b'', self.fresh[:100], self.fresh[:-1], self.fresh + b'bad',
                    fake(self.rows + self.rows)]
        index, items = pack.catalogue(self.fresh)
        item = list(items.values())[1]
        for offset in [0, 4, 20, 24, 32, 48, pack.START, index + 3,
                       index + item.index_offset + 7, index + item.index_offset + 32]:
            blob = bytearray(self.fresh)
            blob[offset] ^= 1
            variants.append(blob)
        overlap = bytearray(self.fresh)
        struct.pack_into('<Q', overlap, index + item.index_offset, 0)
        variants.append(overlap)
        for n, blob in enumerate(variants):
            with self.subTest(n=n), self.assertRaises(ValueError):
                pack.rearrange(self.live, blob)


if __name__ == '__main__':
    unittest.main()
