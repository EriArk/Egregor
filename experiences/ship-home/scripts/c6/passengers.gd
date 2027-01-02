# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local C6 adapter. Keep the manifest, faces, seat animation, dialogue and
## background chatter of CabinPassengers. No bookings, inventory or walking grid.
const D := preload("decks.gd")
const F := preload("frames.gd")
const Parts := preload("passenger_parts.gd")
const Cabin := preload("../cabin_passengers.gd")
const Fleet := preload("../fleet.gd")
const TALK := "passenger"
const LIST := "guest-seats"
var root: Row
var _previous := {}


class Row extends Cabin:
	var chairs: Array[StaticBody3D] = []
	var anchors: Array[Node3D] = []
	var rescue_seat := Marker3D.new()
	var parts: Parts
	var profile := ""
	var selected := -1
	var occupants := {}


	func assemble(art: ShipInterior) -> void:
		name = "Passengers"
		for at: Vector3 in D.PASSENGERS:
			var chair := _mount(at, PI * .5)
			var socket := Marker3D.new()
			socket.name = "Seat"
			socket.position.z = -Parts.INSET
			chair.add_child(socket)
			anchors.append(socket)
		# Evacuation is outside the bookable limit. Use an ordinary empty
		# bay first. The sealed carrier opens only with four fares aboard.
		var fore: Vector3 = D.PASSENGERS[0]
		var carrier := _mount(Vector3(-fore.x, fore.y, fore.z), -PI * .5)
		carrier.name = "Carrier"
		carrier.add_child(rescue_seat)
		rescue_seat.name = "Evacuation"
		rescue_seat.position.z = -Parts.INSET
		rescue_seat.hide()
		parts = Parts.new(art)
		parts.build(self, chairs)
		# GalleyCounter hides and restores this mount. No saucer props.
		kitchenware = Node3D.new()
		kitchenware.name = "GalleyTools"
		kitchenware.hide()
		add_child(kitchenware)


	func _mount(at: Vector3, yaw: float) -> StaticBody3D:
		var chair := StaticBody3D.new()
		chair.name = "Bay%d" % (chairs.size() + 1)
		chair.transform = Transform3D(Basis(Vector3.UP, yaw), at)
		chair.collision_layer = F.WALK_LAYER
		chair.collision_mask = 0
		chairs.append(chair)
		add_child(chair)
		return chair


	func current() -> bool:
		return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(home) \
			and home.passengers == self and home.profile == profile and home.store.owner == profile \
			and home.store.model == Fleet.INDUSTRIAL and not home.crew.bridge.guest \
			and home.studio.mission_deck.rescue_seat == rescue_seat \
			and is_same(home.studio.mission_deck.seats, anchors)


	func clear_trip() -> void:
		# The C6 has no route through the Wayfarer galley or its tank.
		traveller = ""
		path.clear()
		returning = false
		wait = 0.


	func tick(dt: float, _flight_time: bool) -> void:
		if not guests.is_empty():
			super.tick(dt, false)


	func _aboard(id: String, owner_profile: String) -> bool:
		return current() and super._aboard(id, owner_profile)


	func clear_state() -> void:
		end_chat()
		for g: Dictionary in guests.values():
			g.node.free()
		guests.clear()
		occupants.clear()
		selected = -1
		world = null
		rescue_seat.hide()
		parts.set_occupied(0)


	func sync(current_world, rescue: Dictionary = {}, observers: Array = []) -> void:
		if not current() or not current_world or current_world != home.flight.avionics.world \
				or current_world.passengers() + observers.size() > anchors.size():
			clear_state()
			return
		var count: int = current_world.passengers() + observers.size()
		var evacuating: bool = rescue.get("kind") == "evacuate" and rescue.get("phase") == "deliver" \
			and typeof(rescue.get("id")) in [TYPE_INT, TYPE_FLOAT] and is_finite(rescue.id) \
			and rescue.id == int(rescue.id) and rescue.get("name") is String and not rescue.name.strip_edges().is_empty()
		var index: int = Parts.Deck.BOARDING_ORDER[count] if count < anchors.size() else anchors.size()
		if evacuating and rescue_seat.get_parent() != chairs[index]:
			rescue_seat.reparent(chairs[index], false)
			# The marker is stable while its supporting frame can change.
			for g: Dictionary in guests.values():
				if g.seat == rescue_seat:
					g.seat = null
		rescue_seat.visible = evacuating
		super.sync(current_world, rescue if evacuating else {}, observers)
		occupants.clear()
		selected = -1
		var mask := 0
		for g: Dictionary in guests.values():
			var slot := chairs.find(g.seat.get_parent())
			occupants[slot] = g.id
			mask |= 1 << slot
			if not g.has("face"):
				_fit(g)
		parts.set_occupied(mask)


	func _fit(g: Dictionary) -> void:
		var actor: Node3D = g.node
		var visual: Resident.Citizen = actor.get_node("Chubrik")
		# The native clip has already reached the end of SitDown. Retain
		# the rig's own proportions and aim at its face, not the slot label.
		var rig := visual.rig
		var head := rig.get_bone_global_pose(rig.find_bone("Head"))
		g.face = actor.to_local(rig.to_global(head * Vector3(0., .107, .105)))
		var bubble: Label3D = g.bubble
		bubble.position.y = 1.324 - (actor.position.y - D.LOWER)
		bubble.pixel_size = .00145
		bubble.font_size = 28
		bubble.width = 378.
		bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for skin: GeometryInstance3D in actor.find_children("*", "GeometryInstance3D", true, false):
			skin.layers = F.CABIN_LAYER
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	func _ready_for_visit() -> bool:
		return current() and world != null and home.flight.avionics.world == world and not home.outside \
			and is_visible_in_tree() and global_basis.get_scale().is_equal_approx(Vector3.ONE)


	func contact(id: String) -> Vector3:
		if selected < 0 or not _ready_for_visit() or not chairs[selected].is_visible_in_tree():
			return Vector3.INF
		var key: String = occupants.get(selected, "")
		if key.is_empty():
			if id == LIST and selected < anchors.size():
				return chairs[selected].to_global(Parts.BADGE)
			return Vector3.INF
		if id != TALK or not guests.has(key):
			return Vector3.INF
		var g: Dictionary = guests[key]
		if not g.node.is_visible_in_tree() or not g.seat.is_visible_in_tree():
			return Vector3.INF
		return g.node.to_global(g.face)


	func station(feet: Vector3) -> String:
		selected = -1
		if not feet.is_finite() or feet.y < D.LOWER - .002 or feet.y >= D.LOWER + .045 \
				or feet.z < D.PASSENGERS[0].z - .27 or feet.z > D.PASSENGERS[-1].z + .27 \
				or not _ready_for_visit() or not D.supports(Vector3(feet.x, D.LOWER, feet.z)) \
				or feet.distance_to(D.FOYER) <= .19:
			return ""
		for i in chairs.size():
			var at := (feet - chairs[i].position) * chairs[i].basis
			if absf(at.x) > .266 or at.z < .665 or at.z > .865:
				continue
			selected = i
			var id := TALK if occupants.has(i) else LIST
			var point := contact(id)
			var from := to_global(feet + Vector3.UP * ShipWalker.AVATAR_EYE_HEIGHT)
			if point.is_finite() and point.distance_to(from) <= 1.16:
				var ray := PhysicsRayQueryParameters3D.create(from, point, 3)
				ray.hit_from_inside = true
				var hit := get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or hit.collider == chairs[i]:
					return id
			selected = -1
			break
		return ""


	func nearby(feet: Vector3) -> String:
		return occupants[selected] if station(feet) == TALK else ""


func _init(room: Node3D, art: ShipInterior) -> void:
	if not is_instance_valid(room) or not art or room.has_node("Passengers"):
		push_error("Expected a free passenger row in C6")
		return
	root = Row.new()
	root.assemble(art)
	room.add_child(root)


# Bind after the old cabin leaves the tree, before the first manifest
# refresh. Home keeps using passengers.nearby / caption / chat / tick.
func bind(ship, live := false) -> bool:
	if not is_instance_valid(ship) or not is_instance_valid(root) or not root.is_inside_tree() \
			or ship.profile == "" or ship.store.owner != ship.profile or ship.crew.bridge.guest \
			or ship.store.model != Fleet.INDUSTRIAL:
		return false
	if not _previous.is_empty():
		return root.home == ship and root.current()
	var deck = ship.studio.mission_deck
	var old = ship.passengers
	if not deck or old is Row or (is_instance_valid(old) and old.is_inside_tree()):
		return false
	_previous = {"deck": deck, "seats": deck.seats, "rescue": deck.rescue_seat, "controller": old}
	if live:
		# DeckAccess uses the seat bank's port-facing local rectangle.
		# Keep its physical proximity check and restore the original array.
		_previous.saloons = deck.saloons
		var rows: Array[Node3D] = []
		for i in root.anchors.size():
			var bank := Marker3D.new()
			bank.rotation.y = PI * .5
			root.chairs[i].add_child(bank)
			rows.append(bank)
		deck.saloons = rows
	root.home = ship
	root.profile = ship.profile
	deck.seats = root.anchors
	deck.rescue_seat = root.rescue_seat
	ship.passengers = root
	return true


func sync(world, rescue: Dictionary, observers: Array = []) -> void:
	if is_instance_valid(root):
		root.sync(world, rescue, observers)


func station(feet: Vector3) -> String:
	return root.station(feet) if is_instance_valid(root) else ""


func target(id: String) -> Vector3:
	return root.contact(id) if is_instance_valid(root) else Vector3.INF


func release() -> void:
	if not is_instance_valid(root):
		return
	root.end_chat()
	if not _previous.is_empty():
		var deck = _previous.deck
		if _previous.has("saloons"):
			deck.saloons = _previous.saloons
		if is_same(deck.seats, root.anchors):
			deck.seats = _previous.seats
		if deck.rescue_seat == root.rescue_seat:
			deck.rescue_seat = _previous.rescue
		if is_instance_valid(root.home) and root.home.passengers == root:
			root.home.passengers = _previous.controller
		_previous.clear()
	root.home = null
	root.free()
	root = null
