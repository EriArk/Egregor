# SPDX-License-Identifier: GPL-3.0-or-later
extends SubViewport
## A working scale model in the right-hand cloche. Reuse the landmark's meshes
## and pivots without mounting a district or sharing its world or materials.
const Works = preload("../works/public_works.gd")
const SYMBOL := {
	"conservatory":0, "condenser":1, "mill":2, "kiln":3, "observatory":4, "derrick":5
}
const WINDOW := Rect2(700, 133, 180, 208)
var _stand := Node3D.new()
var _enamel := ShaderMaterial.new()
var _head: MeshInstance3D
var _rope: MeshInstance3D
var _family: String
var _last := -1.


func _piece(key: String, finish: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = load(Works.ART+key+".res")
	piece.material_override = finish
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stand.add_child(piece)
	return piece


func build(craft: String) -> void:
	name = "UnderGlass"
	size = Vector2i(WINDOW.size*2.)
	transparent_bg = true
	gui_disable_input = true
	world_3d = World3D.new()
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 4.42
	lens.position = Vector3(0., 3.25, 12.)
	lens.rotation.x = -.122
	add_child(lens)
	add_child(_stand)
	_family = Works.FAMILY[craft]
	_enamel.shader = preload("miniature.gdshader")
	_piece(_family, _enamel)
	_head = _piece(craft, _enamel)
	_head.position = Works.SOCKET[_family]
	if _family == "derrick":
		_rope = _piece("hawser", _enamel)
		_rope.position = _head.position
	if _family in ["conservatory", "condenser"]:
		var film := StandardMaterial3D.new()
		film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		film.albedo_color = Color("abe3ec24")
		_piece("panes_"+_family, film)
	pose(0.)


func pose(t: float) -> void:
	# The dial plate can animate independently. Keep a single cached view
	# until the pressure front reaches the cloche.
	if _last == t:
		return
	_last = t
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var drive := smoothstep(0., .29, t)
	var travel := t*smoothstep(0., .36, t)
	_enamel.set_shader_parameter("drive", drive)
	_stand.rotation.y = -.22 + .37*smoothstep(0., 1., t)
	match _family:
		"derrick":
			# The sheave stays put. Shorten the rope by the lifted distance.
			var drop := 1.51-1.07*smoothstep(.04, .94, t)
			_rope.scale.y = drop
			_head.position.y = _rope.position.y-drop
		"observatory":
			_head.position.y = Works.SOCKET[_family].y-.705*(1.-smoothstep(0., .56, t))
			# Keep the barrel in profile while raising the polar shaft.
			_head.rotation.y = -.58 - 1.11*smoothstep(.25, 1., t)
		"mill":
			_head.rotation.z = .49 - 2.91*travel
		"condenser":
			_head.rotation.z = .13 + 3.52*travel
		_:
			_head.rotation.y = travel*2.7
