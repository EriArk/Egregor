"""Validate face integration, palette bindings and every shipped garment hash."""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np
from build_pack import GLB
from garment_motion import CHANNELS, DRAPED
from orchard_sundress import EXTENSION, OUTFITS
from check_garment_fit import depth_profile


def check_tailoring(pack, manifest):
    # Validate the wearable itself, including extra surfaces, independently of
    # which combinations happen to be visible in the wardrobe demo.
    count = 0
    valances = {}
    for key, entry in manifest['wearables'].items():
        assert manifest['files'][entry['file']] == entry['sha256'], key
        garment = GLB(pack / entry['file'])
        model = garment.g
        bones = [model['nodes'][i]['name'] for i in model['skins'][0]['joints']]
        assert len(bones) == 54, key
        mesh, = model['meshes']
        targets = 0 if entry.get('workshop') else 46
        if manifest['revision'] >= 18 and key in DRAPED:
            expected = CHANNELS
            if manifest['revision'] >= 22 and key in OUTFITS:
                expected = CHANNELS + EXTENSION
                assert entry['tintRole'] == ('shirtColor' if key == 'sundress' else 'shortsColor')
                assert entry['tintMaterial'] == 'dress'
                valances[key] = check_valances(garment, mesh)
            assert mesh['extras']['targetNames'][targets:] == expected, key
            targets += len(expected)
        assert len(mesh.get('extras', {}).get('targetNames', [])) == targets, key
        for part in mesh['primitives']:
            a = part['attributes']
            v, n, j, w = [garment.acc(a[k]) for k in ('POSITION', 'NORMAL', 'JOINTS_0', 'WEIGHTS_0')]
            assert len(v) == len(n) == len(j) == len(w) > 0, key
            assert np.isfinite(v).all() and np.allclose(np.linalg.norm(n, axis=1), 1, atol=.01), key
            assert j.max() < len(bones) and w.min() >= 0 and np.allclose(w.sum(1), 1, atol=.0003), key
            indices = garment.acc(part['indices'])
            assert len(indices) % 3 == 0 and indices.max() < len(v), key
            assert len(part.get('targets', [])) == targets, key
            for t in part.get('targets', []):
                assert all(model['accessors'][idx]['count'] == len(v) for idx in t.values()), key
            if entry.get('workshop'):
                # Raising either hand must never lift a hem, purse or trouser leg.
                slot = entry['slot']
                allowed = {
                    'top': {'pelvis', 'spine', 'chest', 'thigh', 'clavicle', 'shoulder_blend', 'upper_arm', 'forearm'},
                    'bottom': {'pelvis', 'thigh', 'shin', 'foot', 'toes'},
                    'shoes': {'thigh', 'shin', 'foot', 'toes'},
                    'headwear': {'head'},
                }[slot]
                used = {bones[k].split('.')[0] for k in np.unique(j[w > 0])}
                assert used <= allowed, (key, used - allowed)
                if slot == 'top':
                    ends = np.array([b.startswith(('upper_arm.', 'forearm.')) for b in bones])
                    on_arm = (ends[j] & (w > 0)).any(1)
                    assert not (on_arm & (v[:, 1] < .415)).any(), key
            count += 1
    if manifest['revision'] >= 22:
        assert valances['sundress'] == valances['sundress-skirt'], 'Divergent skirt assets'
    return count


def check_valances(garment, mesh):
    """Both cuts must share moving cloth and piping, including the native clips."""
    names = mesh['extras']['targetNames']
    panels = mesh['primitives'][-2:]
    result = hashlib.sha256()
    for panel, material in zip(panels, ('dress', 'ivory')):
        assert garment.g['materials'][panel['material']]['name'] == material
        attrs = panel['attributes']
        v = garment.acc(attrs['POSITION'])
        assert .20 < v[:, 1].min() < .26 and np.ptp(v[:, 0]) > .45
        assert np.allclose(garment.acc(attrs['JOINTS_0'])[:, 0], 1), 'Hem must follow pelvis'
        result.update(garment.acc(panel['indices']).tobytes())
        for attr in ('POSITION', 'NORMAL', 'COLOR_0', 'JOINTS_0', 'WEIGHTS_0'):
            result.update(garment.acc(attrs[attr]).tobytes())
        for name in CHANNELS + EXTENSION:
            target = panel['targets'][names.index(name)]
            for attr in ('POSITION', 'NORMAL'):
                delta = garment.acc(target[attr])
                assert np.isfinite(delta).all() and np.any(delta), (material, name)
                result.update(delta.tobytes())
    sit, = [clip for clip in garment.g['animations'] if clip['name'] == 'Sit']
    track = garment.acc(sit['samplers'][0]['output']).reshape(-1, len(names))
    for side in 'LR':
        assert track[:, names.index('ClothKnee' + side)].max() > .8
    return result.digest()


def check(pack, output):
    m=json.loads((pack/'manifest.json').read_text());assert m['revision']>=9
    for name, digest in m['files'].items():
        assert Path(name).name==name
        assert hashlib.sha256((pack/name).read_bytes()).hexdigest()==digest,name
    model=GLB(pack/'template.glb');g=model.g
    body=g['meshes'][m['preparedBodyMesh']]
    p=model.acc(body['primitives'][0]['attributes']['POSITION'])
    faces=np.concatenate([model.acc(t['indices']).reshape(-1,3) for t in body['primitives']])
    errors=[];reference=None
    if m['revision'] >= 10:
        from check_face_reference import check as check_reference
        reference=check_reference(pack)
    else:
        # Historical revision 9 validation, superseded by the owner reference.
        ys=np.linspace(.778,.835,65)
        for x in [-.03,-.02,0,.02,.03]:
            z=depth_profile(p,faces,x,ys)[:,1]
            target=.11913+(ys-.770)*((.12426-.11913)/(.840-.770))-4*x*x
            errors.append(float(abs(z-target).max()))
        assert max(errors)<.00025,errors
    palette={p['accessor'] for p in m['vertexPalette']}
    colours={p['attributes']['COLOR_0'] for mesh in g['meshes'] for p in mesh['primitives'] if 'COLOR_0' in p['attributes']}
    assert palette<=colours,'Palette refers to obsolete pre-subdivision colours'
    for patches in m['headwearFits'].values():
        for patch in patches:
            assert hashlib.sha256(model.acc(patch['accessor']).astype('<f4').tobytes()).hexdigest()==patch['sourceSha256']
    for mesh in g['meshes']:
        for prim in mesh['primitives']:
            count=g['accessors'][prim['attributes']['POSITION']]['count']
            assert all(g['accessors'][a]['count']==count for a in prim['attributes'].values())
            assert all(g['accessors'][a]['count']==count for t in prim.get('targets',[]) for a in t.values())
            assert model.acc(prim['indices']).max()<count
    assert len(g['skins'][0]['joints'])==54 and len(g['animations'])==8
    assert len(m['eyeNodes'])==14 and len(g['extras']['trainerFace']['expressions'])==(20 if m['revision']>=20 else 14)
    if m['revision'] >= 20:
        assert set(m['hairNodes']) >= {'swept','ponytail','crop','bob','buns','waves','braid'}
        face = g['extras']['trainerFace']
        assert set(face['reactions']) >= {'discover','concentrate','succeed','recover','welcome','doubt'}
        for event in face['reactions'].values():
            assert event['expression'] in face['expressions'] and event['hold'] > 0
        for hair, node in m['hairNodes'].items():
            mesh = g['meshes'][g['nodes'][node]['mesh']]
            assert mesh['extras']['targetNames'] == ['HairSide', 'HairBack'] and mesh['weights'] == [0, 0]
            for hat in ('golf-cap','golf-visor','racing-helmet','rose-racing-helmet','workshop'):
                assert m['headwearFits'][hat+'/'+hair], (hat, hair)
            for prim in mesh['primitives']:
                assert len(prim['targets']) == 2
                for axis, target in zip((0, 2), prim['targets']):
                    delta = model.acc(target['POSITION'])
                    assert np.isfinite(delta).all() and np.isfinite(model.acc(target['NORMAL'])).all()
                    assert np.max(np.abs(delta)) <= .086
                    if prim['material'] == 7:
                        assert not delta.any(), hair
                    else:
                        assert delta[:,axis].max() > 0 and (delta == 0).all(axis=1).any(), hair
            for patch in m['headwearFits']['golf-visor/'+hair]:
                if 'position' not in patch['file']: continue
                x, y, z = np.fromfile(pack/patch['file'], dtype='<f4').reshape(-1, 3).T
                fringe = (y > .858) & (y < .91) & (z > .06)
                assert (np.hypot(x[fringe]/.138, z[fringe]/.157) < 1.).all(), hair
    if m['revision'] >= 19:
        assert (pack/'manifest.json').stat().st_size <= 65536
        for hair, node in m['hairNodes'].items():
            primitives = g['meshes'][g['nodes'][node]['mesh']]['primitives']
            shade = model.acc(primitives[0]['attributes']['COLOR_0'])
            assert np.isfinite(shade).all() and .4 < shade.min() < shade.max() <= 1, hair
            patches = m['headwearFits']['workshop/'+hair]
            expected = {p['attributes'][k] for p in primitives for k in ('POSITION', 'NORMAL')}
            assert {entry['accessor'] for entry in patches} == expected
            for entry in patches:
                values = np.fromfile(pack/entry['file'], dtype='<f4')
                assert values.size == model.acc(entry['accessor']).size and np.isfinite(values).all()
                assert m['files'][entry['file']] == entry['sha256']
    assert m['starterSets']==['starter-sundress','starter-denim'] and len(m['outfitSets'])==(8 if m['revision'] >= 18 else 4)
    # Revision 16 also ships three Workshop sets outside the base catalogue.
    workshop = {name for name, item in m['wearables'].items() if item.get('workshop')}
    assert len(m['wearables']) - len(workshop) == (34 if m['revision'] >= 18 else 23 if m['revision'] >= 16 else 22)
    if workshop:
        slots = {'top': 'top', 'bottom': 'bottom', 'boots': 'shoes', 'hat': 'headwear'}
        styles = ['traveller', 'mage', 'merchant']
        if m['revision'] >= 18:
            styles.extend(['captain', 'botanist', 'polar'])
            assert m['outfitSets']['reef-set'] == ['reef-top', 'reef-shorts']
            for suit in ('reef-suit','aloha-shorts','sunset-shorts'):
                assert m['outfitSets'][suit]==[suit]
                assert m['wearables'][suit]['slot']=='top' and m['wearables'][suit]['covers']==['bottom']
        assert len(workshop) == len(styles) * 4
        for outfit in styles:
            for part, slot in slots.items():
                key = outfit + '.' + part
                assert key in workshop and m['wearables'][key]['slot'] == slot, key
        for key in workshop:
            item = m['wearables'][key]
            assert m['files'][item['file']] == item['sha256'], key
    if m['revision']>=16:
        hems=[]
        heights=np.linspace(.221,.283,9)
        for name in ('denim-breeches','denim-breeches-womens'):
            garment=GLB(pack/m['wearables'][name]['file'])
            mesh=garment.g['meshes'][0]
            assert mesh['name']==name
            panel=next(t for t in mesh['primitives'] if garment.g['materials'][t['material']]['name']=='denim')
            v=garment.acc(panel['attributes']['POSITION'])
            f=garment.acc(panel['indices']).reshape(-1,3)
            hems.append(v[:,1].min())
            # Both sides of each knee must remain inside the finished leg panel.
            for x in (-.09,-.075,-.055,.055,.075,.09):
                skin=depth_profile(p,faces,x,heights)
                cloth=depth_profile(v,f,x,heights)
                assert (skin[:,0]>cloth[:,0]).all() and (skin[:,1]<cloth[:,1]).all(),(name,x)
        assert .02<hems[1]-hems[0]<.04
    for item in ('sundress','racing-suit','rose-racing-suit'):assert m['wearables'][item]['covers']==['bottom']
    for prefix in ('','rose-'):
        assert m['wearables'][prefix+'racing-suit']['companions']==[prefix+'racing-gloves']
        helmet=prefix+'racing-helmet'
        if m['revision']>=16:
            assert not m['wearables'][helmet].get('hidesHair')
            for hair in m['hairNodes']:assert m['headwearFits'][helmet+'/'+hair]
        else:assert m['wearables'][helmet]['hidesHair']
    report=dict(passed=True,revision=m['revision'],templateBytes=(pack/'template.glb').stat().st_size,
                files=len(m['files']),wearables=len(m['wearables']),eyeSets=14,
                paletteAccessors=len(palette),hairFitSourcesPreserved=True,rigBones=54,clips=8,
                manifestSha256=hashlib.sha256((pack/'manifest.json').read_bytes()).hexdigest())
    if m['revision'] >= 17:
        report['garmentSurfaces'] = check_tailoring(pack, m)
    if reference:report['approvedFace']=reference
    else:report['maxBridgePlaneErrorMetres']=max(errors)
    output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('pack',type=Path);p.add_argument('output',type=Path)
    a=p.parse_args();check(a.pack,a.output)
