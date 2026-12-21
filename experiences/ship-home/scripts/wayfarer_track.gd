# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All poses below use the flying saucer as the reference frame. Flight's
## inverse transform is applied only at the boundary with the piloted craft.
const Exterior=preload("res://scripts/ship_exterior.gd")
const Rig=preload("res://scripts/wayfarer_carriage.gd")
const LIP:=Exterior.BAY_SILL.z+Exterior.BAY_RUN
const PARK:=13.21
const READY:=5.78
const LANDED:=5.831
const DONE:=6.828
const REAR:=-.78
const FRONT:=.73
const RADIUS:=.397
const AXLE:=.39
const RIM:=7.90
const CLIMB:=5.35
const START:=Vector3(0.,6.,-6.)
var ground_y:float
var track:=PackedFloat32Array()
var camber:=PackedFloat32Array()

# The track samples extend beyond the front axle. Rays may hit the real
# ground or the landing plate, never the extending ramp or the buggy itself.
func plot(home) -> bool:
 var space:PhysicsDirectSpaceState3D=home.get_world_3d().direct_space_state
 track.clear();camber.clear()
 for i in 16:
  var z:=LIP+i*.2
  var heights:=Vector2.ZERO
  for side in 2:
   var start:=Vector3(-.75+1.5*side,-2.67,z)
   var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+Vector3.DOWN*3.64,home.flight.WALK_LAYER))
   if not hit or hit.normal.y<.82:return false
   heights[side]=hit.position.y
  var level:=(heights.x+heights.y)*.5
  if absf(heights.x-heights.y)>.42 or (i and absf(track[i-1]-level)>.205):return false
  track.append(level)
  camber.append((heights.y-heights.x)/1.5)
 ground_y=track[0]+.75*absf(camber[0])
 if ground_y> -3.83 or ground_y< -5.91:return false
 # Test the whole sweep, with the driver's head and payload included.
 var query:=PhysicsShapeQueryParameters3D.new()
 query.collision_mask=home.flight.WALK_LAYER
 var shell:=BoxShape3D.new()
 shell.size=Vector3(1.93,1.46,2.408)
 query.shape=shell
 for i in 24:
  var pose:=axles(lerpf(4.,PARK,i/23.))
  query.transform=pose.translated_local(Vector3(0.,1.035,0.))
  if not space.intersect_shape(query,1).is_empty():return false
 return true

func _sample(profile:PackedFloat32Array, at:float) -> float:
 var index:=clampf((at-LIP)*5.,0.,profile.size()-1.)
 return lerpf(profile[floori(index)],profile[ceili(index)],fposmod(index,1.))

func _surface(z:float) -> float:
 if z<LIP:return Exterior.bay_height(z,ground_y)
 return _sample(track,z)

func _wheel(z:float) -> float:
 # Support a circle on the bevels of all three plates. A ray directly
 # below the axle sinks into the inclined surface and jumps at the hinge.
 var y:=_surface(z)+RADIUS
 for j in range(-7,8):
  if j==0:continue
  var offset:=.04*j
  y=maxf(y,_surface(z+offset)+sqrt(RADIUS*RADIUS-offset*offset))
 return y

func axles(z:float) -> Transform3D:
 var pitch:=0.
 var y:=0.
 for i in 4:
  var rear:=_wheel(z+AXLE*sin(pitch)+REAR*cos(pitch))
  var front:=_wheel(z+AXLE*sin(pitch)+FRONT*cos(pitch))
  pitch=asin(clampf((rear-front)/(FRONT-REAR),-.84,.84))
  y=(rear+front)*.5-AXLE*cos(pitch)+.5*(FRONT+REAR)*sin(pitch)
 var lean:=atan(_sample(camber,z))*smoothstep(LIP-.57,LIP+.58,z)
 var body:=Basis(Vector3.BACK,lean)*Basis(Vector3.RIGHT,pitch)
 return Transform3D(body,Vector3(0.,y,z))

func drive(t:float) -> Transform3D:
 return axles(lerpf(Rig.BERTH_Z,PARK,smoothstep(3.936,LANDED,t)))

static func plane(t:float,inbound:bool) -> Transform3D:
 var carriage:=smoothstep(3.229,3.914,t)
 var forward:=smoothstep(4.307,4.684,t)
 var away:=smoothstep(4.116,4.329,t)
 var rise:=smoothstep(4.654,5.089,t)
 var depart:=smoothstep(5.089,READY,t)
 var heading:=smoothstep(4.927,5.296,t)
 var y:=Rig.SILL_Y+.82+.338*away+.28*forward+(CLIMB-Rig.SILL_Y-.82-.618)*rise
 var z:=lerpf(lerpf(Rig.BERTH_Z,Rig.OUT_Z,carriage),RIM,forward)
 # The craft launches aft and clears the curved roof before turning. On
 # return the skis meet the same saddle facing inboard. It turns below deck.
 var point:=Vector3(0.,y,z).lerp(START,depart)
 var yaw:=PI*(heading if inbound else 1.-heading)
 var turn:=sin(heading*PI)
 var tilt:=smoothstep(4.408,4.675,t)*(1.-smoothstep(4.849,5.176,t))
 var pitch:=(1.112*tilt+.075*sin(depart*PI))*(-1. if inbound else 1.)
 var body:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,-.51*turn)
 return Transform3D(body,point)

static func clear_sky(home) -> bool:
 # Sample the swept wings, tail and belly against the harbour. Do not
 # include the bay's own still-closed doors in the preflight sweep.
 var shape:=BoxShape3D.new()
 shape.size=Vector3(2.637,.934,2.726)
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=shape
 query.collision_mask=home.flight.WALK_LAYER
 var space:PhysicsDirectSpaceState3D=home.get_world_3d().direct_space_state
 for inbound in [false,true]:
  for i in 62:
   var t:=lerpf(3.42,READY,i/61.)
   var craft:=plane(t,inbound)
   query.transform=craft.translated_local(Vector3(0.,.076,-.084))
   if not space.intersect_shape(query,1).is_empty():return false
 return true
