#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check localized release data or rebuild the small CJK subsets with FontTools."""
import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2] / 'ship-home'
LANGUAGES = ('en', 'ru', 'zh_Hans', 'es', 'pt_BR', 'ja')
DOMAINS = ('title', 'pilot', 'transit', 'settings', 'controls', 'launcher')
TOKEN = re.compile(r'\{\w+\}|%(?:\d+|\.\d+f|[sdf%])')


def messages(game):
    folder = game / 'data/i18n'
    required = [folder / (name + '.json') for name in DOMAINS]
    # Include new lesson and device catalogues in validation and font subsetting.
    for file in required + sorted(set(folder.glob('*.json')).difference(required)):
        rows = json.loads(file.read_text(encoding='utf-8'))
        seen = set()
        if not isinstance(rows, list) or not rows:
            raise ValueError(f'{file}: no translations')
        for index, row in enumerate(rows, 1):
            if (not isinstance(row, list) or len(row) != len(LANGUAGES)
                    or not all(isinstance(s, str) and s.strip() for s in row)):
                raise ValueError(f'{file}: invalid row {index}')
            if row[0] in seen:
                raise ValueError(f'{file}: duplicate {row[0]!r}')
            seen.add(row[0])
            for locale, text in zip(LANGUAGES, row):
                if TOKEN.findall(row[0]) != TOKEN.findall(text):
                    raise ValueError(f'{file}: check placeholders in {locale}: {row[0]!r}')
            yield row


def subset_fonts(root, rows, source, check):
    from fontTools import subset
    from fontTools.ttLib import TTFont
    for locale, face, region, label in [('zh_Hans', 2, 'SC', '简体中文'), ('ja', 0, 'JP', '日本語')]:
        chars = label + ''.join(row[LANGUAGES.index(locale)] for row in rows)
        required = {ord(ch) for ch in chars if ord(ch) >= 0x3000}
        path = root / 'assets/i18n' / (locale + '.otf')
        if source:
            font = TTFont(source, fontNumber=face, recalcTimestamp=False)
            if font['name'].getDebugName(1) != 'Noto Sans CJK ' + region:
                raise ValueError('Expected NotoSansCJK-Regular.ttc')
            options = subset.Options()
            options.name_IDs += [0, 13, 14]
            sub = subset.Subsetter(options=options)
            sub.populate(unicodes=required | set(range(32, 127)))
            sub.subset(font)
            path.parent.mkdir(parents=True, exist_ok=True)
            font.save(path)
        if source or check:
            missing = required - TTFont(path).getBestCmap().keys()
            if missing:
                raise ValueError(f'{locale}: missing ' + ''.join(map(chr, sorted(missing))))


def validate(root=ROOT):
    rows = list(messages(root))
    for name in ('ja.otf', 'zh_Hans.otf'):
        if not (root / 'assets/i18n' / name).is_file():
            raise ValueError('Missing ' + name)
    if not (root / 'licenses/NotoSansCJK-OFL.txt').is_file():
        raise ValueError('Missing CJK font license')
    news = root / 'title/news.json'
    if news.exists():
        data = json.loads(news.read_text(encoding='utf-8'))
        daily = root / 'data/i18n' / f"daily-{int(data['build'])}.json"
        if daily.exists():
            originals = [r[0] for r in json.loads(daily.read_text(encoding='utf-8'))]
            if originals != [data['title'], *data['lines']]:
                raise ValueError(f'{daily}: translated news no longer matches this build')
        else:
            print(f'No {daily.name} yet. Displaying the original release card.')
    return len(rows)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--game', type=Path, default=ROOT)
    parser.add_argument('--subset', type=Path, help='path to NotoSansCJK-Regular.ttc')
    parser.add_argument('--check-fonts', action='store_true')
    args = parser.parse_args()
    if args.subset or args.check_fonts:
        subset_fonts(args.game, list(messages(args.game)), args.subset, args.check_fonts)
    print(f'{validate(args.game)} messages, {len(LANGUAGES)} languages')
