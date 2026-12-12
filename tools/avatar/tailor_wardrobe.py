# SPDX-License-Identifier: GPL-3.0-or-later
"""Cut the revision 17 collection from a revision 16 avatar pack and ship previews.

All modelling dimensions below are millimetres in the SDK bind pose. Work from
a separate source tree to keep repeated bakes lossless. No edits to the person,
hair fits, slot metadata, palette or animation library.
"""

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from build_golf_clothes import normals
from build_pack import GLB, Builder
from finish_wardrobe import Garment
from package_ship_garments import build_piece
from workshop_binding import ease

ROOT = Path(__file__).resolve().parents[2]
PACK = Path("assets/avatar/packs/trainer-avatar-1")
OUTFITS = Path("experiences/ship-home/assets/outfits")


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1)[:, None], 1e-9)


def shape(item, v):
    """Shape all layers in the same coordinate field, including their fasteners."""
    x, y, z = v.T
    u = np.abs(x)
    out = v.copy()
    theta = np.arctan2(x, z - 7)
    if item in ("everyday-tee", "polo-short-sleeve", "polo-sleeveless"):
        loose = ease(y, 556, 469)
        out[:, 0] *= 1 + loose * (0.215 if item == "everyday-tee" else 0.055)
        out[:, 2] += (
            (z - 18) * loose * ((0.202 if item == "everyday-tee" else 0.064) + 0.015 * np.cos(9 * theta))
        )
        if item == "everyday-tee":
            out[:, 1] -= loose * (7 + 3 * np.cos(2 * theta))
        # Square off the diagonal sleeve edge without pinching the armpit.
        if item != "polo-sleeveless":
            cuff = ease(u, 88, 109) * ease(y, 626, 573)
            out[:, 1] -= cuff * (3 + 0.12 * (u - 105))
            out[:, 0] -= np.sign(x) * cuff * 1.2
            out[:, 1] += 10 * ease(u, 70, 82) * ease(u, 102, 86) * ease(y, 511, 532) * ease(y, 579, 546)
    elif item in ("sundress", "pleated-skirt"):
        dress = item == "sundress"
        flare = ease(y, 443, 282 if dress else 305)
        fold = np.cos((14 if dress else 18) * theta)
        out[:, 0] *= 1 + flare * ((0.105 if dress else 0.072) + 0.038 * fold)
        out[:, 2] += (z - 6) * flare * (0.09 + 0.034 * fold)
        out[:, 1] += flare * ((4 if dress else 2) * fold - 10)
        if dress:
            # Sweetheart neckline, leaving the two straps intact.
            out[:, 1] -= ease(y, 577, 612) * ease(y, 649, 614) * (7 + 6 * np.cos(x * 0.096))
    elif item.startswith("denim-") or item == "golf-shorts":
        wide = item == "denim-breeches"
        hem = 175 if wide else 207 if "womens" in item else 304
        shape = ease(y, 380, hem + 13)
        ease_out = shape * (0.122 if wide else 0.043) + 0.067 * np.exp(-(((y - hem - 12) / 13) ** 2))
        ease_out += 0.045 * np.exp(-(((y - hem - 42 - 0.34 * (u - 80)) / 11) ** 2))
        out[:, 0] += (x - np.sign(x) * 72) * ease_out
        out[:, 2] += (z + 9) * ease_out
    elif item.endswith("racing-suit"):
        # Give the jumpsuit a bloused waist over a narrow belt, a folded
        # upper arm, shaped knee and a fuller leg gathered into the boot.
        arm = ease(u, 92, 141) * ease(y, 420, 446)
        out[:, 2] += (z - 14) * (1 - arm) * 0.065 * np.exp(-(((y - 515) / 22) ** 2))
        out[:, 0] += np.sign(x) * (1 - arm) * 5 * np.exp(-(((y - 514) / 22) ** 2))
        out[:, 2] += z * arm * (0.09 + 0.07 * np.cos(0.11 * y))
        out[:, 0] += np.sign(x) * arm * 4
        volume = ease(y, 422, 329) * (
            0.09 + 0.09 * np.exp(-(((y - 166) / 16) ** 2)) + 0.036 * np.sin(0.12 * y + 0.043 * u)
        )
        out[:, 0] += (x - np.sign(x) * 76) * volume
        out[:, 2] += (z + 8) * volume
    elif item.endswith(("gloves", "socks")):
        glove = item.endswith("gloves")
        height = 420 if glove else (175 if item == "crew-socks" else 123)
        rib = 0.085 * np.exp(-(((y - height) / 11) ** 2))
        out[:, 0] += (x - np.sign(x) * (180 if glove else 74)) * rib
        out[:, 2] += (z + (0 if glove else 18)) * rib
    elif "shoes" in item or item.endswith("racing-boots"):
        toe = ease(z, 42, 110) * ease(y, 14, 40)
        out[:, 1] += toe * (6 if item != "golf-shoes-classic" else 3)
        out[:, 0] += (x - np.sign(x) * 85) * 0.04 * toe
    elif item in ("golf-visor", "golf-cap"):
        out[:, 1] -= ease(z, 119, 206) * (4 + 10 * (x / 125) ** 2)
        out[:, 2] += ease(z, 120, 212) * 5
    elif item.endswith("racing-helmet"):
        # Shallow rear fairing. Keep the complete visor opening and skull clearance.
        out[:, 2] -= ease(z, -48, -153) * ease(y, 749, 890) * (12 if item.startswith("rose") else 20)
    elif item.endswith(".top"):
        lower = ease(y, 452, 270)
        out[:, 2] += (z - 8) * lower * (0.235 + 0.036 * np.cos(theta * 10))
        out[:, 0] *= 1 + 0.055 * lower
        out[:, 1] -= lower * ease(z, 65, -111) * 17
        out[:, 2] += (z - 7) * 0.04 * np.exp(-(((y - 566) / 56) ** 2))
    elif item.endswith(".bottom"):
        puff = 0.11 * np.exp(-(((y - 278) / 55) ** 2))
        out[:, 0] += (x - 69 * np.sign(x)) * puff
        out[:, 2] += z * puff
    elif item.endswith(".boots"):
        out[:, 2] += ease(z, 45, 106) * 9
        out[:, 1] -= ease(y, 22, 1) * 5
        out[:, 0] += (x - np.sign(x) * 88) * 0.087 * ease(y, 86, 38)
        out[:, 1] += ease(z, 48, 116) * ease(y, 13, 38) * 6
        out[:, 0] += (x - np.sign(x) * 86) * 0.064 * ease(y, 78, 150)
    elif item.endswith(".hat"):
        if item == "mage.hat":
            out[:, 0] += ease(y, 1010, 1154) * 38
            out[:, 1] -= ease(y, 1050, 1154) * 19
        elif item == "merchant.hat":
            out[:, 0] -= ease(y, 944, 1024) * 19
            out[:, 1] += ease(y, 960, 1035) * (x * 0.076)
        else:
            out[:, 1] += ease(y, 951, 1030) * (9 - 0.084 * x)
    return out


def recut(model, item, mesh, writer):
    """Update positions in place and transfer only the change of shading normal."""
    for p in mesh["primitives"]:
        a = p["attributes"]
        v = model.acc(a["POSITION"])
        f = model.acc(p["indices"]).reshape(-1, 3)
        new = (shape(item, v.astype(float) * 1000) / 1000).astype("<f4")
        original = model.acc(a["NORMAL"])
        change = normals(new, f) - normals(v, f)
        n = unit(original + change * np.sign((original * normals(v, f)).sum(1))[:, None]).astype("<f4")
        for field, arr in [("POSITION", new), ("NORMAL", n)]:
            acc = model.g["accessors"][a[field]]
            view = model.g["bufferViews"][acc["bufferView"]]
            assert "byteStride" not in view and view["byteLength"] == arr.nbytes
            offset = view.get("byteOffset", 0)
            writer.b[offset : offset + arr.nbytes] = arr.tobytes()
            if field == "POSITION":
                acc.update(min=arr.min(0).tolist(), max=arr.max(0).tolist())
    model.b = bytes(writer.b)


class Pattern:
    """Clip panels on the actual 3D surface, retaining barycentric donors.

    Each constraint is a signed distance at the fabric vertices. Intersections
    on shared edges are welded. Trim follows both bone weights and morph deltas.
    """

    def __init__(self, model, prim):
        attr = prim["attributes"]
        self.v = model.acc(attr["POSITION"]).astype(float) * 1000
        self.n = model.acc(attr["NORMAL"]).astype(float)
        self.f = model.acc(prim["indices"]).reshape(-1, 3)
        self.parts = {}

    def pin(self, color, x, y, r, points, inner=0.56, lift=0):
        """Conical pin with a turned rim following the hat or panel curvature."""
        angles = np.arange(points * 2) * np.pi / points
        radius = r * np.where(np.arange(len(angles)) % 2 == 0, 1.0, inner)
        rim = np.column_stack((x + radius * np.cos(angles), y + radius * np.sin(angles)))
        query = np.vstack([[x, y], rim, rim])
        # Reuse the visible-surface projection in finish_wardrobe.
        projection = Garment.__new__(Garment)
        projection.vertices = self.v
        projection.faces = self.f
        projection.mesh = {"name": "pin"}
        xyz, _, _ = projection.surface(query)
        n = len(rim)
        xyz[0, 2] += lift + 7
        xyz[1 : n + 1, 2] += lift + 3
        xyz[n + 1 :, 2] -= 1
        triangles = []
        for i in range(1, n + 1):
            j = i % n + 1
            triangles.extend([(0, i, j), (i, i + n, j), (j, i + n, j + n)])
        self.parts.setdefault(color, []).append((xyz / 1000, np.array(triangles), None, None))

    def fold(self, color, mask, direction):
        """Fold an open edge inwards. Each return inherits its rim vertex exactly."""
        edges = np.vstack([self.f[:, [0, 1]], self.f[:, [1, 2]], self.f[:, [2, 0]]])
        _, first, counts = np.unique(np.sort(edges, axis=1), axis=0, return_index=True, return_counts=True)
        edges = edges[first[counts == 1]]
        rim, local = np.unique(edges[mask[edges].all(1)].ravel(), return_inverse=True)
        a, b = local.reshape(-1, 2).T
        n = len(rim)
        faces = np.vstack([np.column_stack([b, a, a + n]), np.column_stack([b, a + n, b + n])])
        xyz = np.vstack([self.v[rim], self.v[rim] + direction[rim]])
        rows = np.tile(rim, 2)
        self.parts.setdefault(color, []).append(
            (xyz / 1000, faces, np.repeat(rows[:, None], 3, 1), np.tile([1.0, 0.0, 0.0], (len(rows), 1)))
        )

    def panel(self, color, *distances, lift=1.3):
        fields = np.column_stack(distances)
        faces = self.f[np.all(np.max(fields[self.f], axis=1) > 0, axis=1)]
        coords = []
        donors = []
        triangles = []
        for f in faces:
            polygon = list(np.eye(3))
            for field in fields[f].T:
                if field.min() >= 0:
                    continue
                clipped = []
                a = polygon[-1]
                da = a @ field
                for b in polygon:
                    db = b @ field
                    if da * db < 0:
                        clipped.append(a + (b - a) * (da / (da - db)))
                    if db >= 0:
                        clipped.append(b)
                    a, da = b, db
                polygon = clipped
                if len(polygon) < 3:
                    break
            if len(polygon) < 3:
                continue
            start = len(coords)
            triangles.extend((start, start + i, start + i + 1) for i in range(1, len(polygon) - 1))
            coords.extend(polygon)
            donors.extend([f] * len(polygon))
        if not triangles:
            raise ValueError(f"Empty {color} panel")
        ids = np.array(donors)
        bary = np.array(coords)
        xyz = (self.v[ids] * bary[:, :, None]).sum(1)
        xyz += lift * unit((self.n[ids] * bary[:, :, None]).sum(1))
        _, keep, inv = np.unique(xyz.round(4), axis=0, return_index=True, return_inverse=True)
        tri = inv.ravel()[triangles]
        a, b, c = xyz[keep][tri].transpose(1, 0, 2)
        tri = tri[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1.0e-5]
        use, tri = np.unique(tri.ravel(), return_inverse=True)
        keep = keep[use]
        if not len(keep):
            raise ValueError("Degenerate trim")
        self.parts.setdefault(color, []).append(
            (xyz[keep] / 1000, tri.reshape(-1, 3), ids[keep], bary[keep])
        )

    def band(self, color, h, lo, hi, *limits, **kw):
        self.panel(color, h - lo, hi - h, *limits, **kw)


def base_cut(item, path, dest):
    rose = item.startswith("rose-")
    dark = "plum" if rose else "dark"
    cloth = "rose" if rose else "race"
    fabric = {
        "polo-sleeveless": "forest",
        "golf-shorts": "forest",
        "denim-breeches": "denim",
        "denim-breeches-womens": "denim",
        "sundress": "dress",
        "golf-cap": "forest",
        "golf-visor": "forest",
        "racing-suit": cloth,
        "racing-helmet": "ivory" if rose else cloth,
        "racing-boots": cloth,
        "racing-gloves": dark,
    }.get(item.removeprefix("rose-"), "ivory")
    g = Garment(path, fabric)
    recut(g.model, item, g.mesh, g.builder)
    g.vertices = g.model.acc(g.fabric["attributes"]["POSITION"])
    pattern = Pattern(g.model, g.fabric)
    x, y, z = pattern.v.T
    u = abs(x)
    band = pattern.band
    panel = pattern.panel
    if item in ("everyday-tee", "polo-short-sleeve"):
        inward = np.column_stack([np.sign(x) * (111 - u), np.zeros(len(x)), -z])
        pattern.fold("forest", (y > 528) & (y < 592) & (u > 78), 0.36 * inward)
    if item in (
        "sundress",
        "pleated-skirt",
        "everyday-tee",
        "golf-shorts",
        "denim-breeches",
        "denim-breeches-womens",
    ):
        legs = item.startswith("denim") or item == "golf-shorts"
        radial = np.column_stack(
            [x - 74 * np.sign(x) if legs else x, np.zeros(len(y)), z + 8 if legs else z - 7]
        )
        pattern.fold(fabric, y < y.min() + 20, -unit(radial) * 3.6)
    if item == "everyday-tee":
        # Breton knit. The piping ends at the underarm instead of running
        # across the inside of the arm when the character waves.
        band("forest", y, 499, 508)
        band("forest", y, 518, 527)
        band("forest", y, 537, 546, 85 - u)
        band("forest", y - 0.18 * u, 539, 553, u - 98)
        band("forest", y + 0.15 * z, 661, 699)
        g.button(0.045, 0.587, 0.005, "stitch")
    elif item.startswith("denim-"):
        if item.endswith("womens"):
            band("denim-light", y - 0.37 * u, 262, 271, u - 49)
            band("stitch", y - 0.37 * u, 274, 277, u - 49)
            for s in (-1, 1):
                g.button(s * 0.062, 0.442, 0.004, "stitch")
        else:
            # Reinforced knees and box pocket flaps on the wider work cut.
            panel("denim-light", 252 - y + 0.2 * u, y - 211 + 0.16 * u, z - 22, u - 41, 118 - u)
            band("stitch", y + 0.15 * u, 397, 403, u - 62, z - 8)
            band("denim-light", y + 0.15 * u, 376, 395, u - 62, z - 8)
            g.button(0, 0.455, 0.006, "stitch")
    elif item == "sundress":
        wave = y - 5 * np.cos(14 * np.arctan2(x, z - 6))
        band("ivory", wave, 294, 305)
        band("ivory", wave, 311, 315)
        band("dress-light", y, 470, 492)
        band("ivory", y + 3 * np.cos(x * 0.14), 585, 595, 81 - u)
        for a in [-0.045, 0, 0.045]:
            g.button(a, 0.334, 0.007, "ivory")
    elif item.startswith("polo-"):
        sleeveless = item == "polo-sleeveless"
        sash = y + (0.44 * x if sleeveless else -0.34 * u)
        band("ivory" if sleeveless else "forest", sash, 530, 555)
        band("peach" if not sleeveless else "forest", sash, 518, 524)
        if sleeveless:
            band("ivory", sash, 562, 566)
    elif item == "golf-shorts":
        band("ivory", y - 0.11 * u, 310, 318)
        panel("ivory", u - 102, 400 - y, y - 320)
    elif item == "pleated-skirt":
        band("forest", y, 315, 321)
        band("peach", y, 325, 330)
    elif item.endswith("socks"):
        h = 150 if item == "crew-socks" else 99
        band("forest", y, h - 7, h)
    elif "shoes" in item:
        if item == "canvas-shoes":
            panel("sole", z - 88)
            band("forest", z - 0.54 * y, 1, 12)
        elif item == "golf-shoes-classic":
            band("forest", z - 0.23 * y, -20, 24)
            panel("forest", z - 96 + abs(u - 85) * 0.5)
        else:
            band("peach", z - 0.7 * y, -30, -16)
            band("forest", z - 0.7 * y, -9, -1)
            panel("forest", -z - 49)
    elif item == "golf-cap":
        band("ivory", y, 898, 906)
        # Framed club patch around the existing crown button.
        panel("peach", 23 - u - 0.85 * abs(y - 950), z - 90, lift=2.3)
    elif item == "golf-visor":
        band("ivory", z - 0.32 * abs(x), 179, 186)
    elif item.endswith("racing-suit"):
        # Two racing liveries on the same safety cut. High contrast at
        # shoulders and knees remains readable behind the wheel.
        arm = u - 104
        band("ivory", y + 0.45 * u, 580, 602, arm)
        band("ivory" if rose else "orange", y + 0.45 * u, 565, 574, arm)
        band(dark, y, 450, 481, u - 145)
        band("ivory", y - (0.44 if rose else -0.32) * u, 535, 546, 76 - u)
        knee = abs(u - 71) * 0.59 + abs(y - 257)
        panel(dark, 49 - knee, z - 11)
        band("ivory" if rose else "orange", y + 0.28 * u, 282, 290, 37 - knee, z - 10, lift=2.7)
        panel(dark, u - 114, 398 - y, y - 161)
        band("ivory" if rose else "orange", y, 189, 203)
    elif item.endswith("racing-gloves"):
        band("ivory", y + 0.16 * u, 428, 434)
    elif item.endswith("racing-boots"):
        panel(dark, z - 85 + 0.37 * abs(u - 85))
        band("ivory", y, 115, 127)
        band(dark, y, 101, 109)
    elif item.endswith("racing-helmet"):
        # The seam loops around the shell, never over the visor.
        if rose:
            band("plum", y + 0.45 * z, 830, 839, u - 84)
            band("rose", y + 0.45 * z, 844, 867, u - 88)
            band("plum", u, 23, 30, y - 875)
        else:
            band("ivory", u, 25, 33, y - 884)
            band("ivory", y + 0.31 * z, 803, 822, u - 105)
            band("orange", y + 0.31 * z, 825, 834, u - 108)
    else:
        raise ValueError(item)
    for color, pieces in pattern.parts.items():
        g.parts[color].extend(pieces)
    g.save(dest)


def workshop_cut(src, style, output):
    model = GLB(src)
    writer = Builder.__new__(Builder)
    writer.g = model.g
    writer.b = bytearray(model.b)
    materials = {m["name"]: i for i, m in enumerate(model.g["materials"])}
    for node in model.g["nodes"]:
        slot = node["name"].lower()
        mesh = model.g["meshes"][node["mesh"]]
        recut(model, style + "." + slot, mesh, writer)

        def on(name, mesh=mesh):
            return Pattern(model, next(p for p in mesh["primitives"] if p["material"] == materials[name]))

        if slot == "top":
            surface = on({"mage": "indigo", "traveller": "teal", "merchant": "oat"}[style])
            x, y, z = surface.v.T
            if style == "mage":
                edge = y + 0.19 * abs(x)
                surface.band("lilac", edge, 277, 288)
                surface.band("silver", edge, 296, 300)
                surface.band("lilac", y - 0.48 * abs(x), 485, 494)
                surface.pin("brass", 0, 620, 27, 4, 0.39, 10)
                surface.pin("gem", 0, 620, 12, 4, 0.75, 16)
            elif style == "traveller":
                surface.band("saffron", y + 0.17 * abs(x), 391, 398)
                surface.band("fern", y + 0.17 * abs(x), 403, 418)
                surface.pin("brass", -39, 614, 18, 8, 0.84, 15)
                surface.pin("pine", -39, 614, 12, 4, 0.36, 22)
            else:
                surface.band("brick", y, 356, 365)
                surface.band("wine", y, 373, 380)
                surface.pin("brick", 40, 418, 21, 6, 0.85)
                surface.pin("brass", 40, 418, 13, 6, 0.5, 6)
        elif slot == "hat":
            surface = on({"mage": "indigo", "merchant": "brick", "traveller": "pine"}[style])
            x, y, z = surface.v.T
            if style == "mage":
                surface.band("lilac", y - 0.18 * x, 983, 1001)
                surface.band("brass", y - 0.18 * x, 1008, 1013)
                surface.pin("brass", -42, 992, 26, 4, 0.36)
            elif style == "traveller":
                surface.band("saffron", y + 0.09 * x, 960, 968)
                surface.pin("brass", -68, 966, 17, 4, 0.8, 4)
            else:
                surface.band("plum", y + 0.24 * x, 967, 993)
                surface.band("brass", y + 0.24 * x, 994, 1000)
                surface.pin("brass", -61, 993, 22, 12, 0.94, 1)
                surface.pin("plum", -61, 993, 13, 5, 0.49, 7)
        elif slot == "boots":
            surface = on({"mage": "indigo", "traveller": "hide", "merchant": "umber"}[style])
            x, y, z = surface.v.T
            if style == "mage":
                surface.band("lilac", y + 0.27 * abs(x), 110, 123)
                surface.band("silver", y + 0.27 * abs(x), 129, 134)
            elif style == "merchant":
                surface.panel("hide", z - 79 + 0.44 * abs(abs(x) - 88))
                surface.band("brass", y, 38, 42)
            else:
                surface.band("tan", y, 57, 71)
                surface.panel("umber", z - 88)
        else:
            # Bottoms have just one dye channel. Model the welt in relief.
            surface = Pattern(model, mesh["primitives"][0])
            x, y, z = surface.v.T
            color = model.g["materials"][mesh["primitives"][0]["material"]]["name"]
            surface.band(color, y + 0.22 * abs(x), 322, 337, lift=3)
        for color, parts in surface.parts.items():
            for xyz, faces, _, _ in parts:
                att = {
                    "POSITION": writer.acc(xyz.astype("<f4")),
                    "NORMAL": writer.acc(normals(xyz, faces).astype("<f4")),
                }
                mesh["primitives"].append(
                    {
                        "attributes": att,
                        "indices": writer.acc(faces.astype("<u2").ravel()),
                        "material": materials[color],
                    }
                )
    writer.save(output)


def bake(source, ship):
    pack = ROOT / PACK
    manifest = json.loads((source / "manifest.json").read_text())
    if (
        manifest["revision"] != 16
        or source.resolve() == pack.resolve()
        or ship.resolve() == (ROOT / OUTFITS).resolve()
    ):
        raise ValueError("Pass a separate revision 16 pack and original ship outfits")
    current = json.loads((pack / "manifest.json").read_text())
    if (
        current["revision"] not in (16, 17)
        or current["files"]["template.glb"] != manifest["files"]["template.glb"]
    ):
        raise ValueError("Target pack is not compatible with this cut")
    for entry in manifest["wearables"].values():
        asset = source / entry["file"]
        if hashlib.sha256(asset.read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"Source garment mismatch: {asset.name}")
    for item, h in manifest["wearables"].items():
        if h.get("workshop"):
            continue
        path = pack / h["file"]
        base_cut(item, source / path.name, path)
        h["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
    template = GLB(pack / "template.glb")
    for style in ("traveller", "merchant", "mage"):
        path = ROOT / OUTFITS / (style + ".glb")
        workshop_cut(ship / path.name, style, path)
        model = GLB(path)
        for node in model.g["nodes"]:
            key = style + "." + node["name"].lower()
            manifest["wearables"][key] = build_piece(model, node, key, template)
    for h in manifest["wearables"].values():
        manifest["files"][h["file"]] = h["sha256"]
    manifest["revision"] = 17
    (pack / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("outfits", type=Path)
    args = parser.parse_args()
    bake(args.source, args.outfits)
