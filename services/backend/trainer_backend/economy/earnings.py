# SPDX-License-Identifier: GPL-3.0-or-later
"""Egregore income. No client-submitted amounts and no automatic exchange."""

RATES = {
    'fishing': 5, 'botany': 10, 'mining': 15, 'hunting': 20,
    'cooking': 10, 'refining': 10, 'fabrication': 20,
}


def produced(conn, player, activity, item):
    """Called inside the issuing transaction, only for newly completed work."""
    conn.execute("""INSERT INTO trainer_backend.egregore_income
        (output_id,player_id,activity,credits) VALUES (%s,%s,%s,%s)
        ON CONFLICT (output_id) DO NOTHING""", (item, player, activity, RATES[activity]))
    return item


def totals(conn, player):
    rows = conn.execute("""SELECT activity,SUM(credits) AS credits
        FROM trainer_backend.egregore_income WHERE player_id=%s GROUP BY activity""",
                        (player,)).fetchall()
    return {row['activity']: row['credits'] for row in rows}
