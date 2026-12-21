# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One pressure lock, two different launch paths. No extra inventory or
## persistent state. Save callbacks keep the last safe parking position.
const L=preload("res://scripts/game_language.gd")
const WAIT_POINT:=1.883
const Track=preload("res://scripts/wayfarer_track.gd")
const Rig=preload("res://scripts/wayfarer_carriage.gd")
const BUSY:="The stern bay is in use. Wait for the doors to close."
const OBSTRUCTED:="Move clear of the cradle and its rails."
const SKY:="The stern is blocked. Move the ship into open space."
const SOUND:=[
 [.061,"relay",-14.,.84],[.37,"latch",-13.,1.17],[.53,"lift",-11.,.98],
 [1.47,"rail",-15.,.7],[2.29,"pressure",-11.,.93],[2.69,"rail",-9.,.94],
 [3.23,"lift",-12.,1.19],[3.939,"latch",-12.,.91],[4.245,"swish",-13.,.92],
 [4.879,"rail",-14.,.93],[5.25,"latch",-13.,.8]]
var rig:=Rig.new()
var road:=Track.new()
var home
var view:Camera3D
var actor
var clock:=0.
var ground:=false
var inbound:=false
var mirror:=false
var parking:=Transform3D.IDENTITY
var joining:=Transform3D.IDENTITY
var blended:=0.
var waiting:=false
var last_road:=0.
var skip:=false
var stowing:=false
var active:bool:
 get:return actor!=null
var cabin:bool:
 get:return active and clock<1.87
var filming:bool:
 get:return active and (ground or (home.crew.panel.camera_view if mirror else not actor.crew_remote))

func bind(ship) -> void:
 home=ship
 rig.bind(ship)
 view=Camera3D.new()
 view.name="SternView"
 view.near=.036;view.far=14000
 home.add_child(view)
 view.current=false

# Translate at the display boundary only. Crew packets and gameplay
# checks keep the same canonical messages on all six clients.
func text(source:String) -> String:
 if home.art.trim.industrial:return source
 return L.t(source,"passage" if source=="Skip" else "wayfarer")

func actions() -> Array:
 if waiting:return [[[],text(OBSTRUCTED)]]
 if ground:return [["field_interact",text("Skip")]]
 if inbound or actor.returning:return [["kite_recall",text("Skip recovery")]]
 return [["kite_brake",text("Skip")],["kite_recall",text("Recall")]]

func check(is_buggy:bool) -> String:
 if home.art.trim.industrial:return ""
 if active:return BUSY
 if rig.blocked(is_buggy):return OBSTRUCTED
 if is_buggy:
  if not road.plot(home):return "No clear lane around this pad."
 elif not Track.clear_sky(home):return SKY
 return ""

func begin(vehicle, backs:=false, replica:=false) -> void:
 if home.art.trim.industrial:return
 actor=vehicle
 ground=vehicle==home.rover
 inbound=backs
 turn_on_entry=backs and not ground
 mirror=replica
 skip=false;waiting=false
 rig.reserve(ground)
 clock=(Track.DONE if ground else Track.READY) if inbound else 0.
 joining=actor.global_transform
 blended=1. if inbound and not replica else 0.
 if ground:
  parking=actor.transform
  last_road=Track.PARK if inbound else Rig.BERTH_Z
 _pose()
 if filming:
  view.make_current()
  view.reset_physics_interpolation()

func reset(parked:=true) -> void:
 if not active:return
 var vehicle=actor
 var filming_before:=filming
 rig.reset(parked)
 if not ground:
  for flame in vehicle.jets:flame.show()
 else:
  _rider_on_deck(false)
  home.walker.visual.visible=true
 if filming_before and is_instance_valid(vehicle.camera) and view.current:vehicle.camera.make_current()
 actor=null
 clock=0.;mirror=false;waiting=false
 inbound=false;skip=false;blended=0.
 ground=false

func _sounds(before:float) -> void:
 for event in SOUND:
  if ground and event[0]>=4.:continue
  if minf(before,clock)<event[0] and maxf(before,clock)>=event[0]:
   home.sound.cue(event[1],event[2]-(4. if not filming else 0.),event[3]*(.923 if inbound else 1.))
 if ground and minf(before,clock)<5.867 and maxf(before,clock)>=5.867:home.sound.cue("rail",-10.,.87)

func advance(dt:float) -> void:
 if mirror or not active:return
 if not ground and actor.returning and not inbound:
  # Reverse the actual outgoing cycle, even before the pressure door
  # opens. The craft still faces out, so no mid-stroke half-turn.
  inbound=true
 if blended>0.:
  blended=maxf(0.,blended-dt/(.836 if ground else .26))
  if skip:blended=0.
  _pose()
  if blended>0.:return
 var duration:=Track.DONE if ground else Track.READY
 var before:=clock
 var next:=move_toward(clock,0. if inbound else duration,duration if skip else dt)
 if inbound and clock>=WAIT_POINT and next<WAIT_POINT and rig.blocked(ground,ground):
  if not waiting and not filming:home.notify(text(OBSTRUCTED))
  waiting=true;skip=false
  next=WAIT_POINT
 else:waiting=false
 clock=next
 if not skip:_sounds(before)
 _pose()
 if inbound and clock<=0.:
  var vehicle=actor
  if ground:
   vehicle.transform=parking
   vehicle.set_driver()
   stowing=true
   vehicle.interact()
   stowing=false
   if active:
    # Restoring the crew or saving the expedition can fail. Keep the
    # original rover and driver available for another attempt.
    reset(false);vehicle.show();vehicle.camera.make_current()
  else:vehicle.finish()
 elif not inbound and clock>=duration:
  var vehicle=actor
  if ground:
   var f=home.flight
   vehicle.basis=f.attitude
   vehicle.set_driver()
   vehicle.speed=0.
   vehicle.velocity=Vector3.ZERO
  else:
   var f=home.flight
   vehicle.transform=Transform3D(f.attitude,f.location+f.attitude*Track.START)
   vehicle.speed=f.velocity+f.attitude*(f.turn_rate.cross(Track.START))
   vehicle.trail.assign([vehicle.position])
   vehicle.neutral=true
   vehicle.throttle=0.
   vehicle.trigger_drive=false
  vehicle.show()
  reset(false)
  if vehicle==home.rover:vehicle.remember()
  vehicle.reset_physics_interpolation()

func _pose() -> void:
 rig.lower(clock,turn_on_entry)
 rig.outer(clock,turn_on_entry,road.ground_y if ground else home.flight.GROUND_Y)
 if ground:
  _buggy()
  if filming:_camera()
 else:align_guide()

func align_guide() -> void:
 _kite()
 if filming:_camera()

# On a normal recovery the nose points into the lock. If the operator
# aborts deployment, follow the outgoing pose back down the guide instead.
var turn_on_entry:=false

func _kite() -> void:
 var pose:=Track.plane(clock,turn_on_entry)
 if blended>0.:pose=pose.interpolate_with(joining,smoothstep(0.,1.,blended))
 actor.global_transform=pose
 actor.visible=not rig.contained
 for flame in actor.jets:
  flame.visible=clock>4.77
  flame.scale.z=.18+.72*smoothstep(4.75,5.45,clock)

func _buggy() -> void:
 var pose:=road.drive(clock)
 var distance:=pose.origin.z-last_road
 last_road=pose.origin.z
 if blended>0.:
  var approach:=pose.interpolate_with(joining,smoothstep(0.,1.,blended))
  distance=(approach.origin-actor.global_position).dot(approach.basis.z)
  pose=approach
 actor.global_transform=pose
 actor.visible=not rig.contained
 actor.wheel_angle=wrapf(actor.wheel_angle+distance/Track.RADIUS,-PI,PI)
 for wheel in actor.wheels:wheel.rotation=Vector3(actor.wheel_angle,0.,0.)
 actor.set_driver()
 if actor.loading_mark:actor.loading_mark.visible=clock>Track.LANDED
 _rider_on_deck(cabin)
 if cabin:home.walker.visual.global_transform=rig.moving.global_transform.translated_local(Vector3.UP*.18)*actor.rider_pose
 home.walker.visual.visible=cabin or actor.visible

var cabin_seat:=false
func _rider_on_deck(inside:bool) -> void:
 if cabin_seat==inside:return
 cabin_seat=inside
 for mesh:GeometryInstance3D in home.walker.visual.find_children("*","GeometryInstance3D",true,false):
  mesh.layers=home.Exterior.CABIN_LAYER if inside else 1

func _camera() -> void:
 var was_inside:=view.get_cull_mask_value(18)
 var changed:=was_inside!=cabin
 home.Exterior.configure_camera(view,cabin)
 var eye:Vector3
 var look:Vector3
 var fov:=56.
 if cabin:
  var x:=rig.frames[rig.index].global_position.x
  var side:=1. if ground else -1.
  var u:=smoothstep(0.,1.7,clock)
  eye=Vector3(x+side*lerpf(1.578,1.115,u),-.606,.891-.91*u)
  look=Vector3(x,-1.896-1.064*u,-2.458)
  fov=55.+u*4.
 else:
  var out:=smoothstep(1.87,4.13,clock)
  var craft:Vector3=actor.global_position
  eye=Vector3(3.971+1.154*out,-.447-.56*out,9.317+.537*out)
  look=Vector3(0.,-1.387,5.171+.45*out)
  if ground:
   var roll_out:=smoothstep(2.688,4.945,clock)
   eye=eye.lerp(Vector3(5.274,-2.862,12.821),roll_out)
   look=look.lerp(craft+Vector3.UP*.894,smoothstep(3.823,4.74,clock))
  else:
   # View the working side of the carriage from inside the pier's
   # roofline. Pull above the roof as the skis release.
   eye=Vector3(3.164+1.342*out,-.823-.31*out,7.776+.25*out)
   eye=eye.lerp(Vector3(5.55,3.271,8.723),smoothstep(4.,5.144,clock))
   look=look.lerp(craft,smoothstep(3.17,4.48,clock))
  var chase:=smoothstep(5.213,6.658,clock) if ground else smoothstep(5.079,Track.READY,clock)
  fov=lerpf(56.,actor.camera.fov,chase)
  eye=eye.lerp(actor.camera.global_position,chase)
  look=look.lerp(actor.camera.global_position-actor.camera.global_basis.z*4.74,chase)
 view.global_position=eye
 view.look_at(look)
 view.fov=fov
 if changed:view.reset_physics_interpolation()

# The captain owns all motion and the ship's energy. A guest animates the
# same joints locally from a bounded phase, never a client-supplied pose.
var remote_away:=false
var last_sample:=-1.
var since_sample:=0.

func follow_peer(crew,dt:float) -> void:
 if not crew.bridge.guest or home.art.trim.industrial or not crew.telemetry.has("loader"):
  detach_peer()
  return
 var state:Array=crew.telemetry.loader
 var wing=crew.wing
 var away:bool=not crew.telemetry.kite.is_empty() or not state.is_empty()
 if remote_away!=away:
  remote_away=away
  wing.cradle(not away)
 if state.is_empty():
  if mirror:
   reset(not away)
   if not crew.panel.camera_view:wing.hide()
   elif away:wing.show()
  return
 if not mirror:
  if active:return
  if not wing.camera:wing.build()
  begin(wing,state[1]!=0,true)
  last_sample=-1.
 inbound=state[1]!=0
 turn_on_entry=state[2]!=0
 var stamp:float=state[0]
 var stopped:=inbound and is_equal_approx(stamp,WAIT_POINT)
 if stopped and not waiting and not filming:home.notify(text(OBSTRUCTED))
 waiting=stopped
 if not is_equal_approx(last_sample,stamp):
  since_sample=0.
  last_sample=stamp
 var before:=clock
 since_sample=0. if waiting else minf(.095,since_sample+dt)
 var target:=clampf(stamp+since_sample*(-1. if inbound else 1.),0.,Track.READY)
 clock=target if absf(target-clock)>.35 else move_toward(clock,target,dt*1.55)
 _pose()
 if absf(before-clock)<.23:_sounds(before)
 if filming and not view.current:view.make_current()

func detach_peer() -> void:
 if mirror:reset()
 if remote_away:
  remote_away=false
  home.crew.wing.cradle(true)
  home.crew.wing.hide()
