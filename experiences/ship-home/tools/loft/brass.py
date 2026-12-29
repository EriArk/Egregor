# SPDX-License-Identifier: GPL-3.0-or-later
"""Sliding porthole vanes, the survey escapement and the sealed window rim."""
from casting import *


def shutter(side):
    # The pressed vanes slide radially between the cross and the retaining
    # ring. In this one finish UV is the guide axis in the door plane.
    origin = (.507*side,1.732,6.858)
    leaf = meshes[IRIS]
    for k in range(10):
        a = k*tau/10
        u = cos(a)
        v = sin(a)
        c = shade(BRASS if k%2 else COPPER,.76+.134*sin(a))
        def pt(r,b):
            p = add(origin,(r*cos(a+b),r*sin(a+b),-.001*(k%2)))
            return leaf.vertex(p,(0,0,-1),c,u,v)
        # The rounded boss behind the retaining ring covers the moving rim.
        leaf.quad(pt(.196,-.328),pt(.196,.322),pt(.069,.547),pt(.062,-.069))
    with place((origin[0],origin[1],origin[2]-.006),yaw(pi)):
        with place(O,pitch(pi/2)):
            turn(O,[(0,.274),(.022,.262),(.029,.199),(.014,.182),
                    (-.001,.182)],INK,METAL,32,False)
        rim((0,0,.026),.236,.021,GOLD,n=32)
        rim((0,0,.019),.186,.009,COPPER,n=32)
        repeat_arc((0,0,.023),10,.205,(.019,.022,.018),WHITE,FLAG)
        for i in range(6):
            with place((0,0,.005),roll(i*pi/3)):
                disk((0,.271,.009),.023,.021,GOLD,n=6)


def lift():
    for s in SIDES:
        shutter(s)
        with place((s*.507,0,6.926),yaw(pi)):
            # Thin inlaid fans. Entirely flush below shoulder level.
            for i in range(-3,4):
                h = 1.116-.047*abs(i)
                bar((i*.028,.574,.002),(i*.103,h,.001),.014,.009,PEARL,METAL)
                disk((i*.103,h,.004),.024,.007,GOLD,n=6)
            for y in (.503,2.088):
                slab((0,y,.003),(.704,.026,.008),GOLD,METAL)
                rivets([-.32,.32],y,.006)
            for y in (.641,2.051):
                for k in SIDES:
                    with place((k*.338,y,.011),roll(pi/4)):
                        slab(O,(.042,.042,.011),WHITE,FLAG)
        # Mechanical rail and branch to each jamb. Stop clear of the exit.
        with place((s*1.345,1.13,6.357),yaw(pi)):
            rod((0,-.789,0),(0,.993,0),.029,BRASS)
            for y in (-.761,-.417,.362,.954):
                disk((0,y,-.023),.058,.076,INK,n=8)
                disk((0,y,.053),.043,.014,GOLD,n=6)
    # Split raised bezel above the lintel. The actual chevrons stay clear.
    for s in SIDES:
        for i in range(3):
            h = .049+i*.118
            tube([(s*.519,2.86+h,6.448),(s*.68,2.86+h,6.438),
                  (s*.837,2.833+h,6.438),(s*1.296,2.833+h,6.438),
                  (s*1.391,2.833+h,6.566),(s*1.391,2.87+h,6.726)],
                 .029 if i else .048,COPPER if i else GOLD,METAL,7)
        with place((s*.951,2.991,6.517),yaw(pi)):
            disk(O,.115,.127,BRASS,n=10)
            disk((0,0,.127),.091,.026,INK,n=10)
            ray((0,0,.153),.073,SUN,METAL)


def survey():
    # A pair of conductive brakes on the angular position of the paper
    # carriage. The collar carries the wire that feeds the central lamp.
    with place((3.657,1.835,3.2),yaw(-pi/2)):
        tube(arc((0,.005,-.025),.737,.117,pi-.117,36),.013,GOLD,METAL,6)
        for i in range(1,24):
            with place((0,.005,-.026),roll(pi*(.5-i/24))):
                slab((0,.707,0),(.013,.064,.017),BRASS,METAL)
        for s in SIDES:
            x = .652*s
            with place((x,.078,-.084)):
                disk((0,0,-.173),.074,.253,INK,n=10)
                disk((0,0,.073),.062,.039,BRASS,n=10)
                rim((0,0,.109),.054,.011,GOLD,n=12)
                disk((0,0,.111),.034,.011,PEARL,BEACON,10)
            # Knees, brackets and wrapped collars linking both rails.
            rod((.207*s,.047,-.449),(.498*s,.008,-.449),.041,BRASS)
            rod((.278*s,.047,-.449),(.278*s,.036,-.293),.027,BRASS)
            rod((.278*s,.036,-.293),(.491*s,.036,-.356),.014,GOLD)
            for k in range(3):
                rod((s*(.32+k*.022),.047,-.449),(s*(.332+k*.022),.047,-.449),
                    .064,BRASS)
            tube([(x,.076,-.213),(.659*s,.005,-.191),(.684*s,-.106,-.143),
                  (.721*s,-.288,-.091),(.734*s,-.523,-.081),
                  (.733*s,-.618,-.105)],.019,ROPE,CLOTH,6)
            # Side bearing is secured by a pierced plate to the foot.
            with place((.749*s,-.623,-.032)):
                disk((0,0,-.19),.118,.047,INK,n=12)
                disk((0,0,-.144),.096,.034,COPPER,n=12)
                rim((0,0,-.108),.079,.012,GOLD,n=12)
                ray((0,0,-.103),.069,GOLD)
                rod((0,-.264,-.198),(0,0,-.185),.031,BRASS)


def sill():
    # A wipe-down strip and gaskets fitted below the view. The handrail
    # wraps the indicators. The shoulder bolts stop at the sill ends.
    for s in SIDES:
        for y in (.107,.471):
            rod((s*.881,y,.315),(s*3.68,y,.315),.016,BRASS)
        for i in range(5):
            x = s*(.951+.661*i)
            slab((x,.302,.337),(.027,.402,.021),GUN,METAL)
            for y in (.132,.439):
                disk((x,y,.345),.029,.012,GOLD,n=6)
        for y in (.602,3.851):
            with place((s*3.82,y,.279),roll((-1 if y<1 else 1)*s*.626)):
                box(O,(.197,.146,.06),MOSS,METAL,.023)
                rivets([-.053,.053],0,.028,.026)
        # A pair of brass barometers set into the two stanchions. Read the
        # fluorescent needle against a dark dial even across the room.
        with place((s*3.888,2.044,.286)):
            disk(O,.212,.064,INK,PAINT,20)
            disk((0,0,.056),.185,.029,"292837",METAL,24)
            rim((0,0,.071),.192,.021,GOLD,n=22)
            repeat_arc((0,0,.087),16,.157,(.012,.034,.013),PEARL,OPAL)
            slab((0,.06,.104),(.021,.164,.02),SUN,POINTER)
            disk((0,0,.104),.043,.029,BRASS,n=10)
        for j in SIDES:
            tube([(s*3.912,2.044+j*.172,.333),(s*3.952,2.044+j*.31,.305),
                  (s*3.952,2.044+j*.633,.306),(s*3.944,2.044+j*.716,.249)],
                 .022,BRASS,METAL,6)
