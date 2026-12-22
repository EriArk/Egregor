# SPDX-License-Identifier: GPL-3.0-or-later
class_name OctoFoxCharacterEquipment
extends Node
## One active handheld item. The game resolves ownership and implements each action.
const Item = preload("held_item.gd")
signal equipped_changed(instance_id: String)
signal used(instance_id: String, action: StringName)
var instance_id := ""
var definition: Item
var _attachment: Node3D
## Opt in only when the game advances the hand pose every physics frame.
var animate_switches := false
var _outgoing: Node3D
var presented_item: Item
var _switch_time := 0.0
var _stowed:=false
const LOWER := 0.15
const RAISE := 0.21

## Resolve the item from the current inventory before calling this method.
## Pass a null skeleton for a simulation without graphics.
func equip(id: String, item: Item, rig: Skeleton3D = null, fallback_socket: Node3D = null) -> bool:
	if id.is_empty() or item == null or item.action.is_empty(): return false
	var attachment: Node3D
	if item.model != null and (rig != null or fallback_socket != null):
		if rig != null and rig.find_bone(item.socket) < 0: return false
		var visual := item.model.instantiate()
		if not visual is Node3D:
			if visual != null: visual.free()
			return false
		if rig != null:
			var bone := BoneAttachment3D.new()
			rig.add_child(bone)
			bone.bone_name = item.socket
			attachment = bone
		else:
			attachment = Node3D.new()
			fallback_socket.add_child(attachment)
		attachment.add_child(visual)
		visual.transform = item.grip
	instance_id = id
	definition = item
	_switch_visual(attachment)
	equipped_changed.emit(id)
	return true

func unequip() -> void:
	if definition == null: return
	instance_id = ""
	definition = null
	_switch_visual(null)
	equipped_changed.emit("")

func use_item() -> bool:
	if definition == null: return false
	finish_switch()
	used.emit(instance_id, definition.action)
	return true

func _discard(node: Node3D) -> void:
	if not is_instance_valid(node): return
	node.hide()
	if node.get_parent(): node.get_parent().remove_child(node)
	node.queue_free()

func _switch_visual(next: Node3D) -> void:
	var previous := _attachment
	_attachment = next
	if not animate_switches or (not is_instance_valid(previous) and not is_instance_valid(next)):
		_discard(previous)
		finish_switch()
		return
	# Repeated input while lowering replaces only the pending item.
	if _switch_time > RAISE:
		_discard(previous)
	else:
		_outgoing = previous
		_switch_time = RAISE + LOWER * (1.0 - _switch_time / RAISE)
	if next: next.hide()

## Returns the hand's blend toward the belt. Logical selection is already live.
func advance_switch(delta: float) -> float:
	if _stowed:finish_switch()
	if _switch_time <= 0.0: return 0.0
	_switch_time = maxf(0.0, _switch_time - delta)
	if _switch_time > RAISE: return 1.0 - smoothstep(RAISE, RAISE + LOWER, _switch_time)
	if _outgoing != null:
		_discard(_outgoing)
		_outgoing = null
	presented_item = definition
	if is_instance_valid(_attachment): _attachment.show()
	return smoothstep(0.0, RAISE, _switch_time)

## Aim a tool with local -Z forward without twisting the wrist or moving its grip.
func orient_model(world_basis: Basis, weight := 1.0, palm := Vector3.ZERO) -> void:
	var socket := _outgoing if _switch_time > RAISE else _attachment
	if not is_instance_valid(socket) or presented_item == null: return
	var visual: Node3D = socket.get_child(0)
	var parent := socket.global_basis
	if socket is BoneAttachment3D:
		var rig: Skeleton3D = socket.get_parent()
		parent = rig.global_basis * rig.get_bone_global_pose(rig.find_bone(presented_item.socket)).basis
	var local := parent.orthonormalized().inverse() * world_basis.orthonormalized()
	visual.position = palm + presented_item.grip.origin
	visual.basis = Basis.IDENTITY.slerp(local, clampf(weight, 0.0, 1.0)) * presented_item.grip.basis

## The currently equipped model. Never expose the outgoing hand during a switch.
func equipped_model() -> Node3D:
	if not is_instance_valid(_attachment) or not _attachment.get_child_count(): return null
	return _attachment.get_child(0) as Node3D

## Temporarily free both hands without losing the selected slot or
## detaching the item. advance_switch restores it when traversal ends.
func stow_for_traversal() -> void:
	finish_switch()
	_stowed=true
	if is_instance_valid(_attachment):_attachment.hide()

func finish_switch() -> void:
	_stowed=false
	_switch_time = 0.0
	_discard(_outgoing)
	_outgoing = null
	presented_item = definition
	if is_instance_valid(_attachment): _attachment.show()

func _exit_tree() -> void:
	unequip()
	finish_switch()
