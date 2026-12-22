#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report tracker changes since the last human review. Read-only."""
import json
from pathlib import Path
import re
import subprocess
import sys

INDEX = Path(__file__).resolve().parents[1] / 'docs' / 'ISSUES_RU.md'
ROW = re.compile(r'^- \[№(\d+)\]\(https://github\.com/EriArk/OctoFox-OS/issues/\1\)'
                 r' · ([^·]+) · .* <!-- (\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ) -->$', re.M)


def priority(issue):
    if issue['state'] == 'closed':
        return {'completed': 'выполнено', 'not_planned': 'снято'}.get(
            issue['state_reason'], 'закрыто')
    values = [label['name'][9:] for label in issue['labels']
              if label['name'].startswith('roadmap: ')]
    return ', '.join(sorted(values)) or 'без метки'


def compare(text, issues):
    saved = {}
    for number, status, updated in ROW.findall(text):
        key = int(number)
        if key in saved:
            yield f'№{key} встречается дважды'
        saved[key] = (status, updated)
    if not saved:
        raise ValueError('Не найдены строки указателя')
    live = {i['number']: (priority(i), i['updated_at']) for i in issues
            if 'pull_request' not in i}
    if not live:
        raise ValueError('GitHub не вернул ни одной задачи')
    for key in sorted(saved.keys() | live.keys()):
        if key not in live:
            yield f'№{key} отсутствует в ответе GitHub'
        elif saved.get(key) != live[key]:
            reason = 'появилась' if key not in saved else 'изменилась'
            yield f'№{key} {reason} · {live[key][0]} · {live[key][1]}'


def main():
    result = subprocess.run(
        ['gh', 'api', '--paginate',
         'repos/EriArk/OctoFox-OS/issues?state=all&per_page=100',
         '--jq', '.[] | select(.pull_request == null) | {number,state,state_reason,updated_at,labels}'],
        text=True, stdout=subprocess.PIPE, check=True)
    issues = [json.loads(line) for line in result.stdout.splitlines() if line]
    changes = list(compare(INDEX.read_text(encoding='utf-8'), issues))
    print(f'OctoFox OS · {len(issues)} задач · требуют сверки {len(changes)}')
    for change in changes:
        print(change)
    return int(bool(changes))


if __name__ == '__main__':
    sys.exit(main())
