# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the Pier 03 twin-valance sundress into avatar pack 22.

Use a stock revision 21 pack as input and a separate working copy as output.
The bodice keeps its existing skin. Both forms of the skirt share exactly the
same folds, cloth masks and hems. No second outfit or runtime mesh builder.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_pack import GLB, Builder
from garment_motion import CHANNELS as BASE

OUTFITS = ('sundress', 'sundress-skirt')
EXTENSION = ['Valance' + key for key in (
    'Palm.L', 'Palm.R', 'Heel.L', 'Heel.R', 'Kneel.L', 'Kneel.R',
    'Breeze', 'Sway', 'Stride.L', 'Stride.R',
)]
CHANNELS = BASE + EXTENSION


def smooth(x, low, high):
    f = np.clip((x-low)/(high-low), 0, 1)
    return f*f*(3-2*f)


def normal(grid):
    along = np.roll(grid, -1, axis=1)-np.roll(grid, 1, axis=1)
    axis = np.cross(np.gradient(grid, axis=0), along)
    return axis / np.maximum(1e-10, np.linalg.norm(axis, axis=-1, keepdims=True))


def float32(v):
    return np.ascontiguousarray(v.reshape(-1, v.shape[-1]), dtype='<f4')


def pattern(upper):
    """Pier 03's ten irregular folds, rolled lip and inset pearl trim."""
    columns = 128
    lines = [.0, .05, .1, .15, .2, .25, .3, .35, .4, .45, .5, .55, .6, .67, .73, .79,
             .84, .885, .909, .916, .947, .981, 1.]
    rows = len(lines)
    a, t = np.meshgrid(2*np.pi*np.arange(columns)/columns, lines+[1.]*4)
    lip = np.maximum(0, np.arange(rows+4)-rows+1).reshape(-1, 1)*np.pi*.25
    phase = 10*a + (0 if upper else 1.37) + .40*np.sin(4*a) + .43*np.sin(3*a+1.34*t) + .83*t
    fold = .93*np.cos(phase) + .052*np.cos(phase*2+.5) + .19*np.cos(7*a+2*t)
    r = .090 + .036*t + (.055 if upper else .092)*t**1.51 + .013*t**6
    r += (.001+.025*t**1.41)*fold + .002*np.sin(lip)
    y = .514-.153*t if upper else .480-.220*t
    y += (.017*np.cos(phase+1.11)+.009*np.sin(3*a+1)+.004*np.sin(5*a-2))*smooth(t, 0, 1)
    y += (1-smooth(t, 0, .2))*.007*np.cos(a) + .008*smooth(t, .86, 1)*np.sin(5*a+1.2)
    y -= .002*(1-np.cos(lip))
    if upper:
        r += .007*smooth(t, .30, .84)*np.clip(-fold, 0, 1)
    else:
        r -= .002*smooth(t, .05, .41)*(1.-smooth(t, .65, 1.))
    twist = a-.039*np.cos(phase+1.5)*t*t
    v = np.stack((np.sin(twist)*r, y, np.cos(twist)*r*(.815+.131*t)+.012), axis=-1)
    # The waist tucks under the lower seam of both loose tops and fitted
    # bodices. Keep full volume at the hem, with a clean edge at the belt.
    v[:, :, 0] *= 1+.045*smooth(t, .08, .3)*(1.-smooth(t, .6, .87))
    if upper:
        amount = smooth(t, .0, .36)
        y = .492-.080*t-.051*t*t
        lining = np.stack((np.sin(a)*(.087+.010*amount), y,
                           np.cos(a)*(.067+.011*amount)+.020), axis=-1)
        mix = smooth(t, .270, .528)[..., None]
        lining[:, :, 1] += (v[:, :, 1]-(.514-.153*t))*smooth(t, 0., .52)
        v[:, :, 1] = lining[:, :, 1]
        v = lining + (v-lining)*mix
    else:
        lining = np.stack((.079*np.sin(a), v[:, :, 1], np.cos(a)*.058+.018), axis=-1)
        v = lining+(v-lining)*smooth(t, .0, .225)[..., None]
        v[:, :, 2] -= .010*smooth(t, .05, .22)*(1.-smooth(t, .30, .57))*smooth(np.cos(a), .48, .96)
    shade = .876+.109*fold+.013*np.sin(3*a+1.3)
    if not upper:
        shade *= .69+.31*smooth(t, .47, .964)
    occlusion = 1-.138*smooth(t, .09, .88)*(.5-.5*np.cos(phase))
    if not upper:
        occlusion -= .131*(1-smooth(t, .51, .935))
    # A dye-neutral colour multiplier, stored in linear colour as required
    # by glTF. Embroidery, turned edge and overlap remain visible on any dye.
    neutral = np.clip((.415+.585*shade)**2.18 * occlusion, .24, 1)
    colour = np.repeat(neutral[:, :, None], 3, axis=-1)
    if not upper:
        colour *= .85
    stitch = (t > .90) & (t < .92)
    colour[stitch] += (1-colour[stitch]) * (.30+.28*np.cos(64*a[stitch, None]))
    col = np.arange((len(t)-1)*columns).reshape(-1, columns)
    right = np.roll(col, -1, axis=1)
    faces = np.stack((col, col+columns, right, right, col+columns, right+columns), axis=-1)
    middle = (t[:-1]+t[1:])*.5
    pearl = ((middle > .67) & (middle < .79) & upper) | ((middle > .98) & (middle < 1.))
    return v, faces, colour, pearl, a, t


def response(v, a, t, top):
    """Match the two hanging panels at the waist. Drive each half separately."""
    s, c = np.sin(a), np.cos(a)
    side = smooth(s, -.49, .49)
    front = smooth(c, -.26, .94)
    free = smooth(t, .025, 1.)
    for key, (dx, dz) in zip(BASE, ((-1, 0), (1, 0), (0, -1), (0, 1))):
        drag = free*(.007+.012*smooth(dx*s+dz*c, -.8, .9))
        y = drag * (.96 if dz<0 else .24)
        yield key, np.stack((dx*drag, y, dz*drag), axis=-1)
    h = .516-v[:, :, 1]
    for letter, half in [('L', side), ('R', 1-side)]:
        raised = (.018+.052*np.sin(np.pi*np.clip(h/.32, 0, 1)))*smooth(h, .006, .088)
        outward = .118*smooth(h, .004, .148)
        panel = half*front
        # Bone correctives respond immediately. The garment spring supplies
        # the remaining lift once the knee reaches its highest point.
        lift = np.stack((panel*s*.035*smooth(h, .036, .131), panel*raised, panel*outward), axis=-1)
        yield 'HipHigh.' + letter, .41*lift
        yield 'ClothKnee' + letter, .59*lift
        # The curled edge falls below the wrist and gathers in against
        # the side. The lower skirt retains enough volume to clear the leg.
        weight = smooth(np.abs(s), .49, .94)*half*smooth(h, .050, .162)*(1.-.85*smooth(h, .163, .28))
        bend = np.stack((-s*weight*.025, -weight*.049, -c*weight*.018), axis=-1)
        yield 'ValancePalm.' + letter, bend
        rear = (1-front)*half*free
        heel = np.stack((.012*s*rear, (.046 if top else .077)*rear, -.017*rear), axis=-1)
        yield 'ValanceHeel.' + letter, heel
        # Kneeling: bring just the fabric over the raised thigh forward.
        arc = smooth(t, 0., .29)*(1.-smooth(t, .34, 1.))
        support = half*smooth(c, .12, .78)*(1. if top else .39)
        lap = np.stack((.064*s*arc, .093*arc, .043*arc), axis=-1)*support[..., None]
        foot = half*smooth(c, .12, .76)*smooth(t, .25, .72)
        lap += np.stack((.079*s*foot, -.014*foot, .032*foot), axis=-1)
        # Compress the high side until each cuff clears the upper hem.
        flank = half*smooth(np.abs(s), .75, .97)*smooth(h, .032, .133)
        lap -= np.stack((s*flank*.054, flank*.016, flank*.018), axis=-1)
        yield 'ValanceKneel.' + letter, lap
        spread = half*smooth(np.abs(s), .58, .92)*smooth(h, .024, .14)
        yield 'ValanceStride.' + letter, np.stack((.080*s*spread, .014*spread, .018*c*spread), axis=-1)
    for phi, key in [(0., 'Breeze'), (np.pi/2, 'Sway')]:
        wave = np.sin(3*a+2.1*t+phi)
        yield 'Valance' + key, .005*free[..., None]*np.stack((np.sin(-3*a+phi), wave, wave), axis=-1)


def valances(writer, mesh, materials):
    """Use one drawable per material for both tiers, sharing seam normals."""
    names = mesh['extras']['targetNames']
    panels = [pattern(True), pattern(False)]
    for material, trim in [('dress', False), ('ivory', True)]:
        attributes = {k: [] for k in ['POSITION', 'NORMAL', 'COLOR_0']}
        triangles, poses, offset = [], {}, 0
        for tier, (grid, faces, colour, pearl, a, t) in enumerate(panels):
            indices, local = np.unique(faces[pearl == trim].ravel(), return_inverse=True)
            # Drafts and static cards strip all morph targets. Tuck the cloth
            # against the relaxed hands in the bind mesh. The two independent
            # palm channels release it when the wearer lifts either hand.
            deformations = dict(response(grid, a, t, tier == 0))
            palms = ('ValancePalm.L', 'ValancePalm.R')
            rest = grid + deformations[palms[0]] + deformations[palms[1]]
            base = normal(grid)
            if trim:
                colour = .53+.42*colour
            for k, value in zip(attributes, [rest, normal(rest), colour]):
                attributes[k].append(float32(value)[indices])
            triangles.append(local.astype('<u4') + offset)
            offset += len(indices)
            for key, delta in deformations.items():
                change = normal(grid + delta) - base
                if key in palms:
                    delta, change = -delta, -change
                pose = poses.setdefault(key, {'POSITION': [], 'NORMAL': []})
                pose['POSITION'].append(float32(delta)[indices])
                pose['NORMAL'].append(float32(change)[indices])
        packed = {k: writer.acc(np.concatenate(v)) for k, v in attributes.items()}
        ids = np.zeros((offset, 4), dtype='<u2')
        ids[:, 0] = 1  # pelvis
        packed['JOINTS_0'] = writer.acc(ids)
        packed['WEIGHTS_0'] = writer.acc(ids.astype('<f4'))
        empty = writer.acc(np.zeros((offset, 3), dtype='<f4'), sparse=True)
        targets = [({'POSITION': empty} if name not in poses else
                    {k: writer.acc(np.concatenate(v), sparse=True) for k, v in poses[name].items()})
                   for name in names]
        mesh['primitives'].append(dict(attributes=packed, indices=writer.acc(np.concatenate(triangles)),
                                       material=materials[material], targets=targets))


def preview_channels(template):
    """Also support SDK clients that play the clips without a live solver."""
    skin, = template.g['skins']
    nodes = template.g['nodes']
    inverse = template.acc(skin['inverseBindMatrices']).reshape(-1, 4, 4)
    rests = np.linalg.inv(inverse.transpose(0, 2, 1))
    bind = {nodes[k]['name']: m for k, m in zip(skin['joints'], rests)}
    shin = {n['name']: np.array(n['translation']) for n in nodes if n['name'].startswith('shin.')}
    for clip in template.g['animations']:
        channels = {}
        for link in clip['channels']:
            target = link['target']
            name = nodes[target['node']]['name']
            if target['path'] != 'rotation' or name not in ('thigh.L', 'thigh.R'):
                continue
            sampler = clip['samplers'][link['sampler']]
            rotation = template.acc(sampler['output'])
            if sampler.get('interpolation') == 'STEP':
                assert np.allclose(rotation, rotation[0])
                rotation = rotation[:1]
            # Local knee in pelvis bind space, as in avatar_correctives.gd.
            side = name[-1]
            axis = bind['pelvis'][:3, :3] @ Rotation.from_quat(rotation).as_matrix()
            offset = axis @ shin['shin.' + side]
            knee = bind[name][:3, 3] + offset
            channels['ClothKnee' + side] = smooth(offset[:, 2], .045, .19)
            channels['ValanceKneel.' + side] = smooth(knee[:, 1], .411, .54)
            channels['ValanceStride.' + side] = smooth(abs(knee[:, 0]), .104, .188)
        yield clip['name'], channels


def garment(source, outfit, poses, out):
    # The SDK matches fitted joint streams by hash. Preserve those exact
    # position, joint, and weight arrays by cutting at the existing seam.
    master = GLB(source / 'wear-sundress-top.glb')
    model = copy.deepcopy(master.g)
    writer = Builder(model)
    skin, = model['skins']
    assert model['nodes'][skin['joints'][1]]['name'] == 'pelvis'
    skin['inverseBindMatrices'] = writer.acc(master.acc(skin['inverseBindMatrices']), 'MAT4')
    mesh, = model['meshes']
    mesh['name'] = outfit
    node, = [node for node in model['nodes'] if 'mesh' in node]
    node['name'] = outfit
    names = mesh['extras']['targetNames']
    n = len(names)
    names.extend(CHANNELS)
    mesh['weights'].extend([.0]*len(CHANNELS))
    for clip in model['animations']:
        sampler, = clip['samplers']
        sampler['input'] = writer.acc(master.acc(sampler['input']))
        weights = master.acc(sampler['output']).reshape(-1, n)
        padded = np.pad(weights, ((0, 0), (0, len(CHANNELS))))
        for key, values in poses[clip['name']].items():
            padded[:, names.index(key)] = values
        sampler['output'] = writer.acc(padded.ravel())
    materials = {item['name']: k for k, item in enumerate(model['materials'])}
    originals, mesh['primitives'] = mesh['primitives'], []
    if outfit == 'sundress':
        for p in originals:
            # Drop the previous pale waistband, keeping the little bow.
            if p['material'] == materials['dress-light']:
                width = np.ptp(master.acc(p['attributes']['POSITION'])[:, 0])
                if width > .10:
                    continue
            for key, index in p['attributes'].items():
                p['attributes'][key] = writer.acc(master.acc(index))
            p['indices'] = writer.acc(master.acc(p['indices']))
            for target in p['targets']:
                for key, index in target.items():
                    target[key] = writer.acc(master.acc(index), sparse=True)
            count = model['accessors'][p['attributes']['POSITION']]['count']
            empty = writer.acc(np.zeros((count, 3), dtype='<f4'), sparse=True)
            p['targets'].extend([dict(POSITION=empty) for _ in CHANNELS])
            mesh['primitives'].append(p)
    model['materials'][materials['dress']]['pbrMetallicRoughness']['roughnessFactor'] = .76
    valances(writer, mesh, materials)
    writer.save(out)


def build(source, out):
    manifest = json.loads((source / 'manifest.json').read_bytes())
    if manifest['revision'] != 21 or source.resolve() == out.resolve():
        raise ValueError('Supply a separate stock revision 21 and working copy')
    for name in ('template.glb', 'wear-sundress-top.glb'):
        if hashlib.sha256((source / name).read_bytes()).hexdigest() != manifest['files'][name]:
            raise ValueError(f'Unexpected input {name}')
    poses = dict(preview_channels(GLB(source / 'template.glb')))
    files = [f'wear-{name}.glb' for name in OUTFITS] + ['manifest.json']
    for name in files:
        path = out / name
        if path.is_symlink() or (path.exists() and path.stat().st_nlink > 1):
            raise ValueError(f'Expected a writable private copy of {path}')
    for outfit in OUTFITS:
        row = manifest['wearables'][outfit]
        file = out / f'wear-{outfit}.glb'
        assert row['file'] == file.name
        garment(source, outfit, poses, file)
        row['sha256'] = manifest['files'][file.name] = hashlib.sha256(file.read_bytes()).hexdigest()
    manifest['revision'] = 22
    data = json.dumps(manifest, indent=0, separators=(',', ':')) + '\n'
    assert len(data.encode('utf-8')) <= 65536
    (out / 'manifest.json').write_bytes(data.encode('utf-8'))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    build(args.source, args.output)
