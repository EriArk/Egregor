# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressed portals and backlit enamel signs, modelled facing local +Z."""
from foundry import *
from west.profiles import plate, profile, table
from west.fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, rivet, sconce, star

DARK, WALNUT, MINT = "102129", "895035", "9bfdec"
GILT, MILK, STEEL = "efb869", "ffdf9f", "53646a"


def rim(p, w, h, r, band, depth, color=TEAL, mat=ENAMEL, bevel=.015, n=6):
    """Hollow rolled section. w × h is the clear aperture, p the face centre."""
    b = min(band * .43, depth * .49, bevel)

    def section(t, z, side, axial, light=1.):
        radius = tuple(a+t for a in r) if isinstance(r, tuple) else r+t
        return (w+2*t, h+2*t, radius, z, side, axial, light)

    profile(p, [
        section(0, -depth, -1, 0, .72),
        section(0, -b, -1, .06, .91),
        section(.27*b, -.27*b, -.7, .7, 1.06),
        section(b, 0, -.06, 1),
        section(band-b, 0, .06, 1),
        section(band-.27*b, -.27*b, .7, .7, 1.06),
        section(band, -b, 1, .06),
        section(band, -depth, 1, 0, .74),
    ], color, mat, n)


def corners(p, w, h, r, color=IVORY):
    """Close the four gaps between a rounded reveal and the square wall cut."""
    profile(p, [
        (w, h, 0, 0, 0, 1), (w, h, r, 0, 0, 1)
    ], color, ENAMEL, 7)


def arch(p, w, h, radius, depth=.23, lights=True, tint=TEAL):
    """The two feet terminate below the floor. The role of +Y is unchanged."""
    with place(p):
        # Deep reveal, pressure gasket, brass pipe and structural enamel.
        height = h+.25
        y = h-height*.5
        radii = (radius, radius, 0, 0)
        corners((0, y, -.11), w, height, radii, tint)
        for offset, band, z, color, material in (
            (0, .032, -.041, DARK, ENAMEL),
            (.028, .029, -.018, BRASS, ALLOY),
            (.053, .108, 0, tint, ENAMEL),
            (.155, .014, -.028, COPPER, ALLOY),
        ):
            rim((0, y, z), w+2*offset, height+2*offset,
                tuple(r+offset for r in radii), band, depth+z, color, material, .022, 7)
        for s in (-1, 1):
            x = s*(w*.5+.104)
            for a, b in ((.015, .214), (h-radius-.055, h-radius+.059)):
                plate((x, (a+b)*.5, -.087), (.148, b-a, .204), COPPER, ALLOY, .021, .012)
                for c in (a+.013, b-.013):
                    box((x, c, -.071), (.151, .014, .177), BRASS, ALLOY, .004)
            for v in (.295, h-radius-.132, h-radius):
                rivet((x, v, .016 if v == h-radius else .001), .014)
            if lights:
                plate((x, 1.275, .003), (.088, .369, .025), DARK, ENAMEL, .033, .006)
                for v in (-.103, 0, .103):
                    plate((x, 1.275+v, .017), (.062, .082, .014), MILK, LIGHT, .018, .005, 2)
            for i in range(3):
                a = (i+1)*pi/8.
                rivet((s*(w*.5-radius+(radius+.11)*cos(a)),
                       h-radius+(radius+.11)*sin(a), .002), .012)


def disc(p, radius, color, mat=ALLOY, thickness=.008, n=24):
    with place(p, pitch(pi*.5)):
        turn(O, [(-thickness, radius), (0, radius)], color, mat, n)


def round_lamp(p, radius):
    """Rim and frosted convex lens under the ceiling."""
    r = radius
    with place(p):
        turn(O, [(-.07, .88*r), (-.063, .97*r), (-.035, r), (.017, r)], BRASS, ALLOY, 24)
        turn(O, [(-.127, .11*r), (-.122, .41*r), (-.11, .7*r),
                 (-.085, .85*r), (-.065, .88*r)], MILK, LIGHT, 24)
        turn(O, [(-.135, .06*r), (-.122, .105*r)], BRASS, ALLOY, 12)
        for s in range(4):
            with place(O, yaw(s*pi*.5+pi*.25)):
                tube([(.09*r, -.129, 0), (.41*r, -.123, 0), (.7*r, -.112, 0),
                      (.85*r, -.087, 0), (.90*r, -.064, 0)], .005, BRASS, ALLOY, 5)


def plaque(p, w, h, color=NAVY):
    """Reference face lies at z=0. Shallow edge lights reflect in the bezel."""
    with place(p):
        plate((0, 0, -.062), (w, h, .112), COPPER, ALLOY, .105, .016, 6)
        plate((0, 0, -.014), (w-.049, h-.049, .028), color, ENAMEL, .081, .009, 6)
        rim((0, 0, .002), w-.052, h-.051, .081, .013, .015, BRASS, ALLOY, .005, 5)
        for x in (-1, 1):
            for y in (-1, 1):
                rivet((x*(w*.5-.077), y*(h*.5-.075), .001), .013)


def stroke(points, width, color=MILK, material=LIGHT):
    """A continuous luminous inlay, with a mitre at each bend in XY."""
    m = meshes[material]
    closed = points[0] == points[-1]
    last = []
    for i, p in enumerate(points):
        prev = points[i-1] if i else points[-2] if closed else p
        after = points[i+1] if i+1 < len(points) else points[1] if closed else p
        n1 = norm((prev[1]-p[1], p[0]-prev[0], 0))
        n2 = norm((p[1]-after[1], after[0]-p[0], 0))
        normal = norm(add(n1, n2))
        t = .5*width/max(.4, dot(normal, n1), dot(normal, n2))
        row = [m.vertex(madd((*p, 0), normal, s*t), Z, color, i, s) for s in (-1, 1)]
        if last:
            m.connect(last, row)
        last = row


def parcel_icon(at, size):
    with place(at):
        def path(*points):
            stroke([(size*x, size*y) for x, y in points], size*.049)
        path((0, .51), (.54, .31), (.54, -.25), (0, -.51),
             (-.54, -.25), (-.54, .31), (0, .51))
        path((-.54, .31), (0, .106), (.54, .31))
        path((0, .11), (0, -.51))
        path((-.25, .01), (-.25, .2), (.29, .41))
        path((.25, .01), (.25, .2), (-.29, .41))


def ferry_icon(at, size, arrow=False):
    # Silhouette inspired by Willow, with raised bridge, wheelhouse and mast.
    with place(at):
        def points(*coords):
            return [(x*size, y*size) for x, y in coords]
        m = meshes[LIGHT]
        hull = points((-.48, -.02), (-.42, -.14), (.33, -.14), (.54, .014))
        m.quad(*[m.vertex((*v, 0), Z, MILK, *v) for v in hull])
        stroke(points((-.55, -.16), (.35, -.16)), .023*size)
        stroke(points((-.38, -.04), (-.345, .101), (.318, .122), (.429, -.011)), .024*size)
        stroke(points((-.183, .095), (-.167, .203), (.158, .21), (.204, .113)), .021*size)
        for x in (-.24, -.085, .04, .173, .304):
            stroke(points((x, -.015), (x-.011, .079)), .017*size)
        stroke(points((-.09, .21), (-.09, .26)), .022*size)
        if arrow:
            stroke(points((.721, .016), (1.084, .016)), .047*size)
            stroke(points((.916, .181), (1.084, .016), (.916, -.149)), .047*size)


def dispatch_name(p, height=.169):
    """Single-line station lettering in etched glass. The strokes are geometry."""
    glyphs = {
        'D': (.77, [[(0,0),(0,1),(.38,1),(.59,.96),(.72,.8),(.76,.58),
                     (.73,.31),(.61,.11),(.4,.014),(.0,0),(-.054,0)]]),
        'I': (.09, [[(.04,0),(.04,1)]]),
        'S': (.74, [[(.683,.809),(.614,.933),(.457,1),(.247,.99),(.101,.91),
                     (.056,.76),(.128,.621),(.31,.55),(.531,.482),(.679,.38),
                     (.699,.233),(.61,.083),(.44,.007),(.245,.012),(.07,.09),(-.007,.239)]]),
        'P': (.71, [[(0,0),(0,1),(.40,1),(.58,.953),(.676,.837),(.68,.689),
                     (.603,.536),(.433,.473),(.0,.473)]]),
        'A': (.86, [[(-.016,0),(.36,1),(.467,1),(.854,0)],[(.115,.305),(.733,.305)]]),
        'T': (.74, [[(-.013,1),(.775,1)],[(.381,1),(.381,0)]]),
        'C': (.81, [[(.757,.765),(.66,.92),(.48,1),(.301,.985),(.148,.9),
                     (.055,.739),(.029,.5),(.055,.25),(.15,.097),(.287,.012),
                     (.486,0),(.654,.062),(.779,.263)]]),
        'H': (.73, [[(0,0),(0,1)],[(.731,0),(.731,1)],[(0,.536),(.731,.536)]])
    }
    text = 'DISPATCH'
    advance = .255
    width = sum(glyphs[ch][0] for ch in text)+(len(text)-1)*advance
    with place(p):
        x0 = -width*.5
        for ch in text:
            w, paths = glyphs[ch]
            for path in paths:
                stroke([((x0+x+.16*(y-.5))*height, (y-.5)*height) for x,y in path], height*.131)
            x0 += w+advance
