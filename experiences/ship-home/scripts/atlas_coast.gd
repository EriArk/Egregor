# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_coast.gd"
## Only the remote Atlas has a survey pad, two stakes and a cargo line here.
## Leave room for a full mesh cell beyond the apron. Flattening just the
## continuous surface lets a neighbouring hillside pierce a coarse triangle.
const GRADE:=Rect2(-10.2,-11.4,29.3,21.)
const GAP:=.028
const DIAL:=8.79
const SILL:=3.8

# On the seaward flank, cut back a soft bed under a tilted resistant lip.
# Keep one broad break, interrupted by gullies draining into the shelf's
# bays. All distances and the drop to the rim come from this same spoke.
func _sea_cut(pos:Vector2,turn:float,f:float,scale:float,y:float,hard:bool,cleft:float,line:float)->float:
 var distance:=pos.length()
 if distance<=50.:return 0.
 # Protect the full approach, cross street and inland walk, with room for
 # the vertices of neighbouring polar triangles beyond the foundations.
 var lane:=Vector2(PAD_FROM_CENTER.x,maxf(PAD_FROM_CENTER.y,pos.y))
 var street:=Vector2(clampf(pos.x,PAD_FROM_CENTER.x,17.),PAD_FROM_CENTER.y)
 var clearance:=minf(pos.distance_squared_to(lane),pos.distance_squared_to(street))
 if clearance<=34.*34.:return 0.
 var run:=distance*(1.-f)/f
 var flank:=smoothstep(.13,.34,y/maxf(1.,run))*smoothstep(.55,.74,f)
 if flank<=0.:return 0.
 flank*=smoothstep(50.,68.,distance)*smoothstep(34.*34.,47.*47.,clearance)
 flank*=1.-smoothstep(.11,.20,y/scale)
 # Undo polar()'s compression before taking the two bearings shared with
 # BiomeShelf.measure. The cut bends inland along the existing faults.
 var a:=atan2(pos.y/.90,pos.x)
 var reach:=cos(2.*a-3.*turn+.63)
 var bay:=sin(6.*a+turn+1.13*reach)
 var chute:=sin(8.*a-2.*turn+.5*line+.68*cleft+2.8*(1.-f))
 var scour:=smoothstep(.18,.95,.79*chute+.35*bay-.28*line)
 var lip:=scale*((.092 if hard else .074)+.009*cleft+.007*reach+.009*line+.013*chute)
 var wave:=minf(.98,.70+.19*reach-.09*line+.16*cleft)
 var bench:=minf(.89*(y-SILL),scale*(.033 if hard else .029))
 bench*=wave*(1.-smoothstep(lip-.012*scale,lip+.012*scale,y))
 # The deeper incision wins at a confluence. Neither can fill an inlet
 # or eat through the low walkable bed, even where the cuts coincide.
 return flank*maxf(bench,scour*minf(.82*(y-SILL),scale*.035))

# Resistance changes by bed, along the ridge and across its joints. Preserve
# the low alluvial terraces and the sill of every navigable channel. This is
# relief in the actual collision lattice, not a vertex shader offset.
func _erode(pos:Vector2,radius:float,turn:float,fraction:float,form:String,h:float)->float:
 # The crown is a series of flooded benches. Only an exposed riser can
 # weather. Rounding the level beds would strand walkers and landing gear.
 var edge:=INF
 if form=="crown":
  edge=minf(minf(absf(h-18.),absf(h-41.)),minf(absf(h-62.),absf(h-79.)))
  if edge<2.65:return h
 var scale:=minf(212.,radius)
 var p:=(pos/radius).rotated(turn)
 var cleft:=sin(11.*p.x+2.6*p.y+turn+1.28*sin(5.1*p.y-turn))
 var line:=cos(9.*p.y-3.4*p.x-turn+cleft*.91)
 var gully:=smoothstep(.41,.99,line)*smoothstep(-.66,.58,cleft)
 # Only the common landform reaches the bare flight planner. The dry
 # mesa, reef rift and ash caldera share a thicker resistant bed.
 var hard:=form in ["mesa","rift","caldera"]
 var width:=scale*(.065 if hard else .049)
 var axis:=p.x*.47+p.y*.29+.14*cleft
 var bed:=fposmod(h/width+axis,1.)
 var face:=smoothstep(.31,.66,bed)-bed
 var exposure:=.58+.28*cleft+.12*line
 var joint:=width*(face*exposure-.57*gully+.146*line)
 # Faults pinch together into a broken crest. Windward faces stand higher,
 # while runoff scours saddles on the same axis down to the next shelf.
 var rib:=absf(sin(7.3*p.y+3.9*p.x+turn+.59*cleft))
 var spur:=.17*smoothstep(.33,.89,rib)-.31*smoothstep(.43,.98,line)-.052
 var crest:=spur*h*smoothstep(6.5,scale*.182,h)
 if form=="crown":
  return h+smoothstep(2.65,7.5,edge)*clampf(joint+.16*crest,-.41*edge,.41*edge)
 var y:=h+smoothstep(12.,28.,pos.length())*(smoothstep(SILL,scale*.119,h)*joint+crest)
 if form=="delta" or fraction<=.55 or y<=SILL or y>=scale*.20:return y
 return y-_sea_cut(pos,turn,fraction,scale,y,hard,cleft,line)

func grade(pos:Vector2,radius:float,seed_angle:float,fraction:float,form:String)->float:
 var h:=super.relief(pos,radius,seed_angle,fraction,form)
 var p:=pos-PAD_FROM_CENTER
 var margin:=maxf(8.,4.+1.42*radius/land_rings(form))
 var d:=p.distance_to(p.clamp(GRADE.position,GRADE.end))
 return h*smoothstep(margin,margin+12.,d)

func relief(pos:Vector2,radius:float,seed_angle:float,fraction:float,form:String)->float:
 var h:=grade(pos,radius,seed_angle,fraction,form)
 if h<=SILL:return h
 return _erode(pos,radius,seed_angle,fraction,form,h)
