# SPDX-License-Identifier: GPL-3.0-or-later
"""Small authenticated group directory. No per-frame data, chat or credentials."""
from typing import Literal
from uuid import UUID, uuid4
from pydantic import Field
from .accounts.routes import StrictBody
from .accounts.provider import AuthError

UUID_RE = r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
SUBJECT = r'^[0-9]{1,32}$'


class Signal(StrictBody):
    action: Literal['list', 'invite', 'accept', 'decline', 'cancel', 'leave']
    subject: str = Field(pattern=SUBJECT)
    kind: Literal['party', 'crew', 'world'] = 'party'
    friend: str = Field(default='', pattern=SUBJECT)
    ticket: str = Field(default='', pattern=UUID_RE)


def deny(reason):
    raise AuthError(reason, 409)


def identity(conn, instance, subject):
    row = conn.execute("""SELECT player_id FROM trainer_backend.external_identities
        WHERE provider='fluxer' AND instance=%s AND subject=%s""", (instance, subject)).fetchone()
    return row['player_id'] if row else None


def invite(conn, request, actor, instance):
    signal = request.signal
    recipient = identity(conn, instance, signal.friend)
    sender, kind = actor.player_id, signal.kind
    if not recipient or recipient == sender:
        deny('invite_unavailable')
    prior = conn.execute("""SELECT ticket FROM trainer_backend.field_invites
        WHERE sender=%s AND recipient=%s AND kind=%s""", (sender, recipient, kind)).fetchone()
    if prior:
        deny('invite_pending')
    if conn.execute("""SELECT count(*) AS n FROM trainer_backend.field_invites
            WHERE sender=%s""", (sender,)).fetchone()['n'] >= 12:
        deny('invite_limit')
    room = {}
    if kind == 'world':
        room = conn.execute("""SELECT instance_id,generation,visibility,visit,world,allowed
            FROM trainer_backend.world_visits WHERE visit=%s AND player_id=%s AND device=%s
            AND world=%s AND seen>clock_timestamp()-interval '18 seconds'""",
            (UUID(request.visit), sender, actor.session_id, request.world)).fetchone()
        if not room or (room['visibility'] == 'friends' and recipient not in room['allowed']):
            deny('world_unavailable')
        rows = conn.execute("""SELECT player_id FROM trainer_backend.world_visits WHERE
            instance_id=%s AND seen>clock_timestamp()-interval '18 seconds'""",
            (room['instance_id'],)).fetchall()
        if any(r['player_id'] == recipient for r in rows):
            deny('already_here')
        if len(rows) >= 4:
            deny('world_full')
    else:
        ensure_room(conn, sender, recipient, kind)
    conn.execute("""INSERT INTO trainer_backend.field_invites
        (ticket,kind,sender,recipient,world,visibility,instance_id,generation,issuer_visit)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
        (uuid4(), kind, sender, recipient, room.get('world'), room.get('visibility'),
         room.get('instance_id'), room.get('generation'), room.get('visit')))


def ensure_room(conn, sender, recipient, kind):
    rows = conn.execute("""SELECT pilot,leader FROM trainer_backend.field_members WHERE
        kind=%s AND (leader=%s OR pilot IN (%s,%s))""", (kind,sender,sender,recipient)).fetchall()
    for row in rows:
        if row['pilot']==sender and row['leader']!=sender:
            deny('leader_only')
        if row['pilot']==recipient:
            deny('already_member')
    if len(rows)>=4:
        deny('group_full')


def leave(conn, pilot, kind):
    row = conn.execute("""DELETE FROM trainer_backend.field_members
        WHERE kind=%s AND pilot=%s RETURNING leader""", (kind,pilot)).fetchone()
    if row and row['leader']==pilot:
        conn.execute('DELETE FROM trainer_backend.field_members WHERE kind=%s AND leader=%s', (kind,pilot))
    conn.execute('DELETE FROM trainer_backend.field_invites WHERE kind=%s AND sender=%s', (kind,pilot))


def respond(conn, actor, signal):
    if not signal.ticket:
        deny('invite_expired')
    pilot = actor.player_id
    row = conn.execute("""SELECT * FROM trainer_backend.field_invites WHERE ticket=%s
        AND expires>clock_timestamp() FOR UPDATE""", (UUID(signal.ticket),)).fetchone()
    if not row or row['kind']!=signal.kind or row['sender' if signal.action=='cancel' else 'recipient']!=pilot:
        deny('invite_expired')
    if signal.action == 'accept':
        if signal.kind=='world':
            deny('join_at_destination')
        ensure_room(conn, row['sender'], pilot, signal.kind)
        for member in (row['sender'],pilot):
            conn.execute("""INSERT INTO trainer_backend.field_members (kind,pilot,leader)
                VALUES (%s,%s,%s) ON CONFLICT DO NOTHING""", (signal.kind,member,row['sender']))
        conn.execute("""DELETE FROM trainer_backend.field_invites
            WHERE kind=%s AND (recipient=%s OR sender=%s)""", (signal.kind,pilot,pilot))
    else:
        conn.execute('DELETE FROM trainer_backend.field_invites WHERE ticket=%s', (row['ticket'],))


def directory(conn, instance, actor, request):
    signal, pilot = request.signal, actor.player_id
    if not request.world.startswith('egregore.') or identity(conn, instance, signal.subject)!=pilot:
        deny('wrong_pilot')
    if signal.action!='list':
        # Only explicit changes take this lock. No polling, world updates or
        # external requests contend for it. Two final-seat accepts cannot race.
        conn.execute('SELECT pg_advisory_xact_lock(1414680199)')
        conn.execute('DELETE FROM trainer_backend.field_invites WHERE expires<=clock_timestamp()')
        if signal.action=='invite':
            invite(conn, request, actor, instance)
        elif signal.action=='leave':
            leave(conn, pilot, signal.kind)
        else:
            respond(conn, actor, signal)
    roster = conn.execute("""SELECT m.kind, p.display_name AS name, m.pilot=m.leader AS captain, m.leader AS group_id,
        m.pilot=%s AS me, x.subject AS peer FROM trainer_backend.field_members mine
        JOIN trainer_backend.field_members m USING(kind,leader)
        JOIN trainer_backend.public_profiles p ON p.player_id=m.pilot
        LEFT JOIN trainer_backend.external_identities x ON x.player_id=m.pilot
            AND x.provider='fluxer' AND x.instance=%s
        WHERE mine.pilot=%s
        ORDER BY m.kind,captain DESC,m.joined,m.pilot""", (pilot,instance,pilot)).fetchall()
    tickets = conn.execute("""SELECT i.ticket,i.kind,i.sender=%s AS sent,x.subject AS peer,
        i.world,i.visibility,p.display_name AS name,
        ceil(extract(epoch FROM i.expires-clock_timestamp()))::int AS seconds
        FROM trainer_backend.field_invites i JOIN trainer_backend.external_identities x
        ON x.player_id=CASE WHEN i.sender=%s THEN i.recipient ELSE i.sender END
        JOIN trainer_backend.public_profiles p ON p.player_id=x.player_id
        WHERE x.provider='fluxer' AND x.instance=%s AND (i.sender=%s OR i.recipient=%s)
        AND i.expires>clock_timestamp() ORDER BY i.expires DESC LIMIT 64""",
        (pilot,pilot,instance,pilot,pilot)).fetchall()
    return {'player_id':pilot, 'roster':roster, 'tickets':tickets}


def crew_access(conn, player, world, visibility):
    # No one else can simulate the captain's ship, even during a partition.
    leader = UUID(world[5:])
    members = conn.execute("""SELECT pilot FROM trainer_backend.field_members WHERE
        kind='crew' AND leader=%s""", (leader,)).fetchall()
    participants = [m['pilot'] for m in members]
    if visibility!='public' or player not in participants or leader not in participants:
        deny('crew_only')
    conn.execute("""DELETE FROM trainer_backend.world_visits WHERE world=%s
        AND player_id<>ALL(%s::uuid[])""", (world, participants))
    captain = conn.execute("""SELECT visit FROM trainer_backend.world_visits
        WHERE world=%s AND player_id=%s""", (world,leader)).fetchone()
    if not captain:
        if player!=leader:
            deny('captain_away')
        conn.execute('DELETE FROM trainer_backend.world_visits WHERE world=%s', (world,))


def destination(conn, player, request, allowed, capacity):
    """Resolve inside the ordinary region admission transaction, never bypass visibility."""
    row = conn.execute("""SELECT * FROM trainer_backend.field_invites WHERE ticket=%s
        AND recipient=%s AND kind='world' AND world=%s AND visibility=%s
        AND expires>clock_timestamp() FOR UPDATE""",
        (UUID(request.join),player,request.world,request.visibility)).fetchone()
    if not row:
        deny('invite_expired')
    members = conn.execute("""SELECT player_id,visit,generation,allowed FROM trainer_backend.world_visits
        WHERE instance_id=%s AND visibility=%s AND world=%s""",
        (row['instance_id'],request.visibility,request.world)).fetchall()
    if not any(m['player_id']==row['sender'] and m['visit']==row['issuer_visit']
               and m['generation']==row['generation'] for m in members):
        deny('world_changed')
    if sum(m['player_id']!=player for m in members)>=capacity:
        deny('world_full')
    if request.visibility=='friends' and any(
            m['player_id']!=player and (m['player_id'] not in allowed or player not in m['allowed'])
            for m in members):
        deny('friends_only')
    conn.execute('DELETE FROM trainer_backend.field_invites WHERE ticket=%s',(row['ticket'],))
    return row['instance_id']
