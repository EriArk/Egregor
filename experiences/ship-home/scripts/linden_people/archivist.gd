# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The passenger's ordinary rig, off the ferry. No independent clock or payroll.
const Shift = preload("shift.gd")
const Resident = preload("../port_resident.gd")
const Aboard = preload("../conversations/aboard.gd")
const ACTION := "linden_archivist"

var identity: String
var title: String
var _home: int
var _until: int
var _citizen: Resident.Citizen
var _file: Node3D
var _attention := preload("../conversations/portrait.gd").Attention.new()
var _clock := -1.
var _delay := 0.
var _next := -1.


func dress(w, row: Dictionary) -> void:
	var person := Shift.Exchange.member(row)
	identity = person.id
	title = Shift.Exchange.role(w, row.dest)
	_home = row.home
	_until = row.until
	set_meta("traveller", identity)
	set_meta("name", title)
	Resident.dress(self, person.model, person.uniform, Resident.PASSENGER_HEIGHT, identity, "", true)
	_citizen = get_node("Chubrik") as Resident.Citizen


func matches(row: Dictionary) -> bool:
	return not row.is_empty() and row.home == _home and row.until == _until


func work(art: ShipInterior) -> void:
	# The carry clips place both hands relative to Chest. This reading copy
	# stays with the rig. It is never a consignment or a warehouse withdrawal.
	var socket := BoneAttachment3D.new()
	_citizen.rig.add_child(socket)
	socket.bone_name = "Chest"
	_file = Node3D.new()
	socket.add_child(_file)
	_file.position = Vector3(0., -.063, .199)
	_file.rotation.x = -.18
	var cloth := Color("bd5542")
	art.box(_file, Vector3.ZERO, Vector3(.305, .043, .174), art.PAPER)
	for side in [-1, 1]:
		art.box(_file, Vector3(0., side * .025, 0.), Vector3(.322, .009, .187), cloth)
	art.box(_file, Vector3(0., 0., .092), Vector3(.322, .058, .011), cloth)
	art.box(_file, Vector3(-.066, 0., .099), Vector3(.102, .032, .005), art.BRASS)
	_file.hide()


func _play(clip: String, elapsed := 0.) -> void:
	var player := _citizen.player
	if player.assigned_animation == clip:
		return
	player.play(clip, .14)
	if clip == "PickUp":
		player.seek(elapsed, true)


func step(clock: float, foot: Vector3) -> void:
	if _attention.busy():
		_delay += maxf(0., clock - _clock)
		_clock = clock
		_next = clock
		return
	if clock >= _clock and clock < _next:
		return
	if clock < _clock:
		_delay = 0.
	var start := _until - Shift.Exchange.Service.SHIFT
	var t := fposmod(clock - start - _delay, Shift.PERIOD)
	var target := Shift.position_at(t)
	# The west aisle is walkable. Give way without changing the end of the shift.
	if clock > _clock and clock - _clock < .5 and target.distance_squared_to(foot) < .68 * .68 \
			and (target - position).dot(foot - position) > 0.:
		_delay += clock - _clock
		_clock = clock
		_play("Idle_Carry" if _file.visible else "Idle")
		return
	position = target
	rotation.y = Shift.facing(t)
	if _clock < 0. or absf(clock - _clock) > .5:
		reset_physics_interpolation()
	_clock = clock
	_file.visible = t >= 2.55 and t < 16.85
	var lifting := t >= 1.7 and t < 3.4
	var shelving := t >= 16. and t < 17.7
	var walking := (t >= 4.5 and t < 7.7) or (t >= 12.7 and t < 15.9)
	if lifting or shelving:
		_play("PickUp", t - (1.7 if lifting else 16.))
	elif walking:
		_play("Walk_Carry")
	else:
		_play("Idle_Carry" if _file.visible else "Idle")
	# Let the animation player breathe on its own between movements.
	_next = clock
	if t < 1.7:
		_next += 1.7 - t
	elif t >= 8.7 and t < 11.6:
		_next += 11.6 - t
	elif t >= 17.7:
		_next += Shift.PERIOD - t


func syllable(_strength: float, seconds: float) -> void:
	_citizen.speak(seconds + .13)


func rest(_seconds := 0.) -> void:
	_citizen.talking = 0.


func holding_chat(hold: bool) -> void:
	if hold:
		_play("Idle_Carry" if _file and _file.visible else "Idle")
	else:
		_attention.release(self)


func face_captain(point: Vector3) -> void:
	_attention.face(self, get_parent_node_3d().to_local(point))


func _here(h) -> bool:
	return h.outside and h.passage_site() == Shift.ARCHIVE and is_visible_in_tree() \
			and matches(Shift.at(h.flight.avionics.world, Shift.ARCHIVE))


func chat(h) -> void:
	if h.speech.visible or not _here(h):
		return
	var w = h.flight.avionics.world
	var pages: Array
	if w.transit.present(Shift.ARCHIVE).paid:
		pages = [tr_line("I always look in the margins first. See that little sketch of the coast?"),
				tr_line("Even if the numbers wash off in the rain, I can still find the bay.")]
	else:
		pages = [tr_line("While I wait for work, I trace the way home with my finger."),
				tr_line("Right where I change ferries, there’s a fold in the timetable.")]
	h.walker.acknowledge(global_position + Vector3.UP)
	h.speech.begin(identity, Aboard.member(title), pages, self, {"alive": _here.bind(h), "mood": "quiet"})


static func tr_line(words: String) -> String:
	return Aboard.L.t(words, "linden-people")
