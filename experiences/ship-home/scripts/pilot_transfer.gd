# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single reversible move. The helm stays reserved until the feet reach the
## aisle. Neither a tween nor a delayed callback can claim a new profile's seat.
signal finished
const SECONDS:=2.36
const EMERGENCY:=.69
const SWITCH:=.48
const NO_ROOM:="There is no clear space to stand up."
const BLOCKED:="The approach to this console is blocked"
var active:=false
var boarding:=false
var reversing:=false
var side:=1
var t:=0.
var duration:=SECONDS
var start:=Vector3.ZERO
var behind:=Vector3.ZERO
var edge:=Vector3.ZERO
var facing:=PI
var on_foot:Transform3D
var at_helm:Transform3D
var first_person:=false
var others:Callable
var obstruction:=""
var initial:Array[Transform3D]=[]

# Use the deck capsule, not just a ray through the middle of the actor. Sweep
# each leg of the approach and test the floor at the actual footsteps.
func clear(w)->bool:
 var chair=w.helm.chair
 var space:PhysicsDirectSpaceState3D=w.get_world_3d().direct_space_state
 var query:=PhysicsShapeQueryParameters3D.new()
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.25;capsule.height=1.3
 query.shape=capsule;query.collision_mask=7;query.exclude=chair.bodies+[w.get_rid()]
 var crowd:Array=others.call() if others.is_valid() else []
 var previous:=start
 for at:Vector3 in [start,behind,edge]:
  var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.12,at-Vector3.UP*.18,3,query.exclude))
  if floor_hit.is_empty() or floor_hit.normal.y<.8:return false
  query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.68)
  query.motion=Vector3.ZERO
  if not space.intersect_shape(query,1).is_empty():return false
  if at!=previous:
   query.motion=previous-at
   if space.cast_motion(query)[0]<1.:return false
  for other:Vector3 in crowd:
   if absf(other.y-at.y)>1.3:continue
   var p:=Vector3(other.x,at.y,other.z)
   if p.distance_to(Geometry3D.get_closest_point_to_segment(p,previous,at))<.48:return false
   if p.distance_to(w.PILOT_ORIGIN+Vector3.BACK*.28)<.72:return false
  previous=at
 query.motion=Vector3.ZERO
 return chair.clearance(space,query,side)

func plan(w,entering:bool)->bool:
 var preferred:=side
 if entering and absf(w.position.x)>.05:preferred=1 if w.position.x>0 else -1
 for sign_side:int in [preferred,-preferred]:
  points(w.position if entering else Vector3(sign_side*.34,.025,-2.55),sign_side)
  if clear(w):return true
 return false

func points(aisle:Vector3,sign_side:int)->void:
 side=sign_side;start=aisle
 # Stay between the side consoles, even when both crew posts are raised.
 edge=Vector3(side*.53,.01,-3.015)
 behind=Vector3(side*.207,.01,-2.98)
 if start.distance_to(edge)<.355 or start.x*side>.47:behind=start.lerp(edge,.49)

func step_point()->Vector3:
 return start.lerp(behind,smoothstep(0.,.195,t)).lerp(edge,smoothstep(.195,.435,t))

func weight()->float:
 return smoothstep(.435,.652,t)

func begin(w,urgent:=false)->bool:
 if active or not plan(w,not w.seated):return false
 active=true;boarding=not w.seated;reversing=false;obstruction=""
 duration=EMERGENCY if urgent and boarding else SECONDS
 t=0. if boarding else 1.
 initial.clear()
 if boarding:
  w.standing_position=w.position;w.standing_yaw=w.yaw;w.standing_pitch=w.pitch
  facing=w.visual.rotation.y
  on_foot=w.camera.get_camera_transform()
  if w.skeleton:
   for i in w.skeleton.get_bone_count():initial.append(w.skeleton.get_bone_pose(i))
 else:
  facing=PI
  at_helm=w.pilot_camera.global_transform
  w.pivot.rotation=Vector3(w.standing_pitch,w.standing_yaw,0)
 first_person=w.sight.enabled
 w.sight.hide()
 w.stationary=true;w.shadow.hide();w.velocity=Vector3.ZERO;w.is_moving=false
 w.collision_layer=0;w.collision_mask=0
 w.pilot_camera.current=true
 sample(w)
 return true

func cancel()->void:
 if active and ((boarding and t<SWITCH) or (not boarding and t>.65)):reversing=true

func advance(w,dt:float)->void:
 var forward:=boarding!=reversing
 var old:=t
 t=move_toward(t,1. if forward else 0.,dt/duration)
 # Recheck after the chair opens. A passenger can step into a path that was
 # clear on button-down. Reverse before committing weight to that side.
 var check_exit:bool=not boarding and ((old>.625 and t<=.625) or (old>.38 and t<=.38))
 if not reversing and ((boarding and old<SWITCH and t>=SWITCH) or check_exit):
  if not clear(w):
   obstruction=BLOCKED if boarding else NO_ROOM
   reversing=true
 sample(w)
 if t==0. or t==1.:
  finish(w,t==1.)
  finished.emit()
  if obstruction:w.suit_notice.emit(obstruction)

func finish(w,seated:bool)->void:
 active=false;initial.clear()
 w.helm.chair.move(side,0.)
 w.stationary=false
 w.pilot_camera.transform=Transform3D(Basis.IDENTITY,Vector3(0,0,-.095))
 w.pilot_camera.near=.20;w.pilot_camera.fov=78.
 if seated:
  if not w.seated:
   w.sit()
   w.standing_position=start
  w.helm_reach=1.;w.last_axes=Vector2.INF;w.steer(Vector2.ZERO,0.)
 else:
  w.restore_deck(start)
  w.visual.rotation.y=facing
  w.pivot.rotation=Vector3(w.pitch,w.yaw,0)
  w.require_neutral=true
 w.sight.sync(w,0.)
 w.reset_physics_interpolation()

func sample(w)->void:
 var chair=w.helm.chair
 chair.move(side,t)
 if not boarding and w.last_axes.is_finite():
  var release:=smoothstep(.835,1.,t)
  w.helm.deflect(w.last_axes*release,w.last_power*release)
 var walking:=step_point()
 var load:=weight()
 var origin:Vector3=chair.pivot.to_global(Vector3(0,.02,-.03))
 w.position=walking.lerp(origin,load)
 var yaw:=lerp_angle(facing,PI,smoothstep(0.,.195,t))
 yaw=lerp_angle(yaw,PI+chair.pivot.rotation.y,smoothstep(.255,.53,t))
 w.visual.rotation.y=yaw
 w.visual.position=Vector3.ZERO
 if w.skeleton:
  w.pose.board(w.visual,w.helm,self,walking,load)
  w.behavior.correctives.apply()
 else:
  w.visual.global_position=walking.lerp(chair.pivot.to_global(Vector3(0,.02,-.005)),load)
  w.guest_pose(load,smoothstep(.84,.985,t))
 camera(w,walking,load)

func camera(w,walking:Vector3,load:float)->void:
 var cam:Camera3D=w.pilot_camera
 var eye:Vector3=w.visual.to_global(Vector3.UP*w.visual.eye_height) if w.skeleton else w.position+w.PILOT_EYE
 var sitting:=Transform3D(Basis(Vector3.RIGHT,-.055),eye).translated_local(Vector3(0,0,-.095))
 if not boarding:
  sitting=sitting.interpolate_with(at_helm,smoothstep(.83,1.,t))
  on_foot=w.camera.get_camera_transform()
  if first_person:
   on_foot=Transform3D(w.pivot.global_basis,walking+Vector3.UP*w.AVATAR_EYE_HEIGHT)
 var view:=smoothstep(.51,.965,t)
 cam.fov=lerpf(w.camera.fov,78.,view)
 cam.near=lerpf(w.camera.near,.20,view)
 if first_person:
  var direct:=Transform3D(Basis(Vector3.UP,w.visual.rotation.y-PI)*Basis(Vector3.RIGHT,-.28),eye)
  cam.global_transform=on_foot.interpolate_with(direct,smoothstep(0.,.25,t)).interpolate_with(sitting,view)
  w.visual.visible=t>.91
  return
 # Drift over the open shoulder, then slide above the headrest into the
 # existing cockpit camera. It remains the only active lens throughout.
 var focus:=walking.lerp(w.helm.chair.pivot.global_position,load)+Vector3.UP*.82
 var point:=focus+Vector3(side*1.26,1.02,1.18)
 var over:=Transform3D(Basis.looking_at(focus-point,Vector3.UP),point)
 var rise:=smoothstep(.45,.83,t)
 over.origin=over.origin.lerp(eye+Vector3(side*.54,.46,.18),rise)
 over.basis=over.basis.slerp(Basis(Vector3.RIGHT,-.29),rise)
 var orbit:=smoothstep(0.,.39,t)
 var follow:=on_foot.interpolate_with(over,orbit)
 # Orbit the head when approached from the side or while looking back.
 # Crossing the chord between the two cameras would run through the pilot.
 var offset:=on_foot.origin-(start+Vector3.UP*.82)
 if offset.length()>.8 and orbit<1.:
  follow.origin=focus+offset.slerp(over.origin-focus,orbit)
 var settle:=smoothstep(.69,.97,t)
 cam.global_transform=follow.interpolate_with(sitting,settle)
 cam.global_position+=Vector3.FORWARD*.155*sin(settle*PI)
 w.visual.show()
