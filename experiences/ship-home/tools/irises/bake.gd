# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Godot 4.7.2 --headless --script res://tools/irises/bake.gd -- OUT [biome ...]
## Four silhouettes share a batch. The table carries two poses, linear dye,
## dusk emission and articulation class. Every unused triangle stays collapsed.
const Sprig := preload("sprig.gd")
const Marsh := preload("marsh.gd")
const Grove := preload("grove.gd")
const Dry := preload("dry.gd")
const Prism := preload("prism.gd")
const ART := {"reed":Marsh,"fen":Marsh,"orchard":Grove,"autumn":Grove,
		"steppe":Dry,"ember":Dry,"prism":Prism}
const SIDE := .86
const WIDTH := 40
const FORMS := 4
const MAX_TRIS := 248
var failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Supply an existing output directory after --")
		quit(1)
		return
	for id: String in ART:
		if args.size()==1 or id in args:
			_write(id,args[0].path_join(id+".res"))
	quit(int(failed))

static func _texture(img: Image,id: String) -> ImageTexture:
	var tex := ImageTexture.create_from_image(img)
	tex.resource_scene_unique_id = "Iris_"+id
	tex.get_image().resource_scene_unique_id = "Pixels_"+id
	return tex

func _write(id: String,path: String) -> void:
	var counts := PackedInt32Array()
	var drawings: Array[Sprig] = []
	var mask := PackedByteArray()
	mask.resize(WIDTH*WIDTH*FORMS)
	var width := 0
	for k in FORMS:
		var plant: Sprig = ART[id].new()
		plant.call("sculpt",id,k)
		plant.fit()
		var n := plant.points.size()
		if n==0 or n%3 or n!=plant.folded.size() or n!=plant.pigments.size() \
				or n!=plant.classes.size() or not plant.classes.has(2) or n>MAX_TRIS*3:
			push_error("Malformed or over-budget plant %s %d (%d vertices)" % [id,k,n])
			failed = true
			return
		width = maxi(width,n)
		counts.append(n/3)
		drawings.append(plant)
		_print_contact(plant,k,mask)
	var table := Image.create(width,3*FORMS,false,Image.FORMAT_RGBAH)
	table.fill(Color(.0,.0,.0,.0))
	for k in FORMS:
		var item := drawings[k]
		for i in item.points.size():
			var a := item.points[i]
			var b := item.folded[i]
			var dye := item.pigments[i].srgb_to_linear()
			table.set_pixel(i,k*3,Color(a.x,a.y,a.z,item.classes[i]))
			table.set_pixel(i,k*3+1,Color(b.x,b.y,b.z,dye.a))
			table.set_pixel(i,k*3+2,Color(dye,1.))
	var tile := Image.create_from_data(WIDTH,WIDTH,false,Image.FORMAT_RGBA8,mask)
	tile.generate_mipmaps()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	drawings[0].points.resize(width)
	arrays[Mesh.ARRAY_VERTEX] = drawings[0].points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.resource_name = "Meadow_"+id
	mesh.resource_scene_unique_id = mesh.resource_name
	mesh.custom_aabb = AABB(Vector3(-.59,-.11,-.59),Vector3(1.18,1.17,1.18))
	mesh.set_meta(&"botany",_texture(table,id+"_Forms"))
	mesh.set_meta(&"silhouettes",_texture(tile,id+"_Shade"))
	mesh.set_meta(&"side",SIDE)
	var uid := ("Irises/1/"+id).sha256_text().left(15).hex_to_int()
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(path,uid)!=OK:
		push_error("Could not write "+path)
		failed = true
	print(id," triangles ",counts," packed ",width/3)

# Project low leaves and branching joints from a handful of elevations.
# Tall moving petals carry almost no contact weight. Feather near the tile
# edge to account for the falling ground on a change of grade.
static func _print_contact(plant: Sprig, kind: int, mask: PackedByteArray) -> void:
	const RAYS := 7
	var shade := PackedFloat32Array()
	var total := PackedFloat32Array()
	shade.resize(WIDTH*WIDTH)
	total.resize(WIDTH*WIDTH)
	for j in RAYS:
		var sun := Vector2.from_angle(2.39996*j)*sqrt(float(j)/RAYS)*.86
		shade.fill(.0)
		for i in range(0,plant.points.size(),3):
			var a := plant.points[i]
			var b := plant.points[i+1]
			var c := plant.points[i+2]
			var depth := 1.-smoothstep(.038,.48,(a.y+b.y+c.y)/3.)
			if depth<=.001:
				continue
			var u := _onto(a,sun)
			var v := _onto(b,sun)
			var w := _onto(c,sun)
			if absf((v-u).cross(w-u))<.00001:
				continue
			var low := Vector2i(u.min(v).min(w).floor()).max(Vector2i.ZERO)
			var high := Vector2i(u.max(v).max(w).ceil()).min(Vector2i.ONE*WIDTH)
			for y in range(low.y,high.y):
				for x in range(low.x,high.x):
					if Geometry2D.point_is_inside_triangle(Vector2(x+.5,y+.5),u,v,w):
						shade[y*WIDTH+x] = maxf(shade[y*WIDTH+x],depth)
		for i in shade.size():
			total[i] += shade[i]
	for y in range(1,WIDTH-1):
		for x in range(1,WIDTH-1):
			var i := y*WIDTH+x
			var sum := .0
			for row: int in [i-WIDTH,i,i+WIDTH]:
				sum += total[row-1]+2.*total[row]+total[row+1]
			var radius := (Vector2(x+.5,y+.5)/WIDTH-Vector2.ONE*.5).length()
			var soft := 1.-smoothstep(.26,.495,radius)
			var root := .73*(1.-smoothstep(.018,.123,radius))
			mask[i*FORMS+kind] = roundi(255.*soft*maxf(root,sum/(12.*RAYS)))

static func _onto(v: Vector3,sun: Vector2) -> Vector2:
	return (Vector2.ONE*.5+(Vector2(v.x,v.z)+sun*maxf(.0,v.y))/SIDE)*WIDTH
