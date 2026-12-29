# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One walkable arcade per visit. Opening a door never starts an order.
## Only the regional director advances time. The signs, hands, machines and
## workshop phrases sample the same work turn, including after an absence.
const Orders = preload("orders.gd")
const Trial = Orders.Trial
const Needs = Orders.Needs
const Hall = preload("../arcade/hall.gd")
const Staff = preload("performance.gd")
const Portrait = preload("../conversations/portrait.gd")
const Neighbours = preload("../plaza/interior.gd")
const Song = preload("../guildsong/hall.gd")
const SHOPS := [Staff.Baker, Staff.Chart, Staff.Glass]
const HEIGHT := Vector3(0.,710.,0.)
const ENTRY := Vector3(0.,.05,4.53)
const EXIT := Vector3(0.,0.,4.96)
const KEYS := ["shift_bread","shift_chart","shift_plants"]
var light := preload("../districts/inside/lighting.gd").new()
var hall: Hall
var song: Song
var offers: Array[Dictionary] = [{},{},{}]
var bays: Array[Node3D] = []
var stalls: Array[Node3D] = []
var actors: Array[Node3D] = []
var _stage: Array[Dictionary] = [{},{},{}]
var _state := {"phases":PackedInt32Array([0,0,0]),"work":PackedFloat32Array([0.,0.,0.]),
		"staffed":PackedByteArray([0,0,0]),"focus":-1,"talking":false,"day":1.}
var _second := -1
var _age := 0.
var _daylight := 0.


static func place(slot: int) -> Vector3:
	return Hall.bay(slot) * Vector3(-.32,0.,1.32) if slot in range(3) else EXIT


static func near(at: Vector3) -> String:
	if at.distance_squared_to(EXIT) < 1.27*1.27:
		return "shift_door"
	for slot in 3:
		# Reach even the illustrated part of the counter, short of its return.
		var p := Hall.bay(slot).affine_inverse()*at
		if absf(p.x)<2.09 and p.z>.40 and p.z<1.96 and absf(p.y)<.62:
			return KEYS[slot]
	return ""


func prepare(v) -> bool:
	var book = v.ship.store.frontier
	var now: int = v.ship.flight.avionics.world.now
	for slot in 3:
		offers[slot] = book.shifts.offer(book,v.id,slot,now)
		if offers[slot].is_empty():
			return false
	return true


func build(v) -> void:
	position = HEIGHT
	name = "TradesHall"
	light.enter(v,self)
	_state.day = light.daylight(v)
	var block = v.shore.town.plan
	var spec := {"key":v.entry.key,"entry":v.entry,"biome":v.entry.habitat.biome,
			"craft":block.craft,"layout":block.layout,"style":block.style,
			"day":_state.day,"seed":int((v.entry.key+"/hall").hash() & 0x7fffffff),
			"layer":v.Shore.FLOOR,"light":v.Shore.SKY_LAYER,"slot":-1}
	hall = Hall.new()
	add_child(hall)
	hall.build(spec)
	for slot in 3:
		var bay := Node3D.new()
		bay.name = KEYS[slot]
		bay.transform = Hall.bay(slot)
		add_child(bay)
		bays.append(bay)
		var stall: Node3D = SHOPS[slot].new()
		bay.add_child(stall)
		stalls.append(stall)
		actors.append(null)
		var settings := spec.duplicate()
		settings.slot = slot
		stall.build(settings)
		_sync(v,slot)
	# Keep the last note in the entrance, outside the disposable scenery.
	song = Song.new()
	v.shore.add_child(song)
	song.position = HEIGHT
	spec.ship = v.ship
	song.build(spec)
	v.Shore.layer(self)
	v.Exchange.place(v,HEIGHT+ENTRY,0.)
	_second = v.ship.flight.avionics.world.now
	tick(v,0.)
	song.touch("open")


func _sync(v, slot: int) -> void:
	var card := offers[slot]
	var phase: int = card.phase
	var report: Dictionary = card.statement
	var staffed: bool = card.here
	if actors[slot] == null and staffed:
		var citizen := Staff.new()
		bays[slot].add_child(citizen)
		var person := Neighbours.person(card.actor,card.trade)
		citizen.setup(slot,person.key,person.model,person.role,person.uniform)
		actors[slot] = citizen
		v.Shore.layer(citizen)
	var inputs: Dictionary = report.get("stock",{}) if not report.is_empty() else Trial.opening(card.profile,slot)
	var material: String = Trial.RESERVE[slot] if card.recipe==Trial.ALTERNATE else Trial.STOCK[slot]
	var amount := int(report.get("shelf",0))
	var displayed := 0 if amount<=0 else clampi(ceili(3.*amount/Needs.LOT[slot]),1,3)
	_state.phases[slot] = phase
	_state.staffed[slot] = int(staffed)
	_stage[slot] = {"phase":phase,"work":0.,"stock":int(inputs.get(material,0)),
			"ready":displayed,"staffed":staffed,"focus":false,"day":_state.day}


func refresh(v, slot: int, cue := true) -> bool:
	var book = v.ship.store.frontier
	var next: Dictionary = book.shifts.offer(book,v.id,slot,v.ship.flight.avionics.world.now)
	if next.is_empty():
		return false
	var previous := offers[slot]
	offers[slot] = next
	_sync(v,slot)
	if cue:
		if previous.phase==Trial.WORKING and next.phase==Trial.READY:
			song.touch("ready",slot)
		elif next.here and next.phase==Trial.WORKING and (not previous.here or previous.phase!=Trial.WORKING):
			song.touch("start",slot)
	return true


func tick(v, dt: float) -> bool:
	var at: Vector3 = v.local()-HEIGHT
	if at.y < -1. or at.y > 4.2 or absf(at.x)>6.5 or absf(at.z)>5.86:
		return false
	var key := near(at)
	if not v.contact.is_empty() and key!=v.contact:
		v.close_menu()
	var world = v.ship.flight.avionics.world
	var now: int = world.now
	var clock: float = now + world.fraction
	_age += dt
	if _age>=_daylight:
		_state.day = light.daylight(v)
		_daylight = _age+.5
	var eye: Vector3 = v.shore.lens.global_position if v.portrait_far>0. else v.ship.walker.camera.global_position
	var focus := KEYS.find(key)
	_state.focus = focus
	_state.talking = not v.contact.is_empty() and not v.menu.is_empty()
	for i in 3:
		var card := offers[i]
		if now!=_second and card.phase in [Trial.WORKING,Trial.READY]:
			if not refresh(v,i):
				return false
			card = offers[i]
		var turn := .0
		if card.phase==Trial.WORKING and card.here:
			turn = fposmod(clock-float(card.statement.when.x),4.)*.25
		_state.work[i] = turn
		var data := _stage[i]
		data.focus = focus==i
		data.work = turn
		data.day = _state.day
		stalls[i].tick(dt,eye,data)
		if actors[i]:
			actors[i].pose(clock,card.phase,turn,card.here,focus==i)
	hall.tick(dt,eye,_state)
	song.tick(dt,eye,_state)
	_second = now
	return true


func lens(v, slot: int, goods := false, speaking := false) -> void:
	var camera: Camera3D = v.shore.lens
	if v.portrait_far<=0.:
		v.shot=camera.transform
		v.angle=camera.fov
		v.portrait_far=camera.far
	var actor: bool = offers[slot].here and not goods
	var eye := Vector3(-1.32,1.43,1.48) if actor else Vector3(.33,1.54,1.99)
	var aim := Vector3(.14,1.084,-.54) if actor else Vector3(1.58,1.12,-.54)
	var frame := Transform3D(Basis.looking_at(aim-eye),eye)
	camera.fov = 37. if actor else 49.
	if actor and speaking and is_instance_valid(actors[slot]):
		# A sheet with two rows of replies fills the lower half of the view.
		# Frame once on opening. Let the worker breathe and move their hands
		# without making the camera follow every nod or stroke.
		var host := actors[slot] as Staff
		if not host.visible:
			host.pose(v.ship.flight.avionics.world.now,offers[slot].phase,0.,true,true)
		var head: Transform3D = host.rig.global_transform*host.rig.get_bone_global_pose(3)*host.citizen.head.transform
		var eyes: Vector3 = head*Portrait.EYES
		var upright := host.global_basis.orthonormalized()
		var site := eyes+upright*Vector3(-.14,.13,2.04)
		var line := minf(Portrait.EYE_LINE,(v.conversation.frame(4,true).position.y-119.)/720.)
		camera.global_transform=Portrait.frame_eyes(eyes,site,upright.y,tan(deg_to_rad(camera.fov*.5)),line)
	else:
		camera.global_transform = global_transform*Hall.bay(slot)*frame
	camera.far = 58.
	camera.reset_physics_interpolation()
	camera.make_current()


func drop(v, soft: bool):
	v.Shops.release_portrait(v)
	var tail = null
	if soft and song.is_inside_tree():
		song.touch("close")
		tail = song
	else:
		song.drop()
		song.queue_free()
	for stall in stalls:
		stall.drop()
	hall.drop()
	light.restore(v)
	hide()
	queue_free()
	return tail
