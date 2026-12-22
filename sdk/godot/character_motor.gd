# SPDX-License-Identifier: GPL-3.0-or-later
class_name TrainerCharacterMotor
extends Node
## Optional third-person simulation. Caller owns input, camera, identity and spawn.
## Call step once from the CharacterBody3D's _physics_process. +Y up, metres.
@export var walk_speed := 1.5
@export var run_speed := 4.4
@export var sprint_speed := 6.2
@export var crouch_speed := 1.05
@export var acceleration := 24.0
@export var braking := 32.0
@export var run_threshold := 2.4
@export var gait_on_surface := false
@export var gravity := 20.0
@export var jump_speed := 6.0
@export var standing_height := 1.8
@export var crouch_height := 1.4
@export var radius := 0.27
@export var slide_speed := 7.5
@export var slide_duration := 0.65
## Optional physical slide for worlds with hills. Zero retains the fixed slide.
@export var slide_gravity := 0.0
@export var slide_steer := 0.0
var _slide_velocity := 0.0
@export var bullet_speed := 9.0
@export var bullet_lift := 7.2
## Zero keeps the original constant-speed leap. A positive exit speed
## gives a brief launch impulse that eases into the landing.
@export var bullet_exit_speed := 0.0
const LEAP_TIME := .64
@export var jet_acceleration := 15.0
@export var jet_climb_speed := 4.5
## An edge accepted this tick, for one-shot costs and effects.
var started_mobility: StringName
const ROLL_TIME:=.46
var _mobility: StringName
var _remaining := 0.0
var _heading := Vector3.ZERO
var body: CharacterBody3D
var collider: CollisionShape3D
var crouched := false
## Horizontal motion relative to the supporting platform, after collision resolution.
var ground_velocity := Vector3.ZERO
var actual_speed := 0.0
## Travel along the floor tangent for cadence. Ignore vertical floor snapping.
var surface_speed := 0.0
var gait := "idle"
var coyote := 0.0
var jump_buffer := 0.0
var landed := false
var landing_speed := 0.0
## Optional aerial movement is selected by the game via step(). A floor contact
## renews the extra jump. Glide softens descent without cancelling fall velocity.
var air_step_used:=false
var gliding:=false

## Map a radial stick once: dead zone then linear travel, never magnitude squared.
static func stick_direction(value: Vector2, dead_zone := 0.18, outer_dead_zone := 0.20) -> Vector2:
	var inner := clampf(dead_zone,0.0,0.95)
	var full := maxf(inner+0.01,1.0-clampf(outer_dead_zone,0.0,0.95))
	var amount := value.length()
	if amount<=inner:return Vector2.ZERO
	return value.normalized()*clampf(inverse_lerp(inner,full,amount),0.0,1.0)

func bind(character: CharacterBody3D) -> void:
	body=character
	collider=CollisionShape3D.new()
	var capsule := CapsuleShape3D.new();capsule.radius=radius;capsule.height=standing_height
	collider.shape=capsule;collider.position.y=standing_height*0.5
	body.add_child(collider)
	body.floor_snap_length=0.32;body.floor_constant_speed=true
	body.floor_stop_on_slope=true;body.floor_max_angle=deg_to_rad(46)

func can_stand() -> bool:
	return can_stand_at(body.global_position)

func can_stand_at(feet:Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new();shape.radius=radius;shape.height=standing_height-0.04
	query.shape=shape;query.transform=body.global_transform
	query.transform.origin=feet+Vector3.UP*(standing_height*0.5+0.02)
	query.collision_mask=body.collision_mask;query.exclude=[body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func reset() -> void:
	air_step_used=false;gliding=false
	started_mobility = &""
	_mobility = &""
	_remaining = 0.0
	ground_velocity=Vector3.ZERO;surface_speed=0.0;landed=false;landing_speed=0.0
	body.velocity=Vector3.ZERO;actual_speed=0.0;gait="idle";coyote=0.0;jump_buffer=0.0

# Optional post-step recovery. Require continued input, momentum and
# a clear runout before committing to the same roll as a dodge. Damage
# is resolved by the caller before this presentation/movement choice.
func roll_landing(intent:Vector3,threshold:=8.8) -> bool:
	if not landed or landing_speed<threshold or crouched or gliding or _mobility!=&"":return false
	if actual_speed<walk_speed or intent.dot(ground_velocity.normalized())<.55:return false
	var heading:=ground_velocity.normalized()
	var runout:=(walk_speed+run_speed*1.28)*.5*ROLL_TIME+radius
	if not _clear_runout(heading,runout):return false
	_heading=heading
	_remaining=ROLL_TIME
	_mobility=&"roll";gait="roll";coyote=0;jump_buffer=0
	return true

## Intentional landing slide. Reuse normal slope steering and drag.
## Preserve the impact speed for the caller's damage calculation.
func slide_landing(intent:Vector3) -> bool:
	if not landed or gliding or actual_speed<run_threshold:return false
	var heading:=ground_velocity.normalized()
	if intent.dot(heading)<.5:return false
	var carry:=clampf(actual_speed,slide_speed,maxf(slide_speed,sprint_speed))
	if not _clear_runout(heading,carry*slide_duration+radius):return false
	_heading=heading;_slide_velocity=carry;_remaining=slide_duration
	_mobility=&"slide";gait="slide";coyote=0.;jump_buffer=0.
	_set_height(true)
	return true

func _clear_runout(heading:Vector3,runout:float) -> bool:
	var space:=body.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,body.collision_mask,[body.get_rid()])
	var at:=body.global_position
	var samples:=maxi(4,ceili(runout/.48))
	for i in samples:
		var ahead:=at+heading*(runout/samples)
		ray.from=ahead+Vector3.UP*.32
		ray.to=ahead-Vector3.UP*.32
		var hit:=space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<.8:return false
		at=hit.position
	# An obstruction at shoulder height must not trigger a recovery.
	ray.from=body.global_position+Vector3.UP*crouch_height*.6
	ray.to=at+Vector3.UP*crouch_height*.6
	if not space.intersect_ray(ray).is_empty():return false
	return true

func _set_height(low:bool) -> void:
	crouched=low
	var height:=crouch_height if low else standing_height
	var capsule:=collider.shape as CapsuleShape3D
	if not is_equal_approx(capsule.height,height):
		capsule.height=height;collider.position.y=height*.5

## Optional guided movement (e.g. parkour) takes the place of step for one
## tick. Keep the same swept capsule and platform-relative speed accounting.
func traverse(velocity:Vector3,mode:String,begin:bool) -> void:
	_mobility=&"";_remaining=0
	started_mobility=StringName(mode) if begin else &""
	gliding=false;coyote=0.;jump_buffer=0.
	body.velocity=velocity
	var snap:=body.floor_snap_length
	body.floor_snap_length=0.
	_move_and_measure(body.is_on_floor())
	body.floor_snap_length=snap
	gait=mode

## Call on a fresh jump edge after checking wall/ledge actions. Preserve
## coyote time for a normal first jump off a drop.
func can_double_jump() -> bool:
	return is_instance_valid(body) and not body.is_on_floor() and not air_step_used and coyote<=0. and (not crouched or can_stand())

func step(delta: float, direction: Vector3, wants_sprint := false, wants_crouch := false, jump_pressed := false, enabled := true, wants_walk := false, mobility: StringName = &"", aim_glide := false) -> void:
	started_mobility = &""
	if not is_instance_valid(body) or delta<=0:return
	var on_floor := body.is_on_floor()
	landed=false
	if on_floor:air_step_used=false
	gliding=false
	direction.y=0;direction=direction.limit_length()
	if not enabled:
		direction=Vector3.ZERO;jump_pressed=false;wants_sprint=false
		jump_buffer=0.0
		_mobility = &""
	elif mobility==&"air_step" and can_double_jump():
		air_step_used=true;started_mobility=&"air_step"
		_mobility=&"";jump_buffer=0;coyote=0;jump_pressed=false
		body.velocity.y=jump_speed
	elif ((mobility == &"bullet_jump" and on_floor) or (mobility == &"ledge_jump" and not on_floor)) and not direction.is_zero_approx() and (not crouched or can_stand()):
		started_mobility = &"bullet_jump"
		_mobility = &"bullet_jump"
		_remaining = LEAP_TIME
		_heading = direction.normalized()
		body.velocity.y = bullet_lift
	elif mobility in [&"slide",&"roll"] and on_floor and actual_speed > (0.1 if mobility==&"roll" else walk_speed):
		started_mobility = mobility
		_mobility = mobility
		_remaining = ROLL_TIME if mobility==&"roll" else slide_duration
		_heading = ground_velocity.normalized()
		_slide_velocity = maxf(slide_speed,surface_speed)
	elif mobility == &"jetpack" and (not crouched or can_stand()):
		_mobility = &"jetpack"
	elif _mobility == &"jetpack" or _remaining <= 0.0 or (_mobility in [&"slide",&"roll"] and not on_floor):
		_mobility = &""
	if _mobility in [&"slide",&"roll"] or (wants_crouch and _mobility == &""):_set_height(true)
	elif crouched and can_stand():_set_height(false)
	if _mobility != &"":
		_step_mobility(delta, direction, on_floor)
		return
	var was_running:=gait in ["run","sprint"]
	var speed := crouch_speed if crouched else sprint_speed if wants_sprint else walk_speed if wants_walk else run_speed
	# Gentle stick travel is a walk; full stick is the usual game jog.
	var target := direction*speed
	var horizontal := Vector2(body.velocity.x,body.velocity.z)
	horizontal=horizontal.move_toward(Vector2(target.x,target.z),(braking if direction.is_zero_approx() else acceleration)*delta)
	body.velocity.x=horizontal.x;body.velocity.z=horizontal.y
	coyote=0.10 if on_floor else maxf(0,coyote-delta)
	jump_buffer=0.12 if jump_pressed and enabled else maxf(0,jump_buffer-delta)
	if jump_buffer>0 and coyote>0 and not crouched:
		body.velocity.y=jump_speed;coyote=0;jump_buffer=0
	elif on_floor:body.velocity.y=-0.1
	elif enabled and aim_glide and body.velocity.y<=0:
		gliding=true
		body.velocity.y=move_toward(body.velocity.y,-1.45,delta*gravity*(1.8 if body.velocity.y < -1.45 else .25))
	else:body.velocity.y-=gravity*delta
	_move_and_measure(on_floor)
	var pace:=surface_speed if gait_on_surface else actual_speed
	if pace<0.08:gait="idle"
	elif crouched:gait="crouch"
	# Do not slow a running clip almost to a stop for partial stick travel or
	# acceleration. Choose the gait from actual travel; speed stays continuous.
	elif pace<=run_threshold+(-.12 if was_running else .12):gait="walk"
	elif wants_sprint and pace>run_speed+0.2:gait="sprint"
	else:gait="run"

## Slide and bullet_jump are edge requests. Jetpack is held while thrust is available.
func _step_mobility(delta: float, direction: Vector3, was_on_floor: bool) -> void:
	var horizontal := Vector3(body.velocity.x, 0, body.velocity.z)
	match _mobility:
		&"roll":
			horizontal=_heading*lerpf(walk_speed,run_speed*1.28,clampf(_remaining/ROLL_TIME,0,1))
			body.velocity.y=-0.1
		&"slide":
			var progress := clampf(_remaining / maxf(slide_duration, 0.001), 0.0, 1.0)
			if slide_steer>0.0 and direction.length_squared()>.04:
				var angle := _heading.signed_angle_to(direction.normalized(),Vector3.UP)
				var limit := slide_steer*delta*direction.length()
				_heading=_heading.rotated(Vector3.UP,clampf(angle,-limit,limit))
			if slide_gravity>0.0:
				var slope := body.get_floor_normal()
				var grade := Vector3.DOWN.slide(slope).dot(_heading)
				var drag := (slide_speed-walk_speed)/maxf(slide_duration,.001)
				horizontal=_heading*_slide_velocity
				_slide_velocity=clampf(_slide_velocity+(slide_gravity*grade-drag)*delta,0.0,slide_speed*1.25)
				if _slide_velocity<walk_speed*.5:_remaining=0.0
			else:
				horizontal = _heading * lerpf(walk_speed, slide_speed, progress)
			body.velocity.y = -0.1
		&"bullet_jump":
			var speed:=bullet_speed
			if bullet_exit_speed>0.:
				speed=lerpf(bullet_speed,bullet_exit_speed,smoothstep(.12,LEAP_TIME,LEAP_TIME-_remaining))
			horizontal = _heading * speed
			body.velocity.y -= gravity * delta
		&"jetpack":
			horizontal = horizontal.move_toward(direction * run_speed, acceleration * delta)
			body.velocity.y = minf(jet_climb_speed, body.velocity.y + jet_acceleration * delta)
	body.velocity.x = horizontal.x
	body.velocity.z = horizontal.z
	_move_and_measure(was_on_floor)
	coyote = 0.0
	jump_buffer = 0.0
	gait = _mobility
	if _mobility != &"jetpack": _remaining -= delta
	if _mobility==&"bullet_jump" and bullet_exit_speed>0. and (landed or body.is_on_wall() or body.is_on_ceiling()):
		# Preserve the collision normal response, never reapply the launch
		# impulse when the head brushes a low ceiling.
		var exit_velocity:=Vector2(body.velocity.x,body.velocity.z).limit_length(bullet_exit_speed)
		body.velocity.x=exit_velocity.x;body.velocity.z=exit_velocity.y
	if (_mobility in [&"slide",&"roll"] and actual_speed < 0.08) or (_mobility == &"bullet_jump" and (landed or body.is_on_wall() or body.is_on_ceiling())):
		_remaining = 0.0

func _move_and_measure(was_on_floor: bool) -> void:
	var approach:=body.velocity
	body.move_and_slide()
	var real := body.get_real_velocity() - body.get_platform_velocity()
	ground_velocity = Vector3(real.x, 0.0, real.z)
	actual_speed = ground_velocity.length()
	surface_speed = actual_speed
	if body.is_on_floor() and actual_speed>.001:
		var normal := body.get_floor_normal()
		var rise := -normal.dot(ground_velocity)/maxf(.5,normal.y)
		surface_speed = Vector2(actual_speed,rise).length()
	landed = not was_on_floor and body.is_on_floor()
	landing_speed=0.0
	if landed:
		landing_speed=maxf(0.0,-(approach-body.get_platform_velocity()).dot(body.get_floor_normal()))
