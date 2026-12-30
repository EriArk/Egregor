# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resident presentation of an island. The route survives eviction. No
## character's registration, money, practice or inventory is owned by a mesh.
const Plan = preload("plan.gd")
const Site = Plan.Site
const Channel = Site.Channel
const Paving = preload("paving.gd")
const Houses = preload("../nearshore_arch/atelier.gd")
const Arrival = preload("../arrival_art/gate.gd")
const Company = preload("../threshold_life/company.gd")
const Works = preload("../slipway_art/works.gd")
const Practice = preload("../practice_art/grounds.gd")
const Clinic = preload("../clinic_art/centre.gd")
const Lab = preload("../shore_lab/instruments.gd")
const Grove = preload("../shore_orchard/grove.gd")
const Campus = preload("../campus_arch/campus.gd")
const North = preload("../city_north/residence.gd")
const Parks = preload("../city_gardens/parks.gd")
const Strand = preload("../city_strand/strand.gd")
const Foundry = preload("../city_works/works.gd")
const Park = preload("../city_power/park.gd")
const Grid = preload("../city_power/grid.gd")
const Main = preload("../city_works/conduit.gd")
var grid := Grid.new()
var park := Park.new()
var trunk := Main.new()
const Freight = preload("../city_freight/freight.gd")
const Transit = preload("../city_transit/transit.gd")
var foundry := Foundry.new()
var freight := Freight.new()
var tram := Transit.new()
var trail: Plan
var origin: Node3D
var hulls: Array[AABB] = []
var gate := Arrival.new()
var company := Company.new()
var slip := Works.new()
var practice := Practice.new()
var med := Clinic.new()
var lab := Lab.new()
var centre: Dictionary = {}
var bench: Dictionary = {}
var reading: Dictionary = {}
var portal: Dictionary = {}
var yard: Dictionary = {}
var field: Dictionary = {}
var rooms: Dictionary = {}
var ready := false
var _cast_for := 0
var _on_mat := ""
var _tick := -1
var _parked := false
var _previous := Vector3.INF
var _houses := Houses.new()
var _paving := Paving.new()
var ambient := preload("../city_light/ambient.gd").new()

func assembly(shore: Node3D, art, layer: int, way: Plan, layout: Dictionary) -> Array[Callable]:
	origin = shore
	trail = way
	trail.frame = shore
	layout["waterfront"] = trail.gardens()
	layout["paving_shade"] = trail.shade()
	var work: Array[Callable] = [_paving.mount.bind(shore, trail, layer)]
	work.append(preload("../city_wayfinding/signs.gd").mount.bind(shore, trail))
	for name: String in Site.BUILDINGS:
		work.append(_house.bind(art, layer, name))
	work.append(_portal.bind(art, layer))
	work.append(_yard.bind(art, layer))
	work.append(_clinic.bind(art, layer))
	work.append(_research.bind(art, layer))
	work.append(_school.bind(art, layer))
	work.append(_campus.bind(layer))
	work.append_array(North.assembly(origin,layer,hulls))
	work.append(_plant.bind(layer))
	work.append(_energy.bind(layer))
	var stores := freight.prepare(origin,layer)
	layout.waterfront.append_array(stores.reserved)
	for deliver: Callable in stores.steps:
		work.append(deliver)
	work.append(_register.bind(stores.hulls))
	work.append(_line.bind(layer,layout))
	work.append(_margins.bind(layer,layout))
	work.append(_quay.bind(layer,layout))
	work.append(_outcrops.bind(layer,layout))
	work.append(company.warm.bind(shore))
	work.append(_garden.bind(art, layer, layout))
	work.append_array(Parks.assembly(origin,layer,trail,layout,hulls))
	# The strand samples the completed banks and the last reserved beds.
	# It contributes no hard geometry to the harbour or to the flight grid.
	work.append_array(Strand.assembly(origin,trail,layout))
	work.append_array(ambient.assembly(origin))
	work.append(_complete)
	return work

func _register(volumes: Array) -> void:
	hulls.append_array(volumes)

func _margins(layer: int, layout: Dictionary) -> void:
	var verge := preload("../city_verge/seams.gd").new()
	var result := verge.mount(origin,layer,trail)
	_register(result.hulls)
	layout.waterfront.append_array(verge.reserved)

func _campus(layer: int) -> void:
	_register(Campus.new().mount(origin,layer).hulls)

func _quay(layer: int, layout: Dictionary) -> void:
	var edge := preload("../city_quay/banks.gd").new()
	_register(edge.mount(origin,layer,trail,layout).hulls)
	layout.waterfront.append_array(edge.reserved)

func _outcrops(layer: int, layout: Dictionary) -> void:
	var rocks := preload("../city_crags/outcrops.gd").new()
	_register(rocks.mount(origin,layer,trail,layout).hulls)
	layout.waterfront.append_array(rocks.reserved)

func _plant(layer: int) -> void:
	_register(foundry.mount(origin,layer).hulls)

func _energy(layer: int) -> void:
	_register(park.mount(origin,layer).hulls)
	_register(trunk.mount(origin,layer,Park.SOCKET,Park.OFFSETS).hulls)

func _line(layer: int, layout: Dictionary) -> void:
	var line := tram.mount(origin,layer)
	_register(line.hulls)
	layout.waterfront.append_array(line.reserved)

func _house(art, layer: int, id: String) -> void:
	var design := _houses.mount(origin, art, layer, id, Site.at(id), Site.BUILDINGS[id][1])
	rooms[id] = design.root
	hulls.append_array(design.hulls)

func _portal(art, layer: int) -> void:
	portal = gate.mount(origin, art, layer, Site.LANDING)
	hulls.append_array(portal.hulls)

func _yard(art, layer: int) -> void:
	yard = slip.mount(origin, art, layer)
	hulls.append_array(yard.hulls)

func _clinic(art, layer: int) -> void:
	centre = med.mount(origin,art,layer)
	hulls.append_array(centre.hulls)

func _research(art, layer: int) -> void:
	bench = lab.mount(origin,art,layer)
	hulls.append_array(bench.hulls)

func _school(art, layer: int) -> void:
	field = practice.mount(origin, art, layer)
	hulls.append_array(field.hulls)

func _garden(art, layer: int, layout: Dictionary) -> void:
	var garden := Grove.new().mount(origin, art, layer, trail)
	hulls.append_array(garden.hulls)
	layout.waterfront.append_array(garden.reserved)

func _complete() -> void:
	ready = true

func _bind(art, world) -> void:
	if _cast_for == world.get_instance_id():
		return
	_cast_for = world.get_instance_id()
	company.mount(origin, art, trail, world)
	company.bind_tram(tram)
	_on_mat = ""
	_previous = Vector3.INF
	practice.spar(false)
	_tick = -1

func unmount() -> void:
	ambient.unmount()
	ready = false
	if trail and trail.frame == origin:
		trail.frame = null
	tram.unmount()
	park.unmount()
	freight.unmount()
	foundry.unmount()
	company.unmount()
	med.unmount()
	lab.unmount()
	slip.unmount()
	rooms.clear()
	origin = null

func update_order(world, order: Dictionary, parked: bool) -> void:
	if not ready:
		return
	_tick = world.now
	_parked = parked
	slip.progress(order,parked,world.ports[str(Channel.HOME)].stock)
	foundry.sync(order,world.now)
	company.yard_shift(order,world.now)

func step(art, world, actor: String, dt: float, eye: Vector3, reduced: bool,
		parked: bool, rising: bool, graduate: bool, walker = null, sound = null) -> Dictionary:
	if not ready or not is_instance_valid(origin):
		return {}
	_bind(art,world)
	if _tick != world.now or parked != _parked:
		update_order(world,world.keel.display(actor) if not actor.is_empty() else {},parked)
	var here := origin.to_local(eye) if eye.is_finite() else Vector3.INF
	tram.step(dt,walker,actor,false,reduced,sound)
	foundry.step(dt,here,reduced)
	freight.step(world,actor,dt,here,reduced)
	if grid.step(world,tram,parked,freight.airborne()):
		trunk.update(grid.state)
	park.step(dt,here,reduced,grid.state)
	company.arrival(rising,graduate)
	if not here.is_finite() and not _previous.is_finite():
		return {}
	_previous = here
	company.tick(dt,here,reduced,walker)
	var close := here.distance_squared_to(Site.LANDING) < 35.*35.
	var guest := company.arrival_id()
	if close and not guest.is_empty() and guest != _on_mat:
		gate.pulse(true)
	_on_mat = guest
	gate.tick(dt,close,reduced)
	reading = med.tick(dt,here,reduced)
	lab.tick(dt,here,reduced)
	if not here.is_finite():
		practice.spar(false)
		return {}
	slip.tick(dt,here,reduced)
	return practice.tick(dt,here,reduced)
