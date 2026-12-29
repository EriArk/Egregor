# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A short translucent wash at the surveyed floor. Walk already sampled the
## support segment, including its gradient. No physics query or screen pass.
const Walk = preload("../walk.gd")
const Stock = preload("prop_stock.gd")
const SOLES = preload("res://shaders/soles.gdshader")
var patch: MeshInstance3D
var _ink: ShaderMaterial
var _feet := PackedInt32Array()
var _rest := PackedFloat32Array()
var _rig: Skeleton3D
var _stock: Stock


func _init(rig: Skeleton3D, stock: Stock) -> void:
	_rig = rig
	_stock = stock
	for key: String in ["foot.L","toes.L","foot.R","toes.R"]:
		var id := rig.find_bone(key)
		if id < 0:
			return
		_feet.append(id)
		_rest.append(rig.get_bone_global_rest(id).origin.y)


func hide() -> void:
	if is_instance_valid(patch):
		patch.hide()


func _add(body: Node3D) -> void:
	_ink = ShaderMaterial.new()
	_ink.shader = SOLES
	_ink.set_shader_parameter(&"sun",Vector2(.085,.078))
	patch = MeshInstance3D.new()
	patch.name = "SoleContact"
	patch.mesh = _stock.plane()
	patch.material_override = _ink
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	patch.hide()
	body.add_child(patch)


static func normal(path: Walk) -> Vector3:
	if path.action != "walk" or path.segment < 0 or path.segment >= path.steps.size():
		return Vector3.UP
	var step: Dictionary = path.steps[path.segment]
	var line: PackedVector3Array = step.points
	var d: PackedFloat32Array = step.distances
	var i := clampi(d.bsearch(path.travel),1,line.size()-1)
	var along := line[i-1].direction_to(line[i])
	return Vector3.UP.slide(along).normalized() if absf(along.y) < .7 else Vector3.UP


func _sole(a: Vector3, b: Vector3, key: StringName, height: float) -> float:
	_ink.set_shader_parameter(key,Vector4(a.x,a.z,b.x,b.z))
	return .72*(1.-smoothstep(.018,.174,height))


func follow(body: Node3D, path: Walk, detail: int, action: String) -> void:
	if detail == 0 or action == "fall" or _feet.size() != 4:
		hide()
		return
	if not is_instance_valid(patch):
		_add(body)
	var up := body.basis.inverse()*normal(path)
	var floor_axes := Basis(Quaternion(Vector3.UP,up.normalized()))
	# Stay local to avoid subtracting two astronomical world translations.
	var avatar := _rig.get_parent_node_3d()
	var local := Transform3D(floor_axes.transposed(),Vector3.ZERO)*avatar.transform*_rig.transform
	var scale_y := local.basis.y.length()
	var a := local*_rig.get_bone_global_pose(_feet[0]).origin
	var b := local*_rig.get_bone_global_pose(_feet[1]).origin
	var c := local*_rig.get_bone_global_pose(_feet[2]).origin
	var d := local*_rig.get_bone_global_pose(_feet[3]).origin
	var centre := ((a+b+c+d)*.25).slide(Vector3.UP)
	var l := minf(a.y-_rest[0]*scale_y,b.y-_rest[1]*scale_y)
	var r := minf(c.y-_rest[2]*scale_y,d.y-_rest[3]*scale_y)
	var strength := Vector2(_sole(a-centre,b-centre,&"left_sole",l),
			_sole(c-centre,d-centre,&"right_sole",r))
	_ink.set_shader_parameter(&"weight",strength)
	# The running track and the wind park have inlays up to 31 mm above
	# grade. Keep depth testing on so the feet, bench and steps mask it.
	var lift := .038 if path.place in ["green","utility"] else .026
	patch.transform = Transform3D(floor_axes,floor_axes*centre + up*lift)
	if not patch.visible:
		patch.show()
		patch.reset_physics_interpolation()
