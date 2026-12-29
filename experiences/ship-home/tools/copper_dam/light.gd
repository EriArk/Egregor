# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A tiny offline depth atlas for fixed masonry only. R sees the deck
## along the sun shafts, G sees the same joints from above. No shadow
## viewport, runtime image work or dependence on the host sun's settings.
const SIZE := 512
const CORNER := Vector2(25.5,26.)
const WIDTH := 44.
const SUN := Vector2(.86,-.49)
var data := PackedByteArray()

func build(dest: String) -> bool:
	data.resize(SIZE*SIZE*4)
	for i in SIZE*SIZE: data[i*4+3] = 255
	for label: String in ["terrace","instruments","intake"]:
		var mesh := ResourceLoader.load(dest.path_join(label+".res"),"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if not mesh: return false
		var arrays := mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rays := PackedVector2Array()
		rays.resize(positions.size())
		for channel in 2:
			var direction := SUN if channel==0 else Vector2.ZERO
			for i in positions.size():
				var p := positions[i]
				rays[i] = (Vector2(p.x,p.z)-direction*p.y+CORNER)*(SIZE/WIDTH)-Vector2(.5,.5)
			for i in range(0,indices.size(),3):
				var a := indices[i]
				var b := indices[i+1]
				var c := indices[i+2]
				var alt := Vector3(positions[a].y,positions[b].y,positions[c].y)
				if alt[alt.max_axis_index()]>.04:
					raster(rays[a],rays[b],rays[c],alt,channel)
	var image := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,data)
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "CopperDam_sun"
	texture.resource_scene_unique_id = texture.resource_name
	var path := dest.path_join("sun.res")
	var status := ResourceSaver.save(texture,path,ResourceSaver.FLAG_COMPRESS)
	if status==OK:
		status = ResourceSaver.set_uid(path,("CopperDam/1/sun").sha256_text().left(15).hex_to_int())
	print("sun ",image.get_size()," saved=",status==OK)
	return status==OK

func raster(a: Vector2, b: Vector2, c: Vector2, h: Vector3, channel: int) -> void:
	var u := b-a
	var v := c-a
	var d := u.cross(v)
	if absf(d)<.0001: return
	var low := Vector2i(a.min(b).min(c).ceil().max(Vector2.ZERO))
	var high := Vector2i(a.max(b).max(c).floor().min(Vector2.ONE*(SIZE-1)))
	var dx := Vector2(v.y,-u.y)/d
	for row in range(low.y,high.y+1):
		var p := Vector2(low.x,row)-a
		var uv := Vector2(p.cross(v),u.cross(p))/d
		var k := (row*SIZE+low.x)*4+channel
		for col in range(low.x,high.x+1):
			if uv.x>=-.0001 and uv.y>=-.0001 and uv.x+uv.y<=1.0001:
				var y := h.x+uv.x*(h.y-h.x)+uv.y*(h.z-h.x)
				data[k] = maxi(data[k],roundi((y+3.)*12.75))
			uv += dx
			k += 4
