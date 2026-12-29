# SPDX-License-Identifier: GPL-3.0-or-later
"""Maker stamps and the circular encaustic inlay at the crossing."""
from scenes import Drawing, GOLD, LEAD, WHITE

# Listed in the same order as the stamp cells used by hall.gd.
STAMPS = {
    "council": ('M13 39 L48 13 L83 39Z M19 70 H77 V78 H19Z',
                'M27 43 V64 M41 43 V64 M55 43 V64 M69 43 V64'),
    "research": ('M47 8 L55 38 L85 47 L55 55 L47 85 L39 55 L9 47 L39 38Z',
                 'M21 24 L29 31 M73 67 L80 74 M70 28 L76 21 M25 70 L19 76'),
    "nursery": ('M47 59 Q6 62 16 26 Q48 28 47 59 M49 43 Q43 13 79 17 Q77 49 49 43Z',
                'M47 70 V40 M29 76 Q48 67 67 76'),
    "range": ('M26 26 L43 34 L55 34 L71 26 L66 52 L55 69 L40 69 L30 52Z',
              'M27 45 Q10 38 16 20 M67 45 Q86 38 80 20 M40 43 H41 M55 43 H56 M44 58 H52'),
    "mine": ('M14 21 Q55 11 78 60 L62 47 L28 22Z M53 34 L28 77 L21 71 L48 30Z',
             'M57 68 H72 L76 77 H53Z'),
    "fishery": ('M11 49 Q34 13 64 43 L81 32 L79 66 L64 55 Q34 85 11 49Z',
                'M30 47 H31 M44 36 Q36 48 44 60'),
    "glass": ('M12 38 L29 18 H66 L84 38 L48 79Z',
              'M17 38 H79 M44 21 L32 38 L48 75 L64 38 L52 21'),
    "loom": ('M13 67 Q23 22 81 25 Q72 66 13 67Z',
             'M23 60 L71 32 M56 39 L61 49 M23 75 Q57 64 73 75'),
    "homes": ('M17 42 L48 13 L80 42 H70 V72 H26 V42Z',
              'M42 73 V52 H53 V73 M66 22 V29'),
    "coolant": ('M47 10 Q96 66 48 78 Q2 66 47 10Z',
                'M45 65 Q32 59 36 47'),
    "lodge": ('M32 27 Q16 67 44 67 Q74 67 57 27Z M18 75 H72',
              'M61 32 C88 26 80 53 64 52 M42 15 L39 20 M53 15 L50 20'),
    "exchange": ('M16 27 H80 V69 H16Z',
                 'M18 29 L47 54 L78 29 M19 66 L34 51 M77 66 L62 51'),
}


def stamps():
    pic = Drawing(384,288)
    for i,(shape,line) in enumerate(STAMPS.values()):
        pic.at(i%4*96,i//4*96)
        pic.path('M0 0 H96 V96 H0Z',"205057",w=0)
        pic.disc(48,48,45,LEAD,GOLD,2.7)
        pic.path(shape,GOLD,WHITE,2.7)
        pic.path(line,stroke="725044" if i in (3,5,6,7,9,11) else WHITE,w=5.1)
        pic.end()
    return pic


def flower():
    # Colour separations for a field of ink, two glazes and a brass cloison.
    ink,brass,petal,cream = "000000","ff0000","00ff00","0000ff"
    p = Drawing(384,384)
    p.at(192,192)
    for r,c,w in [(199,ink,0),(187,ink,7),(177,petal,2),(153,ink,4),
                  (143,ink,3),(112,petal,6),(94,ink,3)]:
        p.disc(0,0,r,c,brass,w)
    for i in range(24):
        p.at(0,0,i*15)
        p.path('M0 -154 L18 -165 L0 -178 L-18 -165Z',cream if i%2 else ink,brass,2.7)
        p.disc(0,-165,4,brass,brass,0)
        p.end()
    for i in range(12):
        p.at(0,0,i*30)
        p.path('M0 -105 Q-37 -109 -30 -130 Q-13 -121 0 -144 Q14 -121 30 -130 '
               'Q38 -112 0 -105Z',petal if i%2 else cream,brass,4)
        p.end()
    for i in range(8):
        p.at(0,0,i*45)
        p.path('M0 -8 Q-57 -67 0 -110 Q49 -65 0 -8Z',petal,brass,4)
        p.path('M0 -27 Q-25 -63 0 -92 Q24 -59 0 -27Z',cream if i%2 else ink,brass,3)
        p.path('M0 -45 L0 -72',stroke=brass,w=4)
        p.end()
    p.disc(0,0,31,ink,brass,5)
    p.disc(0,0,17,cream,brass,4)
    p.end()
    return p


def make(dst):
    stamps().save(dst/"guilds.svg")
    flower().save(dst/"flower.svg")
