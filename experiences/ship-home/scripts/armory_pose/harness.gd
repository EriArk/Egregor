# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Three physical stations. Spare inventory, wall trophies and SDK tools never
## become attached meshes. An unsheathed blade leaves its empty case behind.
const Suspension = preload("suspension.gd")
const Art = preload("../armory_art/model.gd")
const Gear = Art.Workshop
const Loadout = preload("../armory/loadout.gd")
const STATIONS := ["holster", "sheath", "back"]


static func station(sku: String) -> String:
	if sku in Gear.SHORT or sku == "prism":
		return "holster"
	if sku in Gear.BLADES and sku != "greatsword":
		return "sheath"
	return "back"


static func carried(kit: Loadout, held: Dictionary) -> Dictionary:
	var rack := {}
	var slots := kit.slots()
	var active := "" if held.is_empty() or held.sku == "hands" else station(held.sku)
	if slots.size() != 8:
		return rack
	# The wheel may be rearranged. Prefer the actual three combat sectors,
	# then fill free physical stations from the remaining occupied sectors.
	for i: int in [2, 1, 0, 3, 4, 5, 6, 7]:
		var id: String = slots[i]
		if id.is_empty() or id == held.get("id", ""):
			continue
		var item := kit.item(id)
		if item.is_empty() or item.on_wall or item.sku == "hands" or not Art.supports(item.sku):
			continue
		var place := station(item.sku)
		if place == active and active != "back":
			continue
		if not rack.has(place):
			rack[place] = item
	return rack


static func _key(item: Dictionary, pose: String, side: String, head: String) -> Array:
	return [item.sku, pose, side, head, item.get("color", ""), item.get("grip", ""),
		item.get("sheath", ""), item.get("finish", ""), item.get("engraving", ""), item.get("mods", [])]


static func discard(models: Dictionary, label: String) -> void:
	if not models.has(label):
		return
	var old: Node3D = models[label]
	models.erase(label)
	if is_instance_valid(old):
		old.free()


static func ensure(parent: Node3D, models: Dictionary, label: String, item: Dictionary,
		pose := "hand", side := "R", head := "standard") -> Node3D:
	var key := _key(item, pose, side, head)
	var current: Node3D = models.get(label)
	if is_instance_valid(current) and current.get_meta("pattern") == key:
		return current
	discard(models, label)
	var style := item.duplicate()
	style.pose = pose
	style.side = "left" if side == "L" else "right"
	style.head = head
	var model := Art.build(item.sku, style)
	model.name = label
	if pose == "case" and station(item.sku) == "back":
		# The same outward-facing sling when drawn and when stored.
		var rig: Dictionary = model.get_meta("armory")
		rig.back = true
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if pose != "hand" and body:
		model.set_meta("bounds", body.transform * body.get_aabb())
	model.set_meta("pattern", key)
	models[label] = model
	parent.add_child(model)
	return model


static func dock(place: String, model: Node3D, hip: Transform3D, back: Transform3D,
		size: float, partner: bool, belt_height: float) -> Transform3D:
	var pad: Vector3 = model.get_node("Mount").position
	var side := -.168 if place == "sheath" else .171
	var shift := .094 if partner else 0.
	if place != "back":
		# Holster on the right thigh, scabbard on the left hip angled aft.
		var angle := -1.26 if place == "holster" else 2.34
		var rot := Basis(Vector3.RIGHT, angle)
		if place == "sheath":
			var tip: Vector3 = model.get_node("Tip").position
			var drop := maxf(.01, tip.y - pad.y)
			var available := maxf(.09, belt_height - .083 - shift)
			angle = minf(angle, acos(-clampf(available / drop, 0., 1.)))
			rot = Basis(Vector3.RIGHT, angle) * Basis(Vector3.UP, PI)
		var pivot := hip * (Vector3(side, .03 - shift * .34, -.006 + shift) * size)
		var basis := hip.basis * rot
		return Transform3D(basis, pivot - basis * pad)
	var frame := Art.mount_transform(model)
	var middle: Vector3 = (model.get_node("Mount2").position + pad) * .5
	# Use both mounting pads. A long shaft has a longer heel below its lower
	# strap. Keep it off the ground and outside the centre of the tail.
	var rig: Dictionary = model.get_meta("armory")
	var lift := 0.
	var lane := .034
	if rig.sku in ["spear", "glaive", "halberd", "scythe"]:
		lift = .182
		lane = .156
	elif rig.sku == "greatsword":
		lift = -.064
	elif rig.sku == "staff":
		lift = .14
	var at := back * (Vector3(lane + shift, lift, .146 + shift * .56) * size)
	var basis := back.basis * frame.basis
	return Transform3D(basis, at - basis * middle)


static func dress(root: Node3D, models: Dictionary, rack: Dictionary, held: Dictionary,
		hip: Transform3D, back: Transform3D, size: float, visible: bool, ground: Transform3D) -> Transform3D:
	var source := Transform3D(hip.basis, hip * Vector3(.13, -.042, -.129))
	var height := (hip.origin - ground.origin).dot(ground.basis.y)
	var selected := station(held.sku) if not held.is_empty() and held.sku != "hands" else ""
	for place: String in STATIONS:
		var item: Dictionary = rack.get(place, {})
		var empty_case := place == selected and (place != "back" or item.is_empty())
		if empty_case:
			item = held
		for i in 2:
			var label := place + str(i)
			if item.is_empty() or (i == 1 and item.sku not in Gear.PAIRS):
				discard(models, label)
				continue
			var pose := "case" if empty_case else ("back" if place == "back" else "sheathed")
			var model := ensure(root, models, label, item, pose, "L" if i == 1 else "R")
			var frame := dock(place, model, hip, back, size, i == 1, height)
			if not model.has_node("Suspension"):
				var mount := back if place == "back" else hip
				var sockets := mount.affine_inverse() * frame
				var support := MeshInstance3D.new()
				support.name = "Suspension"
				support.mesh = Suspension.new().build(place, sockets, model, size, i == 1)
				support.transform = sockets.affine_inverse()
				support.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				model.add_child(support)
			# Keep the heel clear in crouch, using the actual rigid body extent.
			# A mounted item remains full size, including on a smaller avatar.
			if model.has_meta("bounds"):
				var bounds: AABB = model.get_meta("bounds")
				var normal := ground.basis.y
				var axis := frame.basis.transposed() * normal
				var bottom := (frame * bounds.get_center() - ground.origin).dot(normal) - .5 * axis.abs().dot(bounds.size)
				frame.origin += normal * clampf(.036 - bottom, 0., .19)
			model.global_transform = frame
			model.visible = visible
			if empty_case and i == 0:
				source = model.global_transform.orthonormalized()
	return source
