# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional Y-up traversal for CharacterMotor. Call before step(). A true
## result means the motor has already moved once this physics tick.
## The game maps the buttons and owns resets, equipment and presentation.
const GAITS := ["vault","hang","mantle","wall_run","wall_kick","air_dash"]
const REGRIP_TIME:=.18
const KICK_TIME:=.46
const DASH_TIME:=.21
const WALL_TIME := .86
const CATCH_TIME := .14
const PULL_TIME := .58
const U := Vector3.UP
## Maximum lip height above the feet for an automatic pull-up, as a
## fraction of standing height. Higher reachable edges require a grip.
var auto_mantle_ratio := .79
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
var _transferred:=false
var _kick_window:=0.
var _drop_age:=0.
var _keep_grip:=false
var _launch:=Vector3.ZERO
var dash_used:=false
var _released := false
var _pull_queued := false
var _cooldown := 0.
var _check_after:=0.
var _support:PhysicsBody3D
var _anchor:Transform3D
var _ray := PhysicsRayQueryParameters3D.new()

func reset() -> void:
	mode="";phase=0.;side=0.;_support=null
	_reset_air()
	_released=false;_pull_queued=false;_drop_age=0.;_keep_grip=false;_cooldown=0.

func _reset_air() -> void:
	_wall_used=false;_transferred=false;dash_used=false
	_kick_window=0.

func can_kick() -> bool:
	return mode=="wall_run" or (mode=="" and _kick_window>0.)

## Resolve a crouch + jump chord even when drop arrived a few ticks
## earlier. Strip the inward component so the leap clears the lip.
func launch_direction(intent:Vector3) -> Vector3:
	var away:=-facing
	var lateral:=intent.slide(U).slide(away)
	_detach()
	return (lateral+away*maxf(.34,intent.dot(away))).normalized()

func _detach() -> void:
	mode="";_support=null;_released=false;_pull_queued=false;_drop_age=0.;_keep_grip=false;_cooldown=.22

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
	elif rise<h*auto_mantle_ratio:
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

func _wall(m,dir:Vector3,transfer:=false) -> bool:
	var b:CharacterBody3D=m.body
	for sign_x in [-1.,1.]:
		var toward:Vector3=U.cross(dir)*sign_x
		var cast:=_cast(b,b.global_position+U*m.standing_height*.54,toward*m.radius*1.68)
		if not _fixed(cast) or absf(cast.normal.y)>.1 or cast.normal.dot(toward)>-.94:continue
		var normal:Vector3=cast.normal.slide(U).normalized()
		# Only accept a facing wall across the gap. Adjacent collision
		# shapes on one long facade must not renew the run.
		if transfer and normal.dot(_normal)>-.8:continue
		var tangent:=dir.slide(normal).normalized()
		if m.ground_velocity.dot(tangent)<m.walk_speed:continue
		var check:=_cast(b,b.global_position+U*m.standing_height*.53+tangent*m.radius,-normal*m.radius*1.8)
		if not _fixed(check) or check.normal.dot(normal)<.94:continue
		facing=tangent;side=sign_x;_normal=normal
		_kick_window=0.
		if transfer:_transferred=true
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

func _kick(m,dt:float,held:bool,dir:Vector3,begin:bool) -> bool:
	var b:CharacterBody3D=m.body
	if begin:
		_kick_window=0.;phase=0.;mode="wall_kick"
		m.air_step_used=true
		_launch=facing*clampf(m.ground_velocity.dot(facing),m.run_speed,m.sprint_speed)+_normal*4.85
		b.velocity.y=m.jump_speed*1.08
	elif held and not _transferred and dir.dot(facing)>.45 and _wall(m,facing,true):
		return _run(m,dt,facing,true,true)
	phase=minf(1.,phase+dt/KICK_TIME)
	var vertical:float=b.velocity.y-m.gravity*dt
	m.traverse(_launch+U*vertical,mode,begin)
	if b.is_on_floor() or b.is_on_ceiling() or b.is_on_wall() or phase>=1.:
		_detach()
	return true

func _dash(m,dt:float,dir:Vector3,begin:bool) -> bool:
	var b:CharacterBody3D=m.body
	if begin:
		mode="air_dash";phase=0.;side=0.;dash_used=true
		facing=dir.normalized();_kick_window=0.
	phase=minf(1.,phase+dt/DASH_TIME)
	# Horizontal burst only. A late dodge cannot cancel fall damage.
	var speed:=lerpf(15.,5.2,smoothstep(.18,1.,phase))
	m.traverse(facing*speed+U*(b.velocity.y-m.gravity*dt),mode,begin)
	if phase>=1. or b.is_on_wall() or b.is_on_floor() or b.is_on_ceiling():_detach()
	return true

func _present(body:CharacterBody3D) -> bool:
	if not is_instance_valid(_support) or not _support.is_inside_tree():return false
	if not (_support.collision_layer & body.collision_mask):return false
	return _support.global_transform.is_equal_approx(_anchor)

func step(m,dt:float,intent:Vector3,held:bool,pressed:bool,drop:bool,enabled:bool,request:StringName=&"") -> bool:
	if not enabled or dt<=0:
		# Don't save a wall contact through a menu, jet thrust or aiming.
		_kick_window=0.
		if m.body.is_on_floor():_reset_air()
		if mode!="":
			if mode in ["vault","hang","mantle"]:m.body.velocity=Vector3.ZERO
			_detach()
		return false
	var b:CharacterBody3D=m.body
	_cooldown=maxf(0.,_cooldown-dt)
	if b.is_on_floor():_reset_air()
	var dir:=intent.slide(U)
	if request==&"wall_kick" and can_kick() and not b.is_on_floor():
		return _kick(m,dt,held,dir,true)
	_kick_window=maxf(0.,_kick_window-dt)
	if request==&"air_dash" and mode=="" and not dash_used and not b.is_on_floor() and not dir.is_zero_approx():
		return _dash(m,dt,dir,true)
	if mode=="air_dash":
		if request==&"air_step":
			_detach();return false
		return _dash(m,dt,dir,false)
	if mode=="wall_kick":return _kick(m,dt,held,dir,false)
	if mode=="wall_run":
		if not held and not drop and phase<1.:_kick_window=REGRIP_TIME
		if drop or pressed:
			_detach();return false
		return _run(m,dt,dir,held,false)
	if mode!="":
		if not _present(b):
			_detach();b.velocity=Vector3.ZERO;return false
		var pull:=false
		if mode=="hang":
			# A tap drops on release. Give the player a short time to add
			# jump while both hands are still physically on the lip.
			if request==&"hold_grip":
				_keep_grip=true;_drop_age=0.;_pull_queued=false
			if not drop:_keep_grip=false
			if _keep_grip:
				pressed=false;drop=false
			if drop:_drop_age+=dt
			if (_drop_age>0. and not drop) or _drop_age>=REGRIP_TIME or (not drop and not _keep_grip and dir.dot(facing)<-.5):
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
	if gait in ["wall_kick","air_dash"]:
		var dash:=gait=="air_dash"
		var drive:=smoothstep(0.,.18,t)*(1.-smoothstep(.6,1.,t))
		var bank:=wall_side*drive if not dash else 0.
		a._rotate(a.bones.pelvis,Vector3(.44*drive if dash else .07*drive,0.,bank*.36))
		a._rotate(a.bones.spine,Vector3(.29*drive,-.35*bank,0.))
		a._rotate(a.bones.head,Vector3(-.48*drive if dash else -.17*drive,.18*bank,-.16*bank))
		for limb in ["L","R"]:
			var x:=1. if limb=="L" else -1.
			var pushing:=x==wall_side
			var goal:=Vector3(.22*x,.70,-.22) if dash else Vector3(.31*x,.79,-.15 if pushing else .25)
			a.reach_arm(limb,origin+frame*goal,frame*Vector3(x,-1,-.4),drive)
			var ankle:int=a.bones["foot."+limb]
			var now:Vector3=a.rig.to_global(a.point(ankle))
			var aim:=Vector3(x*.12,.24,-.29 if x>0 else -.14)
			if not dash:aim=Vector3(x*.16,.15,-.1) if pushing else Vector3(x*.09,.45,.24)
			a.reach(a.bones["thigh."+limb],a.bones["shin."+limb],ankle,now.lerp(origin+frame*aim,drive),frame*Vector3(x*.22,.36,1.))
		return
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
