# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/island_trail.gd"
## The same survey describes the floor edges, optics and route markers.
## Keep detents independent of visual variation. Only their counts persist.
const COUNT:=80
const QUARTER:=COUNT/4
const OPEN:=2
const CENTRE:=Vector3(0.,0.,33.)
const GATE:=Vector3(5.85,0.,3.85)
const START:=Vector3(1.55,0.,8.25)
const PAD_RADIUS:=9.
const EYE_Y:=2.84
var torn:=false
var phase:=0.
var folds:=0
var lobes:=3
var tilt:=0.
var tint:Color
var west:=0
var east:=0
var focus:=0
var limits:=Vector2i.ZERO
var middle:=PackedVector3Array()
var inner:=PackedVector3Array()
var outer:=PackedVector3Array()
var portal:=0.
var receiver:=Vector3.ZERO
var field:=Vector3.ZERO

static func detents(identity:String)->Vector2i:
 var root:="fold/survey/v1/"+identity
 return Vector2i(1+floori(3.*Seed.sample(root+"/a")),1+floori(3.*Seed.sample(root+"/b")))

func generate(entry:Dictionary)->void:
 key=entry.key
 seed_key="fold/deck/v1/"+key
 limits=detents(key)
 torn=entry.kind=="tear"
 phase=sample("phase")*TAU
 folds=clampi(entry.get("folds",5),3,9)
 # A (2, odd) torus winds as one continuous thread around the aperture.
 lobes=5 if folds%2==0 else 3
 tilt=clampf(entry.get("tilt",0.),-.94,.94)
 tint=entry.get("tint",Color("ff87bb") if torn else Color("89bfff"))
 var rx:=11.46+2.36*sample("east")
 var rz:=13.44+1.22*sample("reach")
 for i in COUNT:
  var a:=TAU*i/COUNT
  var ray:=Vector3(sin(a),0.,-cos(a))
  var waist:=sin(2.*a)
  var shape:=1.-.123*waist*waist if torn else 1.+.039*sin(3.*a+phase)*waist
  var arc:=CENTRE+Vector3(rx*ray.x,0.,rz*ray.z)*shape
  var width:=2.29+1.08*pow(maxf(0.,cos(4.*a)),2.)
  middle.append(arc)
  outer.append(arc+ray*width)
  inner.append(arc-ray*width)
 # The centre cut of the dock meets the loop at the exact guard posts.
 var gap:=minf(outer[OPEN].x,-outer[COUNT-OPEN].x)
 outer[OPEN].x=gap;outer[COUNT-OPEN].x=-gap
 portal=asin(gap/PAD_RADIUS)
 receiver=middle[2*QUARTER]+Vector3(0.,EYE_Y,-2.51)
 field=Vector3(3.8*sin(phase),11.2+3.*cos(phase),108.+5.*sample("depth"))
 var dock:=add_node("",GATE,2.06,"ship")
 var fork:=add_node("",middle[0],2.,"fork")
 west=add_node("",middle[QUARTER],2.17,"a")
 east=add_node("",middle[3*QUARTER],2.17,"b")
 focus=add_node("",middle[2*QUARTER],2.17,"focus")
 var ankle:=PackedVector3Array([GATE,Vector3(3.93,0,6.13),START,Vector3(0.,0.,10.37)])
 for n in range(1,5):ankle.append(ankle[3].lerp(middle[0],n*.25))
 link(dock,fork,ankle,"bridge")
 var via:=[fork,west,focus,east,fork]
 for leg in 4:
  var path:=PackedVector3Array()
  for j in QUARTER+1:path.append(middle[(leg*QUARTER+j)%COUNT])
  link(via[leg],via[leg+1],path,"bridge")

func arm(i:int)->int:
 return 0 if i==west else (1 if i==east else -1)

func optic(side:int)->Vector3:
 var foot:=middle[QUARTER if side==0 else 3*QUARTER]
 return foot+Vector3(-2.51 if side==0 else 2.51,EYE_Y,0.)

func fork_axis(side:int)->Vector3:
 return Vector3.BACK.rotated(Vector3.UP,.052 if side==0 else -.052)

func bearing(side:int)->Vector3:
 return Vector3.BACK.rotated(Vector3.UP,.115 if side==0 else -.115)

func source(side:int)->Vector3:
 return CENTRE+Vector3(4.75 if side==0 else -4.75,EYE_Y,-8.66)

func goal(at:Vector3,locked:Vector2i,done:bool)->int:
 if done:return stops.ship
 if locked.x>0 and locked.y>0:return focus
 if locked.y>0:return west
 if locked.x>0:return east
 return west if at.x>=0. else east

func waypoint(at:Vector3,index:int)->Vector3:
 var path:=route(at,index)
 # Never aim across the open bay. A short chord stays inside both paths
 # even at the bends of the narrower, diamond-shaped platform.
 var incoming:=index==stops.ship and at.z>START.z
 for p in path:
  # Clear the two end posts before turning across the pad to board.
  if incoming and p.z<=START.z:return START
  if at.distance_squared_to(p)>3.64*3.64:return p
 return nodes[index].p
