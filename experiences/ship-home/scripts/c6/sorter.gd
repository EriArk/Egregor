# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One physical device. The six windows sample DriftHold; no pickups,
## capacity, transactions, input polling or second interaction protocol.
const D := preload("decks.gd")
const F := preload("frames.gd")
const Parts := preload("sorter_parts.gd")
const Fleet := preload("../fleet.gd")
const Avionics := preload("../ship_avionics.gd")
const ID := "sorter"
const Y := Vector3.UP
const CONTACT := Vector3(-.84, 1., 0.)
const REACH := .85
var root: Drive
var body: StaticBody3D
var reader := Parts.Reader.new()
var panel: Marker3D
var samples: Array[MeshInstance3D] = []
var lamps: MultiMesh
var powered := false
var _last := {}
var _valid := false
var _source := 0
var _fitted := false
var _feed := false
var _previous


# One event-driven clock for the coupled shaft and six independently guided
# heads. No idle processing. A second delta cannot restart a moving head or
# push it beyond its stops. Stopping the bus parks the heads immediately.
class Drive extends Node3D:
	var host: WeakRef
	var rotor: MeshInstance3D
	var probes: MultiMesh
	var remaining := 0.
	var scans: Array[float] = [0., 0., 0., 0., 0., 0.]

	func _ready() -> void:
		set_process(false)

	func _pose(i: int, time: float) -> void:
		var rise := smoothstep(0., .48, time) - smoothstep(.52, 1., time)
		var at := Parts.centre(i) + Parts.PROBE + Vector3.UP * (.336 * rise)
		probes.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))

	func park() -> void:
		for i in 6:
			scans[i] = 0.
			_pose(i, 0.)
		remaining = 0.
		set_process(false)

	func index_bins(changed: int) -> void:
		if not is_visible_in_tree():
			return
		for i in 6:
			if (changed & (1 << i)) != 0 and scans[i] <= 0.:
				scans[i] = Parts.CYCLE
		remaining = Parts.CYCLE
		set_process(true)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			park()
			return
		if host:
			var ship = host.get_ref()
			if not ship or ship.store.model != Fleet.INDUSTRIAL or ship.sorter != self:
				park()
				return
			if ship.paused or ship.suspended_for_focus:
				return
		var before := remaining
		remaining = maxf(0., remaining - delta)
		# Integrate an eased third-turn. Inactive shaft retains its angle.
		rotor.rotate_x(TAU / 3. * (smoothstep(0., Parts.CYCLE, before)
			- smoothstep(0., Parts.CYCLE, remaining)))
		for i in 6:
			if scans[i] > 0.:
				scans[i] = maxf(0., scans[i] - delta)
				_pose(i, 1. - scans[i] / Parts.CYCLE)
		if remaining <= 0.:
			set_process(false)


func _init(room: Node3D, art: ShipInterior) -> void:
	if not is_instance_valid(room) or not art or room.has_node("OreSorter"):
		push_error("Expected a free C6 sorter mount and its interior builder")
		return
	root = Drive.new()
	root.name = "OreSorter"
	root.transform = D.mount(ID)
	body = StaticBody3D.new()
	body.name = "Housing"
	body.rotation.y = -PI * .5
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	root.add_child(body)
	var parts := Parts.new(art)
	var port := (root.transform * body.transform).affine_inverse() * D.READER
	parts.chassis(body, port)
	root.rotor = parts.rotor(body)
	root.probes = parts.probes(body)
	lamps = parts.lamps(body)
	var rock := StandardMaterial3D.new()
	rock.vertex_color_use_as_albedo = true
	rock.vertex_color_is_srgb = true
	rock.roughness = .47
	rock.metallic = .21
	for i in 6:
		var specimen := parts.sample(body, i, rock)
		specimen.position = Parts.centre(i) + Parts.BED
		samples.append(specimen)
	parts.socket(body, port, reader)
	reader.slot.rotation.x = Parts.TILT
	parts.finish()
	panel = Marker3D.new()
	panel.name = "Inspect"
	panel.position = CONTACT
	root.add_child(panel)
	_case()
	clear_state()
	room.add_child(root)


func _solid(a: Vector3, b: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = b - a
	var guard := CollisionShape3D.new()
	guard.shape = shape
	guard.position = (a + b) * .5
	body.add_child(guard)


func _case() -> void:
	# Local front is +Z. Leave the toe recess open outside the angled reader,
	# protect both handle rows, the drum ends and the projecting pipe clamps.
	_solid(Vector3(-1.25, 0., -.59), Vector3(1.25, .39, .68))
	_solid(Vector3(.481, .049, .68), Vector3(1.039, .363, .877))
	_solid(Vector3(-1.265, .39, -.606), Vector3(1.265, 1.746, .807))
	for y: float in [.474, 1.154]:
		_solid(Vector3(-1.14, y - .044, .807), Vector3(1.14, y + .044, .845))
	for s: float in [-1., 1.]:
		var end := Vector3(1.294 * s, 1.038, -.022)
		var extent := Vector3(.03, .677, .532)
		_solid(end - extent, end + extent)
		var post := Vector3(s * 1.203, 1.065, .835)
		var half := Vector3(.063, .745, .035)
		_solid(post - half, post + half)
	_solid(Vector3(-1.267, 1.746, -.585), Vector3(1.267, 1.997, .764))
	_solid(Vector3(-1.316, 1.717, -.389), Vector3(1.316, 2.086, .005))


func clear_state() -> void:
	if not is_instance_valid(root):
		return
	root.park()
	_last.clear()
	_source = 0
	_valid = false
	powered = false
	_feed = false
	_fitted = false
	reader.sync(false)
	reader.led.hide()
	for specimen in samples:
		specimen.hide()
	for i in 8:
		lamps.set_instance_color(i, Parts.DARK)


# The two-argument call retains Bison.sync's pre-filtered stock contract.
# An isolated preview without telemetry never claims a fitted board. With
# attach(), the same call reads the current ship's actual slots every time.
func sync(stock: Dictionary, minerals: Array) -> void:
	if not is_instance_valid(root):
		return
	if minerals != Fleet.MINERALS:
		clear_state()
	elif not root.host:
		_present(stock, true, true, 0)
	else:
		var ship = root.host.get_ref()
		if not ship or ship.store.model != Fleet.INDUSTRIAL or ship.sorter != root:
			clear_state()
			return
		sync_state(ship.flight.avionics, stock)


func sync_state(a: Avionics, stock: Dictionary) -> void:
	if not is_instance_valid(root) or not a or not a.world or not a.world.devices:
		clear_state()
		return
	var slots := a.world.devices
	var cargo := slots.online()
	_present(stock if cargo else {}, slots.fault(a, ID).is_empty(), cargo, slots.get_instance_id())
	_fitted = slots.online(ID)
	reader.sync(_fitted)
	reader.led.show()


func _present(stock: Dictionary, feed: bool, cargo: bool, source: int) -> void:
	if _source != source:
		clear_state()
	_source = source
	var live := feed and cargo
	if _valid and _feed == feed and powered == live and _last == stock:
		return
	var changed := 0
	var mixed := false
	for sku in stock:
		if sku not in Fleet.MINERALS:
			mixed = mixed or stock[sku] > 0
			if stock[sku] != _last.get(sku, 0):
				changed |= 1 << 5
	for sku in _last:
		if sku not in Fleet.MINERALS and _last[sku] > 0 and not stock.has(sku):
			changed |= 1 << 5
	for i in 6:
		var loaded := mixed
		if i < 5:
			var sku: String = Fleet.MINERALS[i]
			loaded = stock.get(sku, 0) > 0
			if stock.get(sku, 0) != _last.get(sku, 0):
				changed |= 1 << i
		samples[i].visible = loaded
		lamps.set_instance_color(i, F.ICE if live and loaded else Parts.DARK)
	lamps.set_instance_color(6, F.ICE if feed else Parts.DARK)
	lamps.set_instance_color(7, (F.ICE if cargo else F.HONEY) if feed else Parts.DARK)
	_feed = feed
	if not live:
		root.park()
	elif _valid and not powered:
		root.index_bins(0) # Energising the drive never reports a delivery.
	elif _valid and changed != 0:
		root.index_bins(changed)
	_last = stock.duplicate()
	powered = live
	_valid = true


# Reversible binding only for a staged industrial hull. The scene owner
# handles hull switching, movement, visibility, and the existing hold guard.
func attach(ship) -> bool:
	if not _available() or root.host or not root.global_transform.is_equal_approx(D.mount(ID)) \
			or ship.store.model != Fleet.INDUSTRIAL or ship.sorter != null or ship.studio.readers.has(ID) \
			or ship.module_hold != "" or ship.computer.access.device != "":
		return false
	root.host = weakref(ship)
	_previous = ship.ore_rack
	ship.ore_rack = self
	ship.sorter = root
	ship.studio.readers[ID] = reader
	clear_state()
	sync_state(ship.flight.avionics, ship.store.drift.stock)
	return true


func detach() -> bool:
	if not is_instance_valid(root) or not root.host:
		return false
	var ship = root.host.get_ref()
	if not ship or ship.ore_rack != self or ship.sorter != root or ship.studio.readers.get(ID) != reader \
			or ship.module_hold != "" or ship.computer.access.device != "":
		return false
	ship.studio.readers.erase(ID)
	ship.sorter = null
	ship.ore_rack = _previous
	_previous = null
	root.host = null
	clear_state()
	return true


func _available() -> bool:
	return is_instance_valid(root) and root.is_inside_tree() and root.is_visible_in_tree() \
		and not root.is_queued_for_deletion() and root.global_basis.get_scale().is_equal_approx(Vector3.ONE) \
		and body.collision_layer == F.WALK_LAYER


# Only "sorter" is a station. "reader" selects the physical hand/feet
# anchors for the same device, never a second page or a second slot.
func target(id := ID) -> Vector3:
	if not _available():
		return Vector3.INF
	if id == "reader":
		return reader.slot.global_position
	return panel.global_position if id == ID else Vector3.INF


func approach(id := ID) -> Vector3:
	if id == "reader":
		return D.AFT[-1]
	return D.AFT[-2] if id == ID else Vector3.INF


func pitch_to(id := ID) -> float:
	var point := target(id)
	if not point.is_finite():
		return 0.
	var d := root.get_parent_node_3d().to_local(point) - approach(id) - Y * ShipWalker.AVATAR_EYE_HEIGHT
	return atan2(d.y, d.slide(Y).length())


func can_approach(id := ID) -> bool:
	var at := approach(id)
	return at.is_finite() and _available() and D.safe_deck(root.get_parent_node_3d(), at) \
		and station(at, id == "reader") == ID


# Room-local feet, world-space ray. Test after physics has registered the
# equipment. Pass reader_only for a board action, including a held removal.
func station(feet: Vector3, reader_only := false) -> String:
	if not _available() or not feet.is_finite() or feet.y < D.LOWER - .002 or feet.y >= D.LOWER + .045:
		return ""
	var tread := Vector3(feet.x, D.LOWER, feet.z)
	if tread.x > -.38 or tread.z < 2.98 or tread.z > 4.38 or not D.supports(tread):
		return ""
	var slot := absf(tread.z - D.READER.z) <= .30
	if not slot and (reader_only or (_source != 0 and not _fitted)):
		return ""
	var aim := D.READER if slot else D.mount(ID) * CONTACT
	if (aim - tread).slide(Y).length() >= REACH:
		return ""
	var room := root.get_parent_node_3d()
	var eye := room.to_global(tread + Y * ShipWalker.AVATAR_EYE_HEIGHT)
	var ray := PhysicsRayQueryParameters3D.create(eye, room.to_global(aim), 3)
	ray.hit_from_inside = true
	var hit := room.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider != body:
		return ""
	return ID
