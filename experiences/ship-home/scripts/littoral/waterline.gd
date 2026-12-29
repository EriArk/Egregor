# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Project a subset of the full-resolution shelf on the water plane.
## Every point is owned by one triangle, even where two banks converge.
## Preserve the source Y as depth and its normals as the local grade.
const Shelf := preload("../biome_shelf.gd")
const Coast := preload("../atlas_coast.gd")
const CELL := 16.
const DEPTH := 1.6
const LIMIT := 72 # Length of the contacts uniform in wash.gdshader
const QUAD := [Vector3(-.5,0.,-.5),Vector3(.5,0.,-.5),Vector3(.5,0.,.5),Vector3(-.5,0.,.5)]
const DRY := 1
const DEEP := 2
const HIGH := 4
const CLIMB := .228 # rim of the thin returning film, above mean water

var points := PackedVector2Array()
var ends := PackedVector2Array()
var cells: Dictionary[Vector2i, PackedInt32Array] = {}
var sheet := ArrayMesh.new()

func trace(terrain: MeshInstance3D, form: String) -> bool:
	var mesh := terrain.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or terrain.basis != Basis.IDENTITY:
		return false
	var rings := Coast.new(true).land_rings(form)
	var data := mesh.surface_get_arrays(0)
	if not data[Mesh.ARRAY_NORMAL] is PackedVector3Array or not data[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		return false
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	if v.size() != (rings+Shelf.LAGOON+Shelf.SHELL.size()+1)*Shelf.N \
			or data[Mesh.ARRAY_INDEX] != Shelf._strip(rings,1):
		return false
	# Classify once per vertex. Skip the last lip rising to meet the
	# spillway, and all of the hanging underside following it.
	var face := PackedInt32Array()
	var lip := PackedInt32Array()
	var flags := PackedByteArray()
	flags.resize((rings+Shelf.LAGOON)*Shelf.N)
	var touched := PackedByteArray()
	touched.resize(flags.size())
	for i in flags.size():
		var h := v[i].y
		if h>Shelf.SEA:
			flags[i] = DRY|HIGH if h>Shelf.SEA+CLIMB else DRY
		elif h<Shelf.SEA-DEPTH:
			flags[i] = DEEP
	for row in rings+Shelf.LAGOON-1:
		var base := row*Shelf.N
		for i in Shelf.N:
			var k := (i+1)%Shelf.N
			var a := base+i if row else 0
			var b := base+i+Shelf.N
			var c := base+k+Shelf.N
			var d := base+k
			if (flags[a]&flags[b]&flags[c]&flags[d])>DRY:
				continue
			# Same centre fan and diagonal as Shelf._strip(rings,1).
			_face(a,b,c,v,flags,face,lip,touched)
			if row:
				_face(a,c,d,v,flags,face,lip,touched)
	if points.is_empty():
		return false
	_project(v,data[Mesh.ARRAY_NORMAL],data[Mesh.ARRAY_TEX_UV],face,lip,touched)
	# Only the projected band can be visible. Keep its bounds in the
	# same frame as the shore details and the eye, relative to the sea.
	var box := mesh.get_aabb()
	box.position.y = -.01
	box.size.y = CLIMB+.03
	sheet.custom_aabb = box
	return true

# The hanging rock and the dry core can be thousands of vertices.
# Only upload the band. Keep each shared corner exactly once.
func _project(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, face: PackedInt32Array,
		lip: PackedInt32Array, touched: PackedByteArray) -> void:
	var used := PackedInt32Array()
	used.resize(v.size())
	used.fill(-1)
	var points_3d := PackedVector3Array()
	var grades := PackedVector3Array()
	var coords := PackedVector2Array()
	for i in face.size():
		var k := face[i]
		if used[k] < 0:
			used[k] = points_3d.size()
			points_3d.append(v[k])
			grades.append(n[k])
			coords.append(uv[k])
		face[i] = used[k]
	# The return film has its own vertices on the sloping ground. Only
	# triangles with a corner on a wet face get any. This excludes isolated
	# inland depressions. Fade to zero on their shared dry perimeter.
	used.fill(-1)
	for i in range(0,lip.size(),3):
		var a := lip[i]
		var b := lip[i+1]
		var c := lip[i+2]
		if (touched[a]|touched[b]|touched[c])==0:
			continue
		for j in range(i,i+3):
			var k := lip[j]
			if used[k]<0:
				used[k] = points_3d.size()
				points_3d.append(v[k])
				grades.append(n[k])
				coords.append(Vector2(uv[k].x,-3.-touched[k]))
			face.append(used[k])
	# Flat contact prints use the same translucent surface. Its source
	# UV.y is zero throughout the lagoon, leaving 2+ for the slot number.
	for slot in LIMIT:
		var base := points_3d.size()
		for corner: Vector3 in QUAD:
			points_3d.append(corner)
			grades.append(Vector3.UP)
			coords.append(Vector2(0.,slot+2.))
		face.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points_3d
	data[Mesh.ARRAY_NORMAL] = grades
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = face
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

func _face(a: int,b: int,c: int,v: PackedVector3Array,flags: PackedByteArray,face: PackedInt32Array,
		lip: PackedInt32Array,touched: PackedByteArray) -> void:
	var all := flags[a]&flags[b]&flags[c]
	if all>DRY:
		return
	if ((flags[a]|flags[b]|flags[c])&DRY)!=0:
		lip.append(a)
		lip.append(b)
		lip.append(c)
		if all==0:
			touched[a] = 1
			touched[b] = 1
			touched[c] = 1
	if all==DRY:
		return
	face.append(a)
	face.append(b)
	face.append(c)
	# Only mixed faces contribute sites. Cycle the lone corner to the
	# front while preserving winding, including around a crater pool.
	var dry := (flags[a]&DRY)!=0
	if dry == ((flags[b]&DRY)!=0):
		if dry != ((flags[c]&DRY)!=0):
			_cross(v[c],v[a],v[b])
	elif dry == ((flags[c]&DRY)!=0):
		_cross(v[b],v[c],v[a])
	else:
		_cross(v[a],v[b],v[c])

func _cross(a: Vector3,b: Vector3,c: Vector3) -> void:
	var p := a.lerp(b,(Shelf.SEA-a.y)/(b.y-a.y))
	var q := a.lerp(c,(Shelf.SEA-a.y)/(c.y-a.y))
	var u := Vector2(p.x,p.z)
	var v := Vector2(q.x,q.z)
	var id := points.size()
	points.append(u if a.y > Shelf.SEA else v)
	ends.append(v if a.y > Shelf.SEA else u)
	var lo := Vector2i(((u.min(v)-Vector2.ONE*5.)/CELL).floor())
	var hi := Vector2i(((u.max(v)+Vector2.ONE*5.)/CELL).floor())
	for x in range(lo.x, hi.x+1):
		for z in range(lo.y, hi.y+1):
			var cell := Vector2i(x,z)
			if not cells.has(cell):
				cells[cell] = PackedInt32Array()
			cells[cell].append(id)

# Test the complete footprint against the closest bank, including any
# opposite bank nearer than the segment that spawned this candidate.
func afloat(at: Vector2, radius: float) -> bool:
	var cell := Vector2i((at/CELL).floor())
	if not cells.has(cell):
		return false
	var nearest := INF
	var water := false
	for i in cells[cell]:
		var p := points[i]
		var q := ends[i]
		var foot := Geometry2D.get_closest_point_to_segment(at,p,q)
		var r2 := at.distance_squared_to(foot)
		if r2 < radius*radius:
			return false
		if r2 < nearest:
			nearest = r2
			# A reflex tip can be nearest on the dry side of one
			# incident edge and the wet side of the other. Leave
			# these corners bare unless the closest foot is interior.
			water = foot.distance_squared_to(p) > .000001 and foot.distance_squared_to(q) > .000001 \
					and (at-foot).dot((q-p).orthogonal()) > 0.
	return water and nearest <= 25.
