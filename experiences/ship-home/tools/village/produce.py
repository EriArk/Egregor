# SPDX-License-Identifier: GPL-3.0-or-later
"""Rebuild reusable building modules. Python 3.11+, standard library only."""
import json
import sys
from pathlib import Path

# Keep this driver independent of the orchard source's filename.
import kit
import details
from buildings import dwelling, greenhouse

# Reference spans in metres. No site coordinates or plot ordinals. The
# runtime fits each shell horizontally and sizes the substructure separately.
SPANS = {
    "terrace": {"depot":(3.2,3.1), "works":(2.9,2.3), "growhouse":(3.6,2.6),
                "frame":(3.6,2.9), "quarters":(2.85,3.), "loft":(3.2,2.4)},
    "estuary": {"depot":(3.8,2.9), "works":(3.9,2.3), "growhouse":(3.6,2.5),
                "frame":(3.2,2.8), "quarters":(2.95,2.5), "loft":(3.8,3.)},
    "basin": {"depot":(3.7,2.4), "works":(3.4,3.2), "growhouse":(3.4,2.7),
              "quarters":(3.7,2.5)}
}


def produce(key, fn, *args):
    kit.begin(key)
    fn(*args)
    assert kit.f.M == (kit.f.X,kit.f.Y,kit.f.Z) and kit.f.T == kit.O
    return kit.GROUPS


def write(target, key, fn, *args):
    print(key)
    kit.f.save(target / (key+".bin"), produce(key,fn,*args))


def build(target):
    target.mkdir(exist_ok=True, parents=True)
    info = {}
    for style, models in SPANS.items():
        for kind,(w,d) in models.items():
            key = style+"_"+kind
            info[key] = [w,d]
            if kind in ("depot","quarters","loft"):
                write(target,key,dwelling,w,d,style,kind=="depot",kind=="loft")
            else:
                write(target,key,greenhouse,w,d,style,kind=="works",kind=="frame")
    for op in (kit.masonry, kit.piles, kit.mitre, kit.bollard, kit.fruit, kit.fish, details.water):
        key = "catch" if op is kit.fish else op.__name__
        info[key]=[]
        write(target,key,op)
    (target/"modules.json").write_text(json.dumps(info),encoding="utf-8")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
