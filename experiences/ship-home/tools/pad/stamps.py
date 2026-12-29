# SPDX-License-Identifier: GPL-3.0-or-later
"""Original engraved monoline punches. No dependency on installed fonts."""
from PIL import Image, ImageDraw

# 6 × 8 block letter set. Corners are cut to match the enamel panels.
STROKES = {
    '0': '10 50 61 67 58 18 07 01 10 / 06 62',
    '1': '02 30 38 / 08 68',
    '2': '01 10 50 61 63 54 14 05 08 68',
    '3': '00 50 61 63 54 24 / 54 65 67 58 08',
    '4': '58 50 40 05 06 66',
    '5': '60 00 04 54 65 67 58 08',
    '6': '60 10 01 07 18 58 67 65 54 04',
    '7': '00 60 61 37 38 / 24 64',
    '8': '10 50 61 63 54 14 03 01 10 / 14 05 07 18 58 67 65 54',
    '9': '08 58 67 61 50 10 01 03 14 64',
    'A': '08 02 20 40 62 68 / 05 65',
    'B': '00 50 61 63 54 14 / 54 65 67 58 08 00',
    'C': '60 10 01 07 18 68',
    'D': '00 40 62 66 48 08 00',
    'E': '60 00 08 68 / 04 54',
    'F': '60 00 08 / 04 54',
    'G': '60 10 01 07 18 58 67 64 34',
    'R': '08 00 50 61 63 54 04 / 34 68',
    'O': '10 50 61 67 58 18 07 01 10',
}

# Same order as FrontierPad. Each crest lives on both its tools and its dial.
CRESTS = [
    # Droplet above two shallow peat beds.
    [[(32, 4), (45, 24), (45, 32), (38, 39), (26, 39), (19, 32), (19, 24), (32, 4)],
     [(6, 41), (17, 52), (47, 52), (58, 41)], [(24, 60), (40, 60)]],
    # Reed heads in a wave.
    [[(31, 45), (31, 7), (35, 4), (35, 24), (31, 27)],
     [(19, 37), (19, 16), (15, 12), (15, 24), (19, 27)],
     [(44, 42), (44, 21), (48, 16), (48, 29), (44, 33)],
     [(7, 48), (19, 45), (40, 52), (56, 47)], [(18, 56), (40, 61)]],
    # Root and fruit.
    [[(32, 23), (14, 15), (5, 24), (8, 41), (22, 56), (32, 52), (42, 56),
      (56, 41), (59, 24), (50, 15), (32, 23), (29, 9), (45, 5)],
     [(22, 32), (25, 38)], [(42, 32), (39, 38)]],
    # Wind-swept leaf.
    [[(12, 50), (11, 26), (37, 13), (55, 8), (51, 35), (35, 51), (12, 50)],
     [(5, 59), (41, 23)], [(25, 38), (25, 29)], [(32, 32), (42, 32)]],
    # Prism.
    [[(4, 23), (17, 9), (47, 9), (60, 23), (32, 58), (4, 23), (60, 23)],
     [(32, 9), (21, 23), (32, 57), (43, 23), (32, 9)]],
    # Split caldera.
    [[(4, 54), (23, 28), (40, 28), (60, 54), (4, 54)],
     [(22, 38), (32, 31), (42, 38)], [(31, 19), (31, 4)],
     [(20, 18), (14, 10)], [(42, 18), (48, 10)]],
    # Sunrise above a mesa.
    [[(5, 49), (16, 32), (48, 32), (59, 49), (5, 49)], [(15, 57), (49, 57)],
     [(18, 24), (23, 13), (32, 9), (41, 13), (46, 24)],
     [(5, 22), (10, 22)], [(54, 22), (59, 22)]],
]


def stamps(path):
    image = Image.new('L', (4096, 1536))
    pen = ImageDraw.Draw(image)

    def line(points, width=4):
        pts = [(round(x*4), round(y*4)) for x, y in points]
        pen.line(pts, 255, width=round(width*4), joint="curve")
        radius = width*2
        for x, y in (pts[0], pts[-1]):
            pen.ellipse((x-radius, y-radius, x+radius, y+radius), 255)

    def punch(symbol, mid, top, step, weight):
        for linework in STROKES[symbol].split(' / '):
            line([(mid+(int(p[0])-3)*step, top+int(p[1])*step)
                  for p in linework.split()], weight)

    for i, glyph in enumerate("EGREGORE"):
        punch(glyph, 92+i*120, 20, 11, 10)
    for i, glyph in enumerate("0123456789ABCDEF"):
        punch(glyph, 32+i*64, 164, 7, 7)
    for i, crest in enumerate(CRESTS):
        for points in crest:
            line([(i*128+2*x, 256+2*y) for x, y in points], 5)
    (path/'stamps.raw').write_bytes(image.resize((1024, 384), Image.Resampling.LANCZOS).tobytes())
