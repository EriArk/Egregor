# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local read-only view of the collision lattice already held by Underfoot.
## Include the nonuniform lagoon rows. No second terrain or physics query.
const Coast := preload("../atlas_coast.gd")
const Shelf := preload("../biome_shelf.gd")
const N := Shelf.N
const LIFT := .004
const SIZE := Vector2(.228,.342)
const MISSING := Vector4.INF

var origin := Vector3.ZERO
var sea := -INF
var _points := PackedVector3Array()
var _last := 0


func bind(field) -> bool:
	if not field.underfoot or not field.terrain or not field.child:
		return false
	_points = field.underfoot.patches.shelf.points
	_last = Coast.new(true).land_rings(field.entry.land.form)+Shelf.LAGOON
	if _points.size() != (_last+Shelf.SHELL.size()+1)*N:
		return false
	origin = field.child.position+field.terrain.position
	var water := field.child.get_node_or_null("Water") as MeshInstance3D
	if water:
		sea = field.child.position.y+water.position.y+Shelf.SEA
	return true


# Positive outside the chord joining two consecutive spokes.
func _outside(at: Vector2, i: int, k: int, row: int) -> bool:
	var a := _points[row*N+i]
	var b := _points[row*N+k]
	return (at.x-a.x)*(b.z-a.z) > (at.y-a.z)*(b.x-a.x)


# Return the face normal and the visible Y, both in FieldLanding metres.
func sample(point: Vector3) -> Vector4:
	var p := Vector2(point.x-origin.x,point.z-origin.z)
	var i := posmod(floori(Vector2(p.x,p.y/.9).angle()*N/TAU),N)
	var k := (i+1)%N
	if _outside(p,i,k,_last):
		return MISSING
	var lo := 1
	var hi := _last
	while lo < hi:
		var mid := (lo+hi)>>1
		if _outside(p,i,k,mid):
			lo = mid+1
		else:
			hi = mid
	var base := (lo-1)*N
	var a := _points[base+i]
	var d := p-Vector2(a.x,a.z)
	var diagonal := _points[base+N+k]-a
	var normal: Vector3
	if lo>1 and Vector2(diagonal.x,diagonal.z).cross(d)>0.:
		normal = (_points[base+k]-a).cross(diagonal)
	else:
		normal = diagonal.cross(_points[base+N+i]-a)
	normal = normal.normalized()
	if normal.y < .45:
		return MISSING
	var y := a.y+origin.y-(d.x*normal.x+d.y*normal.z)/normal.y
	return Vector4(normal.x,normal.y,normal.z,y)


func sole(at: Vector3, face: Vector4, forward: Vector3, weight: float) -> Transform3D:
	var up := Vector3(face.x,face.y,face.z)
	var toe := forward.slide(up).normalized()
	# Keep the second column vertical for the millimetre corrections below.
	var across := toe.cross(up)*SIZE.x*lerpf(.95,1.055,weight)
	var back := -toe*SIZE.y*lerpf(.961,1.046,weight)
	return Transform3D(Basis(across,Vector3.UP,back),Vector3(at.x,face.w+LIFT,at.z))


# The plane has three vertices across and five along. Capture the height
# error of each vertex once on contact, including across a triangle seam.
func corrections(pose: Transform3D) -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(4)
	for i in 15:
		if i == 7:
			continue
		var at := pose*Vector3(float(i%3)*.5-.5,0.,float(i/3)*.25-.5)
		var face := sample(at)
		var adjust := face.w+LIFT-at.y
		if not is_finite(adjust) or absf(adjust) > .061:
			return PackedVector4Array()
		var v := out[i>>2]
		v[i%4] = adjust
		out[i>>2] = v
	return out
