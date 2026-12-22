# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## Longitudinal sections of the rock. Distance starts at the first covered
## section. The surface ramps, underground water and trails use the same datum.
const Council=preload("res://scripts/meridian_plan.gd")
const Kiln=preload("res://scripts/kiln_plan.gd")
const REV:=1
const LIP:=36.
const MOUTH:=16.
const MID:=-35.
const SLOPE:=.53
const SIDE:=.60
const BANK:=.41
const STRIDE:=2.
var length:float
var reach:float
var depth:float
var bend:float
var phase:float
var lakes:Array[Vector2]=[]
var pigment:Color
var secondary:Color
var samples:Dictionary={}
var passages:Array[Vector2]=[]

static func enabled(place:String,form:String,frontier:bool) -> bool:
 return place in ["meridian-rift","kiln-caldera"] or (frontier and form=="rift")

func width(d:float) -> float:
 var t:=d/length
 var swell:=smoothstep(.05,.40,t)*(1.-smoothstep(.81,1.0,t))
 var folds:=.95+.09*sin(t*13.+phase)+.065*sin(t*23.-phase)
 if lakes.size()>1:folds-=.28*exp(-pow((t-.65)*12.,2.))
 return 10.+reach*swell*folds

func center(d:float) -> float:
 var t:=d/length
 return MID+smoothstep(.03,.94,t)*(24.+bend*sin(6.*t+phase))

func grade(d:float) -> float:
 var delta:=depth-SLOPE*(LIP-MOUTH)
 return -depth+delta*pow(1.-clampf(d*.285/delta,0.,1.),2.)

func basin(u:float,d:float) -> float:
 var nearest:=10.
 for band in lakes:
  nearest=minf(nearest,Vector2(u/BANK,(d-band.x)/band.y).length())
 return nearest+.055*sin(17.*u+d*.37)+.027*cos(d*.77)

func point(u:float,d:float) -> Vector3:
 if d<0.:return Vector3(MID+u*10.,(MOUTH-LIP-d)*SLOPE,MOUTH-d)
 var terrace:=smoothstep(.74,1.,absf(u))*smoothstep(0.,16.,d)
 var bank:=basin(u,d)
 var h:=grade(d)+terrace*(2.4+sin(d*.45+phase))-(1.-smoothstep(.46,1.05,bank))*1.28
 return Vector3(center(d)+u*width(d),h,MOUTH-d)

func roof(u:float,d:float) -> Vector3:
 var arc:=1.-pow(absf(u),3.)
 var arch:=smoothstep(0.,24.,d)
 var clearance:=4.6+arch*(3.5+arc*(depth-16.+2.*sin(d*.25+u*3.+phase)+cos(6.*u+d*.37)))
 var p:=point(u,d)
 p.y=minf(-5.4,grade(d)+clearance)
 return p

func below_shore(at:Vector3) -> bool:
 if key==Kiln.TAG and Kiln.below(at):return true
 # Preserve overboard recovery in the sea and on the ground *above* the chamber.
 var d:=MOUTH-at.z
 if d<MOUTH-LIP-.2 or d>length+.2:return false
 var u:=(at.x-center(d))/width(d)
 if absf(u)>1.02 or at.y<point(u,d).y-1.55:return false
 if d<0.:return absf(u)>.18
 return at.y<=roof(u,d).y+.4

func nearest(p:Vector3) -> int:
 # The ground directly above a lake can be closer to the lake than a gate.
 # A surface route must always enter through one of the openings.
 if key in [Kiln.TAG,Council.KEY]:
  var snapped:=super.nearest(p)
  if below_shore(p) or guide.get_point_position(snapped).y>=-.35:return snapped
 elif below_shore(p):return super.nearest(p)
 var best:int=stops.pad
 var shortest:=p.distance_squared_to(PAD)
 for gate in [stops.west,stops.east]:
  var dist:=p.distance_squared_to(nodes[gate].p)
  if dist<shortest:
   best=gate;shortest=dist
 return best

func project(p:Vector3) -> Vector2:
 if key==Council.KEY and p.y>=-.35 and (p.x<-45. or p.z>=LIP):
  return Vector2((p.x-MID)*3.14,20.+(p.z-LIP)*1.87)
 if key==Kiln.TAG:
  # Spread the surface yard, underground loop and lake on a single chart.
  if p.y>=-.35 and (p.x< -44.9 or p.z>=MOUTH):
   var x:float=clampf(p.x-MID,-10.,10.)
   return Vector2(x*3.24+(p.x-MID-x)*1.72,58.+(p.z-LIP)*(2.22 if p.z>LIP else .86))
  if p.y< -7. and Kiln.below(p):
   return Vector2((p.x-MID)*1.78,(p.z-MOUTH)*1.29)
  if p.z>=MOUTH:return Vector2((p.x-MID)*3.24,(p.z-MOUTH)*2.9)
 var d:=MOUTH-p.z
 if p.z>LIP:
  var offset:=p.x-lerpf(MID,PAD.x,clampf((p.z-LIP)/12.,0.,1.))
  return Vector2(offset*3.24,20.+(p.z-LIP)*2.4)
 var u:=(p.x-center(d))/width(d)
 return Vector2(u*(28.+width(d)*.44),-d)

func waypoint(kind:String,label:String,u:float,d:float) -> int:
 var idx:=add_node(label,point(u,d),0.,kind)
 passages.append(Vector2(u,d))
 return idx

func join(a:int,b:int) -> void:
 var pts:=PackedVector3Array([nodes[a].p])
 var start:=passages[a];var end:=passages[b]
 var n:=ceili(nodes[a].p.distance_to(nodes[b].p))
 for i in range(1,n):
  var q:=start.lerp(end,float(i)/n)
  pts.append(point(q.x,q.y) if a!=0 else nodes[a].p.lerp(nodes[b].p,float(i)/n))
 pts.append(nodes[b].p)
 link(a,b,pts,"cavern")

func build(place:String,form:String) -> void:
 key=place;seed_key=place+"/hollow/v"+str(REV)
 cut=Rect2(MID-10.,MOUTH,20.,LIP-MOUTH)
 var hot:=form=="caldera"
 var split:=place=="split-choir" or (not hot and place!="meridian-rift" and sample("fork")>.48)
 title="Thermal caves" if hot else ("Twin basins" if split else "Prism caverns")
 length=STRIDE*roundf((112. if split else 86.)/STRIDE+sample("length")*5.)
 reach=lerpf(24.,39.,sample("width"))
 depth=lerpf(25.,30.,sample("depth"))
 bend=lerpf(-6.,6.,sample("drift"))
 phase=TAU*sample("facets")
 pigment=Color("ff925f") if hot else (Color("9c8aff") if split else Color("47dfed"))
 secondary=Color("ffdc84") if hot else (Color("53f5cb") if split else Color("ef90fd"))
 if split:
  lakes=[Vector2(length*.49,length*.112),Vector2(length*.79,length*.115)]
 else:lakes=[Vector2(length*.67,length*(.167 if hot else .225))]
 # Sample the same basin coordinates for the schematic map, independent
 # of tessellation and decorative geometry.
 for band in lakes:
  var contour:=PackedVector3Array()
  for i in 40:
   var a:=TAU*i/40.
   contour.append(point(BANK*.94*cos(a),band.x+band.y*.94*sin(a)))
  waters.append(contour)
 var pool_name:="Ember pool" if hot else "Mirror lake"
 places={"pool":"Scan the light floating above the shallows.","garden":"Scan the tallest cluster of lantern caps.",
  "column":"Follow the shore to the luminous mineral fan.","west":"Ascend the western ramp to the harbour.",
  "east":"Ascend the eastern ramp to the harbour.","pad":"Take either ramp up to the boarding lift."}
 if split:places["cross"]="A natural bridge separates the two lakes."
 var pad:=add_node("Landing pad",PAD,0.,"pad");passages.append(Vector2.ZERO)
 var left:=waypoint("west","West gate",-SIDE,MOUTH-LIP)
 var right:=waypoint("east","East gate",SIDE,MOUTH-LIP)
 var first:=waypoint("garden","Lantern grove",-SIDE,length*.41)
 var pier:=waypoint("pool",pool_name,SIDE,lakes[0].x)
 var end:=waypoint("column","Choir stone",0.,length*.96)
 var far_w:=waypoint("turn","",-SIDE,length*.96)
 var far_e:=waypoint("turn","",SIDE,length*.96)
 var mid:=waypoint("entry","",SIDE,length*.33)
 var near:=waypoint("turn","",-SIDE,length*.33)
 if key==Kiln.TAG:Kiln.place_stops(self)
 if key==Council.KEY:Council.stops(self)
 var cross_d:=length*.65
 if split:
  var west:=waypoint("turn","",-SIDE,cross_d)
  var east:=waypoint("turn","",SIDE,cross_d)
  var bridge:=waypoint("cross","Stone sill",0.,cross_d)
  join(first,west);join(west,far_w);join(pier,east);join(east,far_e)
  join(west,bridge);join(bridge,east)
 else:join(first,far_w);join(pier,far_e)
 join(pad,left);join(pad,right)
 join(left,near);join(right,mid);join(near,mid);join(near,first);join(mid,pier)
 join(far_w,end);join(far_e,end)
 if key==Kiln.TAG:Kiln.paths(self)
 if key==Council.KEY:Council.routes(self)
 samples={"lantern-cap":point(-.72,length*.41),"spring-eye":point(.295,lakes[0].x),"choir-stone":point(0.,length*.96+2.7)}
