# SPDX-License-Identifier: GPL-3.0-or-later
"""Refit the open fringes of revision 20 without moving the scalp or hat fits."""
import argparse
import json
from pathlib import Path
import struct

import numpy as np

from build_pack import GLB
from fit_racing_helmets import digest, transformed


def fade(values, low, high):
    x = np.clip((values-low)/(high-low), 0., 1.)
    return x*x*(3.-2.*x)


def fringe(points, style):
    # Roll the part down an arc around the head. Keep tips at eyebrow height,
    # the nape, ears, tied hair and the crown clear of the moving region.
    x, y, z = points.T
    a = np.abs(x)
    strength = {'bob': .147, 'waves': .147, 'swept': .103}.get(style, .251)
    front = fade(z, .006, .104)
    band = fade(y, .825, .929)*(1.-fade(y, .957, 1.013))
    angle = strength*front*band
    q = points.copy()
    q[:, 1] = .822 + (y-.822)*np.cos(angle) - (z+.006)*np.sin(angle)
    q[:, 2] = -.006 + (y-.822)*np.sin(angle) + (z+.006)*np.cos(angle)
    # Carry the side locks forward round the temples instead of sinking
    # them vertically through the skull. The matching bob clip travels too.
    temple = fade(a,.045,.111)*fade(z,-.013,.064)*(1.-fade(z,.115,.18))
    turn = .123*temple*fade(y,.795,.854)*(1.-fade(y,.902,.991))
    q[:, 0] = x*np.cos(turn) - np.sign(x)*q[:, 2]*np.sin(turn)
    q[:, 2] = a*np.sin(turn) + q[:, 2]*np.cos(turn)
    return q


def build(src, out):
    m = json.loads((src/'manifest.json').read_bytes())
    if m['revision'] != 20 or src.resolve() == out.resolve():
        raise ValueError('Start from a separate revision 20 pack')
    model = GLB(src/'template.glb')
    g, binary = model.g, bytearray(model.b)
    hashes = {}
    for style, node in m['hairNodes'].items():
        if style == 'crop':  # already meets the brows
            continue
        for prim in g['meshes'][g['nodes'][node]['mesh']]['primitives']:
            ids = [prim['attributes'][k] for k in ('POSITION','NORMAL')]
            source = [model.acc(i) for i in ids]
            for idx, old, new in zip(ids, source, transformed(*source, lambda p: fringe(p, style))):
                acc = g['accessors'][idx]
                view = g['bufferViews'][acc['bufferView']]
                offset = view.get('byteOffset',0)+acc.get('byteOffset',0)
                assert view.get('byteStride',12)==12 and binary[offset:offset+old.nbytes]==old.tobytes()
                assert np.isfinite(new).all() and new.nbytes==old.nbytes
                binary[offset:offset+old.nbytes] = new.tobytes()
                hashes[idx] = (digest(old.tobytes()), digest(new.tobytes()))
                for key, op in [('min', np.min), ('max', np.max)]:
                    if key in acc:
                        acc[key] = op(new, axis=0).tolist()
    # Fitted poses are absolute replacements. Preserve their approved shapes.
    for entries in m['headwearFits'].values():
        for patch in entries:
            if patch['accessor'] in hashes:
                old, new = hashes[patch['accessor']]
                assert patch['sourceSha256']==old
                patch['sourceSha256'] = new
    data = json.dumps(g, separators=(',',':'), ensure_ascii=False).encode()
    data += b' '*(-len(data)%4)
    glb = struct.pack('<4s4I', b'glTF',2,len(data)+len(binary)+28,len(data),0x4e4f534a)
    glb += data + struct.pack('<II',len(binary),0x004e4942) + binary
    m['files']['template.glb'] = digest(glb)
    m['revision'] = 21
    manifest = (json.dumps(m,indent=0,separators=(',',':'))+'\n').encode()
    assert len(glb)<=64*1024**2 and len(manifest)<=65536
    (out/'template.glb').write_bytes(glb)
    (out/'manifest.json').write_bytes(manifest)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('output',type=Path,help='A working copy of revision 20')
    args = parser.parse_args()
    build(args.source,args.output)
