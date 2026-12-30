# SPDX-License-Identifier: GPL-3.0-or-later
extends Camera3D
## The speaker's +Z faces the visitor. A camera looks along its own -Z.
## Sample the pose directly: BoneAttachment3D may still show the previous
## frame when an interaction arrives before the first simulation tick.
const Citizen=preload("res://addons/avatar/chubriki/citizen.gd")
const EYES:=Vector3(0.,-.011,.124) # quay_crew/gesture.eyes, in Portrait space
const EYE_LINE:=248./720. # centre above the cloud, including two rows of answers
const TURN:=&"_conversation_turn"

# A new greeting can interrupt the turn back to the same route heading.
class Attention:
 var _active:=false
 var _home:=Vector3.ZERO
 var _turn:Tween

 func returning()->bool:return _turn!=null and _turn.is_valid()
 func busy()->bool:return _active or returning()

 # Both points are in the actor's parent frame, including tilted landings.
 func face(body:Node3D,point:Vector3,neck:=false)->void:
  var ray:=point-body.position
  var reach:=Vector2(ray.x,ray.z).length()
  if reach<.01:return
  var first:=not _active
  if first:
   if returning():_turn.kill()
   else:_home=body.rotation
   _active=true
  var turn:=angle_difference(_home.y,atan2(ray.x,ray.z))
  var angles:=_home
  if neck:
   # A visitor behind a chair cannot pull the head round backwards.
   turn=clampf(turn,-.44,.44) if ray.z>0. else clampf(ray.x,-.3,.3)
   angles.x-=clampf(atan2(ray.y,reach),-.16,.22)
  angles.y+=turn
  body.rotation=angles
  if first:body.reset_physics_interpolation()

 func release(body:Node3D)->void:
  if not is_instance_valid(body):return
  if not _active:
   if not returning() and body.has_meta(TURN):body.remove_meta(TURN)
   return
  _active=false
  var target:=_home
  target.y=body.rotation.y+angle_difference(body.rotation.y,_home.y)
  if not body.is_visible_in_tree() or body.rotation.is_equal_approx(target):
   body.rotation=_home
   if body.has_meta(TURN):body.remove_meta(TURN)
   return
  var seconds:=clampf(body.rotation.distance_to(target)*.15,.16,.46)
  _turn=body.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
  _turn.tween_property(body,"rotation",target,seconds)
  if body.has_meta(TURN):_turn.tween_callback(body.remove_meta.bind(TURN))

var _actor:Node3D
var _citizen:Citizen
var _head:Node3D
var _bone:=-1
var _body_turn:Attention
var _neck_turn:Attention
var _height:=1.02
var _line:=EYE_LINE
var _half_view:=.56
var _unit:=1.
var _counter_front:=Vector3.ZERO
var _lumi:=false
var _focus:=Vector3.INF
var _bearing:=Vector3.ZERO
var _probe:=PhysicsShapeQueryParameters3D.new()
var _next_check:=.0
var _last_site:=Vector3.INF
var _angle:=-.24
var _rise:=.18
var _reach:=1.22
var _bounce:OmniLight3D

# Only presentation nodes borrow a turn. Never rotate a seat, route root,
# mail stand or a scripted performer's rig to solve a camera problem.
func _borrow(part:Node3D)->Attention:
 if part.has_meta(TURN):return part.get_meta(TURN) as Attention
 var gaze:=Attention.new()
 part.set_meta(TURN,gaze)
 return gaze

# Frame once for the tallest reply on this page. The speaker's face
# stays above both the name plaque and a two-row response or keyboard.
func reserve(clear_height:float)->void:
 var filled:=clampf((492.-clear_height)/160.,0.,1.)
 _line=lerpf(EYE_LINE,.237,filled)
 _half_view=lerpf(.56,.735,filled)

# Only a physical shopfront sets this. Give the worker enough space for
# hands and shoulders above the existing replies. A customer standing off
# to the side still sees the goods on both ends of the same counter.
func at_counter(normal:Vector3,two_rows:bool)->void:
 _counter_front=normal.normalized()
 # Reserve headroom for high crowns as well as the greeting animation.
 _line=.234 if two_rows else .254
 _half_view=.784 if two_rows else .748
 _angle=0.
 _reach=1.34
 _rise=.24

func bind(w:CollisionObject3D,who:Node3D,eye_height:float,species:String)->void:
 _actor=who
 _height=eye_height
 _citizen=who as Citizen
 if not _citizen:_citizen=who.find_child("Chubrik",true,false) as Citizen
 if _citizen:
  _head=_citizen.head
  _bone=_citizen.rig.find_bone("Head")
  _unit=_citizen.global_basis.y.length()
  var player:=_citizen.player
  if player.active:
   _neck_turn=_borrow(_head)
   if not who.has_method(&"face_captain") and who!=_citizen and player.assigned_animation in [&"Idle",&"Idle_Carry",&"Walk",&"Walk_Carry"]:
    _body_turn=_borrow(_citizen)
 else:
  _lumi=species=="Lumi"
  if _lumi:_head=who.get_node_or_null("Expression") as Node3D
  _unit=who.global_basis.y.length()*maxf(1.,eye_height/.85)
 var clearance:=SphereShape3D.new()
 clearance.radius=clampf(_unit*.115,.10,.18)
 _probe.shape=clearance
 var ignored:Array[RID]=[w.get_rid()]
 if who is CollisionObject3D:ignored.append(who.get_rid())
 _probe.exclude=ignored
 _probe.collision_mask=w.collision_mask

func release()->void:
 if _bounce:_bounce.visible=false
 if _body_turn and is_instance_valid(_citizen):_body_turn.release(_citizen)
 if _neck_turn and is_instance_valid(_head):_neck_turn.release(_head)
 _body_turn=null;_neck_turn=null

func _exit_tree()->void:
 release()

func _face(pilot:Vector3,eyes:Vector3)->Transform3D:
 if _bone>=0:
  if _body_turn:_body_turn.face(_citizen,_citizen.get_parent_node_3d().to_local(pilot))
  var rig:=_citizen.rig
  var neck:=rig.global_transform*rig.get_bone_global_pose(_bone)
  if _neck_turn:_neck_turn.face(_head,neck.affine_inverse()*eyes,true)
  return (neck*_head.transform).translated_local(EYES)
 if _lumi and is_instance_valid(_head):return _head.global_transform.translated_local(Vector3(0.,-.012,.13))
 # Native plaza animals keep their species height and their own animation.
 return _actor.global_transform.translated_local(Vector3.UP*_height)

func _site(eye:Vector3,front:Vector3,up:Vector3)->Vector3:
 return eye+(front.rotated(up,_angle)+up*_rise)*(_reach*_unit)

func _clear(space:PhysicsDirectSpaceState3D,site:Vector3,eye:Vector3)->bool:
 # A line misses a post grazing the lens or crossing just one eye. Sweep
 # the near plane as well, starting outside the speaker's own footprint.
 _probe.transform=Transform3D(Basis.IDENTITY,site)
 _probe.motion=Vector3.ZERO
 if not space.intersect_shape(_probe,1).is_empty():return false
 var path:=eye-site
 # Lumi's walk cylinder shares a single StaticBody3D with the whole quay.
 if _lumi:path=path.limit_length(maxf(0.,path.length()-.34))
 _probe.motion=path
 var travel:=space.cast_motion(_probe)
 return not travel.is_empty() and travel[0]>=1.

# Use the same projection on walk-up portraits and dedicated shop lenses.
# A taller reply sheet can reserve a little more room below the chin.
static func frame_eyes(eye:Vector3,site:Vector3,up:Vector3,half_tangent:float,line:=EYE_LINE)->Transform3D:
 var down:=-atan((1.-2.*line)*half_tangent)
 return Transform3D(Basis.looking_at(eye-site,up),site).rotated_local(Vector3.RIGHT,down)

# A short, shadowless bounce from the visitor's side in dim exteriors.
# Its band comes from island_biome's night fill (.155–.175). No island
# light, material or rig is changed. Dials and other inanimate faces stay dark.
func _light_face(eye:Vector3,front:Vector3,up:Vector3)->void:
 if _height<=0. or (not _citizen and not _lumi and not _actor.has_method(&"syllable")):return
 var sky:=environment if environment else get_world_3d().environment
 if not sky:return
 var low:=1.-smoothstep(.174,.22,sky.ambient_light_energy)
 if low<=.01:
  if _bounce:_bounce.visible=false
  return
 if not _bounce:
  _bounce=OmniLight3D.new()
  _bounce.name="ConversationBounce"
  _bounce.light_color=Color("ffe7c7")
  _bounce.light_specular=.12
  _bounce.light_cull_mask=cull_mask
  _bounce.shadow_enabled=false
  add_child(_bounce)
 var reach:=clampf(_unit,.76,1.32)
 _bounce.visible=true
 _bounce.omni_range=1.52*reach
 _bounce.light_energy=.66*reach*reach*low
 _bounce.global_position=eye+(front*.68+up*.205+front.cross(up)*.32)*reach

func follow(w:CollisionObject3D,eye_offset:Vector3,dt:float)->bool:
 if w!=get_parent() or _actor.get_world_3d()!=w.get_world_3d():return false
 if _bone>=0 and (not is_instance_valid(_head) or not _head.is_visible_in_tree()):return false
 var face:=_face(w.global_position,w.to_global(eye_offset))
 var up:=_actor.global_basis.y.normalized()
 var front:=face.basis.z.slide(up).normalized()
 if front.is_zero_approx() or not face.is_finite() or _unit<.01:return false
 if not _counter_front.is_zero_approx():
  var from_stall:=_counter_front.signed_angle_to(front,up)
  front=_counter_front.rotated(up,clampf(from_stall,-.21,.21))
 # Keep the natural nod and breathing inside the shot. Follow translations
 # in the speaker's frame so a moving ferry carries both eyes and lens.
 var local:=_actor.to_local(face.origin)
 var weight:=1.-exp(-maxf(0.,dt)*12.)
 if not _focus.is_finite():_focus=local
 elif local.distance_to(_focus)>.012*_unit:_focus=_focus.lerp(local,weight)
 var eye:=_actor.to_global(_focus)
 var alignment:=_bearing.dot(front)
 if alignment<.8:_bearing=front
 elif alignment<.999:_bearing=_bearing.lerp(front,weight).slide(up).normalized()
 var site:=_site(eye,_bearing,up)
 _next_check-=dt
 if _next_check<=0. or site.distance_squared_to(_last_site)>.0009 or _probe.collision_mask!=w.collision_mask:
  var space:=w.get_world_3d().direct_space_state
  if not space:return false
  _probe.collision_mask=w.collision_mask
  if not _clear(space,site,eye):
   var found:=false
   for reach:float in [1.22,.87]:
    for angle:float in [-.24,.24,0.,-.43,.43]:
     _angle=angle;_reach=reach;_rise=.32 if absf(angle)>.3 or angle==0. else .18
     site=_site(eye,_bearing,up)
     if _clear(space,site,eye):
      found=true;break
    if found:break
   if not found:return false
  _last_site=site;_next_check=.12
  # Keep uncollided trim next to the lens out of the picture. The face,
  # hands and counter stay well beyond this plane in the close shot.
  near=clampf(.30*_reach*_unit,.05,.46)
  # Preserve the same projected size when the wall requires a shorter shot.
  fov=rad_to_deg(2.*atan(_half_view/_reach))
 global_transform=frame_eyes(eye,site,up,_half_view/_reach,_line)
 _light_face(eye,_bearing,up)
 return true
