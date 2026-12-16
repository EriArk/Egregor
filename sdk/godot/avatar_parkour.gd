# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional Y-up traversal for CharacterMotor. Call before step(). A true
## result means the motor has already moved once this physics tick.
## The game maps the buttons and owns resets, equipment and presentation.
const GAITS := ["vault","hang","mantle","wall_run"]
const WALL_TIME := .86
const CATCH_TIME := .14
const PULL_TIME := .58
const U := Vector3.UP
var mode := ""
var facing := Vector3.ZERO
var phase := 0.
var side := 0.
var edge := Vector3.ZERO
var _from := Vector3.ZERO
var _end := Vector3.ZERO
var _normal := Vector3.ZERO
var _duration := 0.
var _wall_used := false
var _released := false
var _pull_queued := false
var _cooldown := 0.
var _check_after:=0.
var _support:PhysicsBody3D
var _anchor:Transform3D
var _ray := PhysicsRayQueryParameters3D.new()

func reset() -> void:
	mode="";phase=0.;side=0.;_support=null
	_wall_used=false;_released=false;_pull_queued=false;_cooldown=0.

func _detach() -> void:
	mode="";_support=null;_released=false;_pull_queued=false;_cooldown=.22

func _cast(body:CharacterBody3D,origin:Vector3,offset:Vector3) -> Dictionary:
	_ray.from=origin;_ray.to=origin+offset
	return body.get_world_3d().direct_space_state.intersect_ray(_ray)

func _fixed(hit:Dictionary) -> bool:
	return not hit.is_empty() and hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D

# Check both sides of the footprint. Reject spikes, rails too narrow
# to stand on, and lips beside an open drop.
func _supported(body:CharacterBody3D,p:Vector3,across:Vector3) -> bool:
	for offset in [Vector3.ZERO,across,-across]:
		var foot:=_cast(body,p+offset+U*.08,-U*.16)
		if not _fixed(foot) or foot.normal.y<.82:return false
	return true

func _ledge(m,dir:Vector3,vault:bool) -> bool:
	var b:CharacterBody3D=m.body
	var p:=b.global_position
	var r:float=m.radius
	var h:float=m.standing_height
	var face:=_cast(b,p+U*h*(.17 if vault else .39),dir*(r+h*(.46 if vault else .23)))
	if not _fixed(face) or absf(face.normal.y)>.12 or face.normal.dot(dir)>-.78:return false
	var forward:Vector3=-face.normal.slide(U).normalized()
	var rim:Vector3=face.position
	var ceiling:=p.y+h*(.63 if vault else .90)
	var hit:=_cast(b,Vector3(rim.x,ceiling+.02,rim.z)+forward*r*.27,-U*h*.57)
	if not _fixed(hit) or hit.normal.y<.86 or hit.position.y>ceiling:return false
	rim.y=hit.position.y
	var rise:=rim.y-p.y
	if rise<h*(.2 if vault else .43):return false
	var across:=forward.cross(U)*r*.66
	if not _supported(b,rim+forward*r*.27,across):return false
	var landing:=rim+forward*r*1.55
	if vault:
		# Prefer landing beyond a fence. Require a real floor on the
		# far side, otherwise only a broad, walkable top is eligible.
		var far:=rim+forward*r*3.8
		var floor_hit:=_cast(b,far+U*.09,-U*(rise+h*.23))
		if _fixed(floor_hit) and floor_hit.normal.y>.85 and absf(floor_hit.position.y-p.y)<h*.14:
			landing=floor_hit.position
	if not _supported(b,landing,across) or not _supported(b,landing+forward*r*.8,across):return false
	if not m.can_stand_at(landing):return false
	var height:=rim.y+h*(.10 if vault else .07)
	var high:=Vector3(p.x,height,p.z)
	var over:=Vector3(landing.x,height,landing.z)
	# Sweep the actual capsule before committing, including the space
	# above the lip. Subsequent motion still collides with moving props.
	if b.test_move(b.global_transform,high-p):return false
	if b.test_move(Transform3D(b.global_basis,high),over-high):return false
	if b.test_move(Transform3D(b.global_basis,over),landing+U*.02-over):return false
	_support=face.collider;_anchor=_support.global_transform;_check_after=.16
	if vault:
		mode="vault"
		_duration=clampf(p.distance_to(landing)/maxf(m.actual_speed,3.4)+.11,.39,.59)
	elif rise<h*.79:
		# A lip already below the hands needs no second jump.
		mode="mantle";_duration=PULL_TIME
	else:
		mode="hang";_duration=CATCH_TIME
	_from=p;_end=landing;facing=forward;edge=rim;phase=0.
	return true

func _over(m,dt:float,began:bool) -> void:
	var b:CharacterBody3D=m.body
	var h:float=m.standing_height
	phase=minf(1.,phase+dt/_duration)
	var to:Vector3
	if mode=="hang":
		var grip:Vector3=edge-facing*(m.radius+.025)-U*h*.795
		to=_from.lerp(grip,smoothstep(0.,1.,phase))
	elif mode=="vault":
		# Keep momentum through landing. Blend toward a delayed crossing
		# only when starting close enough to catch the capsule on the face.
		var runout:=(_end-_from).dot(facing)
		var approach:float=maxf(0.,(edge-_from).dot(facing)-m.radius)
		var linear:=minf(.82,approach/(runout*.26))
		var travel:=lerpf(smoothstep(.26,.74,phase),phase,linear)
		to=_from.lerp(_end,travel)
		var arc:=4.*phase*(1.-phase)
		var lift:=arc*(1.+.7*(1.-arc))
		to.y=lerpf(lerpf(_from.y,_end.y-.006,phase),edge.y+h*.10,lift)
	else:
		# Pull up before the hips travel across the lip.
		var lift:=smoothstep(0.,.62,phase)
		to=_from.lerp(_end,smoothstep(.50,.98,phase))
		to.y=lerpf(_from.y,edge.y+h*.07,lift)
		to.y=lerpf(to.y,_end.y-.006,smoothstep(.74,1.,phase))
	m.traverse((to-b.global_position)/dt,mode,began)
	if b.global_position.distance_to(to)>.035 or b.is_on_ceiling():
		_detach();b.velocity=Vector3.ZERO
	elif phase>=1. and mode!="hang":
		_detach();b.velocity=facing*minf(m.run_speed,2.6)

func _wall(m,dir:Vector3) -> bool:
	var b:CharacterBody3D=m.body
	for sign_x in [-1.,1.]:
		var toward:Vector3=U.cross(dir)*sign_x
		var cast:=_cast(b,b.global_position+U*m.standing_height*.54,toward*m.radius*1.68)
		if not _fixed(cast) or absf(cast.normal.y)>.1 or cast.normal.dot(toward)>-.94:continue
		var normal:Vector3=cast.normal.slide(U).normalized()
		var tangent:=dir.slide(normal).normalized()
		if m.ground_velocity.dot(tangent)<m.walk_speed:continue
		facing=tangent;side=sign_x;_normal=normal
		mode="wall_run";phase=0.;_wall_used=true
		return true
	return false

func _run(m,dt:float,dir:Vector3,held:bool,begin:bool) -> bool:
	var b:CharacterBody3D=m.body
	if not held or phase>=1. or dir.dot(facing)<.52 or dir.dot(_normal)>.4:
		_detach();return false
	var toward:Vector3=-_normal*m.radius*1.8
	var centre:Vector3=b.global_position+U*m.standing_height*.53
	var wall:=_cast(b,centre,toward)
	if not _fixed(wall) or wall.normal.dot(_normal)<.94:
		_detach();return false
	var ahead:=_cast(b,centre+facing*m.radius,toward)
	if not _fixed(ahead) or ahead.normal.dot(_normal)<.94:
		_detach();return false
	phase=minf(1.,phase+dt/WALL_TIME)
	var drift:=clampf((wall.position.distance_to(centre)-m.radius-.014)/dt,-.75,1.5)
	var speed:=clampf(m.ground_velocity.dot(facing),m.run_speed*1.26,m.sprint_speed)
	m.traverse(facing*speed+U*lerpf(1.35,-1.6,phase)-_normal*drift,mode,begin)
	if b.is_on_floor() or b.is_on_ceiling() or m.ground_velocity.dot(facing)<speed*.6:_detach()
	return true

func _present(body:CharacterBody3D) -> bool:
	if not is_instance_valid(_support) or not _support.is_inside_tree():return false
	if not (_support.collision_layer & body.collision_mask):return false
	return _support.global_transform.is_equal_approx(_anchor)

func step(m,dt:float,intent:Vector3,held:bool,pressed:bool,drop:bool,enabled:bool) -> bool:
	if not enabled or dt<=0:
		if mode!="":
			if mode!="wall_run":m.body.velocity=Vector3.ZERO
			_detach()
		return false
	var b:CharacterBody3D=m.body
	_cooldown=maxf(0.,_cooldown-dt)
	if b.is_on_floor():_wall_used=false
	var dir:=intent.slide(U)
	if mode=="wall_run":
		if drop or pressed:
			_detach();return false
		return _run(m,dt,dir,held,false)
	if mode!="":
		if not _present(b):
			_detach();b.velocity=Vector3.ZERO;return false
		var pull:=false
		if mode=="hang":
			if drop or dir.dot(facing)<-.5:
				_detach();b.velocity=-facing*.8;return false
			if not held:_released=true
			if pressed and _released:_pull_queued=true
			# The front and the walkable top may be separate shapes in a
			# streamed chunk. Never climb onto a missing landing.
			_check_after-=dt
			if _check_after<=0. or _pull_queued:
				_check_after=.16
				var across:=facing.cross(U)*float(m.radius)*.66
				if not _supported(b,_end,across) or not _supported(b,edge+facing*m.radius*.27,across):
					_detach();b.velocity=Vector3.ZERO;return false
			if _pull_queued and phase>=1.:
				_pull_queued=false
				if not m.can_stand_at(_end):
					m.traverse(Vector3.ZERO,mode,false)
					return true
				_from=b.global_position;phase=0.;mode="mantle";_duration=PULL_TIME;pull=true
		_over(m,dt,pull)
		return true
	if _cooldown>0 or drop or m.crouched or dir.length()<.45 or m.gait in ["jetpack","roll","slide","bullet_jump"]:return false
	var ground:=b.is_on_floor()
	if ground and not pressed:return false
	if not ground and (not held or pressed or b.velocity.y>m.jump_speed*.72 or b.velocity.y< -6.):return false
	_ray.collision_mask=b.collision_mask;_ray.exclude=[b.get_rid()]
	dir=dir.normalized()
	if _ledge(m,dir,ground):
		_over(m,dt,true)
		return true
	return not ground and not _wall_used and _wall(m,dir) and _run(m,dt,dir,held,true)

## Additive pose after locomotion and before garment correctives. Peers
## reconstruct the grip from the replicated body, without world queries.
static func pose(a,gait:String,t:float,wall_side:float,lip:Variant=null) -> void:
	var frame:Basis=a.avatar.global_basis.orthonormalized()
	var origin:Vector3=a.avatar.global_position
	if gait=="wall_run":
		var lean:=wall_side*smoothstep(0.,.16,t)*(1.-smoothstep(.8,1.,t))
		a._rotate(a.bones.pelvis,Vector3(0,0,.59*lean))
		a._rotate(a.bones.spine,Vector3(.06*absf(lean),0,-.18*lean))
		# The planted shoe banks against the wall. Keep the returning
		# foot tucked away from it instead of running on an invisible floor.
		for foot in ["L","R"]:
			var ankle:int=a.bones["foot."+foot]
			var at:Vector3=a.rig.to_global(a.point(ankle))
			var local:=frame.inverse()*(at-origin)
			var plant:=1.-smoothstep(.14,.35,local.y)
			var offset:=lerpf(.04,.215,plant)*wall_side
			local.x=lerpf(local.x,offset,absf(lean))
			a.reach(a.bones["thigh."+foot],a.bones["shin."+foot],ankle,origin+frame*local,frame*Vector3(-.25*wall_side,.24,1.))
		a._rotate(a.bones.head,Vector3(0,0,-.19*lean))
		var near:="L" if wall_side>0 else "R"
		a.reach_arm(near,origin+frame*Vector3(wall_side*.255,.89,.26),-frame.z-U,absf(lean)*.8)
		return
	var catching:=gait=="hang"
	var vault:=gait=="vault"
	var weight:=smoothstep(0.,.86,t) if catching else (sin(PI*t) if vault else 1.-smoothstep(.66,1.,t))
	var bend:=weight*(.34 if vault else .13 if catching else .12+.56*sin(t*PI))
	a._rotate(a.bones.spine,Vector3(bend,0,0))
	a._rotate(a.bones.head,Vector3(-bend*.66,0,0))
	var anchor:Vector3=lip if lip!=null else origin+frame*Vector3(0,1.03 if catching else 1.03-1.12*smoothstep(0.,.62,t),.27)
	for hand in ["L","R"]:
		var x:=1. if hand=="L" else -1.
		var plant:Vector3=anchor+frame*Vector3(x*.17,.018,.009)
		if vault:
			plant=origin+frame*Vector3(x*.22,.53,.21*x)
		var arm:=weight if catching or vault else 1.-smoothstep(.31,.55,t)
		a.reach_arm(hand,plant,frame*Vector3(.55*x,-1,-.72),arm)
		var top:int=a.bones["thigh."+hand]
		var knee:int=a.bones["shin."+hand]
		var ankle:int=a.bones["foot."+hand]
		var foot:Vector3=a.rig.to_global(a.point(ankle))
		var raised:bool=hand=="L"
		var aim:=Vector3(x*.105,.36 if raised else .16,.19 if raised else .12)
		if vault:aim=Vector3(x*.15,.42 if raised else .34,.24 if raised else -.16)
		elif not catching:aim+=Vector3(0,.14,.09)*sin(PI*t)
		a.reach(top,knee,ankle,foot.lerp(origin+frame*aim,weight),frame*Vector3(x*.29,.35,1))
