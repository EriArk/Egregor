# SPDX-License-Identifier: GPL-3.0-or-later
extends "../ground/surface.gd"
## The pilot’s collision mesh extends beyond the safe landing surface.
## Only a coastal walk can query the lagoon. Keep the ship's validator
## and neighbourhood on dry land and never include the hanging skirt.
var _outer:=PackedVector3Array()

func build(terrain:MeshInstance3D,form:String)->bool:
 if not super.build(terrain,form):return false
 var full:PackedVector3Array=terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 _outer=full.slice(_rings*N,(_rings+Shelf.LAGOON+1)*N)
 if terrain.position.y!=0.:
  _outer=Transform3D(Basis.IDENTITY,Vector3.UP*terrain.position.y)*_outer
 if _outer.size()!=(Shelf.LAGOON+1)*N:return false
 vertices.append_array(_outer.slice(N))
 indices=Shelf._strip(_rings,1).slice(0,(2*(_rings+Shelf.LAGOON)-1)*N*3)
 return true

func contact(xz:Vector2)->Vector4:
 var land:=super.contact(xz)
 if land.is_finite() or not xz.is_finite() or _outer.is_empty():return land
 var p:=xz-_origin
 var i:=posmod(floori(_sector(p)),N)
 var k:=(i+1)%N
 # Reject points already inside the exact land polygon. Respect missing
 # surfaces around the central fan, including any future holes in it.
 if p.dot(_gradient[i])<_rings-.0001:return MISSING
 # The outer bands are no longer uniformly spaced. Walk only the few
 # edges on this ray. The same diagonal as Shelf._strip splits the cell.
 for row in Shelf.LAGOON:
  var j:=row*N
  var a:=_outer[j+i]
  var b:=_outer[j+N+i]
  var c:=_outer[j+N+k]
  if Vector2(c.x-b.x,c.z-b.z).cross(p-Vector2(b.x,b.z))<-.0001:continue
  var offset:=p-Vector2(a.x,a.z)
  if Vector2(c.x-a.x,c.z-a.z).cross(offset)>0.:
   b=c
   c=_outer[j+k]
  var normal:Vector3=(c-a).cross(b-a).normalized()
  if normal.y<=0. or not normal.is_finite():return MISSING
  return Vector4(normal.x,normal.y,normal.z,a.y-offset.dot(Vector2(normal.x,normal.z))/normal.y)
 return MISSING

## A dry path can cross the visual headland at an ebb. Replace the
## inland-only cut with a boundary at the edge of the physical lagoon.
## Include both triangles for every intersecting wedge. Sweep clips the
## conservative candidate list against the actual boot corridor.
func neighbourhood(xz:Vector2,reach:float,coast:PackedVector2Array)->PackedInt32Array:
 var result:=super.neighbourhood(xz,reach,PackedVector2Array())
 var p:=xz-_origin
 var distance:=Vector2(p.x,p.y/.9).length()
 var first:=0
 var end:=N
 if distance>reach/.9:
  var spread:=asin(reach/(.9*distance))*(N/TAU)
  var center:=_sector(p)
  first=floori(center-spread)
  end=floori(center+spread)+1
 for sector in range(first,end):
  var i:=posmod(sector,N)
  var gradient:=_gradient[i]
  if gradient.dot(p)+reach*gradient.length()+.001<_rings:continue
  var k:=(i+1)%N
  for row in Shelf.LAGOON:
   var j:=row*N
   var b:=_outer[j+N+i]
   var c:=_outer[j+N+k]
   var delta:=Vector2(c.x-b.x,c.z-b.z)
   var across:=delta.cross(p-Vector2(b.x,b.z))
   var range_x:=reach*delta.length()+.001
   if across< -range_x:continue
   var base:=_first(i,row+_rings)
   result.append(base);result.append(base+3)
   if row==Shelf.LAGOON-1:
    coast.append(Vector2(b.x,b.z)-p)
    coast.append(Vector2(c.x,c.z)-p)
   if across>range_x:break
 return result
