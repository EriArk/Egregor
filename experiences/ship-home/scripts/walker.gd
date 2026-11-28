# SPDX-License-Identifier: GPL-3.0-or-later
class_name ShipWalker
extends CharacterBody3D
var pivot:Node3D
var arm:SpringArm3D
var camera:Camera3D
var visual:Node3D
var visual_key := ""
var avatar_owner := ""
var previous_avatar:Node3D
var previous_key := ""
var preview_generation:=0
var decode:=Thread.new()
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
var look_sensitivity:=1.0
var look_y_sign:=1.0
var walking=true
var require_neutral:=false
var rest_visual:=Transform3D.IDENTITY
var rest_pivot:=Transform3D.IDENTITY
var yaw=0.0
var decor_look:=false
var chase_distance:=2.1
var pitch=-0.18
var is_moving=false
var motion:Node
var skeleton:Skeleton3D
var camera_occludes_avatar=false
var stationary=false
var worn_items:Array=[]
var seated=false
var helm:ShipInterior
var pose=preload("res://scripts/pilot_pose.gd").new()
var last_axes:=Vector2(INF,INF)
var last_power:=INF
var guest_arms:Array[Node3D]=[]
var guest_forearms:Array[Node3D]=[]
var pilot_pivot:Node3D
var pilot_camera:Camera3D
var standing_position=Vector3.ZERO
var standing_yaw=0.0
var standing_pitch=0.0
const PILOT_ORIGIN=Vector3(0,0.02,-3.40)+ShipInterior.SEAT_RAIL
const PILOT_EYE=Vector3(0,1.14,0.0)

func _ready() -> void:
 collision_layer=4;collision_mask=3;floor_snap_length=0.3
 var shape=CollisionShape3D.new();var capsule=CapsuleShape3D.new();capsule.radius=0.25;capsule.height=1.3
 shape.shape=capsule;shape.position.y=0.65;add_child(shape)
 pivot=Node3D.new();pivot.position.y=1.25;add_child(pivot)
 arm=SpringArm3D.new();arm.spring_length=2.1;arm.margin=0.2;arm.collision_mask=3
 var probe=SphereShape3D.new();probe.radius=0.14;arm.shape=probe;arm.add_excluded_object(get_rid());pivot.add_child(arm)
 camera=Camera3D.new();camera.fov=68;camera.near=0.06;camera.far=2400;arm.add_child(camera);camera.current=true
 pilot_pivot=Node3D.new();pilot_pivot.position=PILOT_EYE;add_child(pilot_pivot)
 pilot_camera=Camera3D.new();pilot_camera.fov=78;pilot_camera.near=0.20;pilot_camera.far=2400;pilot_pivot.add_child(pilot_camera)
 anonymous()

func discard_previous_avatar() -> void:
 if is_instance_valid(previous_avatar):previous_avatar.free()
 previous_avatar=null;previous_key=""

func _exit_tree() -> void:
 preview_generation+=1
 if decode.is_started():
  var unused=decode.wait_to_finish()
  if is_instance_valid(unused):unused.free()
 discard_previous_avatar()

func anonymous() -> void:
 preview_generation+=1;discard_previous_avatar();visual_key="";avatar_owner=""
 worn_items.clear();guest_arms.clear();guest_forearms.clear()
 if is_instance_valid(motion):motion.free()
 motion=null;skeleton=null
 if is_instance_valid(visual):visual.queue_free()
 visual=Node3D.new();visual.rotation.y=PI;add_child(visual)
 var art=ShipInterior.new()
 art.cylinder(visual,Vector3(0,0.7,0),0.22,0.53,Color("648c85"),0.17)
 var head=MeshInstance3D.new();var sphere=SphereMesh.new();sphere.radius=0.18;sphere.height=0.36
 head.mesh=sphere;head.position.y=1.17;head.material_override=art.material(Color("ceac83"));visual.add_child(head)
 for side in [-1,1]:
  art.box(visual,Vector3(side*0.11,0.25,0),Vector3(0.16,0.5,0.19),Color("394d5b"))
  guest_arms.append(art.box(visual,Vector3(side*0.29,0.70,0),Vector3(0.13,0.48,0.15),Color("648c85")))
  art.box(visual,Vector3(side*0.07,1.20,0.16),Vector3(0.025,0.025,0.025),Color("273e3b"))

 if seated:_seat_pose()

func preview_avatar(descriptor:Dictionary,owner:String,selected:Callable) -> bool:
 preview_generation+=1
 var generation:=preview_generation
 var key:=str(descriptor.get("sha256",""))
 if avatar_owner!=owner or descriptor.get("profile",owner)!=owner or not selected.call():return false
 if key!="" and key in [visual_key,previous_key]:return install_avatar(descriptor,owner)
 while decode.is_started():
  await get_tree().process_frame
  if generation!=preview_generation or not selected.call():return false
 if decode.start(Presenter.from_descriptor.bind(descriptor.duplicate(true)))!=OK:return false
 while decode.is_alive():await get_tree().process_frame
 var model:Node3D=decode.wait_to_finish()
 if not is_instance_valid(model):return false
 if generation!=preview_generation or avatar_owner!=owner or not selected.call():
  model.free();return false
 return install_avatar(descriptor,owner,model)

func install_avatar(descriptor:Dictionary,preview_owner:="",prepared:Node3D=null) -> bool:
 preview_generation+=1
 var owner:=str(descriptor.get("profile",preview_owner))
 var key:=str(descriptor.get("sha256",""))
 if owner.is_empty() or key.is_empty():return false
 if owner!=avatar_owner:
  discard_previous_avatar()
  if not avatar_owner.is_empty():anonymous()
 if owner==avatar_owner and key==visual_key:return true
 var presenter:Node3D
 if key==previous_key and owner==avatar_owner:
  presenter=previous_avatar;previous_avatar=null;previous_key=""
 else:
  presenter=prepared if prepared else Presenter.from_descriptor(descriptor)
 if not is_instance_valid(presenter):return false
 worn_items.clear()
 var appearance=descriptor.get("appearance",descriptor.get("recipe",{}).get("appearance",{}))
 for slot in ["top","bottom","socks","shoes","gloves","headwear"]:
  worn_items.append(str(appearance.get(slot,"")))
 var facing=visual.rotation.y if is_instance_valid(visual) else PI
 if is_instance_valid(motion):motion.free()
 motion=null
 if is_instance_valid(visual):
  if avatar_owner==owner and not visual_key.is_empty():
   discard_previous_avatar();previous_avatar=visual;previous_key=visual_key
   remove_child(visual)
  else:visual.queue_free()
 avatar_owner=owner;visual_key=key
 visual=presenter;visual.rotation.y=facing;add_child(visual)
 visual.scale=Vector3.ONE*(1.15/max(presenter.eye_height,0.5))
 var rigs=presenter.find_children("*","Skeleton3D",true,false)
 skeleton=rigs[0] if not rigs.is_empty() else null
 motion=load("res://addons/avatar/avatar_locomotion.gd").new();add_child(motion)
 if not motion.bind(presenter):
  motion.free();motion=null;push_warning("Shared avatar locomotion is unavailable for this rig.")
 if skeleton!=null:pose.bind(skeleton)
 if seated:_seat_pose()
 return true

func attend(world_target: Variant) -> void:
 if not is_instance_valid(visual) or not visual.has_method("set_attention"):return
 var aim:=Vector2.ZERO
 if world_target is Vector3:
  var ray:Vector3=visual.to_local(world_target)-Vector3.UP*visual.eye_height
  # Let a station behind the shoulders go instead of snapping between sides.
  var horizontal:=Vector2(ray.x,ray.z).length()
  if horizontal>0.001 and ray.z>0:
   aim=Vector2(atan2(ray.x,ray.z)/0.85,atan2(ray.y,horizontal)/0.6)
   aim=aim.limit_length(1.0)*smoothstep(0.0,0.3,ray.z/horizontal)
 visual.set_attention(aim)

func sit() -> void:
 if seated:return
 standing_position=position;standing_yaw=yaw;standing_pitch=pitch
 seated=true;velocity=Vector3.ZERO;position=PILOT_ORIGIN;yaw=0;pitch=-0.055
 collision_layer=0;collision_mask=0
 pilot_pivot.rotation=Vector3(pitch,yaw,0);pilot_camera.current=true
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 _seat_pose()

func stand(at:Vector3) -> void:
 if not seated:return
 seated=false;position=at;velocity=Vector3.ZERO;yaw=standing_yaw;pitch=standing_pitch
 collision_layer=4;collision_mask=3;camera.current=true
 if is_instance_valid(visual):visual.position=Vector3.ZERO
 if not is_instance_valid(skeleton):anonymous()
 if helm:helm.deflect(Vector2.ZERO,0)
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 if is_instance_valid(motion):motion.current="";motion.advance(0.0,0.0,false)
 camera_occludes_avatar=false
 if is_instance_valid(visual):visual.show()

func rest_at(anchor:Node3D) -> void:
 stationary=true;velocity=Vector3.ZERO;attend(null)
 rest_visual=visual.transform;rest_pivot=pivot.transform
 var kind:String=anchor.get_meta("rest")
 var facing:Basis=anchor.global_basis.orthonormalized()
 if kind=="armchair":facing=facing.rotated(Vector3.UP,PI)
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 if kind=="bed":
  # Local +Y runs along the mattress toward the pillow, +Z faces the ceiling.
  facing=Basis(anchor.global_basis.x.cross(Vector3.UP),anchor.global_basis.x,Vector3.UP).orthonormalized()
 visual.global_transform=Transform3D(facing.scaled_local(rest_visual.basis.get_scale()),anchor.global_position)
 if kind!="bed":
  if is_instance_valid(skeleton):
   if is_instance_valid(motion) and motion.player.has_animation("Sitting_Idle_Loop"):
    motion.player.play("Sitting_Idle_Loop",0);motion.player.advance(0);motion.apply_pose(0)
   var hip:int=pose.bones["pelvis"]
   visual.global_position+=anchor.global_position+Vector3.UP*0.08-skeleton.to_global(pose.point(hip))
  else:
   visual.global_position-=Vector3.UP*0.46
   for limb in visual.get_children():
    if limb is MeshInstance3D and is_equal_approx(limb.position.y,0.25):
     limb.rotation.x=-PI/2;limb.position.y=0.46;limb.position.z=0.20
 var approach:Vector3=anchor.to_global(anchor.get_meta("approach"))-anchor.global_position
 pivot.global_position=anchor.global_position+Vector3.UP*0.30
 pivot.rotation=Vector3(-0.18,atan2(approach.x,approach.z),0)
 reset_physics_interpolation()

func finish_rest() -> void:
 stationary=false;require_neutral=true;pivot.transform=rest_pivot;visual.transform=rest_visual
 if is_instance_valid(skeleton):
  skeleton.reset_bone_poses()
  if motion:motion.current="";motion.advance(0,0,false)
 else:anonymous()
 reset_physics_interpolation()

func safe_deck(at:Vector3) -> bool:
 if not can_stand(at):return false
 var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.05,at+Vector3.DOWN*0.23,3,[get_rid()])
 var floor_hit:=get_world_3d().direct_space_state.intersect_ray(ray)
 return not floor_hit.is_empty() and floor_hit.normal.y>0.8

func can_stand(at:Vector3) -> bool:
 var query=PhysicsShapeQueryParameters3D.new();var shape=CapsuleShape3D.new()
 shape.radius=0.25;shape.height=1.3;query.shape=shape
 query.transform=Transform3D(Basis.IDENTITY,at+Vector3(0,0.65,0));query.collision_mask=3
 query.exclude=[get_rid()]
 return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _seat_pose() -> void:
 if not is_instance_valid(visual) or helm==null:return
 visual.rotation.y=PI;visual.position=Vector3.ZERO;visual.show()
 pilot_pivot.position=PILOT_EYE
 if is_instance_valid(skeleton):
  skeleton.reset_bone_poses()
  var hip:int=pose.bones["pelvis"]
  var anchor:=helm.helm_root.to_global(Vector3(0,0.615,0.38))
  visual.global_position+=anchor-skeleton.to_global(pose.point(hip))
  pilot_pivot.position=to_local(visual.to_global(Vector3.UP*visual.eye_height))
 else:
  # The anonymous guest has a rigid mannequin. Fold its legs over the seat.
  visual.position=Vector3(0,0.0,0.025)
  for child in visual.get_children():
   if child is MeshInstance3D and is_equal_approx(child.position.y,0.25):
    child.rotation.x=-PI/2;child.position.y=0.55;child.position.z=0.19
  for side in [-1,1]:
   var shin:=helm.box(visual,Vector3(side*0.11,0.38,0.37),Vector3(0.14,0.31,0.14),Color("394d5b"))
   shin.rotation.x=-0.13
   guest_forearms.append(helm.box(visual,Vector3.ZERO,Vector3(0.11,0.16,0.11),Color("ceac83")))
 # Offset the near plane past the face as the head turns, keeping the torso visible.
 pilot_camera.position=Vector3(0,0,-0.095)
 last_axes=Vector2(INF,INF);steer(Vector2.ZERO,0.0)

func steer(axes:Vector2,power:float) -> void:
 if not seated or helm==null or (last_axes==axes and is_equal_approx(last_power,power)):return
 last_axes=axes;last_power=power;helm.deflect(axes,power)
 if is_instance_valid(skeleton):pose.apply(helm)
 else:
  for i in guest_arms.size():
   var left:=i==1;var side:=1 if left else -1
   var end:=visual.to_local(helm.left_grip.global_position if left else helm.right_grip.global_position)
   var upper:=Vector3(side*0.21,0.90,0.0)
   var elbow:=Vector3(side*0.27,0.74,0.018)
   set_segment(guest_arms[i],upper,elbow,0.48)
   set_segment(guest_forearms[i],elbow,end,0.16)

func set_segment(limb:Node3D,start:Vector3,end:Vector3,length:float) -> void:
 limb.position=(start+end)*0.5
 limb.quaternion=Quaternion(Vector3.UP,(end-start).normalized())
 limb.scale.y=start.distance_to(end)/length

func _process(_delta:float) -> void:
 # Wall retraction must not turn the screen into the inside of the avatar's head.
 # Hide only our own presentation near the camera, with hysteresis at the boundary.
 var distance=arm.get_hit_length()
 if distance<0.85:camera_occludes_avatar=true
 elif distance>1.05:camera_occludes_avatar=false
 if is_instance_valid(visual):visual.visible=seated or stationary or not camera_occludes_avatar

func update_camera_distance(distance:float) -> void:
 chase_distance=distance
 arm.spring_length=0.18 if decor_look else chase_distance

func decoration_view(active:bool) -> void:
 decor_look=active
 update_camera_distance(chase_distance)
 if not active:pitch=clampf(pitch,-0.75,0.45)

func look_pitch(value:float) -> float:
 if decor_look:return clampf(value,-1.4,1.4)
 return clampf(value,-1.10 if seated else -0.75,0.45)

func _unhandled_input(event:InputEvent) -> void:
 if walking and not stationary and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw-=event.relative.x*0.003*look_sensitivity;pitch=look_pitch(pitch-event.relative.y*0.0025*look_sensitivity*look_y_sign)

func _physics_process(delta:float) -> void:
 if stationary:
  velocity=Vector3.ZERO;is_moving=false;return
 var direction=Vector3.ZERO
 if require_neutral:
  require_neutral=not Input.get_vector("walk_left","walk_right","walk_forward","walk_back",0.18).is_zero_approx() or not Input.get_vector("look_left","look_right","look_up","look_down",0.20).is_zero_approx()
 if walking and not require_neutral:
  var look=Input.get_vector("look_left","look_right","look_up","look_down",0.20)
  if seated:look=Vector2.ZERO
  yaw-=look.x*delta*2.2*look_sensitivity;pitch=look_pitch(pitch-look.y*delta*1.7*look_sensitivity*look_y_sign)
  var v=Input.get_vector("walk_left","walk_right","walk_forward","walk_back",0.18)
  direction=Basis(Vector3.UP,yaw)*Vector3(v.x,0,v.y)
 if seated:
  yaw=clamp(yaw,-1.4,1.4);pitch=clamp(pitch,-1.10,0.45)
  pilot_pivot.rotation=Vector3(pitch,yaw,0);velocity=Vector3.ZERO;is_moving=false
  return
 pivot.rotation=Vector3(pitch,yaw,0)
 var speed=4.3 if Input.is_action_pressed("walk_run") else 2.7
 velocity.x=move_toward(velocity.x,direction.x*speed,delta*14)
 velocity.z=move_toward(velocity.z,direction.z*speed,delta*14)
 if not is_on_floor():velocity.y-=14*delta
 else:velocity.y=0
 var before=position
 move_and_slide()
 var travel=Vector2(position.x-before.x,position.z-before.z).length()/max(delta,0.00001)
 is_moving=travel>0.1
 if is_moving and is_instance_valid(visual):visual.rotation.y=lerp_angle(visual.rotation.y,atan2(velocity.x,velocity.z),min(delta*12,1.0))
 _locomotion(delta,travel)

func _locomotion(delta:float,travel:float) -> void:
 # One SDK animator owns idle/walk/run; cadence follows travel after collisions.
 if is_instance_valid(motion):
  motion.advance(delta,travel,walking,false,is_on_floor(),"run" if travel>3.2 else "walk")
