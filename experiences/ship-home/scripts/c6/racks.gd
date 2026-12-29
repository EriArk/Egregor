# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/service_racks.gd"
## C6 service adapter. Keep the shared pack rule, socket selection, reader
## hysteresis, inventory guards and post-commit splitter. No input or saves.
const D := preload("decks.gd")
const F := preload("frames.gd")
const Parts := preload("hold_parts.gd")
const Yard := preload("../yard_catalog.gd")
const SharedChamber := preload("../split_chamber.gd")
const Avionics := preload("../ship_avionics.gd")
const Y := Vector3.UP
const Z := Vector3.BACK
const LOOP_ID := "fuel-loop"
const SLOT_ID := "cargo-slot"
const EMPTY := Vector3.INF
var root := Node3D.new()
var fuel := Node3D.new()
var splitter := Node3D.new()
var field_case := Node3D.new()
var fuel_reader := Parts.Reader.new()
var crates: MultiMeshInstance3D
var meter: MeshInstance3D
var chamber: Receiver
var fixtures := {}
var bodies := {}
var _previous := {}


# The receiver is physically part of the manifold. Retain its original
# camera, tray/blade curves, samples, pause/identity checks and tank write
# to the *display*. Its only gameplay trigger is machinery.split_pulse.
class Receiver extends SharedChamber:
	var strip := MultiMesh.new()

	func build(parts: Parts, level: MeshInstance3D, shift: Vector3) -> void:
		art = parts.p.art
		meter = level
		samples.art = art
		add_child(tray)
		tray.position = shift + Parts.DRAWER
		tray.add_child(feed)
		parts.tray(tray)
		add_child(support)
		blade = parts.shutter(support)
		blade.position = shift + Parts.BLADE
		pane = art.box(support, shift + Vector3(0., 1.42, .62), Vector3(.532, .56, .009), LIVE)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.27, .81, .85, .15)
		glass.roughness = .16
		pane.material_override = glass
		laser = art.box(support, shift + Vector3(0., 1., .594), Vector3(.51, .012, .011), LIVE, false, true)
		for point: Vector3 in PIPE:
			path.add_point(point)
		var bubble := SphereMesh.new()
		bubble.radial_segments = 10
		bubble.rings = 5
		for i in 8:
			var bead := MeshInstance3D.new()
			bead.mesh = bubble
			bead.material_override = art.material(SAFE if i == 0 else LIVE, true)
			add_child(bead)
			packets.append(bead)
		_particles()
		strip.transform_format = MultiMesh.TRANSFORM_3D
		strip.use_colors = true
		var lens_mesh := BoxMesh.new()
		lens_mesh.size = Vector3(.046, .076, .012)
		var lens_mat := StandardMaterial3D.new()
		lens_mat.vertex_color_use_as_albedo = true
		lens_mat.vertex_color_is_srgb = true
		lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lens_mesh.material = lens_mat
		strip.mesh = lens_mesh
		strip.instance_count = 6
		for i in 6:
			strip.set_instance_transform(i, Transform3D(Basis.IDENTITY,
				shift + Vector3((i - 2.5) * .07, .572, .37)))
		var level_strip := MultiMeshInstance3D.new()
		level_strip.multimesh = strip
		add_child(level_strip)
		_layer(self)
		add_child(lamp)
		lamp.position = shift + Vector3(0., 1.12, .816)
		lamp.omni_range = 1.03
		lamp.shadow_enabled = false
		lamp.light_cull_mask = F.CABIN_LAYER | MONITOR_LAYER
		add_child(motor)
		motor.position = shift + Vector3(0., 1., .42)
		motor.unit_size = 1.15
		motor.max_distance = 5.4
		_idle()

	func _layer(parent: Node3D) -> void:
		for part: GeometryInstance3D in parent.find_children("*", "GeometryInstance3D", true, false):
			part.layers = F.CABIN_LAYER
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _load(lines: Array) -> void:
		super._load(lines)
		_layer(feed)

	func _observe(node: VisualInstance3D) -> void:
		# Isolate the existing monitor from the inactive hull's lower batch.
		if get_parent().is_ancestor_of(node):
			super._observe(node)

	func _pose(t: float) -> void:
		super._pose(t)
		for i in 6:
			strip.set_instance_color(i, LIVE if i + 1 <= t * 6. else SAFE if i <= t * 6. else DARK)

	func _idle() -> void:
		super._idle()
		for i in 6:
			strip.set_instance_color(i, DARK)

	func _ready() -> void:
		# A whole cabinet can be assembled before it has a live ship.
		set_process(remaining > 0.)

	func connect_ship(ship) -> void:
		home = ship
		ship.studio.service_lights.append(lamp)
		motor.bus = &"Engineering" if AudioServer.get_bus_index(&"Engineering") >= 0 else &"Effects"
		if ship.sound.enabled and not motor.stream:
			motor.stream = Cycle.sample(SPAN)

	func disconnect_ship() -> void:
		motor.stop()
		_idle()
		home.studio.service_lights.erase(lamp)
		home = null


func _init(room: Node3D, builder: ShipInterior = null) -> void:
	art = builder if builder else ShipInterior.new()
	root.name = "ServiceRacks"
	var parts := Parts.new(art)
	_mount("cargo", cargo)
	_mount("fittings", sockets)
	_mount("fuel", fuel)
	_mount("splitter", splitter, fuel)
	# Both the pulse and the chamber monitor use the original manifold basis.
	assert(splitter.position.is_equal_approx(Vector3(SharedChamber.PIPE[0].x, 0., 0.))
		and splitter.basis.is_equal_approx(Basis.IDENTITY))
	parts.cargo_frame(cargo)
	cargo.add_child(fields)
	parts.containment(fields)
	crates = parts.parcels(cargo, bins)
	cargo.add_child(consignment)
	cargo.add_child(field_case)
	parts.manifest(consignment, false)
	parts.manifest(field_case, true)
	parts.socket(cargo, Parts.SLOT, reader)
	parts.fittings_frame(sockets, mounts)
	for key: String in Yard.KITS:
		var slide := Node3D.new()
		slide.name = key
		slide.position = mounts[key]
		sockets.add_child(slide)
		parts.cartridge(slide, key)
		payloads[key] = slide
		_mark(key, "fittings", slide.position + Vector3(0., .034, .28))
	parts.fuel_frame(fuel)
	parts.socket(fuel, Parts.LOOP, fuel_reader)
	meter = art.box(fuel, Vector3(-.018, 1., .36), Vector3(.08, 1., .024), SharedChamber.LIVE)
	meter.name = "Tank"
	meter.layers = F.CABIN_LAYER
	meter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.receiver_frame(splitter)
	parts.conduit(fuel)
	chamber = Receiver.new()
	chamber.name = "Cycle"
	fuel.add_child(chamber)
	chamber.build(parts, meter, splitter.position)
	parts.finish()
	_mark("cargo", "cargo", Vector3(-.033, .992, .513))
	_mark(SLOT_ID, "cargo", Parts.SLOT + Z * .033)
	_mark(LOOP_ID, "fuel", Parts.LOOP + Z * .033)
	_mark("splitter", "splitter", Vector3(0., 1.05, .673))
	# Broad contact faces, with separate overhangs for the two hand guards.
	# Keep the moving tips just behind fixed steel, even on a remote pulse.
	_solid("cargo", Vector3(-.84, 0., 0.), Vector3(.84, 1.614, .526))
	_solid("fittings", Vector3(-.807, 0., 0.), Vector3(.807, 1.666, .4))
	_solid("fuel", Vector3(-.584, 0., -.03), Vector3(.584, 1.559, .464))
	_solid("splitter", Vector3(-.367, 0., 0.), Vector3(.367, 1.67, .67))
	_solid("splitter", Vector3(-.342, .60, .666), Vector3(.342, .814, .795))
	for key: String in ["cargo", "fuel"]:
		var pos := Parts.SLOT if key == "cargo" else Parts.LOOP
		_solid(key, pos + Vector3(-.234, -.092, 0.), pos + Vector3(.234, .071, .212))
	clear_state()
	room.add_child(root)


func _mount(key: String, fixture: Node3D, parent: Node3D = null) -> void:
	fixtures[key] = fixture
	fixture.name = key
	fixture.transform = D.mount(key)
	if parent:
		fixture.transform = parent.transform.affine_inverse() * fixture.transform
	(parent if parent else root).add_child(fixture)
	var body := StaticBody3D.new()
	body.name = "Casing"
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	fixture.add_child(body)
	bodies[key] = body


func _solid(key: String, low: Vector3, high: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high - low
	shape.shape = box
	shape.position = (high + low) * .5
	bodies[key].add_child(shape)


func _mark(id: String, mount: String, at: Vector3) -> void:
	targets[id] = D.mount(mount) * at


func _mount_id(id: String) -> String:
	if mounts.has(id):
		return "fittings"
	if id == LOOP_ID:
		return "fuel"
	return "cargo" if id == SLOT_ID else id


# All station queries take local feet, like Boarding. World targets for the
# SDK, prompts and DeckAccess are derived from the same physical anchor.
func target(id: String) -> Vector3:
	if not targets.has(id) or not is_instance_valid(root) or not root.is_inside_tree():
		return EMPTY
	return root.to_global(targets[id])


func normal(id: String) -> Vector3:
	return D.mount(_mount_id(id)).basis.z if targets.has(id) else Vector3.ZERO


func approach(id: String) -> Vector3:
	if not targets.has(id):
		return EMPTY
	var dist := .514 if id in [LOOP_ID, SLOT_ID] else .47
	var goal: Vector3 = targets[id] + normal(id) * dist
	goal.y = D.LOWER
	return goal


func pitch_to(id: String) -> float:
	if not targets.has(id):
		return 0.
	var diff: Vector3 = targets[id] - (approach(id) + Y * ShipWalker.AVATAR_EYE_HEIGHT)
	return atan2(diff.y, diff.slide(Y).length())


func station(feet: Vector3, holding_reader := false, pitch := -.18) -> String:
	if not is_instance_valid(root) or not root.is_inside_tree() or not root.is_visible_in_tree() \
			or not root.global_basis.get_scale().is_equal_approx(Vector3.ONE) or not feet.is_finite() \
			or not is_finite(pitch) or feet.y < D.LOWER - .002 or feet.y >= D.LOWER + .045:
		return ""
	var tread := Vector3(feet.x, D.LOWER, feet.z)
	if tread.distance_to(D.BOARD) <= .18 or not D.supports(tread, .25):
		return ""
	var id := nearest(Vector2(feet.x, feet.z), holding_reader, pitch)
	if id.is_empty():
		return ""
	var at: Vector3 = targets[id]
	var key := _mount_id(id)
	if (feet - at).dot(normal(id)) < .16:
		return ""
	var from := root.to_global(feet + Y * ShipWalker.AVATAR_EYE_HEIGHT)
	var ray := PhysicsRayQueryParameters3D.create(from, root.to_global(at), 3)
	ray.hit_from_inside = true
	var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider != bodies[key]:
		return ""
	return id


func can_approach(id: String) -> bool:
	if not targets.has(id) or not is_instance_valid(root) or not root.is_inside_tree():
		return false
	var feet := approach(id)
	return D.safe_deck(root, feet) and station(feet, false, pitch_to(id)) == id


func pack(stacks: Array, sealed: bool, online: bool) -> void:
	super.pack(stacks, sealed, online)
	crates.multimesh.visible_instance_count = packed_count


func sync(installed: Array, online: bool) -> void:
	super.sync(installed, online)
	reader.led.show()
	if not online:
		pack([], false, false)
		consignment.hide()
		field_case.hide()


# Optional standalone presentation for the inspection bench. While bound,
# Home owns pack/sync/manifest and machinery.animate owns the same meter.
func sync_state(a: Avionics, stacks: Array, sealed := false, freight := false, private_case := false) -> void:
	if not a or not a.world or not a.world.devices:
		clear_state()
		return
	var online := a.world.devices.online()
	sync(a.installed, online)
	fuel_reader.sync(a.world.devices.online(LOOP_ID))
	fuel_reader.led.show()
	pack(stacks, sealed, online)
	consignment.visible = freight and online
	field_case.visible = private_case and online
	if chamber.remaining <= 0.:
		if is_finite(a.fuel) and a.fuel >= 0. and a.TANK > 0.:
			chamber._fill(clampf(a.fuel / a.TANK, 0., 1.))
		else:
			meter.hide()


func clear_state() -> void:
	if chamber.remaining > 0.:
		chamber.motor.stop()
		chamber._idle()
	sync([], false)
	fuel_reader.sync(false)
	fuel_reader.led.hide()
	reader.led.hide()
	meter.hide()


# Reversible swap for an idle, isolated C6. The owner manages body activation,
# hull identity, entry/exit, consumers of the other stations and save events.
func attach(ship) -> bool:
	if not _previous.is_empty() or not is_instance_valid(root) or not root.is_inside_tree() \
			or not root.global_transform.is_equal_approx(Transform3D.IDENTITY) \
			or ship.store.model != ship.store.Fleet.INDUSTRIAL or ship.module_hold != "" \
			or ship.computer.access.device != "" or ship.computer.splitter.visible:
		return false
	var studio = ship.studio
	var machine = studio.machines
	if studio.service == self or machine.split_time > 0. or machine.chamber is Receiver:
		return false
	_previous = {"service": studio.service, "reader": studio.readers.get(LOOP_ID),
		"panel": machine.panels.get(LOOP_ID), "meter": machine.meter, "chamber": machine.chamber,
		"case": ship.field_case}
	studio.service = self
	studio.readers[LOOP_ID] = fuel_reader
	machine.panels[LOOP_ID] = fuel
	machine.meter = meter
	machine.chamber = chamber
	ship.field_case = field_case
	chamber.connect_ship(ship)
	sync_state(ship.flight.avionics, [])
	return true


func detach() -> bool:
	if _previous.is_empty() or not is_instance_valid(chamber) or chamber.remaining > 0.:
		return false
	var ship = chamber.home
	var studio = ship.studio
	var machine = studio.machines
	if ship.module_hold != "" or ship.computer.access.device != "" or ship.computer.splitter.visible \
			or studio.service != self or machine.chamber != chamber or machine.meter != meter \
			or studio.readers.get(LOOP_ID) != fuel_reader or machine.panels.get(LOOP_ID) != fuel \
			or ship.field_case != field_case:
		return false
	chamber.disconnect_ship()
	studio.service = _previous.service
	studio.readers.erase(LOOP_ID)
	machine.panels.erase(LOOP_ID)
	if _previous.reader:
		studio.readers[LOOP_ID] = _previous.reader
	if _previous.panel:
		machine.panels[LOOP_ID] = _previous.panel
	machine.meter = _previous.meter
	machine.chamber = _previous.chamber
	ship.field_case = _previous.case
	_previous.clear()
	clear_state()
	return true
