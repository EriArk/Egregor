# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Aft bridge desk. Home retains both actions, input, hold confirmation,
## DeckAccess and module ownership. This adapter only moves the view.
const Parts := preload("comms_parts.gd")
const D := Parts.D
const F := Parts.F
const Fleet := preload("../fleet.gd")
const Avionics := preload("../ship_avionics.gd")
const Indicator := preload("../radio_indicator.gd")
const COMPUTER := "computer"
const RECEIVER := "radio-scanner"
const IDS := [COMPUTER, RECEIVER]
const UP := Vector3.UP
const REACH := .70
const SAMPLE := .10
# The captain turns at one spot for both screens, clear of the lift call
# circle and the foot of the bunk. +X on the desk is port in the hull.
const STAND := Vector3(Parts.ORIGIN.x, D.UPPER, -2.510)

var root: Node3D
var body: StaticBody3D
var readers := {}
var pads := {}
var cpu: Label3D
var rx: Label3D
var cells: MultiMesh
var broadcast_mount: Marker3D
var _rim: Marker3D
var _light: Indicator
var _previous := {}
var _host: WeakRef
var _profile := ""
var _source := 0
var _studio_time := 0.
var _clock: Timer
var _elapsed := 0.


func _init(room: Node3D, art: ShipInterior) -> void:
	if not is_instance_valid(room) or not art or room.has_node("CaptainDesk"):
		push_error("Expected a free C6 desk and its bridge builder")
		return
	root = Node3D.new()
	root.name = "CaptainDesk"
	root.transform = Transform3D(Basis(UP, PI), Parts.ORIGIN)
	body = StaticBody3D.new()
	body.name = "Casting"
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	root.add_child(body)
	# Foot, socket guards (including the complete PCB stroke), palm rest,
	# and raised glass. The backs clear the raised aft glazing bead.
	_box(Vector3(-.443, .521, .001), Vector3(.443, .723, .173))
	_box(Vector3(-.443, .723, .001), Vector3(.443, .909, .303))
	_box(Vector3(-.443, .909, .04), Vector3(.443, 1.004, .253))
	_box(Vector3(-.443, 1.004, .04), Vector3(.443, 1.248, .225))
	var parts := Parts.new(art)
	parts.frame(body)
	cells = parts.cells(root)
	cpu = parts.readout(root, -Parts.COLUMN_X, 1.163)
	rx = parts.readout(root, Parts.COLUMN_X, Parts.LIGHT.y)
	for id: String in IDS:
		var offset := Vector3.RIGHT * (-Parts.COLUMN_X if id == COMPUTER else Parts.COLUMN_X)
		var pad := Marker3D.new()
		pad.name = id
		pad.position = Parts.TOUCH + offset
		root.add_child(pad)
		pads[id] = pad
		var reader := Parts.Reader.new()
		parts.socket(root, Parts.MOUTH + offset, reader)
		reader.slot.name = id + "-reader"
		reader.slot.scale = Vector3.ONE * Parts.SCALE
		readers[id] = reader
	parts.finish()
	_rim = Marker3D.new()
	_rim.name = "ReceiverRim"
	_rim.position = Parts.LIGHT
	_rim.scale = Vector3.ONE * Parts.LIGHT_SCALE
	root.add_child(_rim)
	broadcast_mount = Marker3D.new()
	broadcast_mount.name = "BlankingPlate"
	broadcast_mount.position = Parts.COVER
	root.add_child(broadcast_mount)
	_clock = Timer.new()
	_clock.wait_time = SAMPLE
	_clock.timeout.connect(_refresh)
	root.add_child(_clock)
	clear_state()
	room.add_child(root)


func _box(low: Vector3, high: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = high - low
	var box := CollisionShape3D.new()
	box.shape = shape
	box.position = (low + high) * .5
	body.add_child(box)


static func _local(ship) -> bool:
	return is_instance_valid(ship) and ship.store.model == Fleet.INDUSTRIAL and not ship.crew.bridge.guest \
		and ship.profile != "" and ship.store.owner == ship.profile and ship.flight.avionics != null \
		and ship.flight.avionics.world != null and ship.flight.avionics.world.devices != null \
		and ship.flight.avionics.world.calls != null


static func _idle(ship) -> bool:
	return ship.module_hold == "" and ship.pressing == "" and ship.computer.access.device == ""


func _mounted() -> bool:
	return is_instance_valid(root) and root.is_inside_tree() and not root.is_queued_for_deletion() \
		and root.global_transform.is_equal_approx(Transform3D(Basis(UP, PI), Parts.ORIGIN)) \
		and is_instance_valid(body) and body.get_parent() == root and body.collision_layer == F.WALK_LAYER


# Park the saucer first. Keep the actual lamp, its two labels and the
# ReturnFlight speaker together. No new receiver, tuner or audio owner.
func attach(ship) -> bool:
	if _host or not _mounted() or not _local(ship) or not _idle(ship) \
			or not is_instance_valid(ship.cabin) or not ship.cabin.is_ancestor_of(root):
		return false
	var light := ship.studio.get("radio_light") as Indicator
	if not is_instance_valid(light) or light.is_inside_tree() or light.is_queued_for_deletion() \
			or not light.get_parent() or light.get_parent().is_queued_for_deletion() \
			or not is_same(light.flight, ship.flight) or light.labels.size() != 2 or light.bars.size() != 2:
		return false
	var sockets: Dictionary = ship.studio.readers
	for id: String in IDS:
		var old: Parts.Reader = sockets.get(id)
		if old and (old == readers[id] or (is_instance_valid(old.slot) and old.slot.is_inside_tree())):
			return false
	_previous = {"studio": ship.studio, "registry": sockets, "sockets": {}, "parent": light.get_parent(),
		"pose": light.transform, "index": light.get_index(), "visible": light.visible, "faces": {}}
	for id: String in IDS:
		if sockets.has(id):
			_previous.sockets[id] = sockets[id]
		sockets[id] = readers[id]
	for face: GeometryInstance3D in light.find_children("*", "GeometryInstance3D", true, false):
		_previous.faces[face] = [face.layers, face.cast_shadow]
		face.layers = F.CABIN_LAYER
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = light
	_light.transform = Transform3D.IDENTITY
	_light.reparent(_rim, false)
	_light.visibility_changed.connect(_cover)
	_profile = ship.profile
	_host = weakref(ship)
	_studio_time = _time()
	_elapsed = _studio_time
	sync_view()
	sync()
	_clock.start()
	return true


# Check both readers and the light before changing any binding. During
# teardown the profile and hull may already have changed.
func _bound(ship) -> bool:
	if not is_instance_valid(ship) or _previous.is_empty() or not is_same(ship.studio, _previous.studio) \
			or not is_same(ship.studio.readers, _previous.registry) or not is_instance_valid(root) \
			or not is_instance_valid(_light) or _light.get_parent() != _rim or _light.is_queued_for_deletion() \
			or ship.studio.radio_light != _light or not is_instance_valid(_previous.parent) \
			or _previous.parent.is_queued_for_deletion():
		return false
	for id: String in IDS:
		if ship.studio.readers.get(id) != readers[id] or not is_instance_valid(readers[id].slot) \
				or readers[id].slot.get_parent() != root:
			return false
	return true


func can_detach() -> bool:
	var ship = _host.get_ref() if _host else null
	return _bound(ship) and _idle(ship)


func detach() -> bool:
	if not can_detach():
		return false
	_clock.stop()
	clear_state()
	var sockets: Dictionary = _previous.studio.readers
	for id: String in IDS:
		sockets.erase(id)
	sockets.merge(_previous.sockets)
	var parent: Node = _previous.parent
	_light.visibility_changed.disconnect(_cover)
	_light.reparent(parent, false)
	parent.move_child(_light, mini(_previous.index, parent.get_child_count() - 1))
	_light.transform = _previous.pose
	_light.visible = _previous.visible
	_light.cooldown = 0.
	for face: GeometryInstance3D in _previous.faces:
		if is_instance_valid(face):
			face.layers = _previous.faces[face][0]
			face.cast_shadow = _previous.faces[face][1]
	_previous.clear()
	_light = null
	_host = null
	_profile = ""
	return true


func _current(ship) -> bool:
	return _local(ship) and ship.profile == _profile and _bound(ship) and is_same(_light.flight, ship.flight) \
		and _mounted() and is_instance_valid(ship.cabin) and ship.cabin.is_ancestor_of(root)


func sync_view() -> void:
	var ship = _host.get_ref() if _host else null
	if _bound(ship):
		root.visible = not ship.outside


func _cover() -> void:
	rx.visible = not _light.visible


func clear_state() -> void:
	_source = 0
	if not is_instance_valid(root):
		return
	_rim.hide()
	cpu.text = ""
	rx.text = ""
	for id: String in IDS:
		var reader: Parts.Reader = readers[id]
		if is_instance_valid(reader.board) and is_instance_valid(reader.led):
			reader.sync(false)
			reader.led.hide()
	for i in cells.instance_count:
		cells.set_instance_color(i, Parts.DARK)


func _time() -> float:
	var stamp: Variant = _previous.studio.get("time")
	return float(stamp) if stamp != null else 0.


func _refresh() -> void:
	var ship = _host.get_ref() if _host else null
	if not _current(ship):
		if _source != 0:
			clear_state()
	elif root.is_visible_in_tree() and not ship.outside and not ship.paused and not ship.suspended_for_focus:
		# A running print head can already tick the lamp via Studio.animate.
		# Only supply the idle clock when that animation is asleep.
		var now := _time()
		var idle := now == _studio_time
		_studio_time = now
		_elapsed = _elapsed + SAMPLE if idle else now
		_show(ship.flight.avionics, idle)


func sync() -> bool:
	var ship = _host.get_ref() if _host else null
	if not _current(ship):
		clear_state()
		return false
	_show(ship.flight.avionics)
	return true


static func _line(label: Label3D, caption: String, ink: Color) -> void:
	if label.text != caption:
		label.text = caption
	label.modulate = ink


# Like Studio.sync_devices, a missing board only blanks its own glass.
# The two breaker witnesses are distinct from the receiver's ability to
# hear a carrier. RadioIndicator owns RX, drift, pause, retry, inbox and echo.
func _show(a: Avionics, tick := true) -> void:
	var slots := a.world.devices
	if _source != slots.get_instance_id():
		clear_state()
		_source = slots.get_instance_id()
		tick = true
	for id: String in IDS:
		var reader: Parts.Reader = readers[id]
		var fitted := slots.online(id)
		if not reader.led.visible or reader.board.visible != fitted:
			reader.sync(fitted)
			reader.led.show()
	var computer := slots.online(COMPUTER)
	var radio := slots.online(RECEIVER)
	for i in 3:
		for j in 4:
			cells.set_instance_color(i * 4 + j, Parts.TINT[i] if computer and j < a.pips[i] else Parts.DARK)
	for i in 2:
		var enabled: bool = a.enabled[i + 2]
		cells.set_instance_transform(12 + i, Parts.switch_pose(i, radio and enabled))
		cells.set_instance_color(12 + i, (F.ICE if enabled else F.HONEY) if radio else Parts.DARK)
	_line(cpu, "HULL  %d%%" % floori(a.hull) if computer else "NO MOD", F.ICE if computer else F.HONEY)
	if tick:
		_light.tick(SAMPLE, _elapsed)
	_rim.show()
	var status := "STBY"
	if not radio:
		status = "NO MOD"
	elif not a.enabled[2]:
		status = "SNS OFF"
	elif a.transit > 0.:
		status = "TRANSIT"
	elif not a.enabled[3]:
		status = "COM OFF"
	_line(rx, status, F.ICE if status == "STBY" else F.HONEY)
	_cover()


func _available() -> bool:
	if not _host or _source == 0 or not is_instance_valid(root) or not root.is_visible_in_tree():
		return false
	var ship = _host.get_ref()
	return _current(ship) and not ship.outside and _source == ship.flight.avionics.world.devices.get_instance_id()


func target(id: String, reader := false) -> Vector3:
	if id not in IDS or not _available():
		return Vector3.INF
	var point: Node3D = readers[id].slot if reader else pads[id]
	return point.global_position if point.is_visible_in_tree() else Vector3.INF


func approach(id: String, reader := false) -> Vector3:
	return STAND if target(id, reader).is_finite() else Vector3.INF


# Keep the selected camera axis even when a physical page suspends
# walking. The obstruction check always starts at the avatar's eyes.
func aim_height() -> float:
	var ship = _host.get_ref() if _host else null
	if is_instance_valid(ship) and is_instance_valid(ship.walker):
		var w: ShipWalker = ship.walker
		if not w.sight.enabled and is_instance_valid(w.pivot):
			return w.pivot.position.y
	return ShipWalker.AVATAR_EYE_HEIGHT


func pitch_to(id: String, reader := false) -> float:
	var point := target(id, reader)
	if not point.is_finite():
		return 0.
	var delta := point - STAND - UP * aim_height()
	return atan2(delta.y, delta.slide(UP).length())


func can_approach(id: String, reader := false) -> bool:
	var feet := approach(id, reader)
	if not feet.is_finite() or not D.safe_deck(root.get_parent_node_3d(), feet):
		return false
	var d := target(id, reader) - feet
	var yaw := atan2(-d.x, -d.z)
	var pitch := pitch_to(id, reader)
	return pitch >= -.75 and pitch <= .45 and station(feet, yaw, pitch) == id \
		and at_reader(id, feet, yaw, pitch) == reader


func station(feet: Vector3, yaw: float, pitch: float, holding := "") -> String:
	return _pick(feet, yaw, pitch, holding, false)


func at_reader(id: String, feet: Vector3, yaw: float, pitch: float) -> bool:
	if id not in IDS:
		return false
	var ship = _host.get_ref() if _host else null
	return _pick(feet, yaw, pitch, ship.module_hold if ship else "", true) == id


# Revalidate the same surface on release, even while walking input is
# suspended by a physical page. The seam and the space below the pads
# must not arm a removal. The extra 16 mm belongs only to an existing hold.
func _pick(feet: Vector3, yaw: float, pitch: float, holding: String, reader_only: bool) -> String:
	if not feet.is_finite() or not is_finite(yaw) or not is_finite(pitch) \
			or feet.y < D.UPPER - .002 or feet.y >= D.UPPER + .045 or cos(yaw) >= -.5 \
			or absf(pitch) > 1.1 or not _available() or not D.supports(Vector3(feet.x, D.UPPER, feet.z)):
		return ""
	var eye := root.transform.affine_inverse() * (feet + UP * ShipWalker.AVATAR_EYE_HEIGHT)
	if eye.z < .54 or eye.z > Parts.TOUCH.z + REACH:
		return ""
	var aim := (Basis.from_euler(Vector3(pitch, yaw, 0.)) * Vector3.FORWARD) * root.basis
	var view := eye + UP * (aim_height() - ShipWalker.AVATAR_EYE_HEIGHT)
	var slot := view + aim * ((Parts.MOUTH.z - view.z) / aim.z)
	var pad := view + aim * ((Parts.TOUCH.z - view.z) / aim.z)
	var glass := view + aim * ((Parts.GLASS.z - view.z) / aim.z)
	var slack := .016 if not holding.is_empty() else 0.
	for id: String in IDS:
		if not holding.is_empty() and holding != id:
			continue
		var x: float = pads[id].position.x
		var reader := pad.y < Parts.TOUCH.y - .046 and absf(slot.y - Parts.MOUTH.y) <= .045 + slack \
			and absf(slot.x - x) <= .105 + slack
		if not reader:
			if reader_only or not holding.is_empty():
				continue
			var key := absf(pad.x - x) < .164 and absf(pad.y - Parts.TOUCH.y) <= .046
			var display := absf(glass.x - x) < .167 and absf(glass.y - Parts.GLASS.y) <= .105
			if not key and not display:
				continue
		var point := target(id, reader)
		if not point.is_finite() or (point - feet).slide(UP).length() > REACH:
			return ""
		var ray := PhysicsRayQueryParameters3D.create(root.to_global(eye), point, 3)
		ray.hit_from_inside = true
		var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
		return id if hit.get("collider") == body else ""
	return ""
