# SPDX-License-Identifier: GPL-3.0-or-later
"""A small shared public works ledger, advanced on demand by the database clock."""
from copy import deepcopy
from typing import Literal

from psycopg.types.json import Jsonb

from ..accounts.provider import AuthError
from ..accounts.routes import StrictBody
from . import workshop

PROJECT = 'orchard-v1'
SHIFT = 6 * 3600
LEASE = 2 * 3600
BALLOT = 24 * 3600
# All three timetables use the same pier, supplies and completed trials.
OPTIONS = ('local', 'research', 'mail')  # ties: seats, then low-impact route
# Origin, destination, minimum on-site time, prerequisites. Stable contact IDs.
JOBS = {
    'outward': (15, 19, 0, ()),
    'inward': (19, 15, 0, ()),
    'steel': (15, 15, 0, ()),
    'fittings': (19, 19, 0, ()),
    'catch': (1, 1, 0, ()),
    'galley': (19, 19, 0, ()),
    'gangway': (19, 19, 90, ('steel', 'fittings')),
    'trial': (15, 19, 0, ('outward', 'inward', 'gangway')),
}


class Order(StrictBody):
    project: Literal['orchard-v1']
    action: Literal['read', 'take', 'deliver', 'withdraw', 'vote']
    key: str = ''
    revision: int = 0


def eligible(work, key):
    return all(work.get(other, {}).get('done') for other in JOBS[key][3])


def advance(book, now):
    if not book or 'winner' in book:
        return
    work = book['work']
    # At most eight shifts plus one reserved shift per outstanding job.
    # A long absence does not postpone a ballot until the next login.
    while 'closes' not in book and book['shift'] <= now:
        stamp = book['shift']
        book['shift'] += SHIFT
        for key in JOBS:
            job = work.get(key, {})
            if job.get('done') or job.get('until', 0) > stamp or not eligible(work, key):
                continue
            work[key] = {'done': stamp}
            break
        if all(work.get(k, {}).get('done') for k in JOBS):
            book['closes'] = stamp + BALLOT
    for key, job in list(work.items()):
        if not job.get('done') and job['until'] <= now:
            del work[key]
    if book.get('closes', now + 1) <= now:
        votes = list(book['votes'].values())
        best = max(OPTIONS, key=votes.count)
        tied = sum(votes.count(k) == votes.count(best) for k in OPTIONS) > 1
        book['winner'] = best if len(votes) >= 2 else 'local'
        book['reason'] = 'council' if len(votes) < 2 else 'tie' if tied else 'plurality'


def brief(book, player, now):
    work = book.get('work', {})
    votes = book.get('votes', {})
    done = {k: 'npc' if 'player' not in j else 'you' if j['player'] == player else 'crew'
            for k, j in work.items() if j.get('done')}
    active = {k: {'mine': j['player'] == player, 'left': j['until'] - now,
                  'wait': max(0, j['start'] + JOBS[k][2] - now)}
              for k, j in work.items() if not j.get('done')}
    return dict(project=PROJECT, done=done, active=active, choice=votes.get(player, ''),
                phase='open' if 'winner' in book else 'ballot' if 'closes' in book else 'works',
                left=max(0, book.get('closes', book.get('shift', now)) - now),
                options={k: list(votes.values()).count(k) for k in OPTIONS},
                winner=book.get('winner', ''), reason=book.get('reason', ''))


def apply(conn, book, player, berth, order, now):
    key = order.key
    if order.action == 'read':
        return
    if order.action == 'vote':
        if (key not in OPTIONS or 'closes' not in book or 'winner' in book
                or 'you' not in brief(book, player, now)['done'].values()):
            raise AuthError('ballot_unavailable', 409)
        book['votes'][player] = key
        return
    if key not in JOBS or 'closes' in book:
        raise AuthError('work_closed', 409)
    if not book:
        book.update(work={}, votes={}, shift=now + SHIFT)
    work = book['work']
    job = work.get(key, {})
    if job.get('done'):
        if job.get('player') == player and order.action == 'deliver':
            return
        raise AuthError('work_closed', 409)
    if order.action == 'withdraw':
        if job.get('player') != player:
            raise AuthError('not_your_work', 409)
        del work[key]
        return
    origin, dest, seconds, _ = JOBS[key]
    if (berth.get('departed') is not None or berth.get('revision') != order.revision
            or berth.get('port') != (origin if order.action == 'take' else dest)):
        raise AuthError('check_your_berth', 409)
    if order.action == 'take':
        if job or not eligible(work, key) or any(
                j.get('player') == player and not j.get('done') for j in work.values()):
            raise AuthError('work_unavailable', 409)
        work[key] = dict(player=player, revision=order.revision, start=now, until=now + LEASE)
        if key == 'catch':
            work[key]['after'] = conn.execute("SELECT extract(epoch FROM clock_timestamp())::text AS t").fetchone()['t']
        return
    if job.get('player') != player or job['start'] + seconds > now:
        raise AuthError('work_not_ready', 409)
    if origin != dest and order.revision <= job['revision']:
        raise AuthError('flight_required', 409)
    if key in ('steel', 'fittings'):
        workshop.consume_material(conn, player, 'Steel' if key == 'steel' else 'Aluminium', 1)
    elif key == 'galley':
        meal = workshop.stored(conn, player, 'food', 'fried_rice')
        if not meal:
            raise AuthError('fried_rice_required', 409)
        workshop.eat(conn, player, 'fried_rice', meal['id'])
    elif key == 'catch':
        # The new catch is measured and released to its owner. Never take a pet.
        if not conn.execute("""SELECT 1 FROM trainer_backend.egregore_income e
                JOIN trainer_backend.loot_items i ON i.id=e.output_id
                WHERE e.player_id=%s AND e.activity='fishing' AND i.payload->>'site'='1'
                AND e.earned_at > to_timestamp(%s::double precision)
                LIMIT 1""", (player, job['after'])).fetchone():
            raise AuthError('fresh_catch_required', 409)
    work[key] = dict(player=player, done=now)
    if all(work.get(k, {}).get('done') for k in JOBS):
        book['closes'] = now + BALLOT


def transact(conn, player, berth, order):
    row = conn.execute('SELECT ledger FROM trainer_backend.transit_projects WHERE project=%s FOR UPDATE',
                       (PROJECT,)).fetchone()
    now = conn.execute('SELECT floor(extract(epoch FROM clock_timestamp()))::bigint AS t').fetchone()['t']
    book = deepcopy(row['ledger'])
    advance(book, now)
    apply(conn, book, player, berth, order, now)
    if book != row['ledger']:
        conn.execute('UPDATE trainer_backend.transit_projects SET ledger=%s WHERE project=%s',
                     (Jsonb(book), PROJECT))
    return brief(book, player, now)
