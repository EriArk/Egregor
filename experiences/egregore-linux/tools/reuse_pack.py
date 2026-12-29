#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lay out a fresh 4.7.2 pack to keep more 4 MiB blocks between releases.

Optional release step, after Godot export and before signing. Each output
resource comes from the fresh export. The previous pack supplies positions
only. Never copy old resource bytes into holes, even after a file is removed.
"""
from __future__ import annotations

import argparse
import bisect
import hashlib
import mmap
import struct
from dataclasses import dataclass
from pathlib import Path

HEADER = struct.Struct('<4s5IQQ')
ENTRY = struct.Struct('<QQ16sI')
START = 112
BLOCK = 4 * 1024 * 1024
MAX_GROWTH = 1 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def align(size):
    return (size + 15) & ~15


@dataclass(frozen=True)
class Item:
    start: int
    size: int
    index_offset: int  # relative to start of directory
    digest: bytes

    @property
    def space(self):
        return align(self.size)


def catalogue(data, *, verify=False):
    """Read desktop/Armada file-relative raw packs only. Never extract paths."""
    require(len(data) >= START + 4, 'Short pack')
    intro = HEADER.unpack_from(data)
    require(intro[:-1] == (b'GDPC', 4, 4, 7, 2, 2, START), 'Unsupported pack')
    index = intro[-1]
    require(index % 16 == 0 and START <= index <= len(data) - 4, 'Invalid directory')
    require(not any(data[HEADER.size:START]), 'Unexpected header extension')
    count, = struct.unpack_from('<I', data, index)
    require(0 < count <= 65536, 'Invalid file count')
    cursor = index + 4
    items = {}
    for _ in range(count):
        require(cursor <= len(data) - 4, 'Short name field')
        length, = struct.unpack_from('<I', data, cursor)
        cursor += 4
        require(0 < length <= 4096 and length % 4 == 0 and
                cursor + length + ENTRY.size <= len(data), 'Invalid directory entry')
        name = bytes(data[cursor:cursor + length]).rstrip(b'\0')
        require(length - len(name) <= 3 and b'\0' not in name and name and
                name not in items, 'Empty or duplicate name')
        cursor += length
        relative, size, digest, flags = ENTRY.unpack_from(data, cursor)
        start = START + relative
        require(flags == 0 and size > 0 and start % 16 == 0 and
                start + align(size) <= index, 'Invalid extent')
        items[name] = Item(start, size, cursor - index, digest)
        cursor += ENTRY.size
    require(cursor == len(data), 'Unexpected pack trailer')
    end = START
    for item in sorted(items.values(), key=lambda v: v.start):
        require(item.start >= end, 'Overlapping resources')
        if verify:
            # Match the checksum field emitted by this Godot pack format.
            payload = data[item.start:item.start + item.size]
            require(hashlib.md5(payload, usedforsecurity=False).digest() == item.digest,
                    'Damaged input resource')
            require(not any(data[end:item.start]) and
                    not any(data[item.start + item.size:item.start + item.space]),
                    'Unknown data outside resource')
        end = item.start + item.space
    if verify:
        require(not any(data[end:index]), 'Unknown data before directory')
    return index, items


def plan(previous, fresh):
    """Pin equal extents and place remaining files largest-first in best-fit holes."""
    pinned = {key: old.start for key, old in previous.items()
              if key in fresh and old.space == fresh[key].space}
    holes = []
    tail = START
    for key, pos in sorted(pinned.items(), key=lambda kv: kv[1]):
        if pos > tail:
            holes.append((pos - tail, tail))
        tail = pos + fresh[key].space
    holes.sort()
    moving = sorted((key for key in fresh if key not in pinned),
                    key=lambda key: (-fresh[key].space, key))
    for key in moving:
        space = fresh[key].space
        i = bisect.bisect_left(holes, (space,))
        if i < len(holes):
            length, pos = holes.pop(i)
            if length > space:
                bisect.insort(holes, (length - space, pos + space))
        else:
            pos = tail
            tail += space
        pinned[key] = pos
    return tail, pinned


def blocks(data):
    for pos in range(0, len(data), BLOCK):
        yield data[pos:pos + BLOCK]


def transfer(available, data):
    add = {}
    for block in blocks(data):
        key = hashlib.sha256(block).digest()
        if key not in available:
            add[key] = len(block)
    return sum(add.values())


def rearrange(old, fresh):
    _, prior = catalogue(old)
    index, source = catalogue(fresh, verify=True)
    tail, starts = plan(prior, source)
    if tail > index + MAX_GROWTH:
        return fresh
    result = bytearray(tail + len(fresh) - index)
    result[:START] = fresh[:START]
    result[tail:] = fresh[index:]
    struct.pack_into('<Q', result, 32, tail)
    for name, item in source.items():
        dest = starts[name]
        result[dest:dest + item.size] = fresh[item.start:item.start + item.size]
        struct.pack_into('<Q', result, tail + item.index_offset, dest - START)
    _, written = catalogue(result)
    require(written.keys() == source.keys(), 'Changed file set')
    for name, item in written.items():
        original = source[name]
        require(item.size == original.size and item.digest == original.digest and
                result[item.start:item.start + item.size] ==
                fresh[original.start:original.start + original.size], 'Changed resource')
    return result


def optimize(old, fresh, output):
    available = {hashlib.sha256(block).digest() for block in blocks(old)}
    initial = transfer(available, fresh)
    candidate = rearrange(old, fresh)
    revised = transfer(available, candidate) if candidate is not fresh else initial
    if revised >= initial:
        candidate, revised = fresh, initial
    with output.open('xb') as target:
        require(target.write(candidate) == len(candidate), 'Short write')
    return initial, revised, len(candidate)


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('previous', type=Path)
    args.add_argument('fresh', type=Path)
    args.add_argument('output', type=Path)
    paths = args.parse_args()
    with paths.previous.open('rb') as a, paths.fresh.open('rb') as b:
        with mmap.mmap(a.fileno(), 0, access=mmap.ACCESS_READ) as old, \
                mmap.mmap(b.fileno(), 0, access=mmap.ACCESS_READ) as fresh:
            initial, revised, size = optimize(old, fresh, paths.output)
            print(f'Game data transfer {initial} -> {revised} bytes, pack {size} bytes')


if __name__ == '__main__':
    main()
