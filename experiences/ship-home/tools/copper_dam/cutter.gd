# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Offline stone and metal profiles. Linear dimensions in metres. The back
## faces are visible from the promenade and shaded by the same material.
const P = preload("res://scripts/copper_dam/plan.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
# Alpha is the finish index (eighths), never transparency. The last
# family receives the floor's baked-in lantern and contact shadows.
const INK := Color("14223700")
const DEEP := Color("19354a00")
const PETROL := Color("20526900")
const SHALE := Color("41698000")
const STONE := Color("86aba900")
const PALE := Color("c0dac000")
const BONE := Color("f0e1b600")
const OXIDE := Color("72444220")
const RED := Color("bb633e20")
const COPPER := Color("e9975120")
const BRASS := Color("ffc57920")
const JADE := Color("16898440")
const MALACHITE := Color("265d6440")
const LAMP := Color("ffdf8960")
const MILK := Color("fffbdd60")
const AQUA := Color("74ffe960")
const STATE := Color("fffde980")
const BYPASS := Color("ffcb65a0")
const BLOOM := Color("ffebd2c0")
const READ := Color("ffe994e0")
const TILE := Color("4e7085ff")
const SLAB := Color("789898ff")
var vertices := PackedVector3Array()
var paint := PackedColorArray()
var indices := PackedInt32Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var total := 0

func flush(dest: String, label: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	if not paint.is_empty(): arrays[Mesh.ARRAY_COLOR] = paint
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.resource_name = "CopperDam_"+label
	mesh.resource_scene_unique_id = mesh.resource_name
	var path := dest.path_join(label+".res")
	var result := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		result = ResourceSaver.set_uid(path,("CopperDam/1/"+label).sha256_text().left(15).hex_to_int())
	var count := indices.size()/3
	print(label," triangles=",count," vertices=",vertices.size()," saved=",result==OK)
	if result!=OK or mesh.get_surface_count()!=1: total = -10000000
	total += count
	vertices.clear()
	paint.clear()
	indices.clear()
	uv.clear()
	uv2.clear()

func pt(p: Vector3, c: Color) -> int:
	var i := vertices.size()
	vertices.append(p)
	paint.append(c)
	return i

func tri(i: int, j: int, k: int) -> void:
	indices.append(i)
	indices.append(j)
	indices.append(k)

func face(i: int, j: int, k: int, l: int) -> void:
	tri(i,j,k)
	tri(k,l,i)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var i := pt(a,color)
	pt(b,color)
	pt(c,color)
	pt(d,color)
	face(i,i+1,i+2,i+3)

# A pair of convex end profiles, interleaved for the side walls.
func close(i: int, n: int, caps: bool = true) -> void:
	for k in n:
		var j := i+2*k
		var h := i+2*((k+1)%n)
		face(j,j+1,h+1,h)
		if caps and k>0 and k<n-1:
			tri(i,j,h)
			tri(i+1,h+1,j+1)

func block(p: Vector3, size: Vector3, c: Color, bevel := 0., taper := 1.) -> void:
	var i := vertices.size()
	var a := size.x*.5
	var b := size.z*.5
	var y := Y*size.y*.5
	var s := minf(bevel,.98*minf(a,b))
	var offsets := [Vector3(a,0,-b),Vector3(a,0,b),Vector3(-a,0,b),Vector3(-a,0,-b)]
	if s>0.:
		offsets = [Vector3(a,0,-b+s),Vector3(a,0,b-s),Vector3(a-s,0,b),Vector3(-a+s,0,b),
			Vector3(-a,0,b-s),Vector3(-a,0,-b+s),Vector3(-a+s,0,-b),Vector3(a-s,0,-b)]
	for r: Vector3 in offsets:
		pt(p-y+r,c)
		pt(p+y+r*taper,c)
	close(i,offsets.size())

func polygon(points: Array, extrusion: Vector3, c: Color) -> void:
	var i := vertices.size()
	for v: Vector3 in points:
		pt(v-extrusion*.5,c)
		pt(v+extrusion*.5,c)
	close(i,points.size())

func bar(a: Vector3, b: Vector3, width: float, depth: float, c: Color, outward := Z) -> void:
	var d := a.direction_to(b)
	if absf(d.dot(outward))>.999: outward = Y
	var side := outward.cross(d).normalized()
	var u := side*width*.5
	polygon([a-u,b-u,b+u,a+u],d.cross(side)*depth,c)

func rod(a: Vector3, b: Vector3, r: float, end: float, c: Color, n := 8, caps := true) -> void:
	var i := vertices.size()
	var d := a.direction_to(b)
	var u := (X if absf(d.x)<.85 else Z).slide(d).normalized()
	var v := d.cross(u)
	for k in n:
		var t := TAU*(float(k)+.5)/n
		var axis := u*cos(t)+v*sin(t)
		pt(a+axis*r,c)
		pt(b+axis*end,c)
	close(i,n,caps)

func coin(o: Vector3, r: float, depth: float, c: Color, n := 16, axis := Z) -> void:
	rod(o-axis*depth*.5,o+axis*depth*.5,r,r,c,n)

# Flat-faced raised moulding. Partial arcs can be individually keyed
# voussoirs. Default direction is CCW looking in from the terrace.
func arc(o: Vector3, radius: float, width: float, depth: float, c: Color, n: int,
		start := 0., sweep := TAU, u := X, v := Y) -> void:
	var h := u.cross(v)*depth*.5
	var i := vertices.size()
	for k in n+1:
		var t := start+float(k)*sweep/n
		var d := u*cos(t)+v*sin(t)
		var a := o+d*(radius-width*.5)
		var b := o+d*(radius+width*.5)
		var j := pt(a-h,c)
		pt(a+h,c)
		pt(b+h,c)
		pt(b-h,c)
		if k:
			for side in 4:
				var f := j+side
				var g := j+(side+1)%4
				face(f-4,g-4,g,f)
	if sweep<TAU-.001:
		face(i,i+1,i+2,i+3)
		i += 4*n
		face(i,i+1,i+2,i+3)

func arch(o: Vector3, r: float, w: float, depth: float, n: int, c: Color, along := X) -> void:
	var front := along.cross(Y)
	arc(o-front*depth*.15,r,w*.91,depth*.82,DEEP,n,0.,PI,along,Y)
	for j in n:
		var proud := j*2==n-1
		var tone := c.darkened(.047*((j*13+2)%4))
		arc(o+front*(.05 if proud else 0.),r,w*(1.38 if proud else 1.),depth,
			BONE if proud else tone,1,PI*(j+.012)/n,PI*.976/n,along,Y)

func gem(o: Vector3, width: float, height: float, depth: float, c: Color) -> void:
	var i := pt(o+Z*depth,c.lightened(.2))
	pt(o+Y*height,c)
	pt(o+X*width,c)
	pt(o-Y*height,c.darkened(.21))
	pt(o-X*width,c.darkened(.15))
	for k in 4: tri(i,i+1+k,i+1+(k+1)%4)
