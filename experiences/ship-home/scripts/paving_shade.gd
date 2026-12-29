# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A low-frequency ambient term for planted earth, independent of the sky
## light. Drawn once in island metres into the existing canopy, including on
## the low graphics setting. No projected decals or dynamic shadow casters.
static func draw(image: Image, middle: Vector2, scale: float, survey: Dictionary) -> void:
	for block: Rect2 in survey.get("buildings",[]):
		var centre := middle+block.get_center()*scale
		var size := block.size*scale*.5
		var falloff := (2.35+minf(1.3,size.length()*.12))*scale
		var area := Rect2(centre-size,size*2.).grow(falloff)
		var edge := _bounds(image,area)
		for y in range(edge.position.y,edge.end.y):
			for x in range(edge.position.x,edge.end.x):
				var q := (Vector2(x+.5,y+.5)-centre).abs()-size
				if maxf(q.x,q.y)< -falloff:
					continue
				var d := q.max(Vector2.ZERO).length()
				_plot(image,x,y,.73*(1.-smoothstep(0.,falloff,d)))
	var links: PackedVector4Array = survey.get("links",PackedVector4Array())
	var radii: PackedFloat32Array = survey.get("radii",PackedFloat32Array())
	for i in mini(links.size(),radii.size()):
		var ends := links[i]
		var a := middle+Vector2(ends.x,ends.y)*scale
		var b := middle+Vector2(ends.z,ends.w)*scale
		var width := radii[i]*scale
		var falloff := 1.79*scale
		var bounds := _bounds(image,Rect2(a,Vector2.ZERO).expand(b).grow(width+falloff))
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var at := Vector2(x+.5,y+.5)
				var dist := at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b))
				_plot(image,x,y,.64*(1.-smoothstep(width*.83,width+falloff,dist)))

static func _bounds(image: Image, area: Rect2) -> Rect2i:
	return Rect2i(area.grow(1.)).intersection(Rect2i(Vector2i.ZERO,image.get_size()))

static func _plot(image: Image, x: int, y: int, alpha: float) -> void:
	if alpha<=.0:
		return
	var value := minf(1.-alpha,image.get_pixel(x,y).r)
	image.set_pixel(x,y,Color(value,value,value,1.))
