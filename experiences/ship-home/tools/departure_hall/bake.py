# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate the independent pressure shells and socket-mounted furniture."""
from functools import partial
import argparse
from frame import Blueprint, STYLES
import botany
import mobiles
import office
import promenade
import vault


def stocks():
    kit={"office":office.build,"ledger":office.ledger}
    for key,house in STYLES.items():
        kit["vault_"+key]=partial(vault.build,house=house)
        kit["promenade_"+key]=partial(promenade.build,house=house)
        kit["mobile_"+key]=(lambda b, fn=getattr(mobiles,key):fn())
    for key,fn in botany.STOCK.items():
        kit["bed_"+key]=fn
    return kit


if __name__=="__main__":
    ap=argparse.ArgumentParser()
    ap.add_argument("destination")
    ap.add_argument("parts",nargs="*")
    args=ap.parse_args()
    kit=stocks()
    select=set(args.parts or kit)
    for name in tuple(select):
        if name not in kit:
            ap.error("Unknown piece "+name)
        if name.startswith("bed_"):
            select.update(key for key in kit if key.startswith("bed_"))
        if name.startswith(("promenade_","vault_")):
            family=name.split("_")[1]
            select.update(("vault_"+family,"promenade_"+family,"office"))
    for key,build in kit.items():
        if key in select:
            with Blueprint(args.destination,key) as piece:
                build(piece)
