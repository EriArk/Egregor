# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Quarters owns the chair, transfer, lamps and carriers. Move only the
## projections of the already bound HUD, before Quarters frees its room.
const Bridge := preload("bridge.gd")
const Display := preload("../helm_display.gd")
const Exterior := preload("../ship_exterior.gd")
const VIEW_BITS := Exterior.CABIN_LAYER | Exterior.OWNER_HULL_LAYER

var active: bool:
	get: return _bridge != null
var _display: Display
var _bridge: Bridge
var _original: ShipInterior
var _camera: Camera3D
var _view := 0
var _mounts: Array[Mount] = []


class Mount:
	var face: GeometryInstance3D
	var home: Node3D
	var post: Node3D
	var layers: int
	var pose: Transform3D

	func _init(node: GeometryInstance3D, source: Node3D, target: Node3D) -> void:
		face = node
		home = source
		post = target

	func valid(returning: bool, rail: Node3D) -> bool:
		return is_instance_valid(face) and not face.is_queued_for_deletion() \
			and is_instance_valid(home) and not home.is_queued_for_deletion() and not home.is_inside_tree() \
			and is_instance_valid(post) and not post.is_queued_for_deletion() and post.is_inside_tree() \
			and (post == rail or rail.is_ancestor_of(post)) and face.get_parent() == (post if returning else home)

	func move(returning: bool) -> void:
		# Neither direction can use a world transform on the stored cabin.
		if returning:
			face.reparent(home, false)
			face.transform = pose
			face.layers = layers
		else:
			pose = face.transform
			layers = face.layers
			face.reparent(post, false)
			face.layers = Exterior.CABIN_LAYER


static func _ready_to_move(d: Display, bridge: Bridge) -> bool:
	if not is_instance_valid(d) or not d.is_inside_tree() or d.is_queued_for_deletion() \
			or not is_instance_valid(bridge) or bridge.active or not is_instance_valid(bridge.root) \
			or not bridge.root.is_inside_tree() or bridge.root.is_queued_for_deletion() \
			or not is_instance_valid(d.f) or not is_instance_valid(d.pilot) or d.page != "" \
			or not is_instance_valid(d.faces) or not is_instance_valid(bridge.instruments):
		return false
	var w: ShipWalker = d.pilot
	return w.is_inside_tree() and not w.seated and not w.stationary and not w.transfer.active \
		and w.helm_transfer == bridge and w.helm == bridge.art and is_instance_valid(w.pilot_camera) \
		and d.a == d.f.avionics and d.faces.lenses.size() == 4 and d.surfaces.size() == 2 \
		and d.rims.size() == 2 and d.extensions.size() == 2 and bridge.instruments.slides.size() == 2


static func _complete(art: ShipInterior) -> bool:
	return art != null and is_instance_valid(art.helm_root) and not art.helm_root.is_queued_for_deletion() \
		and is_instance_valid(art.helm_light) and is_instance_valid(art.foot_light) \
		and art.helm_keys.size() == 2 and art.helm_dials.size() == 2


func attach(ship, bridge: Bridge) -> bool:
	if active or not is_instance_valid(ship):
		return false
	var d := ship.instruments as Display
	if not _ready_to_move(d, bridge) or d.f != ship.flight or d.pilot != ship.walker:
		return false
	var old := d.helm_art
	var next := bridge.art
	if not _complete(old) or not _complete(next) or old != d.f.art or old.helm_root.is_inside_tree() \
			or not bridge.root.is_ancestor_of(next.helm_root) or bridge.instruments.art != next \
			or bridge.instruments.slides[0] == bridge.instruments.slides[1]:
		return false
	var moves: Array[Mount] = []
	for i in 2:
		if not is_instance_valid(d.surfaces[i]):
			return false
		# get_parent_node_3d() depends on scene-tree membership.
		var carrier := d.surfaces[i].get_parent() as Node3D
		var slide := bridge.instruments.slides[i]
		if not carrier or not carrier.get_parent() or carrier.get_parent().get_parent() != old.helm_root \
				or not is_instance_valid(slide) or slide.get_parent() == null or slide.get_parent().get_parent() != next.helm_root:
			return false
		moves.append(Mount.new(d.surfaces[i], carrier, slide))
		moves.append(Mount.new(d.rims[i], carrier, slide))
		moves.append(Mount.new(d.faces.lenses[i], old.helm_keys[i], next.helm_keys[i]))
		moves.append(Mount.new(d.faces.lenses[i + 2], old.helm_dials[i], next.helm_dials[i]))
	for face in [d.scanner, d.scope_label, d.dial_glass]:
		moves.append(Mount.new(face, old.radar, next.radar))
	moves.append(Mount.new(d.canopy, old.helm_root, next.helm_root))
	# Validate the entire move before parking even the first drawer.
	for mount in moves:
		if not mount.valid(false, next.helm_root):
			return false
	_display = d
	_bridge = bridge
	_original = old
	_mounts = moves
	_camera = d.pilot.pilot_camera
	_view = _camera.cull_mask & VIEW_BITS
	d.park_helm()
	for slide in bridge.instruments.slides:
		slide.hide()
		slide.position.y = Display.STOWED_Y
	for mount in _mounts:
		mount.move(false)
	# Same windscreen calibration as BridgeInstruments.fit_display, whose
	# one-shot path requires a fresh display built inside the C6 rail.
	d.canopy.position = Vector3(0., 1.156, -.435)
	d.canopy.scale = Vector3.ONE * .45
	d.helm_art = next
	Exterior.configure_camera(_camera, true)
	return true


func can_detach() -> bool:
	if not active or not _ready_to_move(_display, _bridge) or _display.helm_art != _bridge.art \
			or _display.f.art != _original or _display.pilot.pilot_camera != _camera \
			or not _complete(_original) or not _complete(_bridge.art):
		return false
	for mount in _mounts:
		if not mount.valid(true, _bridge.art.helm_root):
			return false
	return true


func detach() -> bool:
	if not can_detach():
		return false
	_display.park_helm()
	for mount in _mounts:
		mount.move(true)
	_display.helm_art = _original
	_camera.cull_mask = (_camera.cull_mask & ~VIEW_BITS) | _view
	_mounts.clear()
	_original = null
	_display = null
	_bridge = null
	_camera = null
	return true
