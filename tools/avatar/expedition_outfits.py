# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the three Workshop collections in millimetres in humanoid-v1 bind space."""

from collections import defaultdict

import numpy as np
from build_golf_clothes import normals
from build_pack import GLB, Builder

STYLES = ("captain", "botanist", "polar")
# Main fabric, secondary fabric, leather, hardware, pants, footwear
SWATCHES = {
    "captain": ("243f64", "f9e9c2", "422b39", "f5bd4b", "e2d5b5", "352934"),
    "botanist": ("567b51", "f4c979", "64462f", "ffae48", "405641", "93582d"),
    "polar": ("b7e2e4", "fbf2da", "244465", "f35932", "30476a", "326682"),
}


def linear(rgb):
    c = np.array(list(bytes.fromhex(rgb))) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).tolist() + [1.0]


class Tailor:
    def __init__(self, style):
        self.style = style
        self.pieces = defaultdict(list)
        self.g = {
            "asset": {"version": "2.0"},
            "scene": 0,
            "nodes": [],
            "scenes": [{"nodes": []}],
            "meshes": [],
            "materials": [],
        }
        self.writer = Builder(self.g)
        self.colors = ["wool", "oat", "hide", "brass", "slate", "leather"]
        for name, code in zip(self.colors, SWATCHES[style]):
            metal = name == "brass" and style == "captain"
            pbr = {
                "baseColorFactor": linear(code),
                "metallicFactor": 0.52 if metal else 0.0,
                "roughnessFactor": 0.36 if metal else 0.78,
            }
            self.g["materials"].append({"name": name, "doubleSided": True, "pbrMetallicRoughness": pbr})

    def mesh(self, name):
        parts = []
        for key, group in self.pieces.items():
            xyz = []
            faces = []
            offset = 0
            for v, f in group:
                xyz.append(v)
                faces.append(f.astype(int) + offset)
                offset += len(v)
            v = np.vstack(xyz) / 1000
            f = np.vstack(faces)
            n = normals(v, f)
            n[np.linalg.norm(n, axis=1) < 0.1] = [0, 1, 0]
            parts.append(
                {
                    "attributes": {
                        "POSITION": self.writer.acc(v.astype("<f4")),
                        "NORMAL": self.writer.acc(n.astype("<f4")),
                    },
                    "indices": self.writer.acc(f.astype("<u2").ravel()),
                    "material": self.colors.index(key),
                }
            )
        self.g["scenes"][0]["nodes"].append(len(self.g["nodes"]))
        self.g["nodes"].append({"name": name, "mesh": len(self.g["meshes"])})
        self.g["meshes"].append({"name": name, "primitives": parts})
        self.pieces.clear()

    def loft(self, mat, rows, n=40, fold=0):
        # y, half width, half depth, z, x. Smooth turned hems without hard normal splits.
        theta = np.arange(n) * (2 * np.pi / n)
        v = []
        f = []
        for i, row in enumerate(rows):
            y, rx, rz, z, x = (*row, *([0] * (5 - len(row))))
            runout = fold * np.clip((457 - y) / 120, 0, 1) * np.cos(12 * theta)
            v.extend(
                np.column_stack(
                    [x + (rx + runout) * np.sin(theta), theta * 0 + y, z + (rz + runout) * np.cos(theta)]
                )
            )
            if not i:
                continue
            for k in range(n):
                a = (i - 1) * n + k
                b = (i - 1) * n + (k + 1) % n
                f.extend([[a, b, a + n], [b, b + n, a + n]])
        self.pieces[mat].append((np.array(v), np.array(f)))

    def stud(self, mat, x, y, z, w, h, d, steps=16):
        self.loft(
            mat,
            [(y + h * np.sin(a), w * np.cos(a), d * np.cos(a), z, x) for a in np.linspace(-1.52, 1.52, 9)],
            steps,
        )

    def ribbon(self, mat, points, width):
        line = np.array(points, dtype=float)
        t = np.gradient(line[:, :2], axis=0)
        offset = np.column_stack((-t[:, 1], t[:, 0], np.zeros(len(t))))
        offset *= width / 2 / np.linalg.norm(offset, axis=1)[:, None]
        v = np.stack([line - offset, line + offset], axis=1).reshape(-1, 3)
        f = np.array([[i, i + 1, i + 2] if i % 2 == 0 else [i + 1, i, i + 2] for i in range(len(v) - 2)])
        self.pieces[mat].append((v, f))

    def flower(self, x, y, z):
        for a in np.arange(6) * np.pi / 3:
            self.stud("oat", x + 12 * np.sin(a), y + 12 * np.cos(a), z, 8, 8, 5, 10)
        self.stud("brass", x, y, z + 4, 9, 9, 6)

    def outerwear(self):
        winter = self.style == "polar"
        garden = self.style == "botanist"
        # Full sleeves bell out around the elbow. Separate cuffs follow the forearm.
        for side in [-1, 1]:
            rows = [
                (449, 35, 35, 166),
                (470, 38, 37, 159),
                (516, 49, 48, 143),
                (557, 53, 49, 123),
                (605, 53, 50, 100),
                (638, 46, 46, 87),
                (659, 31, 34, 71),
                (667, 6, 8, 64),
            ]
            self.loft("wool", [(y, w + 6 * winter, d + 6 * winter, 0, c * side) for y, w, d, c in rows], 28)
            for y, h, mat in [(449, 20, "hide"), (470, 7, "brass"), (482, 6, "oat")]:
                self.loft(
                    mat,
                    [
                        (a, 42 + 6 * winter, 42 + 6 * winter, 0, (166 - (a - 449) * 0.29) * side)
                        for a in (y, y + h)
                    ],
                    28,
                )
        y0 = 305 if garden else (366 if winter else 342)
        w = 156 if garden else 138
        self.loft(
            "wool",
            [
                (y0, w - 6, 116, 9),
                (y0 + 4, w, 120, 9),
                (y0 + 20, w - 3, 117, 9),
                (448, 114, 101, 10),
                (495, 103, 91, 14),
                (556, 111, 93, 13),
                (615, 114, 90, 12),
                (649, 100, 77, 8),
                (683, 45, 52, 7),
            ],
            fold=5,
        )
        self.loft("oat", [(y0 + 8, w + 2, 122, 9), (y0 + 20, w, 120, 9)], fold=5)
        self.loft("hide", [(462, 117, 105, 10), (470, 118, 106, 10), (495, 111, 99, 10)])
        self.stud("brass", 0, 478, 117, 18, 13, 6, 8)
        if self.style == "captain":
            for s in [-1, 1]:
                self.ribbon(
                    "oat", [(s * 52, 656, 83), (s * 53, 618, 99), (s * 17, 568, 109), (0, 550, 112)], 25
                )
                self.stud("brass", s * 97, 649, 6, 43, 13, 53)
                for y in (519, 555, 591):
                    self.stud("brass", s * 38, y, 104, 8, 8, 5)
            self.loft("brass", [(655, 78, 76, 5), (669, 72, 69, 5)])
            self.ribbon("brass", [(0, 356, 136), (0, 407, 128), (0, 463, 116)], 6)
        if garden:
            self.loft("oat", [(541, 149, 107, 7), (562, 143, 108, 6), (640, 126, 92, 6), (676, 70, 72, 5)])
            self.loft("hide", [(537, 152, 111, 7), (546, 151, 110, 7)])
            self.ribbon(
                "hide", [(-70, 653, 81), (-45, 616, 103), (0, 552, 120), (41, 492, 111), (79, 445, 95)], 18
            )
            self.stud("hide", 75, 418, 94, 55, 48, 30)
            self.stud("oat", 75, 435, 116, 50, 20, 10)
            self.stud("brass", 75, 426, 128, 8, 9, 5)
            self.flower(-36, 625, 103)
        if winter:
            for y in (399, 510, 559, 608):
                self.loft(
                    "oat",
                    [(y, 126, 107, 9), (y + 9, 128, 109, 9), (y + 28, 126, 107, 9), (y + 41, 118, 99, 9)],
                )
            self.loft(
                "brass", [(630, 111, 110, 10), (650, 124, 112, 8), (683, 104, 95, 6), (690, 82, 79, 6)]
            )
            self.ribbon("brass", [(49, 659, 119), (57, 611, 126), (38, 548, 130), (48, 502, 134)], 43)
            self.ribbon("oat", [(26, 520, 136), (69, 526, 136)], 8)
            self.ribbon("hide", [(0, 491, 115), (0, 630, 121)], 8)

    def hat(self):
        if self.style == "captain":
            self.loft(
                "hide", [(897, 164, 181, 8), (911, 165, 207, 38), (916, 164, 205, 39), (928, 166, 177, 9)]
            )
            self.loft("wool", [(907, 168, 178, 8), (950, 171, 180, 9)])
            self.loft("brass", [(916, 170, 182, 9), (926, 171, 182, 9)])
            self.loft(
                "oat",
                [
                    (943, 174, 183, 8),
                    (971, 200, 207, 12),
                    (994, 194, 198, 9),
                    (1023, 132, 133, 0),
                    (1035, 1, 1),
                ],
            )
            self.stud("wool", 0, 965, 215, 33, 34, 12)
            self.stud("brass", 0, 965, 228, 21, 23, 6, 4)
        elif self.style == "botanist":
            self.loft(
                "oat",
                [
                    (893, 226, 231, 7),
                    (902, 228, 232, 7),
                    (922, 175, 187, 5),
                    (984, 160, 167, 0),
                    (1008, 141, 147, 0),
                    (1023, 69, 76, 0),
                    (1024, 1, 1),
                ],
            )
            self.loft("hide", [(912, 179, 194, 5), (944, 174, 185, 5)])
            self.loft("wool", [(918, 181, 195, 5), (935, 177, 190, 5)])
            self.flower(-77, 937, 181)
        else:
            self.loft(
                "wool",
                [
                    (901, 167, 179, 7),
                    (959, 171, 182, 7),
                    (1010, 139, 152, 6),
                    (1042, 71, 80, 6),
                    (1048, 1, 1),
                ],
            )
            self.loft(
                "hide", [(898, 170, 181, 7), (908, 181, 192, 7), (942, 179, 189, 7), (950, 171, 181, 7)]
            )
            self.loft("brass", [(968, 169, 180, 7), (981, 163, 172, 7)])
            self.stud("oat", 0, 1065, 0, 39, 39, 39, 24)
            self.stud("brass", 0, 927, 199, 23, 15, 5, 8)

    def lower(self, src):
        for slot in ("Bottom", "Boots"):
            node = next(n for n in src.g["nodes"] if n["name"] == slot)
            for p in src.g["meshes"][node["mesh"]]["primitives"]:
                v = src.acc(p["attributes"]["POSITION"]).astype(float) * 1000
                mat = src.g["materials"][p["material"]]["name"]
                key = (
                    "slate"
                    if slot == "Bottom"
                    else {"sole": "hide", "tan": "oat", "umber": "wool", "brass": "brass"}.get(
                        mat, "leather"
                    )
                )
                if slot == "Bottom":
                    v[:, 0] += (
                        (v[:, 0] - np.sign(v[:, 0]) * 72)
                        * np.exp(-(((v[:, 1] - 296) / 57) ** 2))
                        * (0.17 if self.style == "polar" else 0.04)
                    )
                self.pieces[key].append((v, src.acc(p["indices"]).reshape(-1, 3)))
            for s in (-1, 1):
                if slot == "Bottom":
                    self.stud("slate", s * 108, 316, 49, 23, 39 if self.style == "botanist" else 26, 20, 12)
                else:
                    self.loft(
                        "oat" if self.style == "polar" else "wool",
                        [(163, 65, 74, -15, s * 75), (192, 65, 74, -15, s * 75)],
                    )
                    self.stud("brass", s * 80, 176, 61, 13, 10, 4, 8)
            self.mesh(slot)


def build(style, dir):
    t = Tailor(style)
    t.outerwear()
    t.mesh("Top")
    t.lower(GLB(dir / "traveller.glb"))
    t.hat()
    t.mesh("Hat")
    t.writer.save(dir / (style + ".glb"))
