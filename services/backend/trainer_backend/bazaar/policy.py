# SPDX-License-Identifier: GPL-3.0-or-later
"""Independent of personal-world licences, whose shell route is still a preview."""
import os

# Full private fixture. Never open personal world purchases from the festival switch.
PAYMENTS_AVAILABLE = False


def festival_open():
    return PAYMENTS_AVAILABLE or os.getenv("OCTOFOX_FESTIVAL_MARKET") == "1"


def venue_open(conn, bazaar_id):
    if PAYMENTS_AVAILABLE:
        return True
    return festival_open() and bool(conn.execute("""
        SELECT 1 FROM trainer_backend.bazaar_worlds w
        JOIN trainer_backend.bazaars b ON b.id=w.bazaar_id
        WHERE w.world_key='festival' AND b.kind='official' AND b.id=%s
        """, (bazaar_id,)).fetchone())
