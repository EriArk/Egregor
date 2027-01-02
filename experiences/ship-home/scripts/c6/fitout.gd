# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local hull-change transaction. The original cabin, both dock attachments
## and the new room never share a physics world. Keep the same HUD, flight
## owner, members and chair controller until the return actually succeeds.
const Quarters := preload("quarters.gd")
const Swap := preload("helm_swap.gd")
const Fleet := Quarters.Fleet
var active: bool:
	get: return is_instance_valid(_home) and _rail.active
var quarters := Quarters.new()
var _rail := Swap.new()
var _home
var _original: Node3D
var _mount: Node3D
var _rider: Node3D
var _vacated: Dictionary
var _parked: Array[Node] = []
var _order := PackedInt32Array()
var _cameras := {}
var _changing := false

func can_enter(ship) -> bool:
	if _changing or _home != null or not is_instance_valid(ship) or not ship.is_inside_tree() \
			or ship.is_queued_for_deletion() or ship.crew.bridge.guest or ship.profile == "" \
			or ship.profile != ship.store.owner or not is_instance_valid(ship.walker) \
			or not ship.walker.is_inside_tree() or not is_instance_valid(ship.cabin) \
			or not ship.cabin.global_transform.is_equal_approx(Transform3D.IDENTITY) \
			or not ship.global_transform.is_equal_approx(Transform3D.IDENTITY) \
			or not ship.instruments.is_inside_tree() or ship.instruments.page != "" \
			or ship.instruments.helm_art != ship.art or ship.walker.helm != ship.art \
			or ship.studio.lift == null or not ship.cabin.is_ancestor_of(ship.studio.lift) \
			or not ship.cabin.is_ancestor_of(ship.art.helm_root) \
			or ship.flight.art != ship.art or ship.lift_passage.active or Quarters._busy(ship):
		return false
	for part: Node in [ship.cabin, ship.studio.exit_lift, ship.studio.suspension]:
		if not is_instance_valid(part) or part.get_parent() != ship or part.is_queued_for_deletion():
			return false
	return not is_instance_valid(ship.sorter) or ship.cabin.is_ancestor_of(ship.sorter)

func _park(ship) -> void:
	_home = ship
	_original = ship.cabin
	_rider = ship.sorter
	_vacated = {}
	if ship.studio.readers.has(Quarters.Sorter.ID):
		_vacated[Quarters.Sorter.ID] = ship.studio.readers[Quarters.Sorter.ID]
		ship.studio.readers.erase(Quarters.Sorter.ID)
	ship.sorter = null
	_parked.assign([_original, ship.studio.exit_lift, ship.studio.suspension])
	_parked.sort_custom(func(a:Node,b:Node)->bool:return a.get_index()<b.get_index())
	_order.clear()
	for part in _parked:
		_order.append(part.get_index())
		for lens:Camera3D in part.find_children("*","Camera3D",true,false):
			_cameras[lens] = lens.cull_mask
	for part in _parked:ship.remove_child(part)
	_mount = Node3D.new()
	_mount.name = _original.name
	ship.cabin = _mount
	ship.add_child(_mount)
	ship.move_child(_mount,_order[0])

func _recover() -> void:
	var ship = _home
	ship.remove_child(_mount)
	# Leave Cabin pointed at the empty mount for node_added. A returning
	# speciality light must keep its own assigned layers and cull masks.
	for i in _parked.size():
		var part := _parked[i]
		ship.add_child(part)
		ship.move_child(part,mini(_order[i],ship.get_child_count()-1))
	ship.cabin = _original
	ship.sorter = _rider
	ship.studio.readers.merge(_vacated,true)
	for lens:Camera3D in _cameras:
		if is_instance_valid(lens):lens.cull_mask=_cameras[lens]
	_mount.free()
	_forget()

func _forget() -> void:
	_parked.clear()
	_order.clear()
	_cameras.clear()
	_vacated.clear()
	_rider = null
	_original = null
	_mount = null
	_home = null

func enter(ship) -> bool:
	if active:
		return ship == _home and _mount == ship.cabin and ship.store.model == Fleet.INDUSTRIAL \
			and quarters.select_hull(ship)
	if not can_enter(ship) or ship.store.model != Fleet.INDUSTRIAL:
		return false
	_changing = true
	_park(ship)
	var mounted := quarters.attach(ship, true, not _booking)
	if not mounted or not _rail.attach(ship,quarters.bridge):
		if not mounted or quarters.detach():
			_recover()
		else:
			push_error("Unable to detach the incomplete C6 room")
		_changing = false
		return false
	_changing = false
	return true

func can_leave(ship) -> bool:
	if not active or _changing or ship != _home or ship.cabin != _mount \
			or _mount.get_parent() != ship or not quarters.can_detach() \
			or ship.instruments.page != "" or not _rail.can_detach():
		return false
	for part in _parked:
		if not is_instance_valid(part) or part.get_parent() != null or part.is_queued_for_deletion():
			return false
	return true

func leave(ship) -> bool:
	if not can_leave(ship):return false
	_changing = true
	if not _rail.detach():
		_changing = false
		return false
	if not quarters.detach():
		_rail.attach(ship,quarters.bridge)
		_changing = false
		return false
	_recover()
	_changing = false
	return true

# Only when disposing the owning Home. The active cabin is already one of
# its children and is still responsible for all nodes in that subtree.
func dispose() -> void:
	for part in _parked:
		if is_instance_valid(part) and part.get_parent()==null:part.free()
	_forget()

# Called synchronously by the yard after transaction, cargo and crew checks.
# The store's saving signal must sample the outgoing craft. No owner, flight
# system, manifest, position or inventory changes hands on a rejected write.
const BLOCKED := "Finish the current activity."
const FAILED := "Save failed · Ship unchanged"
var _booking := false

func exchange(ship, items:Array, swap:Dictionary) -> String:
	if _booking or _changing or not is_instance_valid(ship) or ship.crew.bridge.guest:
		return BLOCKED
	var s=ship.store
	var source:String=s.model
	var dest:String=swap.get("model","")
	if source==dest or dest not in Fleet.MODELS or not s.parked.has(dest) \
			or not s.valid_fleet({"model":dest, "parked":swap.get("parked")}) \
			or source not in swap.parked or (source==Fleet.INDUSTRIAL)!=active:
		return BLOCKED
	# On return both ends are intact and the exact inverse is available
	# without allocating a second cockpit, or touching either lift.
	if active and not can_leave(ship):return BLOCKED
	_booking=true
	var installing:=dest==Fleet.INDUSTRIAL
	if installing:
		s.model=dest
		var ready:=enter(ship)
		s.model=source
		if not ready:
			_booking=false
			return BLOCKED
	var written:bool=s.save(items,swap)
	if (installing and not written) or (not installing and written and active):
		if not leave(ship):
			# No frame or user callback runs between readiness and the
			# synchronous store operation. Losing a mount here is a bug.
			push_error("Shipyard changed a checked mount while writing the manifest")
	_booking=false
	return "" if written else FAILED
