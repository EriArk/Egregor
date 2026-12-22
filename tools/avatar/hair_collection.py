# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the shared hairstyles, motion masks and reactions from portrait revision 19."""
import argparse
import copy
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

from build_pack import Builder, GLB
from finish_portraits import hair_shade, tied_locks, under_hat
from fit_racing_helmets import digest, helmet_hair, transformed
from golf_hair_fit import fit_positions

STYLES = ('buns', 'waves', 'braid')
POSES = {
    'curious': {'brow_asymmetric': .75, 'eyes_wide': .65, 'mouth_open': .36},
    'focused': {'brow_angry': .58, 'eyes_half': .30, 'mouth_flat': .87},
    'proud': {'brow_raise': .52, 'eyes_soft': .42, 'mouth_smirk': .84},
    'relieved': {'brow_worry': .48, 'eyes_closed': 1., 'mouth_smile': .65},
    'delighted': {'brow_raise': .65, 'eyes_wide': .68, 'mouth_laugh': .92},
    'skeptical': {'brow_asymmetric': 1., 'eyes_half': .72, 'mouth_frown': .62},
}
REACTIONS = {
    'discover': ('curious', .9), 'concentrate': ('focused', 1.2),
    'succeed': ('proud', 1.35), 'recover': ('relieved', .65),
    'welcome': ('delighted', .8), 'doubt': ('skeptical', .95),
}


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-10)


def lock(path, radii, guide, sides=10):
    """Sweep a tapered oval along a lock, with smooth normals across the seam."""
    tangent = unit(np.gradient(path, axis=0))
    x = unit(np.cross(tangent, guide))
    y = np.cross(tangent, x)
    a = np.arange(sides)*2*np.pi/sides
    radius = np.maximum(np.asarray(radii), .00012).reshape(-1, 1, 1)
    v = path[:, None, :] + radius*(np.cos(a)[None, :, None]*x[:, None, :]
                                   + .77*np.sin(a)[None, :, None]*y[:, None, :])
    u = np.roll(v, -1, 1)-np.roll(v, 1, 1)
    n = unit(np.cross(u, np.gradient(v, axis=0)).reshape(-1, 3))
    i = np.arange(len(path)*sides).reshape(-1, sides)[:-1].ravel()
    j = np.where(i % sides == sides-1, i+1-sides, i+1)
    f = np.column_stack((i, j, i+sides, j, j+sides, i+sides)).reshape(-1, 3)
    return v.reshape(-1, 3), n, f


def extensions(style):
    if style == 'buns':
        # Coiled locks wrap a pair of small, tilted knots.
        t = np.linspace(0., 1., 20)
        for side in (-1, 1):
            for k in range(9):
                a = 2*np.pi*k/9 + 1.05*t
                r = .050*np.sin(np.pi*t)
                path = np.column_stack((side*(.134+r*np.cos(a)+.022*t),
                                        .948-.061*np.cos(np.pi*t),
                                        -.073+r*np.sin(a)))
                yield lock(path, .025*np.sin(np.pi*t)**.53 + .002, [0, 0, 1])
    elif style == 'waves':
        t = np.linspace(0., 1., 21)
        for k in range(-8, 9):
            a = k*.206
            height = .322-.080*(k/8)**2 + .022*np.cos(k*2.7)
            r = .106+.049*np.sin(np.pi*t*.83)+.019*np.sin(8*t+.52*k)*t
            path = np.column_stack((np.sin(a)*r + .018*t*np.sin(9*t+.52*k),
                                    .905-height*t,
                                    -.98*np.cos(a)*r-.064*t*t))
            yield lock(path, .034*np.sin(t*np.pi)**.58*(1-.32*t), [np.sin(a), 0, -np.cos(a)])
    else:
        t = np.linspace(0., 1., 58)
        for k in range(3):
            a = t*5*np.pi+k*2*np.pi/3
            r = .033*(1-.54*t)
            path = np.column_stack((r*np.cos(a)+.076*t*t, .896-.344*t,
                                    -.144-.046*np.sin(t*2.2)+.64*r*np.sin(a*2)))
            yield lock(path, .030*(1-.62*t)*np.minimum(1., (1-t)*9), [0, 0, 1])
        # A doubled cord joins all three strands before the loose tips.
        a = np.linspace(0., 2*np.pi, 26)
        for dy in (0., .009):
            yield lock(np.column_stack((.065+.029*np.cos(a), .572+dy+.005*np.sin(a),
                                       -.184+.022*np.sin(a))), .006, [0, 1, 0], 8)
        t = np.linspace(0., 1., 13)
        for k in range(-2, 3):
            path = np.column_stack((.066+t*(.03+.008*k), .585-.10*t,
                                    -.184+.008*k+.018*t*t))
            yield lock(path, .012*np.sin(np.pi*t)**.55, [0, 0, 1], 8)


def style_data(model, manifest, style):
    # Keep the fitted fringe and temples from the same family as the older cuts.
    ref = 'bob' if style == 'waves' else 'ponytail'
    node = model.g['nodes'][manifest['hairNodes'][ref]]
    prim = model.g['meshes'][node['mesh']]['primitives'][0]
    p, n = (model.acc(prim['attributes'][key]) for key in ('POSITION', 'NORMAL'))
    faces = model.acc(prim['indices']).reshape(-1, 3)
    if ref == 'ponytail':
        keep = ~tied_locks(p, faces)
        faces = (keep.cumsum()-1)[faces[np.all(keep[faces], axis=1)]]
        p, n = p[keep], n[keep]
        # Soften glancing highlights between the swept locks at the nape only.
        radial = unit(p - [0., .838, -.012])
        amount = np.clip((-p[:, 2]-.045)/.065, 0., 1.)[:, None]
        alignment = (radial*n).sum(1, keepdims=True)
        amount *= .27+.65*np.clip((.75-alignment)/.58, 0., 1.)
        n = unit(n*(1.-amount)+radial*amount)
    if style == 'braid':
        p[:, 0] *= -1
        n[:, 0] *= -1
        faces = faces[:, ::-1]
    points, normals, triangles = [p], [n], [faces]
    count = len(p)
    start = count
    for v, normal, f in extensions(style):
        triangles.append(f+count)
        count += len(v)
        points.append(v)
        normals.append(normal)
    return (np.vstack(points).astype('<f4'), np.vstack(normals).astype('<f4'),
            np.vstack(triangles).astype('<u2'), start)


def add_style(model, builder, m, style):
    g = builder.g
    p, n, f, start = style_data(model, m, style)
    head = next(i for i, node in enumerate(g['skins'][0]['joints']) if g['nodes'][node]['name']=='head')
    attrs = {'POSITION': p, 'NORMAL': n, 'COLOR_0': hair_shade(p, n),
             'JOINTS_0': np.tile(np.array([head, 0, 0, 0], '<u2'), (len(p), 1)),
             'WEIGHTS_0': np.tile(np.array([1, 0, 0, 0], '<f4'), (len(p), 1))}
    prim = dict(attributes={k: builder.acc(v) for k, v in attrs.items()},
                indices=builder.acc(f.ravel()), material=6)
    name = 'hair-'+style
    index = len(g['nodes'])
    g['nodes'].append(dict(name=name, skin=0, mesh=len(g['meshes'])))
    g['scenes'][g['scene']]['nodes'].append(index)
    g['meshes'].append(dict(name=name, primitives=[prim]))
    m['hairNodes'][style] = index
    return p, n, start


def fit_hats(m, folder, style, prim, p, n, start, index=0, tail=None):
    hats = ('golf-cap', 'golf-visor', 'workshop', 'racing-helmet') if style in STYLES else ('golf-visor',)
    for hat in hats:
        def shape(v):
            if hat == 'racing-helmet':
                return helmet_hair(v)
            if hat == 'workshop':
                q = under_hat(v)
            elif hat == 'golf-visor':
                # The brim extends below the band. Tuck the fringe under both,
                # including triangles that cross the band between sample rows.
                x, y, z = v.T
                belt = np.clip(np.minimum((y-.815)/.028, (.956-y)/.034), 0., 1.)
                radius = np.hypot(x/.138, z/.157)
                extra = np.maximum(radius-.89, 0.)
                squeeze = (extra**2 / (.075+extra)) / np.maximum(radius, 1.e-8)
                q = v.copy()
                q[:, (0, 2)] *= (1.-belt*squeeze)[:, None]
                if tail is not None:
                    q[tail] = v[tail]
            else:
                q = .965*fit_positions(v, hat)+.035*v
            if style == 'buns':
                q[start:] = v[start:]+[0, -.133, -.029]
            return q
        key = hat+'/'+style
        patches = [] if index == 0 else m['headwearFits'][key]
        for attr, data, src in zip(('POSITION', 'NORMAL'), transformed(p, n, shape), (p, n)):
            filename = f'fit-{hat}-{style}-{index}-{attr.lower()}.bin'
            raw = data.tobytes()
            (folder/filename).write_bytes(raw)
            m['files'][filename] = digest(raw)
            patches.append(dict(accessor=prim['attributes'][attr], file=filename, sha256=digest(raw),
                                sourceSha256=digest(src.tobytes()), min=data.min(0).tolist(), max=data.max(0).tolist()))
        m['headwearFits'][key] = patches
        if hat == 'racing-helmet':
            m['headwearFits']['rose-'+hat+'/'+style] = patches


def motion(builder, prim, style, p, n, start, tail=None):
    # Two signed directions. Root vertices and ornaments never move.
    x, y, z = p.T
    loose = np.clip((.830-y)/.139, 0., 1.)**1.6
    reach = loose * (.007 if style in ('swept','crop') else .013)
    if style == 'ponytail':
        reach[tail] = .065*np.clip((.98-y[tail])/.27 + (-z[tail]-.225)*2., 0., 1.)**1.4
    elif style in ('waves', 'braid'):
        reach[start:] = (.054 if style=='waves' else .085)*np.clip((.814-y[start:])/.295,0.,1.)**1.7
    if prim['material'] == 7:
        reach[:] = 0.
    targets = []
    for axis in (0, 2):
        d = np.zeros_like(p)
        d[:, axis] = reach*(1. if axis == 0 else .72)
        d[:, 1] = d[:, axis]*np.clip(p[:, axis]*1.45, -.35, .35)
        # A small tip rotation keeps the highlights attached to the moving lock.
        angle = d[:, axis]*2.25
        rot = np.zeros_like(n)
        rot[:, axis] = -angle*n[:, 1]
        rot[:, 1] = angle*n[:, axis]
        targets.append(dict(POSITION=builder.acc(d, sparse=True), NORMAL=builder.acc(rot, sparse=True)))
    prim['targets'] = targets


def build(source, output):
    m = json.loads((source/'manifest.json').read_text())
    if m['revision'] != 19 or source.resolve() == output.resolve():
        raise ValueError('Use a separate unmodified revision 19 source pack')
    model = GLB(source/'template.glb')
    builder = Builder.__new__(Builder)
    builder.g, builder.b = copy.deepcopy(model.g), bytearray(model.b)
    g = builder.g
    face = g['extras']['trainerFace']
    face['expressions'].update(POSES)
    for name, (expression, hold) in REACTIONS.items():
        face['reactions'][name] = dict(expression=expression, hold=hold)
    with TemporaryDirectory(dir=output) as tmp:
        folder = Path(tmp)
        fresh = {style: add_style(model, builder, m, style) for style in STYLES}
        for style, node in m['hairNodes'].items():
            mesh = g['meshes'][g['nodes'][node]['mesh']]
            mesh.update(weights=[0.,0.], extras=dict(targetNames=['HairSide','HairBack']))
            for index, prim in enumerate(mesh['primitives']):
                tail = None
                if style in fresh:
                    p, n, start = fresh[style]
                else:
                    p, n = (model.acc(prim['attributes'][key]) for key in ('POSITION','NORMAL'))
                    start = len(p)
                    if style == 'ponytail':
                        tail = tied_locks(p, model.acc(prim['indices']))
                fit_hats(m, folder, style, prim, p, n, start, index, tail)
                motion(builder, prim, style, p, n, start, tail)
        template = folder/'template.glb'
        builder.save(template)
        m['files']['template.glb'] = digest(template.read_bytes())
        m['revision'] = 20
        encoded = json.dumps(m, indent=0, separators=(',', ':'))+'\n'
        print('template',template.stat().st_size,'manifest',len(encoded.encode()))
        assert template.stat().st_size <= 64*1024**2 and len(encoded.encode()) < 65536
        for item in folder.iterdir():
            item.replace(output/item.name)
        (folder/'manifest.json').write_text(encoded)
        (folder/'manifest.json').replace(output/'manifest.json')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path, help='working copy of the revision 19 pack')
    args = parser.parse_args()
    build(args.source, args.output)
