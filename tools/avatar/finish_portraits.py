# SPDX-License-Identifier: GPL-3.0-or-later
"""Build portrait revision 19 from a separate revision 18 pack, preserving the head."""
import argparse
import copy
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from build_pack import Builder, GLB
from fit_eyelids import REFERENCE
from fit_racing_helmets import digest, transformed
from restore_painted_face import Surface


def replace(builder, index, values):
    """Keep the indices used by palette and headwear patches stable."""
    a = builder.g['accessors'][index]
    view = builder.g['bufferViews'][a['bufferView']]
    raw = values.astype('<f4').tobytes()
    assert len(raw) == view['byteLength'] and not a.get('byteOffset') and 'byteStride' not in view
    start = view.get('byteOffset', 0)
    builder.b[start:start+len(raw)] = raw
    if 'min' in a:
        a.update(min=values.min(0).tolist(), max=values.max(0).tolist())


def mouth(model, builder, manifest):
    g = model.g
    body = g['meshes'][manifest['preparedBodyMesh']]['primitives'][0]['attributes']
    surface = Surface(model.acc(body['POSITION']), model.acc(body['NORMAL']),
                      np.load(REFERENCE)['indices'].reshape(-1, 3))
    mesh = next(g['meshes'][node['mesh']] for node in g['nodes'] if node['name'] == 'Face_Mouth')
    outline = mesh['primitives'][0]
    assert g['materials'][outline['material']]['name'] == 'Mouth Contour'
    # Same eight concentric rings as build_expressions.fill_polygon. A rounded
    # stroke keeps the smile continuous when the head spans only 100-200 pixels.
    v = np.r_[0., np.outer(np.arange(1, 9)/8, np.sin(np.arange(64)*np.pi/32)).ravel()]
    poses = dict(zip(mesh['extras']['targetNames'], outline['targets']))
    original = outline['attributes']
    base = model.acc(original['POSITION'])
    normals = model.acc(original['NORMAL'])
    strokes = {'rest': .00070, 'mouth_smile': .00076, 'mouth_flat': .00061,
               'mouth_frown': .00060, 'mouth_smirk': .00062, 'mouth_cat_smile': .00058}
    for name, ids in [('rest', original), *poses.items()]:
        points = base.copy()
        n = normals.copy()
        if name != 'rest':
            points += model.acc(ids['POSITION'])
            n += model.acc(ids['NORMAL'])
        if name in strokes:
            points[:, 1] += v * strokes[name]
            if name == 'rest':
                points[:, 0] *= .93
                points[:, 1] += .00065 * (points[:, 0] / .025)**2
            points, n = surface.fit(points, .00165)
        if name == 'rest':
            new_base, new_normals = points, n
        else:
            # Preserve the absolute open mouth poses, including tooth alignment.
            points, n = points-new_base, n-new_normals
        replace(builder, ids['POSITION'], points)
        replace(builder, ids['NORMAL'], n)


def iris(model, builder, manifest):
    # Sample a little more of each existing painted catchlight below the lid.
    # Warp only the UVs inside the pupil. The gaze, iris perimeter and lids stay put.
    seen = set()
    for nodes in manifest['eyeNodes'].values():
        mesh = model.g['meshes'][model.g['nodes'][nodes[1]]['mesh']]
        for prim in mesh['primitives']:
            index = prim['attributes']['TEXCOORD_0']
            if index in seen:
                continue
            seen.add(index)
            uv = model.acc(index)
            for x, y in [(633, 967), (1422, 968)]:
                centre = np.array([x, y+19])
                offset = uv * 2048 - centre
                weight = np.exp(-np.sum(offset**2, axis=1)/(66**2))
                uv -= ((offset*.24 + [0, 19]) * weight[:, None]) / 2048
            replace(builder, index, uv)


def hair_shade(points, normals):
    # Bake soft depth between locks into the existing tint, without new passes.
    dist, near = cKDTree(points).query(points, k=48)
    rays = points[near]-points[:, None, :]
    cosine = np.einsum('ijk,ik->ij', rays, normals)/np.maximum(dist, 1e-6)
    shadow = np.maximum(cosine, 0)*np.exp(-dist/.022)
    depth = np.clip(shadow.mean(1)*4., 0, 1)
    light = np.clip((points[:, 1]-.73)/.22, 0, 1)
    value = (.79+.21*light)*(1-.37*depth)
    return np.repeat(value[:, None], 3, axis=1).astype('<f4')


def tied_locks(points, triangles):
    # The tail and the hair over the skull overlap in depth. Move whole locks
    # below the rear brim without pulling the hairline off the back of the head.
    _, indices = np.unique(np.round(points, 6), axis=0, return_inverse=True)
    faces = indices.reshape(-1)[triangles.reshape(-1, 3)]
    graph = coo_matrix((np.ones(faces.size), (faces.ravel(), faces[:, [1, 2, 0]].ravel())))
    count, groups = connected_components(graph, directed=False)
    labels = groups[indices.reshape(-1)]
    front = np.full(count, -np.inf)
    np.maximum.at(front, labels, points[:, 2])
    return front[labels] < -.12


def under_hat(p):
    # Ease the crown into a shared band, preserving the loose fringe.
    q = p.copy()
    excess = np.maximum(q[:, 1]-.900, 0.)
    q[:, 1] += .181*excess/(.181+excess)-excess
    radius = np.hypot(p[:, 0]/.139, p[:, 2]/.147)
    tuck = np.clip((q[:, 1]-.852)/.046, 0, 1)
    scale = 1-tuck*.90*(1-1/np.maximum(radius, 1))
    q[:, (0, 2)] *= scale[:, None]
    return q


def hair(model, builder, manifest, output):
    for style, node in manifest['hairNodes'].items():
        mesh = builder.g['meshes'][model.g['nodes'][node]['mesh']]
        patches = []
        for i, prim in enumerate(mesh['primitives']):
            a = prim['attributes']
            pos, normal = (model.acc(a[k]) for k in ('POSITION', 'NORMAL'))
            if model.g['materials'][prim['material']]['name'] != 'HairClip':
                assert 'COLOR_0' not in a
                a['COLOR_0'] = builder.acc(hair_shade(pos, normal))
            fitted, directions = transformed(pos, normal, under_hat)
            if style == 'ponytail':
                tail = tied_locks(pos, model.acc(prim['indices']))
                fitted[tail] = pos[tail] + [0, -.156, .017]
                directions[tail] = normal[tail]
            for key, data in zip(('POSITION', 'NORMAL'), (fitted, directions)):
                name = f'fit-workshop-{style}-{i}-{key.lower()}.bin'
                raw = data.tobytes()
                (output/name).write_bytes(raw)
                manifest['files'][name] = digest(raw)
                patches.append(dict(accessor=a[key], file=name, sha256=digest(raw),
                                    sourceSha256=digest(model.acc(a[key]).tobytes()),
                                    min=data.min(0).tolist(), max=data.max(0).tolist()))
        manifest['headwearFits']['workshop/'+style] = patches


def build(source, output):
    manifest = json.loads((source/'manifest.json').read_text())
    if manifest['revision'] != 18 or source.resolve() == output.resolve():
        raise ValueError('Expected a separate revision 18 source')
    model = GLB(source/'template.glb')
    builder = Builder.__new__(Builder)
    builder.g, builder.b = copy.deepcopy(model.g), bytearray(model.b)
    mouth(model, builder, manifest)
    iris(model, builder, manifest)
    if (output/'manifest.json').read_bytes() != (source/'manifest.json').read_bytes():
        raise ValueError('Output must be a copy of the revision 18 pack')
    # Replace files, never overwrite the backup through shared hard links.
    with TemporaryDirectory(dir=output) as folder:
        staging = Path(folder)
        hair(model, builder, manifest, staging)
        template = staging/'template.glb'
        builder.save(template)
        manifest['files']['template.glb'] = digest(template.read_bytes())
        manifest['revision'] = 19
        encoded = json.dumps(manifest, indent=2)+'\n'
        assert len(encoded.encode()) < 65536
        for item in staging.iterdir():
            item.replace(output/item.name)
        (staging/'manifest.json').write_text(encoded)
        (staging/'manifest.json').replace(output/'manifest.json')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path, help='working copy of the source pack')
    args = parser.parse_args()
    build(args.source, args.output)
