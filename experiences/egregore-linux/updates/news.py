# SPDX-License-Identifier: GPL-3.0-or-later
"""A build's release card travels with both the offline game and the signed index."""
import hashlib
import json
from pathlib import Path


def read_news(source: Path, build: int) -> tuple[dict, bytes]:
    folder = source / 'news'
    card = json.loads((folder / f'{build}.json').read_text(encoding='utf-8'))
    art = (folder / f'{build}.jpg').read_bytes()

    def fits(value, limit):
        return isinstance(value, str) and value.isprintable() and 0 < len(value.strip()) <= limit and value == value.strip()

    lines = card.get('lines')
    if not fits(card.get('title'), 34) or not isinstance(lines, list) or not 2 <= len(lines) <= 3 or not all(fits(line, 70) for line in lines):
        raise ValueError('Provide a short release title and two or three single-line changes.')
    if not art.startswith(b'\xff\xd8\xff') or not art.endswith(b'\xff\xd9') or len(art) > 512 * 1024:
        raise ValueError('Provide a JPEG screenshot of at most 512 KiB.')
    return dict(build=build, title=card['title'], lines=lines,
                sha256=hashlib.sha256(art).hexdigest(), size=len(art)), art
