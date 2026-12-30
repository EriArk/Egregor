# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the south approach and the courtyard in Watch's sight lines. No
## Grounds, flight registration, resident mount, pilot, manifest or order.
const Plan = preload("../nearshore/plan.gd")
const Site = Plan.Site
const Paving = preload("../nearshore/paving.gd")
const House = preload("../nearshore_arch/atelier.gd")
const Tray = preload("../nearshore_arch/intake_tray.gd")
const Quay = preload("../city_quay/banks.gd")
const Gate = preload("gate.gd")
const Works = preload("../slipway_art/works.gd")
const Exterior = preload("../ship_exterior.gd")
const Deck = preload("watch_replay_deck.gd")
const Skyline = preload("watch_replay_skyline.gd")
const Grove = preload("../shore_orchard/grove.gd")
const Pavilion = preload("../clinic_art/pavilion.gd")
const LightRig = preload("watch_replay_light.gd")
const FRONT := ["council", "clinic", "archive", "dorm", "cafe", "academy"]
# Include complete links out to the foundry gate, the power gardens and
# the northern distributor. Both banks of the landing walk end at z=60.65.
const STREET := Rect2(-65, -26, 72, 89)

var origin: Node3D
var trail: Plan
var _quay_plots: Array[Rect2] = []
var yard := {}
var portal := {}
var rooms := {}
var ready := false
var company := preload("../threshold_life/company.gd").new()
var light := LightRig.new()
var exterior: Exterior

# The normal workshops make their contacts alongside their mesh batches.
# Discard those contacts OFF tree, before even the private physics space
# can see them. Do not register the replay with the live scenery manager.
func _publish(batch: Node3D) -> bool:
	for body in batch.find_children("*", "CollisionObject3D", true, false):
		body.free()
	for mesh in batch.find_children("*", "GeometryInstance3D", true, false):
		if mesh.is_in_group(&"scenery_lod"):
			mesh.remove_from_group(&"scenery_lod")
	if batch.get_child_count() == 0:
		batch.free()
		return false
	origin.add_child(batch)
	return true

func waterfront() -> bool:
	trail = Plan.new()
	light.shade(trail)
	var batch := Node3D.new()
	batch.name = "Inlet"
	var k := Quay.Yard.new(0, Quay.Survey.new(trail, {}))
	var wall := Quay.Strand.new(k)
	wall.build()
	Quay.Fittings.new(k).build(wall)
	Quay.Stone.new(k).build(wall)
	Quay.Reeds.new(k).build(wall.pockets)
	_quay_plots = k.reserved
	k.publish(batch)
	return _publish(batch)

func paving() -> bool:
	var batch := Node3D.new()
	batch.name = "Terraces"
	var street := Paving.new()
	street.layer = 0
	for id: String in FRONT + ["reception"]:
		street._sector(Site.at(id))
		street._floor(id)
	for item: Array in [[Site.at("capsules"), Vector2(10.8, 10.5), "capsules"],
			[Site.LANDING - Vector3.BACK * .2, Vector2(9.2, 9.7), "gate"]]:
		street._sector(item[0])
		street._platform(item[0], item[1], item[2])
	var clinic := House.Joinery.new("capsules", Site.frame("capsules"), 0, House.TRADES.clinic)
	Pavilion.new().build(clinic)
	clinic.install(batch)
	_streets(street, batch, false)
	return _publish(batch)

func berth() -> bool:
	var batch := Node3D.new()
	batch.name = "LandingApron"
	var street := Paving.new()
	street.layer = 0
	for item: Array in [Site.SHIPYARD, Site.FERRY, [Site.Channel.PIER, Vector2(3.74, 2.86), "alder"]]:
		street._sector(item[0])
		street._platform(item[0], item[1], item[2])
	street._gangway()
	# Same face as Flight.landing_deck, without the cylinder or its body.
	var deck := MeshInstance3D.new()
	deck.name = "LandingDrum"
	deck.position = Site.LAST_FLOOR - Vector3.UP * Deck.TOP
	var belt := Works.Cradle.BELT - Site.LAST_FLOOR
	var ray := light.sun.basis.z
	var cast := belt - ray * (belt.y / maxf(.05, ray.y))
	var shade := smoothstep(.25, .78, light.sun.light_energy) if light.sun.shadow_enabled else 0.
	Deck.new().fit(deck, Vector2(cast.x, cast.z), shade)
	batch.add_child(deck)
	street._sector(Site.LAST_FLOOR)
	var k := street.k
	# Seat the rim on the same surveyed piles as the neighbouring bridges.
	# Their heads at -0.281 m lie inside the 0.4 m plate.
	for i in 16:
		k.place(Site.LAST_FLOOR, TAU * i / 16.)
		var foot := Vector3(Paving.DIAL - .24, 0., 0.)
		var drop := Site.LAST_FLOOR.y - .281 - street._ground(foot) + .23
		street.grid.support(foot.x, 0., maxf(.45, drop), false)
	k.place()
	Skyline.returns(street)
	_streets(street, batch, true)
	return _publish(batch)

func _streets(street: Paving, batch: Node3D, lower: bool) -> void:
	var joints: Dictionary[Vector3, float] = {}
	for lane: Dictionary in trail.lanes:
		if lane.paved or not STREET.has_point(Vector2(lane.a.x, lane.a.z)) \
				or not STREET.has_point(Vector2(lane.b.x, lane.b.z)):
			continue
		if (minf(lane.a.y, lane.b.y) < 1.) == lower:
			street._sector((lane.a + lane.b) * .5)
			street._span(lane.a, lane.b, lane.width, lane.room_a, lane.room_b)
		# Each end has one owner, even across the break in grade. Include
		# the width of every meeting span when sizing the landing.
		for p: Vector3 in [lane.a, lane.b]:
			if (p.y < 1.) == lower and Paving._open(p):
				joints[p] = maxf(joints.get(p, 0.), lane.width)
	for p: Vector3 in joints:
		street._sector(p)
		street._joint(p, joints[p])
	for zone: Paving.K in street._patches.values():
		zone.install(batch)

func skyline(draw: Callable) -> bool:
	var batch := Node3D.new()
	batch.name = "Harbour" + String(draw.get_method()).to_pascal_case()
	draw.call(batch)
	# The close detail passes end well before the camera reaches these
	# districts. Keep just their structural sheets and wind/solar assemblies.
	for mesh: GeometryInstance3D in batch.find_children("*", "GeometryInstance3D", true, false):
		if mesh.name in [&"Fretwork", &"Household"] or mesh.is_in_group(&"ground_cover"):
			mesh.free()
		else:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _publish(batch)

func gardens() -> bool:
	var batch := Node3D.new()
	batch.name = "ShoreGardens"
	var land := Grove.Survey.new([Site.RADIUS, Site.ANGLE, "ridge"], trail.lanes, trail.gardens())
	var grove := Grove.new()
	var houses := {}
	for id: String in Site.BUILDINGS:
		houses[id] = Site.frame(id)
		land.door(houses[id], Vector3.BACK, 3.78)
		land.door(houses[id], Vector3.RIGHT, 3.54)
	land.protect(Site.LANDING, Vector3(-46, 0, 40), 2.3)
	for id: String in ["yard", "academy", "quay", "deck", "alder"]:
		land.protect(Site.LANDING, Site.at(id), 1.95)
	var kit := Grove.Terrace.new(land, 0)
	var orchard := Grove.Orchard.new(kit)
	var flowers := Grove.Borders.new(kit)
	# The two west windbreaks and the trees behind the public walk.
	for i in Grove.TREES.size():
		var tree: Vector4 = Grove.TREES[i]
		if not STREET.has_point(Vector2(tree.x, tree.y)):
			continue
		var p := Vector2(tree.x, tree.y)
		if not orchard.tree(p, tree.z, i % 3, tree.w):
			orchard.tree(p, tree.z * .84, i % 3, tree.w)
	for bed: Array in Grove.BEDS:
		if STREET.has_point(bed[0]):
			flowers.terrace(bed[0], bed[1], bed[2], bed[3], bed[4])
	for hedge: Vector3 in Grove.HEDGES:
		var at := Vector2(hedge.x, hedge.y)
		if STREET.has_point(at):
			orchard.shrub(at, hedge.z, grove._nearest(houses, at), at.x * .28 + at.y)
	kit.publish(batch)
	# The road stops at the quay, but the planted shoulders follow the inlet.
	land.reserved.append_array(_quay_plots)
	Skyline.banks(batch, trail, land, STREET.merge(Quay.Survey.LOT))
	return _publish(batch)

func facade(id: String) -> bool:
	var batch := Node3D.new()
	batch.name = id.to_pascal_case()
	var k := House.Joinery.new(id, Site.frame(id), 0, House.TRADES[id])
	House.Walls.new().build(k)
	House.Roofs.new().build(k)
	House.Signs.new().build(k)
	k.install(batch)
	return _publish(batch)

func reception(art) -> bool:
	var batch := Node3D.new()
	batch.name = "Reception"
	var room := House.new().mount(batch, art, 1, "reception", Site.at("reception"), Site.BUILDINGS.reception[1])
	if room.is_empty():
		batch.free()
		return false
	rooms.reception = room.root
	# The counter predates registration. Its real lid stays closed.
	var fitted := Tray.new().bind(self)
	return _publish(batch) and fitted

func landing(art) -> bool:
	var batch := Node3D.new()
	batch.name = "Landing"
	var gate := Gate.new()
	portal = gate.mount(batch, art, 1, Site.LANDING)
	# Set the resting light once. Only Watch then drives the bell and signal.
	gate.tick(0., true, true)
	return _publish(batch) and not portal.is_empty()

func slipway(art) -> bool:
	var batch := Node3D.new()
	batch.name = "BuildingSlip"
	var works := Works.new()
	var result := works.mount(batch, art, 1)
	if result.is_empty():
		batch.free()
		return false
	yard = {"root": result.root}
	# Occupied berth, no serial or personal progress. Set lights once;
	# running Works.tick alongside Watch would pose the same winch twice.
	works.progress({}, true)
	works.tick(0., Works.Cradle.BELT, true)
	return _publish(batch)

func wayfarer() -> bool:
	# The display exterior fits the same hull and four gravity emitters in
	# _ready. Only local_ship installs physics, a cabin light and a hull key.
	exterior = preload("res://exterior.tscn").instantiate() as Exterior
	exterior.detailed_ship = true
	exterior.process_mode = Node.PROCESS_MODE_DISABLED
	exterior.name = "Wayfarer"
	exterior.position = Works.Cradle.BELT + Vector3(0, .49, -.26)
	if not _publish(exterior):
		return false
	exterior.set_bay(0., 0., Site.LAST_FLOOR.y - exterior.position.y)
	return true

func frame(lens: Camera3D, seconds: float) -> void:
	light.frame(lens, seconds)
	exterior.ring_material.set_shader_parameter(&"cycle", fmod(seconds * .46, 1.))

func wardrobe() -> bool:
	# Warm only. actor() stays empty, so Watch uses its six manual poses.
	ready = company.warm(origin)
	return ready
