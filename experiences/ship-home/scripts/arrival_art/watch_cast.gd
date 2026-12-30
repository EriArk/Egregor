# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only skin and pose. No second Resident, body, timetable or conversation.
const Cast = preload("../threshold_life/people/cast.gd")
const IK = preload("res://addons/avatar/limb_ik.gd")
const Presenter = preload("res://addons/avatar/avatar_presenter.gd")
const Landing = preload("landing.gd")
const Loft = preload("../slipway_art/loft.gd")
const Site = preload("../nearshore/site.gd")
const ROLES := ["rivet","kite","folio","portal","watch","reception"]

class PlayerPose extends IK:
	var model: Presenter
	var stand: Node3D
	var contact
	var floor_path
	var home: Transform3D
	var placed: Transform3D
	var saved: Array[Transform3D] = []
	var owned := false
	var stride := 1.
	var mouth := 0.
	var used := false

	func release() -> void:
		if owned:
			if is_instance_valid(stand) and stand.visible:
				stand.hide()
		elif is_instance_valid(model):
			var unchanged := placed.is_equal_approx(model.transform)
			model.transform = home
			if unchanged and is_instance_valid(rig):
				for i in saved.size():
					rig.set_bone_pose(i,saved[i])
			model = null
		saved.clear()

	# An already visible resident keeps their real skeleton. Snapshot its
	# local pose only. Their manual player, contact and clock keep running.
	func take(id: String, stage: Node3D, live, art) -> void:
		var source: Presenter = live.visual if is_instance_valid(live) else null
		if is_instance_valid(model):
			if (owned and not source) or model == source:
				return
			release()
			if owned:
				stand.free()
				contact = null
				floor_path = null
		owned = not source
		if owned:
			stand = Node3D.new()
			stand.name = "Watch_"+id
			stand.hide()
			stage.add_child(stand)
			model = art.present(stand,Cast.look(id))
		else:
			model = source
		home = model.transform
		bind(model.get_node(^"Skeleton3D") as Skeleton3D)
		stride = art.clips.walk_speed*model.scale.y
		if owned:
			# All six marks are level. Reuse the wardrobe's sole wash
			# without importing Walk (which itself depends on Gate).
			contact = art.Actor.Contact.new(rig,art.stock)
			floor_path = art.Actor.Walk.new()
			mouth = 0.
		else:
			saved.clear()
			for i in rig.get_bone_count():
				saved.append(rig.get_bone_pose(i))

	func sample(stage: Node3D, at: Vector3, yaw: float, key: StringName, age: float) -> void:
		used = true
		var frame := Transform3D(Basis(Vector3.UP,yaw),at)
		if owned:
			stand.transform = frame
			stand.show()
		else:
			if not placed.is_equal_approx(model.transform):
				for i in saved.size():
					saved[i] = rig.get_bone_pose(i)
			model.global_transform = stage.global_transform*frame.scaled_local(home.basis.get_scale())
			placed = model.transform
		var player := model.animation_player
		var clip := player.get_animation(key)
		var time := age/stride if key == &"Walk" else age
		time = clip.length*clampf(time,0.,1.) if key == &"Wave" else fposmod(time,clip.length)
		if owned:
			if player.current_animation != key:
				player.play(key,0.)
				player.advance(0.)
			player.seek(time,true)
			contact.follow(stand,floor_path,2,"")
			return
		# Company clips consist of one rotation per joint and a pelvis track.
		# Wave retains native track order, so look up the actual joint name.
		for i in clip.get_track_count():
			var joint := rig.find_bone(clip.track_get_path(i).get_subname(0))
			if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				rig.set_bone_pose_rotation(joint,clip.rotation_track_interpolate(i,time))
			elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
				rig.set_bone_pose_position(joint,clip.position_track_interpolate(i,time))

	func look(turn: float, pitch: float) -> void:
		var head: int = bones.head
		var neck := rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
		var goal := Basis.from_euler(Vector3(pitch,turn,0.))*rig.get_bone_global_rest(head).basis
		rig.set_bone_pose_rotation(head,(neck.inverse()*goal).get_rotation_quaternion().normalized())

	func hand(side: String, target: Vector3, strength: float) -> void:
		if strength <= 0.:
			return
		var pole := rig.global_basis*Vector3(.62 if side == "L" else -.62,-.77,-.32)
		reach_arm(side,target,pole,strength)
		close_fingers(side,.26*strength,.34*strength)

	# Leave live facial overrides to the speaker. On the watch's own skin
	# mouth apertures depend only on the radio cue, including a backward seek.
	func voice(t: float, start: float, end: float) -> void:
		if not owned:
			return
		var u := t-start
		var spoken := smoothstep(0.,.12,minf(u,end-t))
		var opening := snappedf(spoken*(.39+.24*sin(22.*u)+.115*sin(34.*u)),.11)
		var blink := clampf(u+.19,0.,Presenter.BLINK_SECONDS)
		var left := Presenter.BLINK_SECONDS-blink if blink > 0. else 0.
		if opening == mouth and model._blink_time == left:
			return
		model._blink_time = left
		mouth = opening
		if mouth > 0.:
			model.set_mouth("open",mouth,0.)
		else:
			model.clear_mouth_override(0.)
		model.set_process(false)

var _stage: Node3D
var _company
var _art
var _players: Dictionary[String,PlayerPose] = {}
var _gate: Vector3
var _mark: Vector3
var _desk: Transform3D
var _cup: Vector3
var orri: Vector3
var ves: Vector3

func build(stage: Node3D, isle, desk: Transform3D, cup: Vector3) -> void:
	_stage = stage
	_company = isle.company
	_art = _company._library
	_gate = isle.portal.root.position
	_mark = isle.portal.duty
	_desk = desk
	_cup = cup
	orri = isle.trail.staff("reception")
	for id: String in ROLES:
		_players[id] = PlayerPose.new()
		if not _company.actor(id):
			_role(id)

func _role(id: String) -> PlayerPose:
	var player := _players[id]
	player.take(id,_stage,_company.actor(id),_art)
	return player

func _classmates(t: float, quiet: bool) -> void:
	for i in 2:
		var distance := (t-18.5)*(1.58 if i == 0 else 1.47)
		if quiet:
			distance = 1.12+distance*.67
		var feet := Site.at("awnings")+Vector3(distance-2.86-1.09*i,0.,-.53+.84*i)
		var student := _role("kite" if i == 0 else "folio")
		student.sample(_stage,feet,PI*.5,&"Walk",distance+.22*i)
		var glance := smoothstep(19.2,20.1,t)*(1.-smoothstep(20.33,21.31,t))
		student.look((.32 if i else -.51)*glance,.03)

func _relief(t: float, quiet: bool) -> void:
	var person := _role("watch")
	var clear := smoothstep(23.66,24.89,t)
	var start := Vector3(-1.63,Landing.RISE,1.72)
	var stop := Vector3(-2.77,Landing.OLD,1.76)
	var flat := start.lerp(stop,clear)
	var turn := smoothstep(24.48,25.23,t)
	var yaw := lerp_angle(2.17,-1.58,smoothstep(23.52,24.15,t))
	yaw = lerp_angle(yaw,2.17,turn)
	if t < 23.66:
		person.sample(_stage,_gate+flat,yaw,&"Idle",t)
	elif t < 24.89:
		person.sample(_stage,_gate+flat,yaw,&"Walk",clear*start.distance_to(stop))
	elif t < 28.5:
		person.sample(_stage,_gate+flat,yaw,&"Wave",(t-24.89)/(3.6 if quiet else 2.73))
	else:
		person.sample(_stage,_gate+flat,yaw,&"Idle",t)
	person.look(.32*(1.-turn),-.12)

func _watch(t: float, quiet: bool, offset: Vector3) -> void:
	var person := _role("portal")
	var start := _desk*Vector3(-.81,0.,.666)
	var path := _mark-start
	var cross := smoothstep(27.72,29.6,t)
	ves = start.lerp(_mark,cross)
	var heading := atan2(path.x,path.z)
	var yaw := lerp_angle(_desk.basis.get_euler().y+PI,heading,smoothstep(27.19,28.42,t))
	var reply := smoothstep(28.97,29.85,t)
	yaw = lerp_angle(yaw,-1.39,reply)
	var waiting := smoothstep(32.55,35.71,t)
	yaw = lerp_angle(yaw,-2.49,waiting)
	if t < 27.72 or t >= 29.6:
		person.sample(_stage,ves,yaw,&"Idle",t*.84)
	else:
		person.sample(_stage,ves,yaw,&"Walk",cross*path.length())
	var alert := smoothstep(23.93,24.88,t)*(1.-smoothstep(26.03,26.65,t))
	var listen := smoothstep(29.55,30.2,t)*(1.-smoothstep(31.93,32.67,t))
	var nod := 0. if quiet else .075*sin(PI*smoothstep(30.74,31.19,t))
	person.look(.52*alert-.24*reply-.16*listen,.24*(1.-cross)-.39*alert-.1*reply-.17*waiting+nod)
	var slide := smoothstep(25.93,26.44,t)*(1.-smoothstep(27.27,27.76,t))
	person.hand("R",_stage.to_global(_desk*(_cup+Vector3(.063,.098,.104))+offset),slide)
	var mic := smoothstep(29.13,29.82,t)*(1.-smoothstep(31.87,32.49,t))
	# Headset is on the right ear (-X in the presenter's +Z facing frame).
	person.hand("R",person.rig.to_global(Vector3(-.193,.737,.068)),mic)
	person.voice(t,29.8,32.24)

func pose(t: float, quiet: bool) -> Vector3:
	for person: PlayerPose in _players.values():
		person.used = false
	var offset := _desk.basis*Vector3(-.213,0.,.061)*smoothstep(26.45,27.24,t)
	if t >= 11. and t < 14.5:
		var guide := _role("rivet")
		guide.sample(_stage,Loft.LIFT+Vector3(1.74,0.,1.16),-2.05,&"Wave",(t-11.)/3.5)
		guide.look(-.15,-.22)
	elif t >= 18.5 and t < 23.:
		_classmates(t,quiet)
	elif t >= 23. and (t < 32.5 or t >= 36.):
		_watch(t,quiet,offset)
		_relief(t,quiet)
	elif t >= 32.5 and t < 36.:
		var clerk := _role("reception")
		clerk.sample(_stage,orri,-.31,&"Idle_Talking",(t-32.5)*(.58 if quiet else .91))
		var glance := smoothstep(32.62,33.56,t)
		clerk.look(.56*glance,.21-.24*glance+.101*sin(PI*smoothstep(33.84,34.37,t)))
		clerk.voice(t,32.72,35.86)
	for person: PlayerPose in _players.values():
		if not person.used:
			person.release()
	return offset

func release() -> void:
	for person: PlayerPose in _players.values():
		person.release()
