# SPDX-License-Identifier: GPL-3.0-or-later
class_name ShipWalker
extends CharacterBody3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
signal performed(move:StringName)
var sight:=preload("res://scripts/pilot_sight.gd").new()
var equipment=preload("res://addons/avatar/character_equipment.gd").new()
const AirSeal=preload("res://addons/avatar/air_seal.gd")
var wake:=preload("res://scripts/ground_motion_fx.gd").new()
var shadow:=preload("res://scripts/ground_shadow.gd").new()
var field_controls:=false:
 set(value):
  field_controls=value
  if not value:shadow.hide()
var field_gravity:=1.
var field_current:=Vector3.ZERO
var field_aiming:=false
var field_sprinting:=false
var gear_open:=false
var pad_overlay:=false
var school_suit
var weapons
var pad_jet:=false
var pad_crouch_time:=-1.0
var pad_crouch_moving:=false
var pad_roll:=false
var pad_drop:=false
var pad_dash:=false
var _sprint_was_down:=false
var air_time:=0.0
var footing:=preload("res://addons/avatar/avatar_footing.gd").new()
var behavior:=preload("res://addons/avatar/avatar_behavior.gd").new()
var gesture_target:=Vector3.ZERO
var sample_model:Node3D
var guest_hand:Node3D
var pivot:Node3D
var arm:SpringArm3D
var camera:Camera3D
var visual:Node3D
var visual_key := ""
var avatar_owner := ""
var previous_avatar:Node3D
var previous_key := ""
var preview_generation:=0
var closing_preview:=false
var decode:=Thread.new()
const AVATAR_EYE_HEIGHT:=1.15
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
var sticks:=preload("res://scripts/stick_travel.gd").new()
var shore_motion:=Vector2.ZERO
var look_sensitivity:=1.0
var look_y_sign:=1.0
const Motor=preload("res://scripts/locomotion/curb_motor.gd")
const Vitals=preload("res://addons/avatar/character_vitals.gd")
const Channel=preload("res://scripts/field_channel.gd")
const WARD_COST:=10.0
var motor:=Motor.new()
var _step_view:=0.
const Parkour=preload("res://addons/avatar/avatar_parkour.gd")
var parkour:=Parkour.new()
var vitals:=Vitals.new()
signal suit_notice(message:String)
var energy_delay:=0.0
var shield_delay:=0.0
signal shield_pulse
signal suit_impact
var melee_time:=0.0
var diving:=false
var wait_for_release:=false
var resting_in_bed:=false
var campus_rest:=false
var _nap:=preload("campus_break/nap.gd").new()
const RECOVERY_SECONDS:=40.0
var rest_elapsed:=0.0
var rest_deficit:Dictionary={}

func rest_caption() -> String:
 if not resting_in_bed or campus_rest:return "Get up"
 if rest_deficit.is_empty() or rest_elapsed>=RECOVERY_SECONDS:return "Recovered · Get up"
 return "Recovering %d s · Get up"%ceili(RECOVERY_SECONDS-rest_elapsed)

func recover_in_bed(delta:float) -> void:
 if not walking or not resting_in_bed or rest_deficit.is_empty() or rest_elapsed>=RECOVERY_SECONDS:return
 rest_elapsed=minf(RECOVERY_SECONDS,rest_elapsed+delta)
 if rest_elapsed>=RECOVERY_SECONDS:
  vitals.refill()
  return
 for pool:StringName in rest_deficit:
  vitals.restore(pool,rest_deficit[pool]*delta/RECOVERY_SECONDS)

var walking:=true:
 set(value):
  if walking and not value and motor.body!=null:stop_maneuvers()
  walking=value
var require_neutral:=false
var transfer:=preload("res://addons/avatar/avatar_transition.gd").new()
var helm_transfer:=preload("res://scripts/pilot_transfer.gd").new()
var lift_view:=false
var before_arrival:=false
var pivot_from:Transform3D
var pivot_goal:Transform3D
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
var counter_camera:Camera3D
var stationary:=false:
 set(value):
  if not stationary and value and motor.body!=null:stop_maneuvers()
  stationary=value
var worn_items:Array=[]
var seated=false
var helm_reach:=1.
var helm:ShipInterior
var pose=preload("res://scripts/pilot_pose.gd").new()
var last_axes:=Vector2(INF,INF)
var last_power:=INF
var guest_arms:Array[Node3D]=[]
var guest_forearms:Array[Node3D]=[]
var guest_thighs:Array[Node3D]=[]
var guest_shins:Array[Node3D]=[]
var pilot_pivot:Node3D
var pilot_camera:Camera3D
var standing_position=Vector3.ZERO
var standing_yaw=0.0
var standing_pitch=0.0
const PILOT_ORIGIN=Vector3(0,0.02,-3.40)+ShipInterior.SEAT_RAIL
const PILOT_EYE=Vector3(0,1.14,0.0)

func _ready() -> void:
 add_child(equipment);add_child(shadow);add_child(wake)
 collision_layer=4;collision_mask=3;floor_snap_length=0.3
 motor.slide_gravity=10.0;motor.slide_steer=1.2
 motor.bullet_speed=18.4;motor.bullet_exit_speed=8.6;motor.bullet_lift=6.35
 # At the higher apex a tall wall still needs a grip before a pull-up.
 parkour.auto_mantle_ratio=.65
 motor.slide_speed=6.2;motor.slide_duration=.72
 add_child(motor);motor.bind(self)
 vitals.configure(100,25,50,100,40)
 pivot=Node3D.new();pivot.position.y=1.25;add_child(pivot)
 arm=SpringArm3D.new();arm.spring_length=2.1;arm.margin=0.2;arm.collision_mask=3
 var probe=SphereShape3D.new();probe.radius=0.14;arm.shape=probe;arm.add_excluded_object(get_rid());pivot.add_child(arm)
 camera=Camera3D.new();camera.fov=68;camera.near=0.06;camera.far=2400;arm.add_child(camera);camera.current=true
 sight.configure(self)
 pilot_pivot=Node3D.new();pilot_pivot.position=PILOT_EYE;add_child(pilot_pivot)
 pilot_camera=Camera3D.new();pilot_camera.fov=78;pilot_camera.near=0.20;pilot_camera.far=2400;pilot_pivot.add_child(pilot_camera)
 anonymous()

func discard_previous_avatar() -> void:
 if is_instance_valid(previous_avatar):previous_avatar.free()
 previous_avatar=null;previous_key=""

func retire_preview() -> void:
 # The glTF importer may be waiting for a render callback. Invalidate the
 # result and keep pumping frames before _exit_tree joins the thread.
 closing_preview=true;preview_generation+=1
 while decode.is_alive():await get_tree().process_frame

func _exit_tree() -> void:
 preview_generation+=1
 if decode.is_started():
  var unused=decode.wait_to_finish()
  if is_instance_valid(unused):unused.free()
 discard_previous_avatar()

func anonymous() -> void:
 if weapons:weapons.clear()
 _settle_pose()
 preview_generation+=1;discard_previous_avatar();visual_key="";avatar_owner=""
 worn_items.clear();guest_arms.clear();guest_forearms.clear()
 guest_thighs.clear();guest_shins.clear()
 clear_gesture()
 behavior.reset()
 equipment.animate_switches=false;equipment.unequip();equipment.finish_switch()
 if is_instance_valid(motion):motion.free()
 behavior=preload("res://addons/avatar/avatar_behavior.gd").new()
 motion=null;skeleton=null
 shadow.bind(null)
 if is_instance_valid(visual):visual.queue_free()
 visual=Node3D.new();visual.rotation.y=PI;add_child(visual)
 var art=ShipInterior.new()
 art.cylinder(visual,Vector3(0,0.7,0),0.22,0.53,Color("648c85"),0.17)
 var head=MeshInstance3D.new();var sphere=SphereMesh.new();sphere.radius=0.18;sphere.height=0.36
 head.mesh=sphere;head.position.y=1.17;head.material_override=art.material(Color("ceac83"));visual.add_child(head)
 for side in [-1,1]:
  guest_thighs.append(art.box(visual,Vector3(side*0.11,0.25,0),Vector3(0.16,0.5,0.19),Color("394d5b")))
  guest_arms.append(art.box(visual,Vector3(side*0.29,0.70,0),Vector3(0.13,0.48,0.15),Color("648c85")))
  art.box(visual,Vector3(side*0.07,1.20,0.16),Vector3(0.025,0.025,0.025),Color("273e3b"))

 guest_hand=Node3D.new();guest_arms[0].add_child(guest_hand);guest_hand.position.y=-0.23;guest_hand.rotation.y=PI
 if seated:_seat_pose()

func preview_avatar(descriptor:Dictionary,owner:String,selected:Callable,worn_key:String) -> bool:
 if closing_preview:return false
 preview_generation+=1
 var generation:=preview_generation
 var key:=str(descriptor.get("sha256",""))
 if key.is_empty() or avatar_owner!=owner or descriptor.get("profile",owner)!=owner or not selected.call():return false
 if key in [visual_key,previous_key]:return install_avatar(descriptor,owner,null,worn_key)
 while decode.is_started():
  await get_tree().process_frame
  if generation!=preview_generation or not selected.call():return false
 if decode.start(Presenter.from_descriptor.bind(descriptor.duplicate(true)))!=OK:return false
 while decode.is_alive():await get_tree().process_frame
 var model:Node3D=decode.wait_to_finish()
 if not is_instance_valid(model):return false
 if generation!=preview_generation or avatar_owner!=owner or not selected.call():
  model.free();return false
 # A readable GLB is not necessarily a wearable pilot. Never replace a
 # working rig with an empty scene or a different skeleton during fitting.
 var rigs:=model.find_children("*","Skeleton3D",true,false)
 if rigs.is_empty() or not is_instance_valid(skeleton) or rigs[0].get_concatenated_bone_names()!=skeleton.get_concatenated_bone_names():
  model.free();return false
 return install_avatar(descriptor,owner,model,worn_key)

func install_avatar(descriptor:Dictionary,preview_owner:="",prepared:Node3D=null,worn_key:="") -> bool:
 _settle_pose()
 preview_generation+=1
 var owner:=str(descriptor.get("profile",preview_owner))
 var key:=str(descriptor.get("sha256",""))
 if owner.is_empty() or key.is_empty():return false
 if owner!=avatar_owner:
  discard_previous_avatar()
  if not avatar_owner.is_empty():anonymous()
 # A confirmed, local costume is staged before the outgoing rig is retired.
 # Keep the SDK owner, public recipe and both real cache keys unchanged.
 var wearer=get_meta(&"_arrival_wearer") if has_meta(&"_arrival_wearer") else null
 var appearance=descriptor.get("appearance",descriptor.get("recipe",{}).get("appearance",{}))
 var fitting:=not preview_owner.is_empty() and not worn_key.is_empty()
 if owner==avatar_owner and key==visual_key:
  if wearer and not wearer.installing(self,visual,owner,appearance,fitting):return false
  if preview_owner.is_empty():discard_previous_avatar()
  return true
 var presenter:Node3D
 if key==previous_key and owner==avatar_owner:
  presenter=previous_avatar
 else:
  presenter=prepared if prepared else Presenter.from_descriptor(descriptor)
 if not is_instance_valid(presenter):return false
 if wearer and not wearer.installing(self,presenter,owner,appearance,fitting):
  if presenter!=previous_avatar:presenter.free()
  return false
 if presenter==previous_avatar:
  previous_avatar=null;previous_key=""
 if weapons:weapons.clear()
 worn_items.clear()
 for slot in ["top","bottom","socks","shoes","gloves","headwear"]:
  worn_items.append(str(appearance.get(slot,"")))
 var facing=visual.rotation.y if is_instance_valid(visual) else PI
 clear_gesture()
 behavior.reset()
 equipment.animate_switches=false;equipment.unequip();equipment.finish_switch()
 if is_instance_valid(motion):motion.free()
 motion=null
 if is_instance_valid(visual):
  if avatar_owner==owner and not visual_key.is_empty():
   remove_child(visual)
   # Keep the confirmed outfit in the one spare slot. Browsing B, C, D
   # must never turn Back into a synchronous reload of the original A.
   if not worn_key.is_empty() and previous_key==worn_key:
    visual.queue_free()
   else:
    discard_previous_avatar();previous_avatar=visual;previous_key=visual_key
  else:visual.queue_free()
 avatar_owner=owner;visual_key=key
 visual=presenter;visual.rotation.y=facing;add_child(visual)
 visual.scale=Vector3.ONE*(AVATAR_EYE_HEIGHT/max(presenter.eye_height,0.5))
 var rigs=presenter.find_children("*","Skeleton3D",true,false)
 guest_hand=null
 skeleton=rigs[0] if not rigs.is_empty() else null
 shadow.bind(skeleton)
 motion=load("res://addons/avatar/avatar_locomotion.gd").new();add_child(motion)
 motion.compact_stride=true;motion.balance_joints=true
 if not motion.bind(presenter):
  motion.free();motion=null;push_warning("Shared avatar locomotion is unavailable for this rig.")
 if skeleton!=null:
  pose.bind(skeleton);footing.setup(skeleton,self)
  behavior.setup(visual,skeleton);equipment.animate_switches=motion!=null
 if seated:_seat_pose()
 return true

func attend(world_target: Variant) -> void:
 behavior.attend(world_target)

func react(event:String) -> void:
 if event=="succeed":performed.emit(&"succeed")
 if is_instance_valid(visual) and visual.has_method("react"):visual.react(event)

func acknowledge(eyes:Vector3) -> void:
 if can_explore() and equipment.definition==null and is_on_floor():
  behavior.greet(eyes);performed.emit(&"greet")

func sit() -> void:
 if seated:return
 standing_position=position;standing_yaw=yaw;standing_pitch=pitch
 stop_maneuvers()
 shadow.hide()
 seated=true;velocity=Vector3.ZERO;position=PILOT_ORIGIN;yaw=0;pitch=-0.055
 collision_layer=0;collision_mask=0
 pilot_pivot.rotation=Vector3(pitch,yaw,0);pilot_camera.current=true
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 _seat_pose()

func stand(at:Vector3) -> void:
 if not seated:return
 restore_deck(at)

func restore_deck(at:Vector3) -> void:
 pose.release_gaze(visual)
 seated=false;position=at;velocity=Vector3.ZERO;yaw=standing_yaw;pitch=standing_pitch
 collision_layer=4;collision_mask=3;camera.current=true
 if is_instance_valid(visual):visual.position=Vector3.ZERO
 if not is_instance_valid(skeleton):anonymous()
 if helm:helm.deflect(Vector2.ZERO,0)
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 if is_instance_valid(motion):motion.pose_at_rest()
 camera_occludes_avatar=false
 if is_instance_valid(visual):visual.show()

func _settle_pose() -> void:
 if not transfer.active:return
 transfer.finish();pivot.transform=pivot_goal

func _begin_transfer(sitting:bool,bed:bool,tread:Variant=null) -> void:
 transfer.begin(sitting,bed,tread)
 if transfer.active:
  pivot_goal=pivot.transform;pivot.transform=pivot_from

func _move_to_anchor(dt:float) -> void:
 if not transfer.active or not walking:return
 transfer.advance(dt)
 pivot.transform=pivot_from.interpolate_with(pivot_goal,smoothstep(0.,1.,transfer.progress))
 behavior.correctives.apply(dt)

func rest_at(anchor:Node3D,tread:Variant=null) -> void:
 _settle_pose()
 transfer.capture(visual,motion);pivot_from=pivot.transform
 resting_in_bed=anchor.get_meta("rest")=="bed"
 campus_rest=anchor.get_meta("campus",false)==true
 rest_elapsed=0;rest_deficit.clear()
 # A bunk at the school is a place to linger. Recovery belongs to ship beds.
 if resting_in_bed and not campus_rest:
  for pool in [&"health",&"shield",&"energy",&"mana"]:
   var missing:float=vitals.get("max_"+String(pool))-vitals.get(pool)
   if missing>0:rest_deficit[pool]=missing
 stop_maneuvers();is_moving=false
 stationary=true;attend(null)
 rest_visual=visual.transform;rest_pivot=pivot.transform
 var kind:String=anchor.get_meta("rest")
 var facing:Basis=anchor.global_basis.orthonormalized()
 if kind=="armchair":facing=facing.rotated(Vector3.UP,PI)
 if is_instance_valid(skeleton):skeleton.reset_bone_poses()
 if kind=="bed":
  # Local +Y runs along the mattress toward the pillow, +Z faces the ceiling.
  facing=Basis(anchor.global_basis.x.cross(Vector3.UP),anchor.global_basis.x,Vector3.UP).orthonormalized()
 visual.global_transform=Transform3D(facing.scaled_local(rest_visual.basis.get_scale()),anchor.global_position)
 if campus_rest and resting_in_bed and is_instance_valid(skeleton):
  _nap.arrange(visual,pose)
 if kind!="bed":
  if is_instance_valid(skeleton):
   if is_instance_valid(motion):motion.pose_at_rest("Sitting_Idle")
   var hip:int=pose.bones["pelvis"]
   visual.global_position+=anchor.global_position+Vector3.UP*0.08-skeleton.to_global(pose.point(hip))
   # Keep the shins beyond the cushion. Vehicles use their own fixed mount.
   if anchor.has_meta("seat_edge") and is_instance_valid(motion):
    var edge:float=anchor.get_meta("seat_edge")*anchor.global_basis.z.length()
    var knee_depth:=INF
    for side in ["L","R"]:
     var knee:Vector3=skeleton.to_global(pose.point(pose.bones["shin."+side]))
     knee_depth=minf(knee_depth,(knee-anchor.global_position).dot(facing.z))
    visual.global_position+=facing.z*clampf(edge+.045-knee_depth,0,edge*.72)
  else:
   visual.global_position-=Vector3.UP*0.46
   for limb in visual.get_children():
    if limb is MeshInstance3D and is_equal_approx(limb.position.y,0.25):
     limb.rotation.x=-PI/2;limb.position.y=0.46;limb.position.z=0.20
 var approach:Vector3=anchor.to_global(anchor.get_meta("approach"))-anchor.global_position
 if is_instance_valid(skeleton):behavior.correctives.apply()
 pivot.global_position=anchor.global_position+Vector3.UP*0.30
 pivot.rotation=Vector3(-0.18,atan2(approach.x,approach.z),0)
 if campus_rest and resting_in_bed:
  pivot.global_position+=anchor.global_basis.x*.45
  pivot.rotation.x=-.235
 _begin_transfer(true,resting_in_bed,tread)
 reset_physics_interpolation()

func finish_rest(animate:=true,exit_at:Variant=null,tread:Variant=null) -> void:
 var bed:=resting_in_bed
 if campus_rest and bed:_nap.finish(visual)
 transfer.capture(visual,motion);pivot_from=pivot.transform
 if exit_at is Vector3 and tread is Vector3:
  var old_pivot:=pivot.global_transform
  var outward:Vector3=exit_at-global_position
  global_position=exit_at
  pivot_from=global_transform.affine_inverse()*old_pivot
  rest_visual.basis=Basis(Vector3.UP,atan2(outward.x,outward.z)).scaled_local(rest_visual.basis.get_scale())
 campus_rest=false
 resting_in_bed=false;stationary=false;require_neutral=true;pivot.transform=rest_pivot;visual.transform=rest_visual
 if is_instance_valid(skeleton):
  skeleton.reset_bone_poses()
  if motion:motion.pose_at_rest()
 else:anonymous()
 if animate:_begin_transfer(false,bed,tread)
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
 # Offset the near plane past the face as the head turns, keeping the torso visible.
 pilot_camera.position=Vector3(0,0,-0.095)
 helm_reach=0. if is_instance_valid(skeleton) else 1.
 last_axes=Vector2(INF,INF);steer(Vector2.ZERO,0.0)

func steer(axes:Vector2,power:float) -> void:
 if not seated or helm==null or (last_axes==axes and is_equal_approx(last_power,power)):return
 last_axes=axes;last_power=power;helm.deflect(axes,power)
 if is_instance_valid(skeleton):
  if not axes.is_zero_approx() or not is_zero_approx(power):helm_reach=1.
  pose.apply(helm,helm_reach);behavior.correctives.apply()
 else:guest_pose(1.,1.)

func prepare_guest_limbs()->void:
 if not guest_shins.is_empty():return
 for i in guest_arms.size():
  guest_shins.append(helm.box(visual,Vector3.ZERO,Vector3(.14,.31,.14),Color("394d5b")))
  guest_forearms.append(helm.box(visual,Vector3.ZERO,Vector3(.11,.16,.11),Color("ceac83")))

func guest_pose(load:float,contact:float)->void:
 prepare_guest_limbs()
 for i in guest_arms.size():
  var side:=1 if i==1 else -1
  var post:=helm.left_grip if i==1 else helm.right_grip
  var upper:=Vector3(side*.29,.94,0).lerp(Vector3(side*.21,.90,0),load)
  var elbow:=Vector3(side*.29,.70,.002).lerp(Vector3(side*.27,.74,.018),load)
  var hand:=Vector3(side*.29,.46,.005).lerp(Vector3(side*.32,.726,.24),load)
  set_segment(guest_arms[i],upper,elbow,.48)
  set_segment(guest_forearms[i],elbow,hand.lerp(visual.to_local(post.global_position),contact),.16)
  var knee:=Vector3(side*.11,.25,.004).lerp(Vector3(side*.11,.55,.37),load)
  var foot:=Vector3(side*.11,0,.009).lerp(Vector3(side*.11,.22,.39),load)
  set_segment(guest_thighs[i],Vector3(side*.11,.5,0),knee,.5)
  set_segment(guest_shins[i],knee,foot,.31)

func set_segment(limb:Node3D,start:Vector3,end:Vector3,length:float) -> void:
 limb.position=(start+end)*0.5
 limb.quaternion=Quaternion(Vector3.UP,(end-start).normalized())
 limb.scale.y=start.distance_to(end)/length

# Freeze the fitting double in the authored garment pose. Avoid copying
# animation scripts, a moving stride or the live pilot's equipment state.
func fitting_copy()->Node3D:
 var model:Node3D=visual.duplicate(0)
 model.position=Vector3.ZERO;model.rotation=Vector3.ZERO;model.show()
 # Godot rewrites autogenerated names when duplicating (e.g. @Node3D@29).
 # Walk matching child indices before removing any garment or attachment.
 for original:Skeleton3D in visual.find_children("*","Skeleton3D",true,false):
  var source:=original.get_node_or_null("FlightOutfit")
  if not source:continue
  for mesh in source.get_meta("covered",[]):
   if not is_instance_valid(mesh) or not visual.is_ancestor_of(mesh):continue
   var chain:=PackedInt32Array()
   var node:Node=mesh
   while node!=visual:
    chain.append(node.get_index())
    node=node.get_parent()
   node=model
   for i in range(chain.size()-1,-1,-1):
    if chain[i]>=node.get_child_count():
     node=null;break
    node=node.get_child(chain[i])
   if node is MeshInstance3D and node.mesh==mesh.mesh:node.show()
 for rig:Skeleton3D in model.find_children("*","Skeleton3D",true,false):
  rig.reset_bone_poses()
  var suit:=rig.get_node_or_null("FlightOutfit")
  if suit:suit.free()
 if has_meta(&"_arrival_wearer"):
  get_meta(&"_arrival_wearer").fitting_copy(self,model)
 return model

func _process(_delta:float) -> void:
 if helm_transfer.active or lift_view:return
 sight.sync(self,_delta)
 if weapons and weapons.active():sight.hide()
 # Wall retraction must not turn the screen into the inside of the avatar's head.
 # Hide only our own presentation near the camera, with hysteresis at the boundary.
 var distance=arm.get_hit_length()
 if not camera.current:camera_occludes_avatar=false
 elif distance<0.85:camera_occludes_avatar=true
 elif distance>1.05:camera_occludes_avatar=false
 if is_instance_valid(visual):
  var at_counter:=is_instance_valid(counter_camera) and counter_camera.current
  visual.visible=not before_arrival and not sight.active and not at_counter and (seated or stationary or not camera_occludes_avatar)

func update_camera_distance(distance:float) -> void:
 chase_distance=distance
 if not sight.active:arm.spring_length=0.18 if decor_look else chase_distance

func decoration_view(active:bool) -> void:
 if active:stop_maneuvers()
 decor_look=active
 update_camera_distance(chase_distance)
 if not active:pitch=clampf(pitch,-0.75,0.45)

func look_pitch(value:float) -> float:
 if decor_look or (sight.enabled and not seated):return clampf(value,-1.4,1.4)
 return clampf(value,-1.10 if seated else -0.75,0.45)

func mouse_look(motion_px:Vector2) -> void:
 var sensitivity:=look_sensitivity*(0.55 if field_aiming else 1.0)
 yaw-=motion_px.x*.003*sensitivity
 pitch=look_pitch(pitch-motion_px.y*.0025*sensitivity*look_y_sign)

# Feedback follows a successful world action. No input lock, timer callback
# or dependency between the animation and the inventory transaction.
func gesture_at(at:Vector3,sample:Node3D=null) -> void:
 _settle_pose()
 clear_gesture()
 if not is_instance_valid(motion) or not can_explore() or equipment.definition!=null or not is_on_floor():
  if sample!=null:sample.free()
  return
 gesture_target=at
 motion.gesture(sample!=null);performed.emit(&"pickup" if sample!=null else &"interact")
 if sample!=null:
  sample_model=sample
  sample.hide();add_child(sample)

func clear_gesture() -> void:
 if is_instance_valid(sample_model):
  sample_model.hide();sample_model.queue_free()
 sample_model=null
 if is_instance_valid(motion):motion.cancel_gesture()

func _clear_step_view() -> void:
 if _step_view!=0.:
  _step_view=0.;sight.offset_camera(self)

func stop_maneuvers() -> void:
 _clear_step_view()
 if not stationary:_settle_pose()
 wake.clear()
 diving=false;melee_time=0
 clear_gesture()
 behavior.reset();equipment.finish_switch()
 footing.reset();air_time=0
 if is_instance_valid(motion):motion.reset_air()
 pad_drop=false;pad_dash=false;_sprint_was_down=true
 parkour.reset()
 motor.reset()
 wait_for_release=true

func can_explore() -> bool:
 return walking and not (stationary or seated or decor_look)

func suit_state() -> Dictionary:
 return {"health":vitals.health,"shield":vitals.shield,"energy":vitals.energy,"mana":vitals.mana}

func load_suit(data:Dictionary) -> void:
 stop_maneuvers()
 energy_delay=0;shield_delay=0
 vitals.refill()
 for pool in ["health","shield","energy","mana"]:
  var value:Variant=data.get(pool)
  if (value is float or value is int) and is_finite(float(value)):
   vitals.set(pool,clampf(value,1 if pool=="health" else 0,vitals.get("max_"+pool)))
 vitals.changed.emit()

func damage(amount:float) -> void:
 shield_delay=6.0
 var before:float=vitals.health+vitals.shield
 vitals.take_damage(amount)
 if vitals.health+vitals.shield<before and can_explore():
  behavior.hurt();suit_impact.emit()

func recharge_shield() -> void:
 if vitals.shield>=vitals.max_shield:
  suit_notice.emit(Channel.t("Shield full"));return
 if not vitals.try_spend(&"mana",WARD_COST):
  suit_notice.emit(Channel.t("Shield pulse needs %d mana")%WARD_COST);return
 vitals.restore(&"shield",25);shield_pulse.emit()
 suit_notice.emit(Channel.t("Shield pulse"))

func _notification(what:int) -> void:
 if what==NOTIFICATION_PAUSED:wait_for_release=true

func _physics_process(delta:float) -> void:
 if weapons:weapons.begin_frame()
 if helm_transfer.active:
  if walking:helm_transfer.advance(self,delta)
  return
 if resting_in_bed:recover_in_bed(delta)
 if stationary:
  _move_to_anchor(delta)
  if campus_rest and resting_in_bed and not transfer.active and walking:_nap.step(skeleton,visual,delta)
  shadow.hide();clear_gesture();velocity=Vector3.ZERO;is_moving=false;return
 var direction=Vector3.ZERO
 if require_neutral:
  require_neutral=false
  for device in Input.get_connected_joypads():
   if sticks.physical(device,false)>.18 or sticks.physical(device,true)>.20:
    require_neutral=true;break
 if walking and not require_neutral and not gear_open:
  var look=sticks.look_stick()
  if seated:look=Vector2.ZERO
  var sensitivity:float=look_sensitivity*(0.55 if field_aiming else 1.0)
  yaw-=look.x*delta*2.2*sensitivity;pitch=look_pitch(pitch-look.y*delta*1.7*sensitivity*look_y_sign)
  var v=sticks.move_stick()
  if field_controls and v.is_zero_approx():v=shore_motion
  # Lift the middle of the walk range, retaining fine input and full speed.
  var amount:float=v.length()
  if amount>0.0 and amount<1.0:
   v*=1.0+.8*amount*(1.0-amount)
  direction=Basis(Vector3.UP,yaw)*Vector3(v.x,0,v.y)
 if seated:
  if walking and helm_reach<1. and is_instance_valid(skeleton) and helm:
   helm_reach=minf(1.,helm_reach+delta/.32)
   pose.apply(helm,helm_reach);behavior.correctives.apply(delta)
  yaw=clamp(yaw,-1.4,1.4);pitch=clamp(pitch,-1.10,0.45)
  pilot_pivot.rotation=Vector3(pitch,yaw,0);velocity=Vector3.ZERO;is_moving=false
  return
 if transfer.active:
  if direction.is_zero_approx() and not Input.is_action_pressed("field_jump" if field_controls else "suit_jump"):
   _move_to_anchor(delta)
   return
  _settle_pose()
 pivot.rotation=Vector3(pitch,yaw,0)
 var exploring:=can_explore() and not require_neutral
 var jump_action:="field_jump" if field_controls else "suit_jump"
 var crouch_action:="field_crouch" if field_controls else "suit_crouch"
 var jet:=pad_jet or Input.is_action_pressed("field_jet" if field_controls else "suit_jet")
 var begin_slide:=false
 if pad_crouch_time>=0:
  var previous:=pad_crouch_time
  pad_crouch_time+=delta
  begin_slide=pad_crouch_moving and previous<.18 and pad_crouch_time>=.18
 var crouch:=not pad_overlay and (Input.is_action_pressed(crouch_action) or pad_crouch_time>=0)
 var jump:=not pad_overlay and Input.is_action_just_pressed(jump_action)
 if not exploring:
  wait_for_release=true
 elif wait_for_release and not (jet or crouch or Input.is_action_pressed(jump_action) or Input.is_action_pressed("suit_ward")):
  wait_for_release=false
 var active:=exploring and not wait_for_release and vitals.health>0
 var run_key:=Input.is_action_pressed("run_key") if InputMap.has_action("run_key") else Input.is_physical_key_pressed(KEY_SHIFT)
 var drop:=crouch or pad_drop or (not pad_overlay and Input.is_action_just_pressed(crouch_action))
 var dash_press:=pad_dash or (run_key and not _sprint_was_down)
 _sprint_was_down=run_key;pad_dash=false
 var request:StringName=&""
 melee_time=maxf(0,melee_time-delta)
 var free:=active and field_controls and not (diving or jet or pad_overlay or gear_open or field_aiming or pad_roll or melee_time>0.)
 var airborne:=field_controls and not is_on_floor() and not diving
 if active:
  if free and airborne and jump and drop and parkour.mode=="hang":
   direction=parkour.launch_direction(direction)
   request=&"ledge_jump"
  elif free and airborne and jump and parkour.can_kick():
   request=&"wall_kick"
  elif jump and not diving and not jet and not gear_open and parkour.mode in ["","air_dash"] and motor.can_double_jump():
   request=&"air_step"
  elif jump and crouch and parkour.mode=="" and not airborne:
   request=&"bullet_jump"
   if direction.is_zero_approx():direction=Vector3(sin(visual.rotation.y),0,cos(visual.rotation.y))
  elif free and airborne and dash_press and parkour.mode=="" and not parkour.dash_used and not jump:
   request=&"air_dash"
   if direction.is_zero_approx():direction=visual.global_basis.z.slide(Vector3.UP).normalized()
  elif pad_roll:request=&"roll"
  elif begin_slide or (pad_crouch_time<0 and Input.is_action_just_pressed(crouch_action)):request=&"slide"
  elif jet:request=&"jetpack"
  if Input.is_action_just_pressed("suit_ward"):recharge_shield()
 if diving and active:
  velocity.y=minf(velocity.y,-9);request=&""
 var impact:float=-velocity.y
 var glide:=active and field_controls and not diving and field_aiming
 pad_roll=false
 if not active:field_sprinting=false
 # Movement stays available even when combat has drained the suit.
 var sprint:=active and (field_sprinting or run_key) and not field_aiming
 if field_aiming:direction*=0.65
 if school_suit and school_suit.before(delta,direction,active,request,jump,drop):
  _clear_step_view()
  return
 # Fields never push a stationary pilot or change stick dead zones.
 var gravity:=motor.gravity
 var jog:=motor.run_speed
 var dash:=motor.sprint_speed
 if active and field_controls:
  motor.gravity*=field_gravity
  var boost:=1.+.54*maxf(0.,field_current.dot(direction))
  motor.run_speed*=boost;motor.sprint_speed*=boost
 var takeoff:=AirSeal.sole(skeleton,global_position) if request==&"air_step" else Vector3.ZERO
 var guided:=parkour.step(motor,delta,direction,Input.is_action_pressed(jump_action),jump,drop,free,request)
 pad_drop=false
 if guided:
  if pad_crouch_time>=0:pad_crouch_moving=false
 else:
  motor.allow_steps=active and not (diving or lift_view or gear_open or jet or jump) and request==&""
  motor.step(delta,direction,sprint,active and crouch and not airborne and (not pad_crouch_moving or pad_crouch_time<0 or pad_crouch_time>=.18),active and jump and not crouch and not diving and request!=&"air_step",
     walking and (not require_neutral) and vitals.health>0,false,request,glide)
 motor.gravity=gravity;motor.run_speed=jog;motor.sprint_speed=dash
 # Ease the view only. Keep the feet, shoulder offsets and spring-arm
 # collision on their real transforms, including in first person.
 if motor.step_height!=0. or _step_view!=0.:
  _step_view=clampf(_step_view-motor.step_height,-.12,.12)*exp(-delta*19.)
  if absf(_step_view)<.001 or guided or not exploring or not is_on_floor():_step_view=0.
  sight.offset_camera(self)
  camera.v_offset+=_step_view*cos(pitch)
 if motor.started_mobility in [&"air_step",&"wall_kick"]:
  if motor.started_mobility==&"air_step":
   var seal:=AirSeal.new()
   add_child(seal);seal.ignite(takeoff)
   performed.emit(&"air_step")
  if is_instance_valid(motion):motion.reset_air()
 if active:
  energy_delay=maxf(0,energy_delay-delta);shield_delay=maxf(0,shield_delay-delta)
  if energy_delay==0:vitals.restore(&"energy",10*delta)
  if shield_delay==0:vitals.restore(&"shield",5*delta)
  if vitals.mana<vitals.max_mana:
   vitals.restore(&"mana",Traits.value(Traits.current(get_parent()),"magic","recovery",1.5)*delta)
 if school_suit:impact=school_suit.after(impact)
 if motor.landed and motor.gait not in ["vault","mantle","hang"]:
  if impact>10 and exploring and not diving:damage(Traits.stagger(Traits.current(get_parent()),(impact-10)*8))
  if active and not diving and not field_aiming and vitals.health>0:
   if field_controls and crouch and motor.slide_landing(direction):
    pad_crouch_moving=false;guided=false
   elif not guided:motor.roll_landing(direction)
 is_moving=motor.actual_speed>0.1
 var facing_tool:bool=equipment.definition!=null and equipment.definition.action in [&"scan",&"attack",&"channel"] and exploring or (weapons!=null and weapons.active() and exploring)
 var maneuver:=guided or motor.gait in ["roll","slide","bullet_jump","jetpack"]
 var locked:bool=(facing_tool or melee_time>0 or (sight.active and exploring)) and not maneuver
 var local_travel:=Vector2.DOWN
 var gesturing:bool=is_instance_valid(motion) and motion.gesturing()
 if gesturing and (is_moving or not exploring or equipment.definition!=null or maneuver or not is_on_floor()):
  clear_gesture();gesturing=false
 if is_moving or not exploring or equipment.definition!=null or maneuver or not is_on_floor() or gesturing:
  behavior.interrupt()
 if is_instance_valid(visual) and (guided or locked or is_moving or gesturing or behavior.greeting()):
  var facing:Vector3=-camera.global_basis.z if locked else motor.ground_velocity
  if guided:facing=parkour.facing
  if gesturing:facing=gesture_target-global_position
  var turn_dt:=delta
  if field_controls and field_gravity!=1. and not guided and not gesturing:
   turn_dt=Traits.inverse(Traits.current(get_parent()),"settlement","gravity_time",delta)
  if is_instance_valid(skeleton):behavior.face(turn_dt,facing,not is_moving)
  else:visual.rotation.y=lerp_angle(visual.rotation.y,atan2(facing.x,facing.z),1.0-exp(-turn_dt*14.0))
  if locked and is_moving:
   var relative:Vector3=motor.ground_velocity.rotated(Vector3.UP,-visual.rotation.y)
   local_travel=Vector2(relative.x,relative.z)
 _locomotion(delta,motor.surface_speed,local_travel)
 if exploring:wake.step(delta,global_position,motor.ground_velocity,motor.gait,is_on_floor(),field_controls)
 if gesturing and motion.gesturing():behavior.interact(motion,gesture_target,sample_model,sample_model!=null)
 elif is_instance_valid(sample_model):clear_gesture()
 if visual.visible and (field_controls or can_explore()):shadow.follow(self,motor.radius,helm.sun if field_controls and helm else null)
 else:shadow.hide()
 if is_instance_valid(skeleton):
  if weapons and weapons.tick(delta):
   equipment.stow_for_traversal()
  elif guided:
   equipment.stow_for_traversal()
  elif not exploring or maneuver:
   equipment.finish_switch()
   if equipment.definition!=null:equipment.orient_model(Basis.IDENTITY,0)
  else:
   var belt:float=equipment.advance_switch(delta)
   var held=equipment.presented_item
   var side:="L" if held!=null and held.socket=="hand.L" else "R"
   if held!=null and held.action in [&"scan",&"channel"]:
    var aligned:=behavior.carry_device(side,camera.global_basis,belt)
    if held.action==&"channel":
     aligned=aligned*Basis(Vector3.BACK,-.28)*Basis(Vector3.RIGHT,-.72 if field_aiming else -.4)
    equipment.orient_model(aligned,1.0-belt,behavior.palm_offset(side))
   elif held!=null and held.action==&"attack" and melee_time<=0:
    var grip:=global_position+Vector3.UP*.9+camera.global_basis.x*.19-camera.global_basis.z*.32
    behavior.carry(side,grip,belt)
   elif belt>0:behavior.carry(side,null,belt)
  behavior.correctives.apply(delta)
 elif is_instance_valid(guest_hand):
  guest_arms[0].rotation.x=-1.14 if locked else 0.0

func _locomotion(delta:float,travel:float,local_travel:=Vector2.DOWN) -> void:
 if is_instance_valid(motion):
  air_time=0.0 if is_on_floor() else air_time+delta
  var grounded:=is_on_floor() or (air_time<.085 and velocity.y<=0.0 and velocity.y> -2.0)
  var vertical:float=-motor.landing_speed if motor.landed else velocity.y
  var wall:=motor.gait=="wall_run"
  var on_edge:=motor.gait in Parkour.GAITS and not wall
  motion.advance(delta,travel,walking,motor.crouched,wall or (grounded and not on_edge),"run" if wall else motor.gait,local_travel,vertical)
  if can_explore():behavior.advance(delta,motion,travel)
  else:behavior.reset()
  if motor.gait in Parkour.GAITS:
   footing.reset()
   Parkour.pose(behavior,motor.gait,parkour.phase,parkour.side,parkour.edge)
  else:footing.apply(self,delta,motion.current,motor.radius)
