# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local confirmed appearance for one walker. Never installs a descriptor,
## replaces identity, requests a recipe, changes ownership or writes a save.
const Look = preload("adapter.gd")
const Pieces = preload("pieces.gd")
const Costume = preload("costume.gd")
const Flight = Look.FlightSet
const Presenter = Look.Presenter
const SESSION := &"_arrival_wearer"
var _walker: WeakRef
var _owner := ""
var _look := {}
var _uniform := ""
var _keep_style := false
var _active: Costume
var _before := ""
var _base: Pieces
var _fitting: Pieces


static func _rig(model: Node3D) -> Skeleton3D:
	if not is_instance_valid(model) or model.is_queued_for_deletion() or model.get_child_count() == 0:
		return null
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return null
	var rig := rigs[0] as Skeleton3D
	var root := model.get_child(0)
	if rig.get_bone_count() != 54 or (rig != root and not root.is_ancestor_of(rig)):
		return null
	return rig


static func _hat(worn: Array) -> String:
	if worn.size() < 6 or worn[5] in ["", "none"]:
		return ""
	var id := String(worn[5])
	return "workshop" if id.ends_with(".hat") else id


# Bound the cache to the confirmed geometry and one fitting. Colour changes
# share read-only meshes. A missing/invalid part never replaces a working set.
func _parts(value: Dictionary, styled: bool, hat: String) -> Pieces:
	var pack := _fitting if styled else _base
	if pack and pack._hat == hat and pack._live.hair == value.hair \
			and pack._live.eyes == value.eyes and (styled or pack._live.top == value.top):
		return pack
	pack = Pieces.new()
	if not pack.prepare(value, styled, hat):
		return null
	if styled:
		_fitting = pack
	else:
		_base = pack
	return pack


# A raw duplicate may have copied the suit's metadata by reference. Never
# let the SDK's undress loop show a mesh belonging to a different actor.
static func _safe(model: Node3D, rig: Skeleton3D) -> bool:
	var suit := rig.get_node_or_null(Flight.NODE)
	if not suit:
		return true
	if not suit is MeshInstance3D or suit.get_meta("kit", "") not in Flight.IDS \
			or not suit.has_meta("covered") or not suit.get_meta("covered") is Array:
		return false
	for part in suit.get_meta("covered"):
		if not is_instance_valid(part) or not part is MeshInstance3D or not model.is_ancestor_of(part):
			return false
	return true


static func _kit(rig: Skeleton3D) -> String:
	var suit := rig.get_node_or_null(Flight.NODE)
	return suit.get_meta("kit", "") if suit else ""


static func _uncover(rig: Skeleton3D) -> void:
	var suit := rig.get_node_or_null(Flight.NODE)
	if suit:
		for part: MeshInstance3D in suit.get_meta("covered"):
			part.show()
		suit.set_meta("covered", [])


# Keep the very same suit mesh when possible. The training pack retains a
# direct reference to it. Refresh only its underneath list, excluding tools.
static func _cover(model: Node3D, rig: Skeleton3D, uniform: String) -> bool:
	var suit := rig.get_node_or_null(Flight.NODE)
	if not suit or _kit(rig) != uniform:
		return Flight.dress(model, uniform)
	var covered: Array[MeshInstance3D] = []
	for part: MeshInstance3D in model.get_child(0).find_children("*", "MeshInstance3D", true, false):
		if part != suit and part.visible and not Costume._attached(part, model):
			covered.append(part)
			part.hide()
	suit.set_meta("covered", covered)
	return true


func _rebind(walker, model: Node3D, rig: Skeleton3D) -> void:
	# install_avatar binds a newly staged presenter itself. An in-place
	# change refreshes just the channels consumed after pose and IK.
	if model is Presenter and walker.visual == model and model.is_inside_tree() \
			and walker.get("behavior") != null and walker.skeleton == rig:
		walker.behavior.correctives.bind(model, rig)
		walker.behavior.correctives.apply()


func _release(walker) -> void:
	var old := _active
	_active = null
	if not old:
		return
	if not is_instance_valid(old.model) or not is_instance_valid(old.rig) or not is_instance_valid(old.group):
		old.dispose()
		return
	var safe := _safe(old.model, old.rig)
	var kit := _kit(old.rig)
	if safe:
		_uncover(old.rig)
	old.restore()
	if safe:
		if kit == _uniform and not old.rig.has_node("CourtPack"):
			kit = _before
		_cover(old.model, old.rig, kit)
	if is_instance_valid(walker):
		_rebind(walker, old.model, old.rig)
		if old.model is Presenter and walker.visual == old.model and old.model.is_inside_tree():
			Costume.settle_restored(old.model)


static func _change_kit(model: Node3D, rig: Skeleton3D, wanted: String) -> bool:
	var prior := _kit(rig)
	if prior == wanted or Flight.dress(model, wanted):
		return true
	Flight.dress(model, prior)
	return false


func _wear(walker, model: Node3D, worn: Array, value: Dictionary, uniform: String, styled: bool) -> bool:
	var rig := _rig(model)
	if not rig or not _safe(model, rig):
		return false
	var same := _active != null and _active.model == model and is_instance_valid(_active.group)
	if rig.has_node(Costume.GROUP) and not same:
		return false
	var hat := _hat(worn) if styled else ""
	var current := _kit(rig)
	var wanted := current if rig.has_node("CourtPack") else uniform
	if same and _active.look == value and _active.styled == styled and _active.pack._hat == hat:
		return _change_kit(model, rig, wanted)
	var pack := _parts(value, styled, hat)
	if not pack:
		return false
	var next := Costume.new()
	if not next.stage(model, rig, pack, value, styled, worn):
		return false
	# All I/O, import and compatibility work succeeded. Swap in the same
	# stack frame. No process-frame wait between restoring and redressing.
	if not _change_kit(model, rig, wanted):
		next.dispose()
		return false
	_uncover(rig)
	if same:
		_active.restore()
	next.install()
	_cover(model, rig, wanted)
	if not same:
		_release(walker)
		_before = current
	_active = next
	_rebind(walker, model, rig)
	return true


## Main thread, only after explicit consent. keep_style retains the actual
## authorised SDK clothes, including hat/helmet, while replacing the person.
func apply(walker, look: Dictionary, uniform: String = "", keep_style := false) -> bool:
	var value := Look.clean(look)
	if value.is_empty() or (uniform != "" and uniform not in Flight.IDS) \
			or not is_instance_valid(walker) or walker.is_queued_for_deletion() \
			or not is_instance_valid(walker.get("visual")):
		return false
	var other = walker.get_meta(SESSION) if walker.has_meta(SESSION) else null
	if other != null and other != self:
		return false
	if _walker and (_walker.get_ref() != walker or _owner != walker.avatar_owner):
		clear()
	if not _wear(walker, walker.visual, walker.worn_items, value, uniform, keep_style):
		return false
	_walker = weakref(walker)
	_owner = walker.avatar_owner
	_look = value
	_uniform = uniform
	_keep_style = keep_style
	walker.set_meta(SESSION, self)
	return true


## Optional first-load path for a confirmed save whose real rig has not
## arrived yet. The supplied owner is only a comparison guard. No actor,
## slot, SDK key or profile is ever created or assigned by this method.
func expect(walker, owner: String, look: Dictionary, uniform: String = "", keep_style := false) -> bool:
	var value := Look.clean(look)
	if value.is_empty() or owner.is_empty() or (uniform != "" and uniform not in Flight.IDS) \
			or not is_instance_valid(walker) or walker.is_queued_for_deletion() \
			or not walker.has_method("install_avatar") or walker.has_meta(SESSION) or _walker:
		return false
	if not keep_style and not _parts(value, false, ""):
		return false
	_walker = weakref(walker)
	_owner = owner
	_look = value
	_uniform = uniform
	_keep_style = keep_style
	walker.set_meta(SESSION, self)
	return true


## Called synchronously before the walker commits a fresh/cached descriptor.
## Scoped fitting previews borrow only the person's features. A return to
## the confirmed model puts its own starting clothes and uniform back.
func installing(walker, model: Node3D, owner: String, appearance: Dictionary, preview: bool) -> bool:
	if not _walker or _walker.get_ref() != walker or owner != _owner:
		clear()
		return true
	var worn := []
	for key: String in ["top", "bottom", "socks", "shoes", "gloves", "headwear"]:
		worn.append(str(appearance.get(key, "")))
	return _wear(walker, model, worn, _look, "" if preview else _uniform, preview or _keep_style)


func fitting_copy(walker, copy: Node3D) -> void:
	if _active and _walker and _walker.get_ref() == walker and _active.model == walker.visual \
			and walker.avatar_owner == _owner and is_instance_valid(_active.group):
		_active.freeze(copy)


## Optional, for an independent unparented walker.fitting_copy() only.
## No session ownership, automatic replacement or active SDK callbacks.
func apply_copy(copy: Node3D, look: Dictionary, uniform: String = "") -> bool:
	var value := Look.clean(look)
	if not is_instance_valid(copy) or copy is Presenter or copy.get_parent() != null \
			or value.is_empty() or (uniform != "" and uniform not in Flight.IDS):
		return false
	var rig := _rig(copy)
	if not rig or not _safe(copy, rig) or (_active and _active.model == copy):
		return false
	var previous := rig.get_node_or_null(Costume.GROUP)
	if previous and not previous.has_meta(&"_arrival_still"):
		return false
	var pack := _parts(value, false, "")
	if not pack:
		return false
	var next := Costume.new()
	if not next.stage(copy, rig, pack, value, false, [], true):
		return false
	if not _change_kit(copy, rig, uniform):
		next.dispose()
		return false
	_uncover(rig)
	if previous:
		previous.free()
	next.install()
	next.freeze(copy)
	_cover(copy, rig, uniform)
	return true


func uniform(walker, id: String) -> bool:
	if not _walker or _walker.get_ref() != walker or walker.avatar_owner != _owner:
		return false
	return apply(walker,_look,id,_keep_style)


func clear() -> void:
	var walker = _walker.get_ref() if _walker else null
	if is_instance_valid(walker) and walker.has_meta(SESSION) and walker.get_meta(SESSION) == self:
		walker.remove_meta(SESSION)
	_release(walker)
	_walker = null
	_owner = ""
	_look = {}
	_uniform = ""
	_keep_style = false
	_before = ""
	_base = null
	_fitting = null
