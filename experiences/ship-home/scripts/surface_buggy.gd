# SPDX-License-Identifier: GPL-3.0-or-later
extends CharacterBody3D

var home
signal stowed
var driving:=false
var tour:Dictionary={}
var wheels:Array=[]
var wheel_angle:=0.
var last_steer:=0.

func touring() -> bool:return not tour.is_empty()
func surveying() -> bool:
 var e:Dictionary=home.flight.avionics.world.expedition
 return home.flight.berth==1 and e.has("rover") and e.get("phase") in ["field","packed"]

func island() -> bool:
 var f=home.flight
 return f.mode==f.Mode.BERTH and f.Regions.ISLANDS.has(f.Regions.BERTH_CONTACT[f.berth]) and home.visit_berth()==f.berth

func departure() -> Dictionary:
 # Probe actual terrain. Leave a clear lane behind the ship and avoid cliffs.
 var f=home.flight
 var pad:Vector3=f.landing_point(f.berth)+Vector3.UP*f.GROUND_Y
 var world:=get_world_3d().direct_space_state
 var box:=BoxShape3D.new();box.size=Vector3(2.,1.6,2.45)
 var clearance:=PhysicsShapeQueryParameters3D.new()
 clearance.shape=box;clearance.collision_mask=f.WALK_LAYER
 for d in [10.,13.,16.]:
  for j in 12:
   var yaw:=PI+j*TAU/12.
   var point:Vector3=pad+Vector3.BACK.rotated(Vector3.UP,yaw)*d
   var center:Vector3=f.to_global(point)
   var ray:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*1.85,center-Vector3.UP*.63,f.WALK_LAYER)
   var hit:=world.intersect_ray(ray)
   if hit.is_empty() or hit.normal.y<.90:continue
   clearance.transform=Transform3D(Basis(Vector3.UP,yaw),hit.position+Vector3.UP*1.07)
   if not world.intersect_shape(clearance,1).is_empty():continue
   var offset:Vector3=f.to_local(hit.position)-pad
   return {"cargo":"tour","site":f.berth,"bay":offset,"x":offset.x,"y":offset.y+.15,"z":offset.z,"yaw":yaw}
 return {}

func recover() -> void:
 if not touring():return
 leave();tour.clear();home._outside(false)
 home.walker.position=home.studio.service.targets["buggy-bay"]+Vector3(0,-.42,.56)
 home.walker.reset_physics_interpolation()
 home.notify("Buggy secured in lower bay")
 stowed.emit()
var speed:=0.0
var seat:Marker3D
var camera:Camera3D
var payload:Node3D
var flag:Node3D
var loading_mark:Node3D
var rider_pose:=Transform3D.IDENTITY
var rails:Dictionary={}
var open_side:=0

func setup(owner_ship) -> void:
 home=owner_ship
 collision_layer=0;collision_mask=home.flight.WALK_LAYER
 floor_snap_length=0.55;floor_max_angle=deg_to_rad(47)
 hide()

func data() -> Dictionary:return tour if touring() else home.flight.avionics.world.expedition.get("rover",{})
func origin() -> Vector3:return (home.flight.landing_point(tour.site) if touring() else home.flight.BERTHS[1])+Vector3.UP*home.flight.GROUND_Y
func garage() -> Vector3:return tour.bay if touring() else home.flight.landing_point(1)-home.flight.BERTHS[1]+Vector3(0,0,-10)
func clearing() -> Vector3:return home.flight.coast.SURVEY_FLAT+Vector3(0,0,4)
func distance(offset:Vector3) -> float:
 var gap:=position-origin()-offset
 return Vector2(gap.x,gap.z).length()
func berthed() -> bool:return data().get("cargo","hangar") in ["hangar","camped"]

func at_bay() -> bool:
 return not home.outside and island() and not home.flight.remote_helm and home._station()=="buggy-bay"

func build() -> void:
 var chassis:=Node3D.new();add_child(chassis);chassis.position.y=-0.18
 home.studio.mission_deck.buggy(chassis,false,wheels)
 for wheel in wheels:chassis.remove_child(wheel)
 home.art.batch_static(chassis)
 for side in [-1,1]:rails[side]=home.studio.mission_deck.side_rail(self,side,.67)
 for wheel in wheels:
  chassis.add_child(wheel);home.art.batch_static(wheel)
 home.art.trim.apply_to(self)
 payload=home.Camp.field_case(home.art,self,Vector3(0,0.82,-0.8))
 seat=Marker3D.new();add_child(seat);seat.position=Vector3(0,0.80,-0.02);seat.set_meta("rest","bench");seat.set_meta("approach",Vector3(0,0,1))
 camera=Camera3D.new();add_child(camera);camera.current=false;camera.position=Vector3(0,2.45,-4.3);camera.rotation=Vector3(-0.24,PI,0);camera.fov=62
 home.Exterior.configure_camera(camera,false)
 var hit:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(1.50,0.72,1.94)
 hit.shape=shape;hit.position.y=0.38;add_child(hit)
 flag=Node3D.new();get_parent().add_child(flag)
 flag.position=home.flight.BERTHS[1]+Vector3.UP*home.flight.GROUND_Y+clearing()+Vector3(2.4,0,0)
 home.art.beam(flag,Vector3.ZERO,Vector3.UP*3.8,0.045,home.art.BRASS)
 home.art.box(flag,Vector3(0.48,3.45,0),Vector3(0.98,0.54,0.045),Color("#ed9749"))
 home.art.box(flag,Vector3(0.21,3.45,0),Vector3(0.09,0.54,0.052),home.art.PAPER)
 home.art.batch_static(flag)
 loading_mark=Node3D.new();get_parent().add_child(loading_mark)
 for side:float in [-1,1]:
  var foot:=Vector3(side*2,0,0)
  home.art.beam(loading_mark,foot,foot+Vector3.UP*1.20,0.08,home.art.TRIM)
  home.art.box(loading_mark,foot+Vector3.UP*1.26,Vector3(0.18,0.18,0.18),home.art.SEA_GLASS,false,true)
 home.art.batch_static(loading_mark)

func sync() -> void:
 if home==null or (home.bay.actor==self and not home.bay.stowing):return
 if not home.outside or (touring() and tour.site!=home.visit_berth()):tour.clear()
 var cart:=data()
 var deployed:=not berthed()
 var parked:Node3D=home.studio.mission_deck.parked_buggy
 if parked.visible==deployed:
  parked.visible=not deployed
  for body:StaticBody3D in parked.find_children("*","StaticBody3D",true,false):body.collision_layer=0 if deployed else 1
 visible=deployed and home.outside and home.visit_berth()==int(cart.get("site",1))
 if visible:
  if payload==null:build()
  if not driving:
   position=origin()+Vector3(cart.x,cart.y,cart.z);rotation.y=cart.yaw
  payload.visible=not touring() and cart.cargo!="sampling"
 if flag:
  flag.visible=visible and not touring();loading_mark.visible=visible;loading_mark.position=origin()+garage()

func remember() -> void:
 if not driving or berthed() or home.bay.actor==self:return
 var offset:=position-origin();var cart:=data()
 cart.x=offset.x;cart.y=offset.y;cart.z=offset.z;cart.yaw=wrapf(rotation.y,-PI,PI)

func dispatch() -> String:
 var slots=home.flight.avionics.world.devices
 if not slots.online("buggy-bay"):return slots.hint("buggy-bay")
 var cart:=data()
 if not at_bay():return "Land on an island and visit the buggy bay."
 var roll_out:bool=berthed() and not home.art.trim.industrial
 if roll_out:
  var error:String=home.bay.check(true)
  if error:return error
 if not surveying():
  if not berthed():return "The buggy is deployed with the survey team."
  if roll_out:
   var apron:=_apron()
   tour={"cargo":"tour","site":home.flight.berth,"bay":apron,"x":apron.x,"y":apron.y+.03,"z":apron.z,"yaw":home.flight.attitude.get_euler().y}
  else:tour=departure()
  if tour.is_empty():return "No clear lane around this pad."
 elif berthed():
  var before:=cart.duplicate(true);var start:=_apron()+Vector3.UP*.03 if roll_out else garage()+Vector3.UP*0.15
  cart.merge({"cargo":"sampling" if cart.cargo=="camped" else "instruments","x":start.x,"y":start.y,"z":start.z,"yaw":PI},true)
  if not home.store.save(home.rows):
   cart.merge(before,true);return home.store.error
 home.computer.close();home._outside(true);sync();mount(false)
 if roll_out:home.bay.begin(self)
 return ""

func _apron() -> Vector3:
 var track=home.bay.road
 var ground:Vector3=track.axles(track.PARK).origin
 var pad:Vector3=home.flight.BERTHS[1] if surveying() else home.flight.landing_point(home.flight.berth)
 return home.flight.location+home.flight.attitude*ground-pad-Vector3.UP*home.flight.GROUND_Y

func _tread(side:int) -> Vector3:
 return to_global(Vector3(side*.72,.42,0.))

func _physics_process(_dt:float):
 if not open_side:return
 var transfer=home.walker.transfer
 var t:=1.
 if visible and transfer.active and transfer.stepping:
  t=transfer.progress
 rails[open_side].rotation.x=-1.32*smoothstep(0.,.18,t)*(1.-smoothstep(.79,1.,t))
 if t>=1.:open_side=0

func _side(side:int):
 if open_side:rails[open_side].rotation.x=0.
 open_side=side

func mount(animate:=true) -> void:
 if driving or not visible:return
 home.kit.stow();var walker=home.walker
 walker._settle_pose()
 var from:Transform3D=walker.visual.global_transform
 var side:=1 if to_local(walker.global_position).x>=0 else -1
 walker.global_position=global_position
 if animate:walker.visual.global_transform=from
 walker.rest_at(seat,_tread(side) if animate else null)
 if not animate:walker._settle_pose()
 # Store the fitted end pose. During boarding, the SDK owns the model.
 var fitted:Transform3D=walker.global_transform*walker.transfer.goal if walker.transfer.active else walker.visual.global_transform
 rider_pose=global_transform.affine_inverse()*fitted
 walker.rest_visual.origin=Vector3.ZERO
 _side(side if animate and walker.transfer.active else 0)
 driving=true;speed=0;velocity=Vector3.ZERO;camera.make_current()

# Probe both running boards before committing a save or changing seats.
func exit_spot() -> Variant:
 var walker=home.walker
 var space:=get_world_3d().direct_space_state
 var shape:=CapsuleShape3D.new()
 shape.height=walker.motor.standing_height;shape.radius=walker.motor.radius
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=shape;query.collision_mask=walker.collision_mask;query.exclude=[walker.get_rid(),get_rid()]
 for side in [1,-1]:
  var centre:=to_global(Vector3(1.42*side,0.,0.))
  var ray:=PhysicsRayQueryParameters3D.create(centre+Vector3.UP*.53,centre-Vector3.UP*.55,home.flight.WALK_LAYER,query.exclude)
  var hit:=space.intersect_ray(ray)
  if hit.is_empty() or hit.normal.y<.79:continue
  var at:Vector3=hit.position+Vector3.UP*.085
  query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(shape.height*.5))
  if not space.intersect_shape(query,1).is_empty():continue
  ray.from=_tread(side)+Vector3.UP*.46;ray.to=at+Vector3.UP*.58;ray.collision_mask=query.collision_mask
  if space.intersect_ray(ray).is_empty():return at
 return null

func leave(exit_at:Variant=null) -> void:
 if not driving:return
 if home.bay.actor==self:home.bay.reset(true)
 remember();driving=false;speed=0;velocity=Vector3.ZERO
 var walker=home.walker
 walker._settle_pose()
 if exit_at is Vector3:
  var side:=1 if to_local(exit_at).x>0 else -1
  _side(side)
  walker.finish_rest(true,exit_at,_tread(side))
 else:
  _side(0)
  walker.finish_rest(false);walker.global_position=to_global(Vector3(1.52,0.25,0))
 walker.camera.make_current();walker.velocity=Vector3.ZERO;walker.reset_physics_interpolation()

func set_driver() -> void:
 home.walker.global_position=global_position
 home.walker.visual.global_transform=global_transform*rider_pose

func step(dt:float) -> void:
 if home.bay.actor==self:
  home.bay.advance(dt);return
 var movement:Vector2=home.walker.sticks.move_stick()
 var stick:=-movement.y
 var throttle:=maxf(stick,Input.get_action_strength("field_use"))-maxf(-stick,Input.get_action_strength("field_aim"))
 speed=move_toward(speed,throttle*(7.0 if throttle>=0 else 3.8),dt*(9.0 if is_zero_approx(throttle) else 5.5))
 last_steer=move_toward(last_steer,movement.x,dt*6.)
 rotation.y-=last_steer*clampf(speed/2,-1,1)*1.65*dt
 var travel:=global_basis.z*speed
 var ahead:=global_position+travel.normalized()*(1.05+absf(speed)*dt)
 var ray:=PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*1.6,ahead-Vector3.UP*2.4,home.flight.WALK_LAYER)
 var ground:=get_world_3d().direct_space_state.intersect_ray(ray)
 if ground.is_empty() or ground.normal.y<0.65 or home.flight.to_local(ground.position).y<origin().y-0.65:
  speed=0;travel=Vector3.ZERO
 velocity=Vector3(travel.x,minf(0,velocity.y)-16*dt,travel.z);move_and_slide()
 wheel_angle=wrapf(wheel_angle+get_position_delta().dot(global_basis.z)/.39,-PI,PI)
 for wheel in wheels:wheel.rotation=Vector3(wheel_angle,-last_steer*.4 if wheel.position.z>0 else 0.,0.)
 home.walker.global_position=global_position
 if absf(speed)>.01 and home.walker.transfer.active:home.walker._settle_pose()
 if not home.walker.transfer.active:home.walker.visual.global_transform=global_transform*rider_pose

func prompt() -> String:
 var cargo:String=data().cargo
 if cargo=="instruments" and distance(clearing())<=5:return "Unload instruments"
 if distance(garage())<=5:return "Load ship and board team" if cargo=="samples" else "Stow buggy"
 return "Park and get out"

func returning() -> bool:return touring() or data().cargo=="samples"

func route_vector() -> Vector3:
 var target:=garage() if returning() else clearing()
 return to_local(get_parent_node_3d().to_global(origin()+target))

# Stop on the real pad before the ramp takes control of the buggy. The
# field team cannot check a driver in after the character has gone aboard.
func _stop_at_bay() -> bool:
 speed=0.;velocity=Vector3.ZERO
 return not home.get(&"search_scene") or home.search_scene.hand_over(home,"buggy")

func interact() -> void:
 var unload:bool=not touring() and data().cargo=="instruments" and distance(clearing())<=5
 var exit_at:Variant=null
 if unload or distance(garage())>5:
  exit_at=exit_spot()
  if exit_at==null:
   home.notify("Both sides blocked · Move the buggy to level ground")
   return
 if exit_at==null and not home.art.trim.industrial and not home.bay.stowing:
  if not home.store.writable and not touring():home.notify(home.store.error);return
  if home.bay.active:home.notify(home.bay.text(home.bay.BUSY));return
  if home.bay.rig.blocked(true,true):home.notify(home.bay.text(home.bay.OBSTRUCTED));return
  if not home.bay.road.plot(home):home.notify(home.bay.text("No clear lane around this pad."));return
  if not _stop_at_bay():return
  home.bay.begin(self,true);return
 if exit_at==null and not _stop_at_bay():return
 if touring():
  if exit_at==null:recover()
  else:leave(exit_at)
  return
 if unload:
  data().cargo="sampling"
  if not home.store.save(home.rows):
   data().cargo="instruments";home.notify(home.store.error);return
 elif distance(garage())<=5:
  var w=home.flight.avionics.world;var before:Dictionary=w.snapshot()
  var with_team:bool=data().cargo=="samples"
  if with_team:
   if not w.Trip.load_return(w):home.notify("Two free passenger seats required.");return
  else:data().cargo="camped" if data().cargo=="sampling" else "hangar"
  if not home.store.save(home.rows):w.restore(before);home.notify(home.store.error);return
  leave();home._outside(false);home.walker.position=home.studio.service.targets["buggy-bay"]+Vector3(0,-0.44,0.60)
  home.notify("Buggy secured · Team and samples aboard" if with_team else "Buggy secured in lower bay");return
 else:
  remember()
  if not home.store.save(home.rows):home.notify(home.store.error);return
 leave(exit_at)
