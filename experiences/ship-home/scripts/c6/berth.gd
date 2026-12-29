# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## C6 upper-deck fixtures. Mount after Decks.build(), alongside Command.
## Local feet and world contact points follow the service-rack convention.
const D := preload("decks.gd")
const F := preload("frames.gd")
const Parts := preload("berth_parts.gd")
const Counter := Parts.Counter
const Y := Vector3.UP
const REST := Vector3(-.552, D.UPPER, -2.48)
# Stop on the approach side of the carriage / open lift gate pinch point.
const COOK := Vector3(.30, D.UPPER, -3.242)
const TABLE_SECONDS := .72

var root: Node3D
var bunk: StaticBody3D
var galley: StaticBody3D
var bed: Marker3D
var board: AnimatableBody3D
var controls := {}
var deployment := 0.
var _counter: Counter


func _init(room: Node3D, art: ShipInterior) -> void:
	if not is_instance_valid(room) or not art or room.has_node("Berth"):
		push_error("Expected an unoccupied C6 berth and its interior builder")
		return
	root = Node3D.new()
	root.name = "Berth"
	bunk = _base("Bunk", D.BUNK, PI * .5)
	galley = _base("Mess", D.GALLEY, -PI * .5)
	board = AnimatableBody3D.new()
	board.name = "Hinge"
	board.sync_to_physics = false
	board.collision_layer = F.WALK_LAYER
	board.collision_mask = 0
	root.add_child(board)
	set_table(0.)
	var parts := Parts.new(art)
	parts.sleeper(bunk)
	parts.mess(galley, board)
	parts.finish()
	_solids()
	# ShipWalker.rest_at uses local X for the spine pointing towards the
	# pillow. Its root stays on the tread during rest and on getting up.
	bed = art.rest_anchor(bunk, "bed", Parts.SOLE, bunk.transform.affine_inverse() * REST)
	bed.name = "Captain"
	_mark("rest", bunk, Parts.HEM)
	_mark("galley", galley, Parts.SWITCH)
	room.add_child(root)


func _base(title: String, area: Rect2, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	var centre := area.get_center()
	body.transform = Transform3D(Basis(Y, yaw), Vector3(centre.x, D.UPPER, centre.y))
	body.collision_layer = F.WALK_LAYER
	body.collision_mask = 0
	root.add_child(body)
	return body


func _mark(id: String, frame: Node3D, at: Vector3) -> void:
	var contact := Marker3D.new()
	contact.name = "Contact"
	contact.position = at
	frame.add_child(contact)
	controls[id] = contact


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collider.shape = bounds
	collider.position = at
	body.add_child(collider)


# Continuous fronts for the capsule and spring arm. The recess above the
# quilt stays open. Do not span the whole hotplate with a tall proxy.
func _solids() -> void:
	_box(bunk, Y * .216, Vector3(1.715, .432, .646))
	for s: float in [-1., 1.]:
		_box(bunk, Vector3(.875 * s, .474, -.04), Vector3(.055, .904, .55))
	_box(bunk, Vector3(0., .845, -.296), Vector3(1.73, .155, .044))
	_box(bunk, Vector3(.815, .595, -.006), Vector3(.064, .416, .483))
	_box(bunk, Vector3(.582, .45, .018), Vector3(.403, .068, .516))
	_box(bunk, Vector3(-.732, .838, -.073), Vector3(.31, .175, .466))
	_box(bunk, Vector3(.752, .867, -.055), Vector3(.194, .094, .128))
	_box(galley, Y * .336, Vector3(1.024, .672, .484))
	_box(galley, Vector3(-.366, .79, -.073), Vector3(.24, .236, .333))
	_box(galley, Vector3(-.34, .72, .151), Vector3(.134, .096, .106))
	_box(galley, Vector3(.401, .788, -.13), Vector3(.188, .232, .136))
	_box(galley, Vector3(.379, .728, .13), Vector3(.238, .112, .23))
	_box(galley, Vector3(.018, .688, -.118), Vector3(.419, .032, .208))
	_box(board, Parts.LEAF_CENTRE, Parts.LEAF)


# Supply a normalised stroke from the existing interaction. No timer or
# input owner here. Reverse along exactly the same arc on cancellation.
func set_table(amount: float) -> bool:
	if not is_instance_valid(board) or not is_instance_valid(galley) \
			or not is_finite(amount) or amount < 0. or amount > 1.:
		return false
	if amount < 1. and is_instance_valid(_counter) and not _counter.is_queued_for_deletion():
		return false
	deployment = amount
	board.transform = galley.transform * Transform3D(
		Basis(Vector3.RIGHT, -PI * (1. - smoothstep(0., 1., amount))), Parts.HINGE)
	return true


# Call immediately after Counter.start, before the first stage. Never edit
# ShipInterior.galley_frame: it is shared by other hulls and passengers.
func fit_counter(counter: Counter) -> bool:
	if deployment != 1. or not _available() or not is_instance_valid(counter) or counter.station \
			or not counter.is_inside_tree() or counter.is_queued_for_deletion() \
			or not counter.get_parent().is_ancestor_of(root) or is_instance_valid(counter.bench) \
			or (is_instance_valid(_counter) and not _counter.is_queued_for_deletion()):
		return false
	counter.global_transform = galley.global_transform * Parts.counter_frame()
	_counter = counter
	return true


func _available() -> bool:
	return is_instance_valid(root) and root.is_inside_tree() and root.is_visible_in_tree() \
		and not root.is_queued_for_deletion() and root.global_basis.get_scale().is_equal_approx(Vector3.ONE)


func target(id: String) -> Vector3:
	if not _available() or not is_instance_valid(controls.get(id)):
		return Vector3.INF
	var marker: Marker3D = controls[id]
	if not marker.is_visible_in_tree():
		return Vector3.INF
	return marker.global_position


func approach(id: String) -> Vector3:
	if id == "rest":
		return REST
	return COOK if id == "galley" else Vector3.INF


func pitch_to(id: String) -> float:
	var point := target(id)
	if not point.is_finite():
		return 0.
	var delta := root.to_local(point) - (approach(id) + Y * ShipWalker.AVATAR_EYE_HEIGHT)
	return atan2(delta.y, delta.slide(Y).length())


func can_approach(id: String) -> bool:
	return controls.has(id) and _available() and D.safe_deck(root, approach(id)) and station(approach(id)) == id


# Query after physics synchronisation. The narrow approach windows keep
# both lift actions and the whole port-side boarding strip unambiguous.
func station(feet: Vector3) -> String:
	if not feet.is_finite() or feet.y < D.UPPER - .002 or feet.y >= D.UPPER + .045 or not _available():
		return ""
	var tread := Vector3(feet.x, D.UPPER, feet.z)
	var id := ""
	if tread.distance_to(REST) <= .21 and tread.x <= -.41 and tread.x >= -.66 and tread.z >= -2.62:
		id = "rest"
	elif tread.x >= .14 and tread.x <= .84 and tread.z >= -3.87 and tread.z <= -3.14 \
			and (tread.z >= -3.28 or tread.x >= .65) \
			and Vector2(tread.x, tread.z).distance_to(D.LIFT) >= .885:
		id = "galley"
	if id.is_empty() or not D.supports(tread):
		return ""
	var point := target(id)
	if not point.is_finite():
		return ""
	var eye := root.to_global(tread + Y * ShipWalker.AVATAR_EYE_HEIGHT)
	var ray := PhysicsRayQueryParameters3D.create(eye, point, 3)
	ray.hit_from_inside = true
	var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider != controls[id].get_parent():
		return ""
	return id
