# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local Bison interior. Home owns the empty Cabin mount, walker, flight,
## permissions and physics tick. Mount/unmount outside a physics query.
const Decks := preload("decks.gd")
const Boarding := preload("boarding.gd")
const Bridge := preload("bridge.gd")
const Racks := preload("racks.gd")
const Distribution := preload("distribution.gd")
const Sorter := preload("sorter.gd")
const Berth := preload("berth.gd")
const Passengers := preload("passengers.gd")
const Comms := preload("comms.gd")
const Workshop := preload("workshop.gd")
const Fleet := preload("../fleet.gd")
const Exterior := preload("../ship_exterior.gd")
const VIEW_BITS := Exterior.CABIN_LAYER | Exterior.OWNER_HULL_LAYER

var room: Node3D
var boarding: Boarding
var bridge: Bridge
var racks: Racks
var bus: Distribution
var sorter: Sorter
var berth: Berth
var passengers: Passengers
var comms: Comms
var workshop: Workshop
var _home
var _profile := ""
var _walk_view := 0
var _helm_view := 0


static func _local(ship) -> bool:
	return is_instance_valid(ship) and ship.store.model == Fleet.INDUSTRIAL \
		and not ship.crew.bridge.guest and ship.profile != "" and ship.profile == ship.store.owner


static func _busy(ship) -> bool:
	var w: ShipWalker = ship.walker
	return w.seated or w.stationary or w.transfer.active or w.helm_transfer.active \
		or w.parkour.mode != "" or ship.riding or ship.editing or ship.pressing != "" \
		or ship.module_hold != "" or ship.computer.access.device != "" \
		or ship.computer.splitter.visible or ship.studio.machines.split_time > 0.


func _current() -> bool:
	return _local(_home) and _home.profile == _profile and is_instance_valid(room) \
		and room.is_inside_tree() and not room.is_queued_for_deletion() \
		and is_instance_valid(boarding.walker) and _home.walker == boarding.walker \
		and boarding.walker.helm_transfer == bridge and boarding.walker.helm == bridge.art \
		and _home.passengers == passengers.root and _home.studio.service == racks and _home.sorter == sorter.root


## Called by the local hull owner after the fleet change succeeds. A
## repeated presentation of the same hull must not reset either platform.
func select_hull(ship) -> bool:
	if not is_instance_valid(ship) or ship.crew.bridge.guest or (_home != null and _home != ship):
		return false
	if ship.store.model != Fleet.INDUSTRIAL:
		return room == null or detach()
	if room == null:
		return attach(ship)
	if not _current():
		return false
	sync_view()
	return sync()


## Refuse even a hidden old cabin. In particular the original exit lift
## lives outside Cabin and would still obstruct the lower hatch.
func attach(ship, live := false, read_manifest := true) -> bool:
	if is_instance_valid(room) or not _local(ship) or not is_instance_valid(ship.walker):
		return false
	var mount: Node3D = ship.cabin
	var w: ShipWalker = ship.walker
	if not is_instance_valid(mount) or not mount.is_inside_tree() or not mount.is_visible_in_tree() \
			or mount.is_queued_for_deletion() or mount.get_child_count() != 0 \
			or not mount.global_transform.is_equal_approx(Transform3D.IDENTITY) \
			or not w.is_inside_tree() or w.get_world_3d() != mount.get_world_3d() or _busy(ship) \
			or ship.sorter != null or ship.studio.readers.has(Sorter.ID) \
			or not ship.flight.avionics or not ship.flight.avionics.world or not ship.flight.avionics.world.devices:
		return false
	for previous: Node3D in [ship.studio.lift, ship.studio.exit_lift, w.helm.helm_root if w.helm else null]:
		if is_instance_valid(previous) and previous.is_inside_tree():
			return false

	room = Node3D.new()
	room.name = "C6"
	Decks.build_level(room, false)
	Decks.build_level(room, true)
	boarding = Boarding.new(room, w)
	bridge = Bridge.new(room)
	racks = Racks.new(room, bridge.art)
	bus = Distribution.new(room, bridge.art)
	sorter = Sorter.new(room, bridge.art)
	berth = Berth.new(room, bridge.art)
	passengers = Passengers.new(room, bridge.art)
	# Home._ship_visual_added assigns the interior layer to every child.
	# Preserve only the carriage parts authored for both sides of the hull.
	var shared: Array[GeometryInstance3D] = []
	for skin: GeometryInstance3D in boarding.lifts.dock.find_children("*", "GeometryInstance3D", true, false):
		if skin.layers & Exterior.OWNER_HULL_LAYER:
			shared.append(skin)
	mount.add_child(room)
	for skin in shared:
		skin.layers = VIEW_BITS
	for lamp: Light3D in room.find_children("*", "Light3D", true, false):
		lamp.layers = Exterior.CABIN_LAYER
	racks.chamber.lamp.light_cull_mask |= racks.chamber.MONITOR_LAYER

	if not passengers.bind(ship, live) or not bridge.attach(w):
		_discard()
		return false
	if not racks.attach(ship):
		bridge.detach()
		_discard()
		return false
	if not sorter.attach(ship):
		racks.detach()
		bridge.detach()
		_discard()
		return false
	if not bus.attach(ship):
		sorter.detach()
		racks.detach()
		bridge.detach()
		_discard()
		return false
	# Only a complete Home has the SDK inventory, physical printer and
	# radio indicator. A failed binding must undo every earlier binding.
	if live:
		comms = Comms.new(room, bridge.art)
		workshop = Workshop.new(room, bridge.art)
		var linked := comms.attach(ship)
		if not linked or not workshop.attach(ship):
			if linked:
				comms.detach()
			bus.detach()
			sorter.detach()
			racks.detach()
			bridge.detach()
			_discard()
			return false
	_home = ship
	_profile = ship.profile
	_walk_view = w.camera.cull_mask & VIEW_BITS
	_helm_view = w.pilot_camera.cull_mask & VIEW_BITS
	bridge.finished.connect(ship._helm_ready)
	boarding.outside_changed.connect(_outside)
	sync_view()
	if read_manifest:
		sync()
	return true


func _outside(on_quay: bool) -> void:
	_home._outside(on_quay)
	sync_view()


## Keep the shared shutter, sleeve and platform visible on the quay.
## Neither the old oval floor cut nor its light lists apply to this shaft.
func sync_view() -> void:
	if not _current():
		return
	var aboard: bool = not _home.outside
	var w := boarding.walker
	Exterior.configure_camera(w.camera, aboard)
	Exterior.configure_camera(w.pilot_camera, true)
	bridge.root.visible = aboard
	berth.root.visible = aboard
	sorter.root.visible = aboard
	bus.root.visible = aboard
	racks.root.visible = aboard or racks.chamber.shown
	if comms:
		comms.sync_view()
		workshop.sync_view()


## One read after Home commits the current ship. Packing includes locker
## items and sealed lots. Ore indications use only this hull's DriftHold.
func sync() -> bool:
	if not is_instance_valid(room):
		return false
	if not _current() or not _home.flight.avionics or not _home.flight.avionics.world \
			or not _home.flight.avionics.world.devices:
		racks.clear_state()
		bus.clear_state()
		sorter.clear_state()
		bridge.instruments.sync_cargo({}, false)
		passengers.root.clear_state()
		return false
	var a: Racks.Avionics = _home.flight.avionics
	var world := a.world
	var records := world.orbital
	var sealed: bool = records.collected() > 0 and records.job.family in ["assay", "recorder", "mining"]
	var shared = _home.computer.captain_freight
	var freight: bool = world.consignment_aboard() or (shared.profile == _profile \
		and (shared.active.get("stage", 0) == 2 or shared.service_cargo()))
	var field: bool = world.Trip.aboard(world.expedition) and world.expedition.carrier == "private"
	racks.sync_state(a, _home.store.locker.stacks(_home), sealed, freight, field)
	var stock: Dictionary = _home.store.drift.stock
	sorter.sync_state(a, stock)
	bus.sync_state(a)
	bridge.instruments.sync_cargo(stock, sorter.powered)
	var rescue: Dictionary = shared.service if shared.profile == _profile else {}
	var observers: Array = []
	if comms:
		comms.sync()
		workshop.sync()
		observers = _home.flight.deeds.watch.roster(_home)
	passengers.sync(world, rescue if rescue.get("kind") == "evacuate" and rescue.get("phase") == "deliver" else {}, observers)
	return true


## Geometric lookup also used by DeckAccess while walking input is paused.
## Do not fall through to any saucer stations on an empty result.
func station() -> String:
	if not _current() or not room.is_visible_in_tree() or boarding.lifts.active or bridge.active:
		return ""
	var w := boarding.walker
	if w.seated or w.transfer.active or w.parkour.mode != "":
		return ""
	if w.stationary:
		# The suit locker freezes walking. Recheck the actual dock plate
		# without exposing other controls or treating a lift call as a ride.
		var pair := boarding.lifts
		if _home.eva.phase == _home.eva.Phase.LOCKER and not _home.outside and w.walking \
				and w.is_on_floor() and pair.can_depart() \
				and pair.action(pair.dock, room.to_local(w.global_position)) == &"ride":
			return "dock_lift"
		return ""
	var lift := boarding.station()
	if not lift.is_empty() or _home.outside:
		return lift
	var feet := room.to_local(w.global_position)
	if bridge.root.is_visible_in_tree() and bridge.station(feet) == "pilot":
		return "pilot"
	var id := berth.station(feet)
	if comms and id.is_empty():
		id = comms.station(feet, w.yaw, w.pitch, _home.module_hold)
	if workshop and id.is_empty():
		id = workshop.station(feet, w.yaw, w.pitch, _home.module_hold)
	if id.is_empty():
		id = racks.station(feet, _home.module_hold == Racks.SLOT_ID, w.pitch)
	if id.is_empty():
		id = sorter.station(feet, _home.module_hold == Sorter.ID)
	if id.is_empty():
		id = bus.station(feet, w.yaw, w.pitch, _home.module_hold)
	if id.is_empty():
		id = passengers.station(feet)
	return id


## A short inspection is possible at the centre. Only the real reader
## authorises starting or continuing the existing hold-to-remove action.
func at_reader(id: String) -> bool:
	if station() != id:
		return false
	if id == Sorter.ID:
		return sorter.station(room.to_local(boarding.walker.global_position), true) == id
	var w := boarding.walker
	var at := room.to_local(w.global_position)
	if comms and id in Comms.IDS:
		return comms.at_reader(id, at, w.yaw, w.pitch)
	if workshop and id in Workshop.IDS:
		return workshop.at_reader(id, at, w.yaw, w.pitch)
	if id in Distribution.IDS:
		return bus.at_reader(id, at, w.yaw, w.pitch)
	return id in [Racks.SLOT_ID, Racks.LOOP_ID]


## World contact for the existing prompt/gesture. Reader is an anchor of
## the same station, never another inventory entry or interaction id.
func target(id: String, reader := false) -> Vector3:
	if not _current() or not room.is_visible_in_tree():
		return Vector3.INF
	if id in ["lift", "dock_lift"]:
		var car := boarding.lifts.dock if id == "dock_lift" else boarding.lifts.bridge
		var y := car.upper if absf(boarding.walker.position.y - car.upper) < .045 else car.lower
		return car.to_global(car.center(y) + Vector3.UP * .12)
	if _home.outside:
		return Vector3.INF
	if id == "pilot":
		return bridge.art.chair.handle.global_position
	if id in ["rest", "galley"]:
		return berth.target(id)
	if id in [Passengers.TALK, Passengers.LIST]:
		return passengers.target(id)
	if id == Sorter.ID:
		return sorter.target("reader" if reader else id)
	if comms and id in Comms.IDS:
		return comms.target(id, reader)
	if workshop and id in Workshop.IDS:
		return workshop.target(id, reader)
	if id in Distribution.IDS:
		return bus.target(id, reader)
	if reader and id in [Racks.SLOT_ID, Racks.LOOP_ID]:
		return (racks.reader if id == Racks.SLOT_ID else racks.fuel_reader).slot.global_position
	return racks.target(id)


## Candidate feet only. Home still owns occupancy, aim, final station
## validation and the decision to move. Never quick-jump onto a platform.
func approach(id: String, reader := false) -> Vector3:
	if not _current() or _home.outside or not room.is_visible_in_tree() \
			or boarding.lifts.active or bridge.active:
		return Vector3.INF
	if id == "pilot":
		var p: Vector3 = Decks.PILOT[-1]
		return p if Decks.safe_deck(room, p) and bridge.station(p) == id else Vector3.INF
	if id in ["rest", "galley"]:
		return berth.approach(id) if berth.can_approach(id) else Vector3.INF
	if id == Sorter.ID:
		var anchor := "reader" if reader else id
		return sorter.approach(anchor) if sorter.can_approach(anchor) else Vector3.INF
	if comms and id in Comms.IDS:
		return comms.approach(id, reader) if comms.can_approach(id, reader) else Vector3.INF
	if workshop and id in Workshop.IDS:
		return workshop.approach(id, reader) if workshop.can_approach(id, reader) else Vector3.INF
	if id in Distribution.IDS:
		return bus.approach(id, reader) if bus.can_approach(id, reader) else Vector3.INF
	return racks.approach(id) if racks.can_approach(id) else Vector3.INF


## Preflight all inverse bindings before changing any one of them.
## A model/profile may already have changed. Never read its cargo on exit.
func can_detach() -> bool:
	if not is_instance_valid(room) or not is_instance_valid(_home) or boarding.lifts.active \
			or berth.deployment != 0. or not is_instance_valid(boarding.walker) \
			or _home.walker != boarding.walker or _busy(_home):
		return false
	var studio = _home.studio
	var m = studio.machines
	if comms and (not comms.can_detach() or not workshop.can_detach()):
		return false
	return bus.can_detach() and boarding.walker.helm_transfer == bridge and boarding.walker.helm == bridge.art \
		and studio.service == racks and m.chamber == racks.chamber and m.meter == racks.meter \
		and studio.readers.get(Racks.LOOP_ID) == racks.fuel_reader and m.panels.get(Racks.LOOP_ID) == racks.fuel \
		and _home.field_case == racks.field_case and _home.sorter == sorter.root and _home.ore_rack == sorter \
		and _home.passengers == passengers.root \
		and studio.readers.get(Sorter.ID) == sorter.reader and racks.chamber.home == _home \
		and sorter.root.host != null and sorter.root.host.get_ref() == _home


func detach() -> bool:
	if not can_detach():
		return false
	if comms and (not workshop.detach() or not comms.detach()):
		return false
	if not bus.detach() or not sorter.detach() or not racks.detach() or not bridge.detach():
		return false
	bridge.finished.disconnect(_home._helm_ready)
	boarding.outside_changed.disconnect(_outside)
	var w := boarding.walker
	w.camera.cull_mask = (w.camera.cull_mask & ~VIEW_BITS) | _walk_view
	w.pilot_camera.cull_mask = (w.pilot_camera.cull_mask & ~VIEW_BITS) | _helm_view
	_discard()
	return true


func _discard() -> void:
	# Synchronous removal also retires lights, plate tweens, both hoists,
	# the bed group and every collision shape before another hull enters.
	if passengers:
		passengers.release()
		passengers = null
	room.free()
	room = null
	comms = null
	workshop = null
	berth = null
	bus = null
	sorter = null
	racks = null
	bridge = null
	boarding = null
	_home = null
	_profile = ""
