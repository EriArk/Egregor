# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Metre-scale cutting bench. Pieces go straight into indexed surfaces, never
## into a graph of temporary MeshInstances. All contacts share one fixed body.
const Finish = preload("finish.gd")
enum { WOOD, METAL, ENAMEL, CLOTH, LIT, LEAF, GLASS, STONE, TILE, CANOPY, BLADE, RIND, SPRAY }
enum { FRAME, CARVING, INSIDE }
const OAK := Color("a86138")
const HONEY := Color("ce8947")
const BEAM := Color("64392e")
const INK := Color("263344")
const PLATE := Color("425264")
const GOLD := Color("f2ba61")
const CU := Color("c37948")
const BONE := Color("ffedc5")
const MILK := Color("fff4da")
const ROCK := Color("8e7970")
const GLINT := Color("ffda88")
const MOSS := Color("40815e")
const APPLE := Color("94bf57")
const RED := Color("c44132")
const LAGOON := Color("25868b")
const SIDES := [-1.,1.]

class Sheet:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var pigments := PackedColorArray()
	var grain := PackedVector2Array()
	var codes := PackedVector2Array()
	var indices := PackedInt32Array()
	var first := 0

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = pigments
		arrays[Mesh.ARRAY_TEX_UV] = grain
		arrays[Mesh.ARRAY_TEX_UV2] = codes
		arrays[Mesh.ARRAY_INDEX] = indices
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return result

var kind: String
var paint: Color
var accent: Color
var plaster: Color
var light: Color
var age: float
var root := Node3D.new()
var body := StaticBody3D.new()
var hulls: Array[AABB] = []
var frame := Transform3D.IDENTITY
var sheets: Array[Sheet] = [Sheet.new(),Sheet.new(),Sheet.new()]
var sheet: Sheet = sheets[FRAME]
var _boxes: Dictionary[Vector3,BoxShape3D] = {}
static var _circles: Dictionary[int,PackedVector2Array] = {}

func _init(id: String, site: Transform3D, layer: int, swatch: Array) -> void:
	kind = id
	paint = Color(swatch[0])
	accent = Color(swatch[1])
	plaster = Color(swatch[2])
	light = Color(swatch[3])
	age = swatch[4]
	root.name = "Nearshore"+id.to_pascal_case()
	root.transform = site
	body.name = "Joinery"
	body.collision_layer = layer
	body.collision_mask = 0
	root.add_child(body)

func use(group: int) -> void:
	sheet = sheets[group]

func place(origin := Vector3.ZERO, yaw := 0.) -> void:
	frame = Transform3D(Basis(Vector3.UP,yaw),origin)

# Finish a flight volume independently of the drawing groups. In particular
# a narrow spire does not raise the collision ceiling over the whole roof.
func seal() -> void:
	var have := false
	var bounds := AABB()
	for layer in sheets:
		for i in range(layer.first,layer.vertices.size()):
			var p: Vector3 = root.transform * layer.vertices[i]
			bounds = bounds.expand(p) if have else AABB(p,Vector3.ZERO)
			have = true
		layer.first = layer.vertices.size()
	if have:
		hulls.append(bounds)

func install(parent: Node3D) -> Dictionary:
	seal()
	var coat := Finish.shared()
	for i in sheets.size():
		if sheets[i].vertices.is_empty():
			continue
		var part := MeshInstance3D.new()
		part.name = ["Outline","Fretwork","Household"][i]
		part.mesh = sheets[i].mesh()
		part.material_override = coat
		if i != FRAME:
			part.visibility_range_end = 68. if i == CARVING else 39.
			part.visibility_range_end_margin = 3.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	parent.add_child(root)
	return {"root":root, "hulls":hulls}

func solid(at: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	if not _boxes.has(size):
		var bounds := BoxShape3D.new()
		bounds.size = size
		_boxes[size] = bounds
	var contact := CollisionShape3D.new()
	contact.shape = _boxes[size]
	contact.transform = frame * Transform3D(axes,at)
	body.add_child(contact)

# Clockwise triangles in Godot. The face arguments go round the outside in
# right-hand order. A fourth point equal to the third denotes a triangle.
func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, finish: int) -> void:
	var p := frame*a
	var q := frame*b
	var r := frame*c
	var s := frame*d
	var along := q-p
	var n := along.cross(r-p).normalized()
	var u := along.normalized()
	var v := n.cross(u)
	var sample := Vector2(p.dot(u),p.dot(v))
	var scale_uv := Vector2(.39,1.32) if finish == WOOD else Vector2(.77,.77)
	var code := Vector2(finish,age)
	var base := sheet.vertices.size()
	var count := 3 if c == d else 4
	for i in count:
		sheet.normals.append(n)
		sheet.pigments.append(col)
		sheet.codes.append(code)
	sheet.vertices.append(p)
	sheet.vertices.append(q)
	sheet.vertices.append(r)
	sheet.grain.append(sample*scale_uv)
	sheet.grain.append((sample+Vector2(along.length(),0))*scale_uv)
	sheet.grain.append(Vector2(r.dot(u),r.dot(v))*scale_uv)
	sheet.indices.append(base)
	sheet.indices.append(base+2)
	sheet.indices.append(base+1)
	if count == 4:
		sheet.vertices.append(s)
		sheet.grain.append(Vector2(s.dot(u),s.dot(v))*scale_uv)
		sheet.indices.append(base)
		sheet.indices.append(base+3)
		sheet.indices.append(base+2)

func box(p: Vector3, size: Vector3, col: Color, finish := WOOD, axes := Basis.IDENTITY) -> void:
	var x := axes.x*size.x*.5
	var y := axes.y*size.y*.5
	var z := axes.z*size.z*.5
	for sign_x: float in SIDES:
		var a := x*sign_x
		var b := z*sign_x
		face(p-a-y+b,p+a-y+b,p+a+y+b,p-a+y+b,col,finish)
		face(p+a-y+b,p+a-y-b,p+a+y-b,p+a+y+b,col,finish)
		var h := y*sign_x
		face(p-x+h+b,p+x+h+b,p+x+h-b,p-x+h-b,col,finish)

# Cut corners across the plan for tabletops, glazed tiles and cushions.
func pad(p: Vector3, size: Vector3, cut: float, col: Color, finish := WOOD) -> void:
	var x := size.x*.5
	var z := size.z*.5
	var h := Vector3.UP*size.y*.5
	var t := minf(cut,minf(x,z)*.89)
	var outline: Array[Vector3] = [
		Vector3(-x+t,0,z),Vector3(x-t,0,z),Vector3(x,0,z-t),Vector3(x,0,t-z),
		Vector3(x-t,0,-z),Vector3(t-x,0,-z),Vector3(-x,0,t-z),Vector3(-x,0,z-t)]
	for i in 8:
		var a := p+outline[i]
		var b := p+outline[(i+1)%8]
		face(a-h,b-h,b+h,a+h,col,finish)
		face(p+h,a+h,b+h,b+h,col,finish)
		face(p-h,b-h,a-h,a-h,col,finish)

# Local X runs along the member. "front" keeps sloping roof planks square.
static func span(a: Vector3, b: Vector3, front := Vector3.BACK) -> Basis:
	var x := (b-a).normalized()
	var ref := front if absf(front.dot(x)) < .999 else (Vector3.UP if absf(x.y)<.99 else Vector3.RIGHT)
	var y := ref.cross(x).normalized()
	return Basis(x,y,x.cross(y))

func beam(a: Vector3, b: Vector3, height: float, depth: float, col: Color, finish := WOOD, front := Vector3.BACK) -> void:
	box((a+b)*.5,Vector3(a.distance_to(b),height,depth),col,finish,span(a,b,front))

static func _circle(n: int) -> PackedVector2Array:
	if not _circles.has(n):
		var table := PackedVector2Array()
		for i in n:
			table.append(Vector2.from_angle(TAU*i/n))
		_circles[n] = table
	return _circles[n]

# Turn a tapered course around an arbitrary axis, including both end caps.
func rod(a: Vector3, b: Vector3, radius: float, col: Color, finish := METAL, top := -1., sides := 8) -> void:
	var axis := span(a,b)
	var ring := _circle(sides)
	var end_radius := radius if top < 0. else top
	var tail := axis.y*radius
	var nose := axis.y*end_radius
	for i in range(1,sides+1):
		var dir := ring[i%sides]
		var ray := axis.y*dir.x + axis.z*dir.y
		var low := ray*radius
		var high := ray*end_radius
		face(a+tail,a+low,b+high,b+nose,col,finish)
		face(a,a+low,a+tail,a+tail,col,finish)
		if end_radius > 0.:
			face(b,b+nose,b+high,b+high,col,finish)
		tail = low
		nose = high

func drum(p: Vector3, radius: float, height: float, col: Color, finish := METAL, top := -1., sides := 8) -> void:
	var h := Vector3.UP*height*.5
	rod(p-h,p+h,radius,col,finish,top,sides)

# Open hoops: the eye can see through the beacon or the instrument.
func hoop(p: Vector3, normal: Vector3, radius: float, width: float, depth: float, col: Color, finish := METAL, sides := 16) -> void:
	var axis := span(Vector3.ZERO,normal)
	var h := axis.x*depth*.5
	var ring := _circle(sides)
	var a := p+axis.y*(radius-width)
	var b := p+axis.y*radius
	for i in range(1,sides+1):
		var dir := ring[i%sides]
		var ray := axis.y*dir.x + axis.z*dir.y
		var c := p+ray*radius
		var d := p+ray*(radius-width)
		face(a+h,b+h,c+h,d+h,col,finish)
		face(d-h,c-h,b-h,a-h,col,finish)
		face(b-h,c-h,c+h,b+h,col,finish)
		face(d-h,a-h,a+h,d+h,col,finish)
		a = d
		b = c
