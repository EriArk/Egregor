# SPDX-License-Identifier: GPL-3.0-or-later
"""Paired lancets. Original leaded-glass cartoons, baked once by Godot."""

LEAD, WHITE, GOLD = "263345", "fff9d2", "ffbf49"
# Upper sky, dawn, foothills, shore, water, leaf, second fire.
GLASS = {
    "orchard": ("58bdd6","fff097","8fc780","388561","23b0b0","b5db53","f56841"),
    "autumn": ("5588b0","ffdb83","de6640","744248","188896","ffad29","e93e28"),
    "reed": ("43b5bf","ffe9a2","89c36c","357d63","1b959d","b4df6a","b95832"),
    "fen": ("45598c","64efce","297b8a","283a60","117481","70e4bd","eeca66"),
    "prism": ("5864c5","aceafa","b9adf5","536598","2e9ee1","80fadd","f492ce"),
    "ember": ("883b5d","ffac52","df5838","573453","238b93","ffad32","ff5528"),
    "steppe": ("309cca","ffdb8c","e38548","a04634","13808c","e1bf52","ed552e"),
}


class Drawing:
    def __init__(self,w,h):
        self.content = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
                        f'viewBox="0 0 {w} {h}">']

    def path(self,d,c=None,stroke=LEAD,w=2.4):
        ink = f'#{c}' if c else 'none'
        self.content.append(f'<path d="{d}" fill="{ink}" stroke="#{stroke}" '
                            f'stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>')

    def disc(self,x,y,r,c,stroke=LEAD,w=2.4):
        self.content.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#{c}" '
                            f'stroke="#{stroke}" stroke-width="{w}"/>')

    def at(self,x,y,angle=0,size=1):
        self.content.append(f'<g transform="translate({x},{y}) rotate({angle}) scale({size})">')

    def end(self):
        self.content.append('</g>')

    def save(self,path):
        path.write_text('\n'.join(self.content+['</svg>'])+'\n',encoding="ascii")


def flower(pic,x,y,c,inner,scale):
    pic.at(x,y,-7,scale)
    for j in range(5):
        pic.at(0,0,72*j)
        pic.path('M0 0 Q-20 -22 -8 -27 L0 -25 L7 -28 Q21 -21 0 0Z',c)
        pic.end()
    pic.disc(0,0,9,inner)
    pic.end()


def grove(pic,palette,autumn):
    _,dawn,low,shade,water,leaf,fruit = palette
    pic.path('M297 208 Q341 149 398 119 Q459 68 583 119 L576 229Z',low)
    pic.path('M346 202 Q406 144 476 153 Q529 157 567 128 L564 220Z',shade)
    # Several high forks run into a single old bole.
    for x,y,r in [(396,94,33),(424,67,33),(459,47,41),(495,68,39),(534,99,30),(441,90,46)]:
        pic.disc(x,y,r,leaf if x%2 else low)
    pic.path('M387 197 Q457 170 440 129 L396 92 Q433 106 447 120 L461 53 '
             'L462 115 Q502 84 521 91 Q452 119 473 159 Q480 179 512 203Z',"744338")
    pic.path('M412 193 Q462 173 453 124 L461 171 L445 192Z',GOLD)
    for x,y in [(398,114),(413,70),(474,91),(504,71),(452,60),(524,107),(430,94)]:
        if autumn:
            pic.at(x,y,x%53-21,.77)
            pic.path('M0 22 L-8 10 L-24 7 L-16 0 L-22 -17 L-6 -9 L0 -28 '
                     'L10 -7 L23 -19 L19 -3 L24 4 L9 11Z',fruit if x%3 else GOLD)
            pic.end()
        elif x%3:
            pic.disc(x,y,10,fruit)
            pic.disc(x-3,y-4,3,WHITE,fruit,.7)
        else:
            flower(pic,x,y,WHITE,GOLD,.57)
    flower(pic,61,181,fruit if autumn else WHITE,GOLD,.87)


def marsh(pic,palette,fen):
    _,dawn,low,shade,water,leaf,fruit = palette
    pic.path('M287 192 Q316 80 428 127 Q469 86 585 128 L585 210Z',low)
    pic.path('M338 180 Q412 128 502 156 L568 139 L576 230Z',shade)
    if fen:
        pic.path('M243 -18 Q194 118 316 77 Q364 113 447 -12Z',low)
        for i,x in enumerate([218,249,286,323,361,397]):
            y = 55+(i*19)%51
            pic.path(f'M{x} 0 Q{x-9} 50 {x+8} {y} Q{x+11} 30 {x+21} 0Z',shade)
            pic.disc(x+8,y+7,6,leaf)
    for i,(x,h) in enumerate(((24,126),(49,90),(385,123),(416,176),(464,153),(507,178),(543,139))):
        pic.at(x,213,-16+i*6)
        pic.path(f'M5 2 L0 {-h+18}',stroke=shade,w=5)
        pic.path(f'M0 {-h+35} Q-18 {-h+2} 0 {-h-13} Q19 {-h+5} 0 {-h+35}Z',fruit)
        pic.path(f'M6 4 Q-19 -46 -50 {-h+60} Q-6 -50 6 4Z',leaf)
        pic.path(f'M0 0 Q6 -54 36 {-h+36} Q34 -21 0 0Z',low)
        pic.end()
    pic.at(350,75,-14)
    for a in (66,113,-66,-113):
        pic.at(0,0,a)
        pic.path('M0 0 Q-16 -16 -6 -37 Q14 -31 0 0Z',WHITE)
        pic.end()
    pic.path('M0 -13 L0 31',stroke=shade,w=6)
    pic.end()


def stone(pic,palette,biome):
    sky,dawn,low,shade,water,leaf,fruit = palette
    if biome=="prism":
        for x,y,w,a in [(395,157,28,-28),(511,177,33,30),(463,190,36,-6),
                        (63,188,17,-13),(431,104,31,8),(515,134,22,11)]:
            pic.at(x,203,a)
            pic.path(f'M{-w} 0 L{-w} {-y+39} L0 {-y} L{w} {-y+39} L{w} 0Z',low)
            pic.path(f'M0 {-y} L{w} {-y+39} L5 4 L-4 {-y+47}Z',leaf)
            pic.path(f'M{-w} {-y+39} L0 {-y} L-4 {-y+47}Z',fruit)
            pic.end()
        return
    if biome=="ember":
        pic.path('M401 101 C380 82 383 69 399 60 C374 33 394 -2 436 -7 '
                 'L542 -11 C507 39 448 28 442 49 Q438 75 401 101Z',shade)
        pic.path('M396 97 Q366 45 342 71 Q363 68 383 104 M408 95 Q422 28 480 73 '
                 'Q437 56 430 97',GOLD)
        pic.path('M263 198 L344 140 L381 88 L430 84 Q490 129 594 168 L579 218Z',shade)
        pic.path('M359 118 L381 88 L430 84 L480 125 L428 108 L461 162 L399 112 '
                 'L372 159 L383 113Z',fruit)
        pic.path('M381 87 L428 84 L404 97Z',GOLD)
        for x,y in [(361,78),(380,48),(452,54),(453,33),(482,100),(335,91)]:
            pic.disc(x,y,5,GOLD)
    else:
        pic.path('M163 217 L289 151 L313 88 L341 79 L403 79 L409 91 L404 103 '
                 'L438 147 L459 79 L485 71 L518 73 L568 171 L576 219Z',low)
        pic.path('M340 81 L375 105 L363 144 L405 194 L290 193 L320 142Z',shade)
        pic.path('M434 174 L463 88 L485 75 L499 102 L493 155 L559 188Z',shade)
        for x in (414,496):
            for a in (-46,-16,12,39):
                pic.at(x,211,a)
                pic.path('M0 3 Q-19 -65 0 -119 Q23 -81 0 3Z',leaf if a<0 else fruit)
                pic.path('M0 0 L0 -80',w=1.8)
                pic.end()


def landscape(biome):
    p = Drawing(560,240)
    colors = GLASS[biome]
    sky,dawn,low,shade,water,leaf,fruit = colors
    p.path('M-5 -5 H565 V245 H-5Z',sky)
    # Broad radial cuts explain the solar instrument between both windows.
    for i in range(12):
        x = -183+75*i
        p.path(f'M144 106 L{x} -8 L{x+75} -8Z',(dawn,sky,"a4e2e2",sky)[i%4])
    p.path('M-3 87 Q107 56 169 89 Q265 61 343 92 Q491 54 564 74 '
           'L570 162 L-6 155Z',dawn)
    for i,(x,y,w) in enumerate(((178,46,1.05),(336,28,.72),(-19,72,.84))):
        p.at(x,y,0,w)
        p.path('M0 0 Q3 -12 25 -12 Q43 -36 63 -13 Q90 -19 97 -6 L111 0Z',WHITE)
        p.end()
    p.disc(134,91,46,GOLD)
    p.disc(134,91,37,WHITE)
    p.path('M-8 104 L43 82 L88 111 L126 101 L227 127 L245 94 L266 89 '
           'L329 126 L420 72 L575 112 L577 196 L-9 196Z',low)
    p.path('M-11 123 L74 128 L114 155 L176 127 L215 129 L265 155 L321 120 '
           'L385 133 L443 169 L564 120 L565 248 L-5 248Z',shade)
    p.path('M-7 158 H574 V254 H-7Z',water)
    for i in range(3):
        y = 166+17*i
        p.path(f'M-4 {y} Q60 {y+32} 138 {y+9} T293 {y-4} T441 {y+12} T563 {y} '
               'V250 H-4Z',("63d3cb",water,"29708a")[i])
    p.path('M134 153 L182 163 L134 170 L209 178 L119 185 L81 176 L115 164 L82 159Z',GOLD)
    if biome in ("orchard","autumn"):
        grove(p,colors,biome=="autumn")
    elif biome in ("reed","fen"):
        marsh(p,colors,biome=="fen")
    else:
        stone(p,colors,biome)
    p.path('M-9 196 Q19 189 55 211 Q156 192 221 223 Q295 189 368 208 '
           'Q445 163 586 185 L579 250 L-6 250Z',shade)
    for i in range(18):
        p.at(i*34-5,238+(i*29)%16,(-1 if i%2 else 1)*29,.79+i%4*.14)
        p.path('M0 0 Q-27 -33 1 -52 Q28 -35 0 0Z',leaf if i%3 else low)
        p.path('M0 0 L1 -37',w=1.8)
        p.end()
    for x,y,r in [(41,122,4),(75,62,6),(198,97,4),(241,70,4),(361,118,3)]:
        p.at(x,y)
        p.path(f'M0 {-2*r} L{r} 0 L0 {r*2} L{-r} 0Z',WHITE,w=1.4)
        p.end()
    return p


def make(dst):
    for name in GLASS:
        landscape(name).save(dst/("pane_"+name+".svg"))
