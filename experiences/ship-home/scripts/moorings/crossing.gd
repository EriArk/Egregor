# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The deck, wake, hull and both cameras use the same actual island frame.
## A lighter crosses the low pass above the village and glides sideways into
## a berth. The pilot can look back at the same coast on the way home.
const Coast=preload("../island_coast.gd")
const Seed=preload("../region_generator.gd")
const FERRY:=Vector3(0.,0.,8.74)
const WORKBOAT:=Vector3(2.80,0.,-8.25)
const ARRIVAL:=Vector3(0.,0.,5.1)
const WINCH:=Vector3(0.,0.,-2.8)
const PARTNER:=Vector3(-1.78,0.,-2.85)
const PIER:=Vector3(0.,0.,5.08)
const PLANE:=Coast.SEA_Y+.85
const TREE_ROOM:=12.
var dock:=Transform3D.IDENTITY
var departure:=Vector3.ZERO
var ceiling:=0.
var duration:=0.
var _run:=0.
var _angle:=0.
var _slide:=0.

static func seabed(coast:Coast,where:Vector2,land:Dictionary)->float:
 var ring:=where/Vector2(1.,.90)
 var a:=ring.angle()
 var fraction:float=ring.length()/(land.radius*coast.headland(a,land.angle))
 if fraction<1.:
  return coast.relief(where,land.radius,land.angle,fraction,land.form)
 return maxf(Coast.SEA_Y,coast.seabed(where,land.radius,land.angle))

func plot(entry:Dictionary,coast:Coast,centre:Vector3,office:Vector3)->void:
 var land:Dictionary=entry.land
 var r:float=land.radius
 # The land edge ends within 1.435 radii, the spillway starts beyond
 # 2.58. Avoid the folded outlying stacks as well as the cliffs themselves.
 var distance:float=(1.96+.13*Seed.sample(entry.key+"/quay/range"))*r
 var road:=acos(Coast.PAD_FROM_CENTER.x/distance)
 var tilt:float=Seed.sample(entry.key+"/quay/lee")-.5
 var best:=INF
 var sea:=Vector2.ZERO
 var start:=Vector2(office.x-centre.x,office.z-centre.z)
 var height:=0.
 for lane:float in [0.,.22,-.22,.42,-.42,.64,-.64]:
  var at:=coast.polar(road+lane+.27*tilt,distance)
  var risk:=0.
  var summit:=0.
  var side:=start.direction_to(at).orthogonal()*12.
  for i in 18:
   var p:=start.lerp(at,float(i)/17.)
   for bank:Vector2 in [p,p+side,p-side]:
    var h:=seabed(coast,bank,land)
    if i>=12:risk+=maxf(0.,h-Coast.SEA_Y)*4.
    summit=maxf(summit,h)
  risk+=summit+absf(lane)*23.
  if risk<best:
   best=risk;sea=at;height=summit
  if best<.2:break
 var away:=Vector3(sea.x,0.,sea.y)
 dock=Transform3D(Basis.looking_at(away.normalized()),centre+away+Vector3.UP*PLANE)
 departure=dock.affine_inverse()*office
 ceiling=maxf(departure.y+23.,height+26.)
 departure.y=ceiling
 _slide=clampf(departure.z*.105,14.,31.)
 var roll_in:=Vector3(0.,0.,FERRY.z+_slide)
 var line:=departure.direction_to(Vector3(0.,ceiling,roll_in.z))
 _angle=atan2(-line.z,line.x)
 _run=departure.distance_to(Vector3(0.,ceiling,roll_in.z))
 duration=clampf(9.+_run*.012,10.5,18.)
 _clear_views(coast,centre,land)

# On a steep headland the boat and its chase camera can be on opposite
# sides of a ridge. Include both real camera tracks in the flight plan,
# not just the central keel. Only the trip above land can change altitude.
func _clear_views(coast:Coast,centre:Vector3,land:Dictionary)->void:
 var rise:=0.
 for n in 27:
  var u:=float(n)*.03
  var scale:=1.-smoothstep(.49,.915,u)
  var to_sea:=view(u)
  var to_town:=view(1.-u,true)
  var hull:=pose(u)
  for at:Vector3 in [to_sea.origin,to_town.origin,hull.origin]:
   var p:=dock*at-centre
   var h:=seabed(coast,Vector2(p.x,p.z),land)
   if h<=Coast.SEA_Y:continue
   rise=maxf(rise,(h+TREE_ROOM-p.y)/scale)
 if rise>0.:
  ceiling+=rise
  departure.y=ceiling

func pose(t:float,returning:=false)->Transform3D:
 var u:=clampf(1.-t if returning else t,0.,1.)
 var forward:=smoothstep(0.,.82,u)
 var settle:=smoothstep(.79,1.,u)
 var p:=departure.lerp(Vector3(0.,0.,FERRY.z+_slide),forward)
 p.z-=_slide*settle
 # Hold altitude past the cliffs. Arrive on a level keel, then draw in
 # sideways so neither end of the boat cuts a corner of the wharf.
 p.y=ceiling*(1.-smoothstep(.49,.915,u))
 var swivel:=smoothstep(.55,.82,u)
 var yaw:=lerp_angle(_angle+PI*int(returning),PI,swivel)
 var heel:=sin(swivel*PI)*.072 * (-1. if returning else 1.)
 var nose:=sin(PI*clampf((u-.46)/.36,0.,1.))*.064*(1. if returning else -1.)
 var axes:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,heel)*Basis(Vector3.BACK,nose)
 return Transform3D(axes,p)

func view(t:float,returning:=false)->Transform3D:
 var frame:=pose(t,returning)
 var f:=clampf(t,0.,1.)
 var u:=1.-f if returning else f
 var height:=smoothstep(.44,.85,u)
 var target:=frame.origin
 var side:=Vector3(1.,0.,0.)
 var chase:=Vector3(0.,0.,1.) if not returning else Vector3(0.,0.,-1.)
 var look:=target-chase*lerpf(7.,2.,height)
 var eye:=target+side*lerpf(-13.,-9.,height)+Vector3.UP*lerpf(5.6,7.,height)
 # Stay aft of the wharf even on departure, then orbit the flying boat.
 eye+=chase*lerpf(12.,-13. if returning else 13.,height)
 if returning:look=look.lerp(target-Vector3.BACK*3.,height)
 return Transform3D(Basis.looking_at(eye.direction_to(look)),eye)
