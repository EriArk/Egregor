# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Staged Godot 4.7.2 --headless --script res://tools/underfoot/bake.gd
## -- /absolute/output/directory [biome ...]. See assets/underfoot/README.md.
const Relief := preload("relief.gd")
const Form := preload("form.gd")
const Mineral := preload("mineral.gd")
const Grove := preload("grove.gd")
const Marsh := preload("marsh.gd")
const MODELS := {"ember": Mineral, "steppe": Mineral, "prism": Mineral, "autumn": Grove,
		"orchard": Grove, "reed": Marsh, "fen": Marsh}
const SIZE := 96
const SIDE := .86
const RAYS := 19
const VARIANTS := 6
var failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Supply a private staging directory after --")
		quit(1)
		return
	if args.size() == 1 or "relief" in args:
		_save(Relief.make_tile(),"relief",args[0].path_join("relief.res"))
	for id: String in MODELS:
		if args.size() == 1 or id in args:
			_bake(id, args[0].path_join(id+".res"))
	quit(int(failed))

func _bake(id: String, path: String) -> void:
	var forms: Array[Form] = []
	var counts := PackedInt32Array()
	var pixels := PackedByteArray()
	pixels.resize(SIZE*SIZE*VARIANTS)
	var extent := AABB(Vector3.ZERO, Vector3.ZERO)
	for kind in VARIANTS:
		var item: Form = MODELS[id].new()
		item.call(id if kind < 3 else id+"_second",kind%3)
		counts.append(item.points.size()/3)
		for p in item.points:
			extent = extent.expand(p)
		_stamp(item, kind, pixels)
		forms.append(item)
	var image := Image.create_from_data(SIZE, SIZE*2, false, Image.FORMAT_RGB8, pixels)
	image.generate_mipmaps()
	var contact := ImageTexture.create_from_image(image)
	contact.resource_scene_unique_id = "Print_"+id
	contact.get_image().resource_scene_unique_id = "ContactPixels_"+id
	var mesh := _pack(id, forms, Array(counts).max())
	mesh.resource_name = "Underfoot_"+id
	mesh.resource_scene_unique_id = "Underfoot_"+id
	mesh.custom_aabb = extent
	mesh.set_meta(&"contact",contact)
	mesh.set_meta(&"side",SIDE)
	print(id, " triangles ", counts, " extent ", extent)
	_save(mesh,id,path)

func _save(asset: Resource, id: String, path: String) -> void:
	# Headless ImageTexture owns a separate nested Image. Pin its ID as
	# well as the texture's to keep compressed rebakes byte-identical.
	if asset is ImageTexture:
		asset.resource_scene_unique_id = "Underfoot_"+id
		asset.get_image().resource_scene_unique_id = "ReliefPixels_"+id
	var uid := ("Underfoot/01/"+id).sha256_text().left(15).hex_to_int()
	if ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS) != OK or ResourceSaver.set_uid(path,uid) != OK:
		push_error("Could not write "+path)
		failed = true

# Same vertex index, six independent sculptures. Unused triangles collapse
# to a point. The GPU reads only one instance buffer and submits the size
# of the largest form, even if a patch mixes all six silhouettes.
static func _pack(id: String, forms: Array[Form], triangles: int) -> ArrayMesh:
	var length := 3*triangles
	# View the first sculpture in a mesh inspector. At runtime all six
	# positions, gloss and colours come from a single half-float table.
	var table := Image.create(length,VARIANTS*2,false,Image.FORMAT_RGBAH)
	for k in forms.size():
		var shape := forms[k]
		for i in shape.points.size():
			var p := shape.points[i]
			table.set_pixel(i,2*k,Color(p.x,p.y,p.z,shape.gloss[i]))
			table.set_pixel(i,2*k+1,shape.paint[i])
	var rows := ImageTexture.create_from_image(table)
	rows.resource_scene_unique_id = "Variants_"+id
	rows.get_image().resource_scene_unique_id = "FormPixels_"+id
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	forms[0].points.resize(length)
	arrays[Mesh.ARRAY_VERTEX] = forms[0].points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta(&"variants",rows)
	return mesh

# Integrate the silhouette over a disc of sky directions. Low seams stay
# sharp, elevated stems leave a wider penumbra. No scene depth lookup.
static func _stamp(item: Form, kind: int, pixels: PackedByteArray) -> void:
	var mask := PackedByteArray()
	var total := PackedInt32Array()
	mask.resize(SIZE*SIZE)
	total.resize(SIZE*SIZE)
	for j in RAYS:
		var sun := Vector2.from_angle(j*2.399963)*sqrt(float(j)/RAYS)*.85
		mask.fill(0)
		var points := PackedVector2Array()
		for p in item.points:
			var q := Vector2(p.x,p.z) + sun*maxf(.0,p.y)
			points.append((q/SIDE + Vector2.ONE*.5)*SIZE)
		for i in range(0,points.size(),3):
			var a := points[i]
			var b := points[i+1]
			var c := points[i+2]
			if absf((b-a).cross(c-a)) < .00001:
				continue
			var lo := Vector2i(a.min(b).min(c).floor()).max(Vector2i.ZERO)
			var hi := Vector2i(a.max(b).max(c).ceil()).min(Vector2i.ONE*SIZE)
			for y in range(lo.y,hi.y):
				for x in range(lo.x,hi.x):
					if Geometry2D.point_is_inside_triangle(Vector2(x+.5,y+.5),a,b,c):
						mask[y*SIZE+x] = 1
		for i in mask.size():
			total[i] += mask[i]
	for y in range(1,SIZE-1):
		for x in range(1,SIZE-1):
			var i := y*SIZE+x
			var sum := 0
			for row in [i-SIZE,i,i+SIZE]:
				sum += total[row-1] + 2*total[row] + total[row+1]
			pixels[3*i+kind%3+(kind/3)*SIZE*SIZE*3] = roundi(minf(255., sum*255./(12.*RAYS)))
