# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Author the small archipelago of wet ledges around a single cove.
## Distances in metres from the conch. Positive Z points at the visitor.
const Paint = preload("res://scripts/pools/palette.gd")
const STONE := 0
const GLAZE := 1
const BLADE := 2
const FLARE := 3
const SHELL := 4
const BASE := 5
const SHINGLE := 6
const WRACK := 7
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var points := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var roots := PackedVector2Array()
var footholds := PackedVector2Array()
var faces := PackedInt32Array()
var coarse := PackedInt32Array()
var rng := RandomNumberGenerator.new()
var bed: Color
var dark: Color
var lip: Color
var pearl: Color
var leaf: Color
var bud: Color
var family: String

func init(id: String) -> void:
	family = id
	var data: Array = Paint.PIGMENT[id]
	dark = Color(data[0])
	bed = Color(data[1])
	lip = Color(data[2])
	pearl = Color(data[3])
	leaf = Color(data[4])
	bud = Color(data[5])
	rng.seed = 7647+id.unicode_at(0)*101+id.length()

func save(dest: String, label: String) -> bool:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = faces
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors
	if not roots.is_empty(): arrays[Mesh.ARRAY_TEX_UV2] = roots
	var mesh := ArrayMesh.new()
	var lods := {.040:coarse} if not coarse.is_empty() else {}
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	if not footholds.is_empty(): mesh.set_meta(&"footholds",footholds)
	mesh.resource_name = "Pools_"+label
	mesh.resource_scene_unique_id = mesh.resource_name
	var path := dest.path_join(label+".res")
	var result := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	if result==OK:
		result = ResourceSaver.set_uid(path,("Pools/1/"+label).sha256_text().left(15).hex_to_int())
	print(label," vertices=",points.size()," triangles=",faces.size()/3," far=",coarse.size()/3," save=",result)
	return result==OK and mesh.get_surface_count()==1

func tri(i: int, j: int, k: int) -> void:
	faces.append(i)
	faces.append(j)
	faces.append(k)

func quad(i: int, j: int, k: int, l: int) -> void:
	tri(i,j,k)
	tri(k,l,i)

func mark(p: Vector3, c: Color, kind := STONE, flex := .0, root := Vector3.ZERO) -> int:
	var i := points.size()
	points.append(p)
	colors.append(c)
	uv.append(Vector2(kind,flex))
	# Plants fold about their shoot. Each loose shore piece instead
	# addresses its own sampled face plane, shared by all its vertices.
	roots.append(Vector2(footholds.size()-1,0.) if kind>=SHINGLE else Vector2(root.x,root.z))
	return i

func turn(t: float) -> Vector3:
	return X*cos(t)+Z*sin(t)

func between(a: float, b: float) -> float:
	return rng.randf_range(a,b)

# A radial family of off-centre terraces. Each bed has a different
# fracture line and inclination. Put the lowest cut into the submerged
# substrate. The top return has a chamfer and a narrow mineral band.
func contour(a: float, s: float) -> Vector3:
	var v := turn(a)
	var direction := Vector3(v.x*(.663+.564*s),0,v.z*(.446+.221*s))
	direction.z += maxf(.0,v.z)*s*(.072+.30*absf(v.x))
	direction.x += (.031+.014*s)*sin(5.*a+.9)+.018*sin(11.*a)
	direction.z += .015*cos(6.*a+.45)+.008*sin(15.*a)
	return direction

func ridge(first: float, last: float, toe: float, edge: float, h: float, n: int, tint: Color) -> void:
	var begin := points.size()
	var tilt := between(-.13,.19)
	var cut := between(.22,.58)
	for j in n+1:
		var t := float(j)/n
		var a := deg_to_rad(lerpf(first,last,t))
		var top := minf(.217,h*(1.+tilt*(t-.5)+between(-.155,.095)))
		if j==0 or j==n: top *= between(.34,.82)
		var u := toe+between(-.01,.098)
		var v := edge+between(-.124,.017)
		var cold := dark.lerp(tint,.26)
		var cap := tint.lerp(lip,between(.13,.43)).darkened(.14*absf(sin(4.6*j+first)))
		# Overhang and the groove directly under the upper lip are cut
		# differently on each side. The end profiles are also closed.
		var i := mark(contour(a,u),cold,BASE)
		mark(contour(a,u)+Y*top*cut,cold)
		mark(contour(a,u+.036)+Y*top*(cut+.12),lip)
		mark(contour(a,u+.017)+Y*top*.82,bed)
		mark(contour(a,u+.11)+Y*top,cap)
		mark(contour(a,v-.08)+Y*top*.93,cap)
		mark(contour(a,v)+Y*top*.65,bed)
		mark(contour(a,v),cold,BASE)
		if j>0:
			for k in 7: quad(i+k-8,i+k,i+k+1,i+k-7)
	# Two fans meeting along the slant of the split.
	for i in [begin,points.size()-8]:
		quad(i,i+1,i+6,i+7)
		quad(i+1,i+2,i+5,i+6)
		quad(i+2,i+3,i+4,i+5)

# The top of a detached flake is horizontal so a little shell or cup
# can rest on it. Put mineral, polished and fractured faces on one mesh.
func seat(at: Vector3, rx: float, rz: float, spin: float, sides: int, c: Color) -> Vector3:
	var o := mark(at,c)
	for j in sides+1:
		var a := TAU*j/sides
		var d := turn(spin)*(rx*cos(a))+turn(spin+PI*.5)*(rz*sin(a))
		if j and j<sides: d *= between(.849,1.04)
		var i := mark(at+d*.79,c.lerp(lip,.16))
		mark(at+d-Y*.018,c)
		mark(at+d*.98-Y*.036,bed)
		mark(at+d*.93-Y*at.y,dark,BASE)
		if j:
			tri(o,i-4,i)
			for k in 3: quad(i-4+k,i-3+k,i+1+k,i+k)
	return at

func shard(o: Vector3, axis: Vector3, r: float, sides: int, c: Color) -> void:
	var foot := axis.normalized()
	var u := X.slide(foot).normalized()
	var v := foot.cross(u)
	var apex := mark(o+axis,c.lerp(pearl,.51),GLAZE)
	for j in sides+1:
		var a := TAU*j/sides
		var d := (u*cos(a)+v*sin(a))*r
		var i := mark(o+d*.82,c.darkened(.42),GLAZE)
		mark(o+d+axis*.66,c,GLAZE)
		if j:
			quad(i-2,i,i+1,i-1)
			tri(i-1,i+1,apex)

func chip(p: Vector3, r: float, c: Color, angle: float) -> void:
	var d := turn(angle)*r
	var w := turn(angle+PI*.5)*r
	var i := mark(p-d,c,SHELL)
	mark(p-w*.76,c.darkened(.15),SHELL)
	mark(p+Y*r*.46,c.lerp(pearl,.39),SHELL)
	mark(p+d*.63-w*.26,c,SHELL)
	mark(p+w*.55,c.darkened(.36),SHELL)
	tri(i,i+1,i+2)
	tri(i+1,i+3,i+2)
	tri(i+3,i+4,i+2)
	tri(i+4,i,i+2)
