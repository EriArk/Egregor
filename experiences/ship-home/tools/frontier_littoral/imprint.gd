# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Project just the silhouette of each sculpture. Each colour channel is
## a separate soft footprint. A sliver of the falloff catches the light.
const SIZE := 48
const SIDE := 1.6

static func _shadow(points: PackedVector3Array) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(SIZE*SIZE)
	var flat := PackedVector2Array()
	for p in points:
		flat.append((Vector2(p.x,p.z)/SIDE+Vector2.ONE*.5)*SIZE)
	for i in range(0,points.size(),3):
		var a := flat[i]
		var b := flat[i+1]
		var c := flat[i+2]
		if absf((a-b).cross(c-b))<.00001:
			continue
		var lo := Vector2i(a.min(b).min(c).floor())
		var hi := Vector2i(a.max(b).max(c).ceil())
		for y in range(lo.y,hi.y):
			for x in range(lo.x,hi.x):
				if Geometry2D.point_is_inside_triangle(Vector2(x+.5,y+.5),a,b,c):
					mask[y*SIZE+x] = 255
	# A soft penumbra wide enough to enclose the motion on the water.
	for step: int in [1,SIZE,1,SIZE]:
		var out := PackedByteArray()
		out.resize(SIZE*SIZE)
		for y in range(2,SIZE-2):
			for x in range(2,SIZE-2):
				var i := y*SIZE+x
				var sum := mask[i-2*step]+mask[i+2*step]+4*(mask[i-step]+mask[i+step])+6*mask[i]
				out[i] = (sum+8)>>4
		mask = out
	return mask

static func bake(id: String, models: Array) -> ImageTexture:
	var image := PackedByteArray()
	image.resize(SIZE*SIZE*4)
	for i in 4:
		var mask := _shadow(models[i].points)
		for k in mask.size():
			image[k*4+i] = mask[k]
	var pixels := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,image)
	pixels.generate_mipmaps()
	var print_map := ImageTexture.create_from_image(pixels)
	print_map.resource_scene_unique_id = "WaterContact_"+id
	print_map.get_image().resource_scene_unique_id = "EdgePixels_"+id
	return print_map
