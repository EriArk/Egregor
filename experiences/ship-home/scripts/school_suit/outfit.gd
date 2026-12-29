# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local fitting of the ship's pressure suit and working flight pack.
## Never save the training kit over the player's account or wardrobe.
const Outfit = preload("res://addons/avatar/items/pressure_outfit.gd")
const Suit = Outfit.Kit
var visual: Node3D
var pressure: Suit
var socket: BoneAttachment3D
var cloth: MeshInstance3D
var _under := ""
var _style := ""
var _covered := {}
var _palm: Node3D
var _arm: Node3D
var _grip: Transform3D
var _spread := 0.
var _phase := 0.


func wearing(w) -> bool:
	if not is_instance_valid(visual) or visual != w.visual or not visual.is_inside_tree() \
			or not is_instance_valid(pressure) or not is_instance_valid(pressure.pack) \
			or not visual.is_ancestor_of(pressure.pack) or not pressure.pack.visible \
			or pressure.style != Outfit.IDS.find(_style):
		return false
	if not is_instance_valid(w.skeleton):
		return pressure.is_inside_tree() and pressure.get_parent() == visual \
				and pressure.visible and pressure.arms.size() == 2 and pressure.legs.size() == 2 \
				and is_instance_valid(_palm) and _palm == w.guest_hand and _palm.get_parent() == pressure.hands[0]
	return is_instance_valid(cloth) and cloth.visible and cloth.mesh != null and cloth.skin != null \
			and cloth.get_parent() == w.skeleton and cloth.get_meta("kit","") == _style \
			and is_instance_valid(socket) and socket.get_parent() == w.skeleton \
			and socket.bone_idx >= 0 and pressure.pack.get_parent() == socket


func fit(w, uniform: String) -> bool:
	if wearing(w):
		return true
	remove()
	if not is_instance_valid(w.visual) or not w.visual.is_inside_tree():
		return false
	visual = w.visual
	_style = uniform if uniform in Outfit.IDS else "eva-tide"
	var rig: Skeleton3D = w.skeleton
	if is_instance_valid(rig):
		var before := rig.get_node_or_null(Outfit.NODE)
		if before:
			_under = before.get_meta("kit","")
			_style = _under if _under in Outfit.IDS else _style
		if rig.find_bone("chest") < 0 or not Outfit.dress(visual,_style):
			remove()
			return false
		cloth = rig.get_node_or_null(Outfit.NODE)
	elif not is_instance_valid(w.guest_hand) or w.guest_arms.size() != 2:
		remove()
		return false
	pressure = Suit.new()
	pressure.fit(Outfit.IDS.find(_style))
	if rig:
		# The SDK's tailored walking mesh omits the airlock pack. Mount
		# that very pack at its authored rest transform on the live chest.
		socket = BoneAttachment3D.new()
		socket.name = "CourtPack"
		rig.add_child(socket)
		socket.bone_name = "chest"
		var rest := rig.get_bone_global_rest(rig.find_bone("chest"))
		pressure.pack.reparent(socket,false)
		pressure.pack.transform = rest.affine_inverse()*pressure.pack.transform
		# Keep even the pose driver owned by the scene on a direct quit.
		pressure.hide()
		socket.add_child(pressure)
	else:
		# Keep Walker's actual tool socket and its current attachment,
		# carried by the moving glove until the fitting is returned.
		for part in visual.get_children():
			if part is MeshInstance3D:
				_covered[part] = part.layers
				part.layers = 0
		pressure.scale = Vector3.ONE*(w.AVATAR_EYE_HEIGHT/.802)
		visual.add_child(pressure)
		_palm = w.guest_hand
		_arm = _palm.get_parent()
		_grip = _palm.transform
		_palm.reparent(pressure.hands[0],false)
		_palm.transform = Transform3D(_grip.basis.scaled(Vector3.ONE / pressure.scale.x),Vector3.ZERO)
	if not wearing(w):
		remove()
		return false
	return true


func remove() -> void:
	if is_instance_valid(_palm) and is_instance_valid(_arm) and is_instance_valid(pressure) \
			and pressure.is_ancestor_of(_palm):
		_palm.reparent(_arm,false)
		_palm.transform = _grip
	_palm = null
	_arm = null
	if is_instance_valid(socket):
		socket.free()
	if is_instance_valid(pressure):
		pressure.free()
	if is_instance_valid(visual) and is_instance_valid(cloth) and visual.is_ancestor_of(cloth) \
			and cloth.get_meta("kit","") == _style and _under != _style:
		Outfit.dress(visual,_under)
	for part in _covered:
		if is_instance_valid(part) and part.layers == 0:
			part.layers = _covered[part]
	_covered.clear()
	cloth = null
	pressure = null
	socket = null
	visual = null
	_under = ""
	_style = ""
	_spread = 0.
	_phase = 0.


func animate(w, dt: float, pulling: bool, reduced: bool) -> void:
	if not wearing(w):
		return
	var thrust: bool = w.motor.gait == "jetpack"
	var airborne: bool = thrust or w.motor.gliding
	_spread = move_toward(_spread,1. if airborne else 0.,dt*6.)
	_phase = fposmod(_phase+dt*(2.+w.motor.surface_speed*2.7),TAU)
	var reach: bool = pulling or (is_instance_valid(_palm) and w.equipment.presented_item != null \
			and is_instance_valid(w.equipment.equipped_model()) and w.equipment.equipped_model().get_parent().visible)
	pressure.pose(0. if reduced else _phase,_spread,1. if thrust else 0.,1. if reach else 0.)
	if not is_instance_valid(w.skeleton) and w.is_on_floor():
		var swing := sin(_phase)*minf(.56,w.motor.surface_speed*.18)
		for i in 2:
			var stride := swing if i == 0 else -swing
			pressure.legs[i].rotation.x = stride
			if i != 0 or not reach:
				pressure.arms[i].rotation.x = -stride*.6


static func battery(w) -> Vector2i:
	var v = w.vitals
	if not is_finite(v.max_energy) or v.max_energy <= 0. or not is_finite(v.energy) \
			or v.energy < 0. or v.energy > v.max_energy:
		return Vector2i(-1,-1)
	return Vector2i(floori(v.energy),floori(v.max_energy))


static func reading(h) -> Vector2i:
	var hud = h.suit_hud
	var sample := battery(h.walker)
	if sample.x < 0 or hud.walker != h.walker or not hud.is_visible_in_tree() or not hud.resources:
		return Vector2i(-1,-1)
	hud.sync(0.,true)
	if hud.readings[2] != sample.x or not is_equal_approx(hud.capacity[2],h.walker.vitals.max_energy):
		return Vector2i(-1,-1)
	return sample


static func _usable(item: Dictionary, device: String) -> bool:
	return not item.is_empty() and not item.on_wall and item.source != "loan" \
			and "ship-field-"+item.sku == device and item.condition > 0


static func personal(gear, device: String) -> String:
	# FieldKit has one model per SKU. The owner's physical instance can
	# be a purchase or a crafted replacement for the original starter.
	if gear.in_range() or device not in ["ship-field-scanner","ship-field-rod"]:
		return ""
	var current: Dictionary = gear.current()
	if _usable(current,device):
		return current.id
	var first: String = gear.first(device.trim_prefix("ship-field-"))
	if first.is_empty():
		return ""
	if _usable(gear.item(first),device):
		return first
	for row: Dictionary in gear.inventory():
		if _usable(row,device):
			return row.id
	return ""


static func presented(h, id: String) -> bool:
	var w = h.walker
	var kit = h.kit
	var hand = w.equipment
	var model: Node3D = hand.equipped_model()
	if kit.slot <= 0 or kit.slot >= kit.IDS.size() \
			or kit.bound_visual != w.visual or kit.IDS[kit.slot] != id or hand.instance_id != id \
			or hand.definition != kit.ITEMS[kit.slot] or hand.presented_item != hand.definition \
			or not is_instance_valid(model) or not model.is_inside_tree() or not model.get_parent().visible:
		return false
	if w.sight.active:
		return w.sight.is_visible_in_tree() and w.sight.item == hand.definition \
				and is_instance_valid(w.sight.model) and w.sight.model.is_visible_in_tree()
	return model.is_visible_in_tree() and w.visual.is_ancestor_of(model)
