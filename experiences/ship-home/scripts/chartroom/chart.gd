# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A small polar sounding sheet for one visit. Each column is an actual
## island sector. Sixteen rows coincide with both 30- and 60-ring terrain.
const Coast := preload("res://scripts/atlas_coast.gd")
const ROWS := 16
const SCALE := .353
var edge := PackedVector2Array()
var berth := Vector2.ZERO
var plate: ImageTexture


func _init(land: Dictionary) -> void:
	var image := Image.create(Coast.SEGMENTS, ROWS, false, Image.FORMAT_RG8)
	var r := float(land.get("radius", 0.))
	if r > 0. and land.has_all(["angle","form"]):
		var terrain := Coast.new(true)
		var angle: float = land.angle
		var form: String = land.form
		var rings := terrain.land_rings(form)
		berth = Coast.PAD_FROM_CENTER * Vector2(1,-1) * (SCALE/r)
		edge.resize(Coast.SEGMENTS)
		for i in Coast.SEGMENTS:
			var p := terrain.land_corner(i, rings, r, angle, form)
			edge[i] = Vector2(p.x,-p.z) * (SCALE/r)
			var rim := Vector2(p.x,p.z/.9).length()/(r*1.5)
			for j in ROWS:
				var row := j*rings/(ROWS-1)
				var v := terrain.land_corner(i, row, r, angle, form)
				# Sea level at .16. Leave room for the submerged delta and caldera.
				image.set_pixel(i,j,Color(rim,clampf(.16+(v.y-Coast.SEA_Y)*2.45/r,.0,1.),0.))
	plate = ImageTexture.create_from_image(image)


func point(fraction: float) -> Vector2:
	if edge.is_empty():
		return Vector2.ZERO
	var along := clampf(fraction,0.,1.)*edge.size()
	var i := mini(floori(along),edge.size()-1)
	return edge[i].lerp(edge[(i+1)%edge.size()],along-i)
