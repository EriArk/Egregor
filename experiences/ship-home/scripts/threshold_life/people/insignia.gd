# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Open-neck duty kit. The head, hair and all facial geometry stay exposed.
## Millimetres in the pilot's bind frame. Bake all the small fittings into a
## single skinned surface, including the reader's wire frames and the radio.
const Suit = preload("res://addons/avatar/items/pressure_suit.gd")
const METAL := Suit.SILVER
const DARK := Suit.GRAPHITE
const MILK := Suit.PEARL
const LIGHT := Suit.LIGHT
const BRASS := Color("e4ad63")
const BOOT := Color("483132")
var _tool := SurfaceTool.new()
var _rig: Skeleton3D
var _joint: int
var _box := BoxMesh.new()

func build(rig: Skeleton3D, look: Dictionary) -> ArrayMesh:
	_rig = rig
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim: Color = look.trim
	var kit: String = look.kit
	_joint = rig.find_bone("chest")
	# The same dark latch and horizontal status light as the suit at the
	# airlock. Brass stripes mark academy rank. Sit just outside the
	# fitted fabrics (85–90 mm at the latch and 91–94 at the sternum).
	_tab(Vector3(-44,608,91),Vector3(44,24,11),DARK,Vector3(.22,-.38,0))
	_tab(Vector3(-46,614,98),Vector3(29,5,4),LIGHT,Vector3(.22,-.38,0))
	if kit in ["rank","radio","tools","medic","lens"]:
		for side: float in [-1.,1.]:
			var seam := Vector3(side*60,627,81)
			_strap(Vector3(side*87,650,51),seam,14,trim)
			_strap(seam,Vector3(side*24,588,98),14,trim)
			_strap(Vector3(side*61,627,86),Vector3(side*39,604,97),4,MILK)
	if kit == "rank":
		for i in 3:
			_tab(Vector3(53,600+i*11,99-i*3),Vector3(31,6,6),BRASS,Vector3(.2,.32,-.21))
	elif kit == "medic":
		_tab(Vector3(45,592,99),Vector3(41,40,9),MILK,Vector3(.1,.28,0))
		for size in [Vector3(27,9,5),Vector3(9,27,5)]:
			_tab(Vector3(47,592,105),size,Color("bc3e4d"),Vector3(.1,.28,0))
	elif kit in ["pendant","whistle"]:
		for side: float in [-1.,1.]:
			_strap(Vector3(side*56,658,60),Vector3(side*28,614,94),5,BRASS)
			_strap(Vector3(side*28,614,94),Vector3(0,567,108),5,BRASS)
		_tab(Vector3(0,557,109),Vector3(27,27,10),BRASS,Vector3(0,0,PI*.25))
		_tab(Vector3(0,557,115),Vector3(17,17,5),trim,Vector3(0,0,PI*.25))
	elif kit in ["apron","satchel"]:
		_strap(Vector3(75,659,51),Vector3(40,612,94),23,BOOT)
		_strap(Vector3(40,612,94),Vector3(0,558,107),23,BOOT)
		_joint = rig.find_bone("spine")
		_strap(Vector3(0,558,107),Vector3(-78,474,73),23,BOOT)
		if kit == "apron":
			_tab(Vector3(0,533,104),Vector3(135,114,9),trim)
			_tab(Vector3(0,514,111),Vector3(97,40,6),Color("cd7745"))
			_tab(Vector3(0,528,115),Vector3(94,4,4),MILK)
		else:
			_pouch(-1.,trim)
	elif kit == "tools":
		_joint = rig.find_bone("pelvis")
		for side: float in [-1.,1.]:
			_pouch(side,trim)
			_tab(Vector3(side*102,496,42),Vector3(14,51,16),METAL,Vector3(0,0,-.22*side))
			_tab(Vector3(side*107,517,44),Vector3(22,16,20),trim)
	elif kit == "scarf":
		for side: float in [-1.,1.]:
			_strap(Vector3(side*78,651,43),Vector3(4,612,96),32,trim)
		_strap(Vector3(4,610,98),Vector3(42,537,101),30,trim)
		_tab(Vector3(5,618,94),Vector3(38,30,24),MILK,Vector3(0,0,-.22))
	_joint = rig.find_bone("head")
	if kit == "reader" or kit == "lens":
		_glasses(BRASS if kit == "reader" else trim,kit == "lens")
	elif kit == "radio":
		_tab(Vector3(-140,790,8),Vector3(45,76,56),DARK,Vector3(.19,0,0))
		_tab(Vector3(-163,790,8),Vector3(14,59,43),trim,Vector3(.19,0,0))
		_strap(Vector3(-133,765,21),Vector3(-98,733,91),7,METAL)
		_strap(Vector3(-98,733,91),Vector3(-48,736,123),7,METAL)
		_tab(Vector3(-48,736,123),Vector3(23,14,15),DARK,Vector3(0,-.29,0))
	_tool.index()
	return _tool.commit()

func _pouch(side: float, trim: Color) -> void:
	var front := Vector3(0,.52*side,.05*side)
	_tab(Vector3(88*side,444,67),Vector3(62,68,33),BOOT,front)
	_tab(Vector3(96*side,460,82),Vector3(64,26,9),trim,front)
	_tab(Vector3(97*side,449,88),Vector3(14,20,5),BRASS,front)

func _glasses(tint: Color, visor: bool) -> void:
	for side: float in [-1.,1.]:
		var centre := Vector3(42*side,795,122)
		for i in 12:
			var a := TAU * i / 12.
			var b := TAU * (i+1) / 12.
			var radius := Vector3(36,21 if visor else 26,-9*side)
			var p := centre + Vector3(cos(a),sin(a),cos(a)) * radius
			var q := centre + Vector3(cos(b),sin(b),cos(b)) * radius
			_strap(p,q,5 if visor else 3.3,tint)
		_strap(centre+Vector3(side*36,0,-9),Vector3(side*121,798,34),6,DARK)
	_tab(Vector3(0,799,131),Vector3(15,4,4),tint)
	if visor:
		_tab(Vector3(75,805,113),Vector3(19,21,10),DARK)
		_tab(Vector3(75,805,119),Vector3(12,5,4),LIGHT)

func _strap(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var axis := (b-a).normalized()
	_draw((a+b)*.5,Vector3(width,minf(10.,width),a.distance_to(b)+1.),
			Basis.looking_at(axis,Vector3.BACK if absf(axis.z)<.94 else Vector3.UP),tint)

func _tab(at: Vector3, size: Vector3, tint: Color, angles := Vector3.ZERO) -> void:
	_draw(at,size,Basis.from_euler(angles),tint)

func _draw(at: Vector3, size: Vector3, frame: Basis, tint: Color) -> void:
	var arrays := _box.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	_tool.set_bones(PackedInt32Array([_joint,0,0,0]))
	_tool.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
	_tool.set_color(tint)
	for i in arrays[Mesh.ARRAY_INDEX]:
		_tool.set_normal(frame*n[i])
		_tool.add_vertex((at+frame*(v[i]*size))*.001)
