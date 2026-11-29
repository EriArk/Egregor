# SPDX-License-Identifier: GPL-3.0-or-later
extends CharacterBody3D

var home
var driving:=false
var speed:=0.0
var seat:Marker3D
var camera:Camera3D
var payload:Node3D
var flag:Node3D
var loading_mark:Node3D
var rider_pose:=Transform3D.IDENTITY

func setup(owner_ship) -> void:
 home=owner_ship
 collision_layer=0;collision_mask=home.flight.WALK_LAYER
 floor_snap_length=0.55;floor_max_angle=deg_to_rad(47)
 hide()

func data() -> Dictionary:return home.flight.avionics.world.expedition.get("rover",{})
func origin() -> Vector3:return home.flight.BERTHS[1]+Vector3.UP*home.flight.GROUND_Y
func garage() -> Vector3:return home.flight.landing_point(1)-home.flight.BERTHS[1]+Vector3(0,0,-10)
func clearing() -> Vector3:return home.flight.coast.SURVEY_FLAT+Vector3(0,0,4)
func distance(offset:Vector3) -> float:
 var gap:=position-origin()-offset
 return Vector2(gap.x,gap.z).length()
func berthed() -> bool:return data().get("cargo","hangar") in ["hangar","camped"]

func at_bay() -> bool:
 return not home.outside and home.flight.mode==home.flight.Mode.BERTH and home.flight.berth==1 and home._station()=="buggy-bay"

func build() -> void:
 var chassis:=Node3D.new();add_child(chassis);chassis.position.y=-0.18
 home.studio.mission_deck.buggy(chassis);home.art.batch_static(chassis)
 payload=home.Camp.field_case(home.art,self,Vector3(0,0.82,-0.8))
 seat=Marker3D.new();add_child(seat);seat.position=Vector3(0,0.80,-0.02);seat.set_meta("rest","bench");seat.set_meta("approach",Vector3(0,0,1))
 camera=Camera3D.new();add_child(camera);camera.current=false;camera.position=Vector3(0,2.45,-4.3);camera.rotation=Vector3(-0.24,PI,0);camera.fov=62
 home.Exterior.configure_camera(camera,false)
 var hit:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(1.50,0.72,1.94)
 hit.shape=shape;hit.position.y=0.38;add_child(hit)
 flag=Node3D.new();get_parent().add_child(flag)
 flag.position=origin()+clearing()+Vector3(2.4,0,0)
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
 if home==null:return
 var cart:=data()
 var deployed:=not berthed()
 var parked:Node3D=home.studio.mission_deck.parked_buggy
 if parked.visible==deployed:
  parked.visible=not deployed
  for body:StaticBody3D in parked.find_children("*","StaticBody3D",true,false):body.collision_layer=0 if deployed else 1
 visible=deployed and home.outside and home.visit_berth()==1
 if visible:
  if payload==null:build()
  if not driving:
   position=origin()+Vector3(cart.x,cart.y,cart.z);rotation.y=cart.yaw
  payload.visible=cart.cargo!="sampling"
 if flag:
  flag.visible=visible;loading_mark.visible=visible;loading_mark.position=origin()+garage()

func remember() -> void:
 if not driving or berthed():return
 var offset:=position-origin();var cart:=data()
 cart.x=offset.x;cart.y=offset.y;cart.z=offset.z;cart.yaw=wrapf(rotation.y,-PI,PI)

func dispatch() -> String:
 var cart:=data()
 if cart.is_empty() or not at_bay() or home.flight.avionics.world.expedition.phase not in ["field","packed"]:return "Visit the buggy bay on Echo Orchard."
 if berthed():
  var before:=cart.duplicate(true);var start:=garage()+Vector3.UP*0.15
  cart.merge({"cargo":"sampling" if cart.cargo=="camped" else "instruments","x":start.x,"y":start.y,"z":start.z,"yaw":PI},true)
  if not home.store.save(home.rows):
   cart.merge(before,true);return home.store.error
 home.computer.close();home._outside(true);sync();mount()
 return ""

func mount() -> void:
 if driving or not visible:return
 home.kit.stow();var walker=home.walker
 walker.global_position=global_position;walker.rest_at(seat)
 rider_pose=global_transform.affine_inverse()*walker.visual.global_transform
 driving=true;speed=0;velocity=Vector3.ZERO;camera.make_current()

func leave() -> void:
 if not driving:return
 remember();driving=false;speed=0;velocity=Vector3.ZERO
 var walker=home.walker;walker.finish_rest();walker.global_position=to_global(Vector3(1.52,0.25,0))
 walker.camera.make_current();walker.velocity=Vector3.ZERO;walker.reset_physics_interpolation()

func step(dt:float) -> void:
 var stick:=Input.get_axis("walk_back","walk_forward")
 var throttle:=maxf(stick,Input.get_action_strength("field_use"))-maxf(-stick,Input.get_action_strength("field_aim"))
 speed=move_toward(speed,throttle*(7.0 if throttle>=0 else 3.8),dt*(9.0 if is_zero_approx(throttle) else 5.5))
 rotation.y-=Input.get_axis("walk_left","walk_right")*clampf(speed/2,-1,1)*1.65*dt
 var travel:=global_basis.z*speed
 var ahead:=global_position+travel.normalized()*(1.05+absf(speed)*dt)
 var ray:=PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*1.6,ahead-Vector3.UP*2.4,home.flight.WALK_LAYER)
 var ground:=get_world_3d().direct_space_state.intersect_ray(ray)
 if ground.is_empty() or ground.normal.y<0.65 or home.flight.to_local(ground.position).y<origin().y-0.65:
  speed=0;travel=Vector3.ZERO
 velocity=Vector3(travel.x,minf(0,velocity.y)-16*dt,travel.z);move_and_slide()
 home.walker.global_position=global_position;home.walker.visual.global_transform=global_transform*rider_pose

func prompt() -> String:
 var cargo:String=data().cargo
 if cargo=="instruments" and distance(clearing())<=5:return "Unload instruments"
 if distance(garage())<=5:return "Load ship and board team" if cargo=="samples" else "Stow buggy"
 return "Park and get out"

func destination() -> String:
 var returning:bool=data().cargo=="samples"
 var target:=garage() if returning else clearing()
 var local:=to_local(get_parent_node_3d().to_global(origin()+target))
 var bearing:=rad_to_deg(atan2(-local.x,local.z))
 var heading:="Ahead" if absf(bearing)<18 else ("Turn back" if absf(bearing)>155 else ("Right" if bearing>0 else "Left"))
 return "%s   ·   %d m   ·   %s"%["Ship loading bay" if returning else "Survey flag",roundi(distance(target)),heading]

func interact() -> void:
 if data().cargo=="instruments" and distance(clearing())<=5:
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
 leave()
