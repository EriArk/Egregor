# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Forward workshop. The ship owns input, card exchanges, repairs and the
## single machinery.animate clock. No menu, inventory or power model here.
const Parts := preload("bus_parts.gd")
const D := Parts.D
const F := Parts.F
const Plant := Parts.Plant
const Avionics := Parts.A
const Fleet := preload("../fleet.gd")
const Machinery := preload("../machinery.gd")
const IDS := Plant.PARTS
const UP := Vector3.UP
const REACH := .85
var root := Node3D.new()
var body := StaticBody3D.new()
var readers := {}
var panels := {}
var meters := {}
var switches: Array[Node3D] = []
var lamps: Array[MeshInstance3D] = []
var rotors: Array[Node3D] = []
var shutters: Array[Node3D] = []
var starters: Array[StandardMaterial3D] = []
var coils := {}
var circuits: Dictionary[String, StandardMaterial3D] = {}
var spill: Dictionary[String, OmniLight3D] = {}
var pips: MultiMesh
var _links := {}
var _saved := {}
var _host: WeakRef
var _profile := ""
var _retired := false
var _source := 0
var _fitted := {}
var _clock := Timer.new()


# The existing repair tool and the relay use panel-local coordinates.
# A scaled reference frame keeps its over-shoulder camera inside the aisle.
# The real face, readers and physics remain in unscaled metres.
class Port extends Marker3D:
	pass


func _init(room: Node3D, art: ShipInterior) -> void:
	root.name = "Distribution"
	root.position = Parts.ORIGIN
	body.name = "Cabinet"
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	root.add_child(body)
	_box(Vector3(-.711, 0., -.045), Vector3(.711, .352, .065))
	_box(Vector3(-.72, .352, -.42), Vector3(.72, 1.467, .041))
	_box(Vector3(-.68, .363, .041), Vector3(.68, .519, .088))
	_box(Vector3(-.68, .73, .041), Vector3(.68, .857, .115))
	var parts := Parts.new(art)
	parts.frame(root)
	pips = parts.pips(root)
	for id: String in IDS:
		var x: float = Parts.COLUMNS[id]
		var socket := Parts.Reader.new()
		parts.socket(root, Parts.MOUTH + Vector3.RIGHT * x, socket)
		socket.slot.name = id + "-reader"
		socket.slot.scale = Vector3.ONE * Parts.SCALE
		readers[id] = socket
		meters[id] = parts.meter(root, x)
		var panel := Port.new()
		panel.name = id
		panel.scale = Vector3(.17, .37, .4)
		panel.position = _anchor(id, false)
		root.add_child(panel)
		panels[id] = panel
		if id.ends_with("-drive"):
			rotors.append(parts.turbine(root, x, null if rotors.is_empty() else (rotors[0] as MeshInstance3D).mesh))
			shutters.append(parts.vent(root, x))
			var light := parts.lens(root, Vector3(x, 1.25, .004), Vector3(.174, .012, .021))
			var finish := art.material(Machinery.TEAL, true).duplicate() as StandardMaterial3D
			light.material_override = finish
			starters.append(finish)
		elif id.ends_with("-core"):
			var tint := F.ICE if id == Plant.SHIELD else Parts.VIOLET
			circuits[id] = art.material(tint, true).duplicate()
			coils[id] = parts.column(root, id, circuits[id])
			var glow := OmniLight3D.new()
			glow.position = Vector3(x, Parts.HUB.y, .065)
			glow.omni_range = .29
			glow.light_color = tint
			glow.light_cull_mask = F.CABIN_LAYER
			glow.layers = F.CABIN_LAYER
			glow.shadow_enabled = false
			root.add_child(glow)
			spill[id] = glow
	var key_mesh: Mesh
	for i in Avionics.MODULES.size():
		var key := parts.breaker(root, i, key_mesh)
		key_mesh = key.mesh
		switches.append(key)
		lamps.append(parts.lens(root, key.position + Vector3(0., .041, .023), Vector3(.045, .009, .013)))
	parts.finish()
	_links = {"art": art, "rotors": rotors, "shutters": shutters, "starters": starters,
		"drive_lamp": art.material(Machinery.TEAL, true).duplicate(), "switches": switches,
		"lamps": lamps, "coils": coils, "circuits": circuits, "spill": spill}
	_clock.wait_time = .1
	_clock.timeout.connect(_refresh)
	root.add_child(_clock)
	clear_state()
	room.add_child(root)


func _box(low: Vector3, high: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high - low
	collider.shape = box
	collider.position = (low + high) * .5
	body.add_child(collider)


static func _anchor(id: String, reader: bool) -> Vector3:
	return Vector3.RIGHT * Parts.COLUMNS[id] + (Parts.MOUTH if reader else Parts.HUB)


func _mounted() -> bool:
	return is_instance_valid(root) and root.is_inside_tree() and root.is_visible_in_tree() \
		and not root.is_queued_for_deletion() and root.global_basis.get_scale().is_equal_approx(Vector3.ONE) \
		and is_instance_valid(body) and body.collision_layer == F.WALK_LAYER


func _ready_here() -> bool:
	return not _retired and _mounted() and (not _host or (_source != 0 and _current(_host.get_ref())))


# Feet, yaw and pitch are room-local. The SDK gesture and prompt use world
# contacts. Both choices on a bay resolve to one DeviceSlots identity.
func target(id: String, reader := false) -> Vector3:
	if not panels.has(id) or not _ready_here():
		return Vector3.INF
	return readers[id].slot.global_position if reader else root.to_global(_anchor(id, false))


func approach(id: String, reader := false) -> Vector3:
	if not panels.has(id) or not _ready_here():
		return Vector3.INF
	# Keep both feet inside the centre aisle, even with the sling occupied.
	return Parts.ORIGIN + Vector3(_anchor(id, reader).x * .46, 0., .63)


func can_approach(id: String, reader := false) -> bool:
	var feet := approach(id, reader)
	if not feet.is_finite() or not D.safe_deck(root.get_parent_node_3d(), feet):
		return false
	var d := Parts.ORIGIN + _anchor(id, reader) - feet - UP * ShipWalker.AVATAR_EYE_HEIGHT
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, d.slide(UP).length())
	return pitch >= -.75 and pitch <= .45 and station(feet, yaw, pitch) == id \
		and at_reader(id, feet, yaw, pitch) == reader


func at_reader(id: String, feet: Vector3, yaw: float, pitch: float) -> bool:
	if not panels.has(id):
		return false
	var ship = _host.get_ref() if _host else null
	return _pick(feet, yaw, pitch, ship.module_hold if ship else "", true) == id


func station(feet: Vector3, yaw: float, pitch: float, holding: String = "") -> String:
	return _pick(feet, yaw, pitch, holding, false)


func _pick(feet: Vector3, yaw: float, pitch: float, holding: String, reader_only: bool) -> String:
	if not feet.is_finite() or not is_finite(yaw) or not is_finite(pitch) \
			or feet.y < D.LOWER - .002 or feet.y >= D.LOWER + .045 \
			or feet.z < Parts.ORIGIN.z + .36 or feet.z > Parts.ORIGIN.z + Parts.HUB.z + REACH \
			or absf(feet.x) > .51 or cos(yaw) < .7 or absf(pitch) > 1.1 \
			or not _ready_here() or not D.supports(Vector3(feet.x, D.LOWER, feet.z), .25):
		return ""
	var eye := feet - Parts.ORIGIN + UP * ShipWalker.AVATAR_EYE_HEIGHT
	var look := Basis.from_euler(Vector3(pitch, yaw, 0.)) * Vector3.FORWARD
	# Project onto the two actual faces instead of picking by distance to
	# the walker. A blank seam cannot begin a hold. Only the same throat
	# gets a small allowance while held, never its upper repair contact.
	var socket := eye + look * ((Parts.MOUTH.z - eye.z) / look.z)
	var pad := .016 if not holding.is_empty() else 0.
	var reader := absf(socket.y - Parts.MOUTH.y) <= .068 + pad
	if not reader and (reader_only or not holding.is_empty()):
		return ""
	var point := socket if reader else eye + look * ((Parts.HUB.z - eye.z) / look.z)
	if not reader and absf(point.y - Parts.HUB.y) > .153:
		return ""
	for id: String in IDS:
		if not holding.is_empty() and holding != id:
			continue
		var contact := _anchor(id, reader)
		var half := .104 + pad if reader else (.156 if id == Plant.BUS else .124)
		if absf(point.x - contact.x) > half:
			continue
		if (contact - eye).slide(UP).length() > REACH:
			return ""
		if _host:
			var ship = _host.get_ref()
			if ship.outside or ship.studio.readers.get(id) != readers[id] or _saved.machine.panels.get(id) != panels[id] \
					or (not reader and not ship.flight.avionics.world.devices.online(id)):
				return ""
		elif not reader and _source != 0 and not _fitted[id]:
			return ""
		var ray := PhysicsRayQueryParameters3D.create(root.to_global(eye), root.to_global(contact), 3)
		ray.hit_from_inside = true
		var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
		return id if hit.get("collider") == body else ""
	return ""


func clear_state() -> void:
	if not is_instance_valid(root):
		return
	_source = 0
	_fitted.clear()
	for id: String in IDS:
		readers[id].sync(false)
		readers[id].led.hide()
		meters[id].text = ""
	for i in switches.size():
		switches[i].rotation.x = 0.
		lamps[i].hide()
	for i in pips.instance_count:
		pips.set_instance_color(i, Parts.DARK)
	for finish in starters:
		finish.albedo_color = Parts.DARK
		finish.emission_energy_multiplier = 0.
	for id: String in coils:
		_glow(id, 0.)


func _glow(id: String, gain: float) -> void:
	var winding := circuits[id]
	winding.albedo_color = Machinery.STEEL.lerp(winding.emission, minf(1., gain)) if gain > 0. else Parts.BLACK
	winding.emission_energy_multiplier = gain
	spill[id].light_energy = gain * .78


static func _reading(a: Avionics, id: String) -> String:
	match id:
		Plant.BUS:
			return "%d/%.1f MW" % [a.reactor_draw(), a.REACTOR_MW * a.plant.factor(id)]
		Plant.SHIELD:
			return "Q %d/%d" % [floori(a.shield), floori(a.shield_capacity())]
		Plant.SHIFT:
			if a.transit > 0.:
				return "TRANSIT"
			if a.charge > 0.:
				return "Q %d%%" % floori(100. * a.charge / a.SHIFT_CHARGE_SECONDS)
			return "RATE %d%%" % roundi(100. * a.power_rate() * a.plant.factor(id))
	return "OUT %d%%" % roundi(100. * a.motor_output(id))


func sync_state(a: Avionics) -> void:
	if not is_instance_valid(root):
		return
	var ship = _host.get_ref() if _host else null
	if not a or not a.world or not a.world.devices or (_host and (not _current(ship) or a != ship.flight.avionics)):
		clear_state()
		return
	var slots := a.world.devices
	if _source != slots.get_instance_id():
		clear_state()
		_source = slots.get_instance_id()
	var bus := slots.online(Plant.BUS)
	var supply := a.supply()
	for i in switches.size():
		switches[i].rotation.x = .42 if a.enabled[i] else -.42
		lamps[i].visible = bus
		lamps[i].material_override = _links.art.material(Machinery.TEAL if a.enabled[i] else Machinery.RED, true)
	for i in a.pips.size():
		for j in 4:
			pips.set_instance_color(i * 4 + j, Parts.PIP[i] if bus and j < a.pips[i] else Parts.DARK)
	for i in Parts.KITS.size():
		var installed: bool = Parts.KITS[i] in a.installed
		pips.set_instance_color(12 + i, F.HONEY if installed else Parts.DARK)
	for id: String in IDS:
		var fitted := slots.online(id)
		var changed: bool = _fitted.get(id) != fitted
		_fitted[id] = fitted
		var socket: Parts.Reader = readers[id]
		if socket.board.visible != fitted or not socket.led.visible:
			socket.sync(fitted)
			socket.led.show()
		var fault := slots.fault(a, id)
		var hp: float = a.plant.health[id]
		var bypass := a.plant.bypass == id
		var off: bool = slots.BREAKERS.has(id) and not a.enabled[slots.BREAKERS[id]]
		var line := "HP %d%%" % floori(hp)
		if off:
			line += " OFF"
		elif bypass:
			line += " BYP"
		var label: Label3D = meters[id]
		var value := _reading(a, id) if fault.is_empty() else fault
		if fault == "OFF":
			value = "KEY " + Parts.KEYS[slots.BREAKERS[id]]
		var message := line + "\n" + value
		if label.text != message:
			label.text = message
		label.modulate = Color("ff8869") if hp < Plant.FIELD_LIMIT else F.HONEY if hp < 100. \
			or not fault.is_empty() or bypass or supply < 1. else F.ICE
		if coils.has(id):
			var gain := supply * a.plant.factor(id) if fault.is_empty() else 0.
			var charge := clampf(a.charge / a.SHIFT_CHARGE_SECONDS, 0., 1.)
			_glow(id, gain * (1.12 if id == Plant.SHIELD else .84 + charge * 1.3))
		elif id.ends_with("-drive"):
			var finish := starters[0 if id == Plant.PORT else 1]
			if not _host or finish.emission_energy_multiplier == 0. or changed:
				finish.emission = Machinery.TEAL if fault.is_empty() else Machinery.RED if off else Machinery.GOLD
				finish.albedo_color = finish.emission
				finish.emission_energy_multiplier = .24 if fault.is_empty() else 0.


# The clock only samples telemetry. The existing machinery drives the
# shafts, their run-down, shutters and pickups, including positional sound.
func _refresh() -> void:
	var ship = _host.get_ref() if _host else null
	if not _current(ship):
		if _source != 0:
			clear_state()
	elif root.is_visible_in_tree() and not ship.outside and not ship.paused and not ship.suspended_for_focus:
		sync_state(ship.flight.avionics)


static func _local(ship) -> bool:
	return is_instance_valid(ship) and ship.store.model == Fleet.INDUSTRIAL and not ship.crew.bridge.guest \
		and not ship.profile.is_empty() and ship.store.owner == ship.profile


func _current(ship) -> bool:
	return _local(ship) and ship.profile == _profile and ship.studio.machines == _saved.machine \
		and ship.flight.avionics and ship.flight.avionics.world and ship.flight.avionics.world.devices \
		and (_source == 0 or ship.flight.avionics.world.devices.get_instance_id() == _source)


func attach(ship) -> bool:
	if _host or not _local(ship) or not _mounted() or ship.module_hold != "" \
			or ship.computer.access.device != "" or not ship.flight.avionics or not ship.flight.avionics.world \
			or not ship.flight.avionics.world.devices or not root.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, Parts.ORIGIN)):
		return false
	var machine: Machinery = ship.studio.machines
	var sockets: Dictionary = ship.studio.readers
	for id: String in IDS:
		if machine.panels.get(id) is Port or sockets.get(id) == readers[id]:
			return false
	_saved = {"machine": machine, "sockets": {}, "panels": {}, "links": {}}
	for id: String in IDS:
		if sockets.has(id):
			_saved.sockets[id] = sockets[id]
		if machine.panels.has(id):
			_saved.panels[id] = machine.panels[id]
		sockets[id] = readers[id]
		machine.panels[id] = panels[id]
		# Register the existing tool's contact, including its authored offset.
		var panel: Port = panels[id]
		panel.position += _anchor(id, false) - root.to_local(machine.repair_socket(id))
	for key: String in _links:
		_saved.links[key] = machine.get(key)
		machine.set(key, _links[key])
	_host = weakref(ship)
	_profile = ship.profile
	_retired = false
	clear_state()
	sync_state(ship.flight.avionics)
	_clock.start()
	return true


# Preflight the whole swap before releasing even one reader. On a hull
# change the profile may already differ. Never copy the new ship's state.
func can_detach() -> bool:
	var ship = _host.get_ref() if _host else null
	if not ship or ship.module_hold != "" or ship.computer.access.device != "" \
			or ship.studio.machines != _saved.machine or not is_instance_valid(root):
		return false
	for id: String in IDS:
		if ship.studio.readers.get(id) != readers[id] or _saved.machine.panels.get(id) != panels[id]:
			return false
	for key: String in _links:
		if not is_same(_saved.machine.get(key), _links[key]):
			return false
	return true


func detach() -> bool:
	if not can_detach():
		return false
	_clock.stop()
	var ship = _host.get_ref()
	for id: String in IDS:
		ship.studio.readers.erase(id)
		_saved.machine.panels.erase(id)
	ship.studio.readers.merge(_saved.sockets)
	_saved.machine.panels.merge(_saved.panels)
	for key: String in _links:
		_saved.machine.set(key, _saved.links[key])
	_host = null
	_profile = ""
	_retired = true
	_saved.clear()
	clear_state()
	return true
