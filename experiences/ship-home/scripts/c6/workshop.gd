# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One port-side enclosure, two existing actions. Home still owns the
## gesture, reader hold, Fabricator, inventory, confirmation and return.
const Parts := preload("workshop_parts.gd")
const D := preload("decks.gd")
const F := preload("frames.gd")
const Fleet := preload("../fleet.gd")
const Machinery := preload("../machinery.gd")
const IDS := ["workbench", "refinery"] # Machinery.fabrication order
const Y := Vector3.UP
const REACH := .85
const STAND := .716 # Both sight lines can reach the lower socket within the chase pitch limit.
var root: Node3D
var body: StaticBody3D
var printer: Node3D
var refinery: Node3D
var toolhead: Node3D
var beam: MeshInstance3D
var drum: MeshInstance3D
var readers := {}
var lines: Array[Label3D] = []
var _host: WeakRef
var _profile := ""
var _source := 0
var _saved := {}


func _init(room: Node3D, art: ShipInterior) -> void:
	# Workshop is already the name of the lower deck's structural body.
	if not is_instance_valid(room) or not art or room.has_node("Fabrication"):
		push_error("Expected an unoccupied C6 fabrication bay")
		return
	root = Node3D.new()
	root.name = "Fabrication"
	root.transform = D.mount("stove")
	body = StaticBody3D.new()
	body.name = "Housing"
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	root.add_child(body)
	# One uninterrupted face protects both complete strokes. No lips,
	# handles or individual reader shapes for the capsule to snag on.
	var guard := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Parts.WIDTH, Parts.HEIGHT, Parts.DEPTH)
	guard.shape = box
	guard.position = Vector3(0., Parts.HEIGHT, Parts.DEPTH) * .5
	body.add_child(guard)
	var parts := Parts.new(art)
	parts.casing(body)
	printer = _unit("Fabricator", Parts.SLIDE)
	# Preserve ship_spatial's local .72 m drum and 1.42 m carriage pickups.
	refinery = _unit("Refinery", Parts.DRUM - Y * .72)
	toolhead = parts.carriage(printer)
	beam = toolhead.get_node("ScanBeam") as MeshInstance3D
	drum = parts.rotor(refinery)
	drum.position = Y * .72
	for id: String in IDS:
		var unit := printer if id == IDS[0] else refinery
		var socket := Parts.Reader.new()
		parts.socket(unit, _anchor(id, true) - unit.position, socket)
		socket.slot.rotation.x = Parts.TILT
		socket.slot.scale = Vector3.ONE * Parts.SCALE
		readers[id] = socket
		lines.append(parts.display(unit, _anchor(id, false) - unit.position))
	parts.finish()
	clear_state()
	room.add_child(root)


func _unit(title: String, at: Vector3) -> Node3D:
	var unit := Node3D.new()
	unit.name = title
	unit.position = at
	root.add_child(unit)
	return unit


static func _anchor(id: String, reader: bool) -> Vector3:
	var x := Parts.CENTRE if id == IDS[0] else -Parts.CENTRE
	return Vector3.RIGHT * x + (Parts.MOUTH if reader else Parts.PAD)


static func _local(ship) -> bool:
	return is_instance_valid(ship) and ship.store.model == Fleet.INDUSTRIAL and not ship.crew.bridge.guest \
		and not ship.profile.is_empty() and ship.profile == ship.store.owner and ship.flight.avionics \
		and ship.flight.avionics.world and ship.flight.avionics.world.devices


static func _idle(ship) -> bool:
	return ship.module_hold == "" and ship.pressing == "" and ship.computer.access.device == "" \
		and is_instance_valid(ship.fabricator) and not ship.fabricator.visible


func _mounted() -> bool:
	return is_instance_valid(root) and root.is_inside_tree() and not root.is_queued_for_deletion() \
		and root.global_transform.is_equal_approx(D.mount("stove")) and is_instance_valid(body) \
		and body.get_parent() == root and body.collision_layer == F.WALK_LAYER


# Fitout parks the original Studio out of tree. Preserve the exact old
# references, including absent vs null reader keys, for the reverse swap.
func attach(ship) -> bool:
	if _host or not _mounted() or not _local(ship) or not _idle(ship) \
			or not is_instance_valid(ship.cabin) or not ship.cabin.is_ancestor_of(root) \
			or not is_instance_valid(ship.studio) or ship.fabricator.ship != ship \
			or not is_instance_valid(ship.avatar_client) or ship.fabricator.workshop != ship.avatar_client:
		return false
	var studio = ship.studio
	var machine: Machinery = studio.machines
	for old: Node3D in [studio.printer, studio.refinery, studio.toolhead, machine.workshop_back]:
		if is_instance_valid(old) and old.is_inside_tree():
			return false
	var previous := {}
	for id: String in IDS:
		if studio.readers.has(id):
			var old_reader: Parts.Reader = studio.readers[id]
			if old_reader and (old_reader == readers[id] or (is_instance_valid(old_reader.slot) and old_reader.slot.is_inside_tree())):
				return false
			previous[id] = old_reader
	_saved = {"studio": studio, "machine": machine, "registry": studio.readers,
		"readers": previous, "printer": studio.printer,
		"refinery": studio.refinery, "toolhead": studio.toolhead, "scan": studio.scan,
		"back": machine.workshop_back, "lines": machine.fabrication,
		"print_display": machine.printer_display, "refine_display": machine.refinery_display}
	_host = weakref(ship)
	_profile = ship.profile
	studio.printer = printer
	studio.refinery = refinery
	studio.toolhead = toolhead
	studio.scan = 0.
	studio.readers.merge(readers, true)
	machine.workshop_back = root
	machine.printer_display = lines[0].get_parent_node_3d()
	machine.refinery_display = lines[1].get_parent_node_3d()
	machine.fabrication = lines
	sync()
	return true


func _bound(ship) -> bool:
	if not is_instance_valid(ship) or _saved.is_empty() or ship.studio != _saved.studio \
			or not is_instance_valid(ship.studio) or ship.studio.machines != _saved.machine \
			or not is_same(ship.studio.readers, _saved.registry) or not _mounted():
		return false
	var studio = ship.studio
	var m: Machinery = studio.machines
	if lines.size() != 2 or not is_same(m.fabrication, lines):
		return false
	for i in IDS.size():
		var id: String = IDS[i]
		var reader: Parts.Reader = readers[id]
		var unit := printer if i == 0 else refinery
		if studio.readers.get(id) != reader or not is_instance_valid(reader.slot) or reader.slot.get_parent() != unit \
				or not is_instance_valid(lines[i]) or not unit.is_ancestor_of(lines[i]):
			return false
	return studio.printer == printer and studio.refinery == refinery and studio.toolhead == toolhead \
		and m.workshop_back == root \
		and m.printer_display == lines[0].get_parent_node_3d() and m.refinery_display == lines[1].get_parent_node_3d()


func _current(ship) -> bool:
	if not _local(ship) or ship.profile != _profile or not _bound(ship) or not is_instance_valid(ship.fabricator) \
			or ship.fabricator.ship != ship or not is_instance_valid(ship.avatar_client) \
			or ship.fabricator.workshop != ship.avatar_client:
		return false
	var client = ship.avatar_client
	if not client.inventory.is_empty():
		return not ship.sample_player().is_empty()
	# A local offline session may legitimately have no SDK identity yet.
	return (client.profile_id == "" or client.profile_id == _profile) \
		and (client.inventory_profile == "" or client.inventory_profile == _profile)


func can_detach() -> bool:
	var ship = _host.get_ref() if _host else null
	return _bound(ship) and _idle(ship)


func detach() -> bool:
	if not can_detach():
		return false
	var studio = _saved.studio
	var machine: Machinery = _saved.machine
	for id: String in IDS:
		studio.readers.erase(id)
	studio.readers.merge(_saved.readers)
	studio.printer = _saved.printer
	studio.refinery = _saved.refinery
	studio.toolhead = _saved.toolhead
	studio.scan = _saved.scan
	machine.workshop_back = _saved.back
	machine.printer_display = _saved.print_display
	machine.refinery_display = _saved.refine_display
	machine.fabrication = _saved.lines
	# Never roll back the live queue to a pre-boarding snapshot.
	machine.update_in = 0.
	_host = null
	_profile = ""
	_saved.clear()
	clear_state()
	return true


func _park() -> void:
	toolhead.position.x = 0.
	beam.hide()


func clear_state() -> void:
	if _source != 0 and _host and _bound(_host.get_ref()):
		_saved.studio.scan = 0.
	_source = 0
	if not is_instance_valid(root):
		return
	_park()
	drum.rotation.z = 0.
	for id: String in IDS:
		var reader: Parts.Reader = readers[id]
		if is_instance_valid(reader.slot):
			reader.sync(false)
			reader.led.hide()
	for line in lines:
		if is_instance_valid(line):
			line.text = ""


func sync_view() -> void:
	var ship = _host.get_ref() if _host else null
	if _bound(ship):
		root.visible = not ship.outside
		if not _current(ship):
			clear_state()


# Replace Home's workshop_status call on C6, including the quick menu
# and periodic refresh. The same Machinery counters protect board removal.
func sync() -> bool:
	var ship = _host.get_ref() if _host else null
	if _bound(ship):
		root.visible = not ship.outside
	if not _current(ship):
		clear_state()
		return false
	var slots = ship.flight.avionics.world.devices
	if _source != slots.get_instance_id():
		clear_state()
		_source = slots.get_instance_id()
	for id: String in IDS:
		var reader: Parts.Reader = readers[id]
		var fitted: bool = slots.online(id)
		if not reader.led.visible or reader.board.visible != fitted:
			reader.sync(fitted)
			reader.led.show()
	ship.studio.machines.workshop_status(ship.fabricator)
	if not slots.online(IDS[0]):
		ship.studio.scan = 0.
		_park()
	elif not ship.studio.machines.printing and ship.studio.scan <= 0.:
		beam.hide()
	return true


func _available(ship) -> bool:
	return _source != 0 and _current(ship) and ship.flight.avionics.world.devices.get_instance_id() == _source \
		and not ship.outside and root.is_visible_in_tree()


# Call in place of Studio.animate, not alongside it. The stock clock drives
# the survey pass and print head. A ready order alone never turns the drum.
func animate(delta: float) -> void:
	var ship = _host.get_ref() if _host else null
	if not _available(ship):
		if _source != 0 and (not _current(ship) or ship.flight.avionics.world.devices.get_instance_id() != _source):
			clear_state()
		return
	if ship.paused or ship.suspended_for_focus or not is_finite(delta) or delta <= 0.:
		return
	var studio = ship.studio
	var m: Machinery = studio.machines
	if ship.fabricator.powered(false):
		if studio.scan > 0. or m.printing or beam.visible or toolhead.position.x != 0.:
			studio.animate(delta)
	else:
		_park()
	if m.running_jobs[1] > 0 and ship.fabricator.powered(true):
		drum.rotate_z(-delta * 2.4)


# Contacts are actual world markers. Approach points are feet in room space.
func target(id: String, reader := false) -> Vector3:
	if id not in IDS or not _host or not _available(_host.get_ref()):
		return Vector3.INF
	return readers[id].slot.global_position if reader else lines[IDS.find(id)].global_position


func approach(id: String, reader := false) -> Vector3:
	if id not in IDS or not _host or not _available(_host.get_ref()):
		return Vector3.INF
	return root.transform * Vector3(_anchor(id, reader).x, 0., STAND)


# The chase arm retracts along its own axis. Its pivot is higher than
# the unobstructed first-person eye. Keep the chosen mode through menus.
func aim_height() -> float:
	var ship = _host.get_ref() if _host else null
	if is_instance_valid(ship) and is_instance_valid(ship.walker):
		var walker: ShipWalker = ship.walker
		if not walker.sight.enabled and is_instance_valid(walker.pivot):
			return walker.pivot.position.y
	return ShipWalker.AVATAR_EYE_HEIGHT


func pitch_to(id: String, reader := false) -> float:
	if id not in IDS:
		return 0.
	var at := _anchor(id, reader)
	return atan2(at.y - aim_height(), STAND - at.z)


func can_approach(id: String, reader := false) -> bool:
	var feet := approach(id, reader)
	if not feet.is_finite() or not D.safe_deck(root.get_parent_node_3d(), feet):
		return false
	var look := -root.basis.z
	var yaw := atan2(-look.x, -look.z)
	var pitch := pitch_to(id, reader)
	return pitch >= -.75 and pitch <= .45 and station(feet, yaw, pitch) == id \
		and at_reader(id, feet, yaw, pitch) == reader


func station(feet: Vector3, yaw: float, pitch: float, holding := "") -> String:
	return _pick(feet, yaw, pitch, holding, false)


func at_reader(id: String, feet: Vector3, yaw: float, pitch: float) -> bool:
	var ship = _host.get_ref() if _host else null
	return id in IDS and ship != null and _pick(feet, yaw, pitch, ship.module_hold, true) == id


# Project the gaze onto the tilted socket and the working face separately.
# The centre web and the gap above each socket cannot start a board hold.
func _pick(feet: Vector3, yaw: float, pitch: float, holding: String, reader_only: bool) -> String:
	if not feet.is_finite() or not is_finite(yaw) or not is_finite(pitch) \
			or feet.y < D.LOWER - .002 or feet.y >= D.LOWER + .045 or absf(pitch) > 1.4 \
			or not _host or not _available(_host.get_ref()):
		return ""
	var eye := root.transform.affine_inverse() * feet + Y * ShipWalker.AVATAR_EYE_HEIGHT
	# Stop short of the last fitting's reach and the sorter's Z >= 2.98 zone.
	if eye.x < -.32 or eye.x > .227 or eye.z < Parts.DEPTH + .249 or eye.z > Parts.PAD.z + REACH \
			or not D.supports(Vector3(feet.x, D.LOWER, feet.z), .25):
		return ""
	var look := root.basis.inverse() * (Basis.from_euler(Vector3(pitch, yaw, 0.)) * Vector3.FORWARD)
	if look.z > -.6:
		return ""
	var view := eye + Y * (aim_height() - ShipWalker.AVATAR_EYE_HEIGHT)
	var face := view + look * ((Parts.PAD.z - view.z) / look.z)
	if absf(face.x) < .024:
		return ""
	var id: String = IDS[0] if face.x > 0. else IDS[1]
	if not holding.is_empty() and holding != id:
		return ""
	var mouth := _anchor(id, true)
	var tilt := Basis(Vector3.RIGHT, Parts.TILT)
	var incidence := look.dot(tilt.z)
	if incidence >= -.1:
		return ""
	var hit := view + look * ((mouth - view).dot(tilt.z) / incidence)
	var offset := tilt.inverse() * (hit - mouth)
	var pad := .014 if not holding.is_empty() else 0.
	var reader := face.y < .934 and absf(offset.x) <= .133 + pad and absf(offset.y) <= .045 + pad
	if not reader:
		if reader_only or not holding.is_empty() or absf(face.x - mouth.x) > .159 \
				or face.y < .942 or face.y > 1.25 or not _host.get_ref().fabricator.powered(id == IDS[1]):
			return ""
	var at := mouth if reader else _anchor(id, false)
	if (at - eye).slide(Y).length() > REACH:
		return ""
	var room := root.get_parent_node_3d()
	# A retracted camera cannot authorise reaching through a wall.
	var ray := PhysicsRayQueryParameters3D.create(root.to_global(eye), root.to_global(at), 3)
	ray.hit_from_inside = true
	var first := room.get_world_3d().direct_space_state.intersect_ray(ray)
	return id if first.get("collider") == body else ""
