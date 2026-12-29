# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Field-local bearings, built once while Survey still owns the ground triangles.
## A pile can be deeper than the wading limit used by Survey.ground().
const Survey = preload("survey.gd")
const Coast = preload("res://scripts/atlas_coast.gd")
const Contact = preload("contact.gd")
const RADIUS := .16
const BURY := .058
const CELL := 4.
var plan: Survey
var shade: Contact
var shoes: Array[Transform3D] = []
var _cells: Dictionary[Vector2i,Array] = {}

func _cell(p:Vector2) -> Vector2i:
 return Vector2i((p/CELL).floor())

func _init(s:Survey,contacts:Contact) -> void:
 plan=s
 shade=contacts
 # Keep only indices into the actual triangles already gathered by Survey.
 for i in range(0,s.terrain.size(),3):
  var a:=s.terrain[i]
  var b:=s.terrain[i+1]
  var c:=s.terrain[i+2]
  var low:=a.min(b).min(c)
  var high:=a.max(b).max(c)
  if high.x<s.LANDING.position.x or low.x>s.PARCEL.end.x:continue
  var lo:=_cell(Vector2(low.x,low.z))
  var hi:=_cell(Vector2(high.x,high.z))
  for x in range(lo.x,hi.x+1):
   for z in range(lo.y,hi.y+1):
    var key:=Vector2i(x,z)
    if not _cells.has(key):_cells[key]=[]
    _cells[key].append(i)

# A linear bearing plane reaches both extrema at vertices of the clipped
# triangles. Keep the changes of grade inside a shoe or under a diagonal.
func limits(a:Vector3,b:Vector3,r:float) -> Vector2:
 var p:=Vector2(a.x,a.z)
 var q:=Vector2(b.x,b.z)
 var lo:=p.min(q)-Vector2.ONE*r
 var hi:=p.max(q)+Vector2.ONE*r
 var grade:=(q-p)*((b.y-a.y)/maxf(.0001,p.distance_squared_to(q)))
 var cuts:=[Plane(Vector3.LEFT,-lo.x),Plane(Vector3.RIGHT,hi.x),
  Plane(Vector3.FORWARD,-lo.y),Plane(Vector3.BACK,hi.y)]
 var low:=INF
 var high:=-INF
 var start:=_cell(lo)
 var end:=_cell(hi)
 var seen:={}
 for x in range(start.x,end.x+1):
  for z in range(start.y,end.y+1):
   for i:int in _cells.get(Vector2i(x,z),[]):
    if start!=end:
     if seen.has(i):continue
     seen[i]=true
    var tri:=plan.terrain.slice(i,i+3)
    for plane:Plane in cuts:
     tri=Geometry3D.clip_polygon(tri,plane)
     if tri.is_empty():break
    for v in tri:
     var y:=v.y-(Vector2(v.x,v.z)-p).dot(grade)
     low=minf(low,y)
     high=maxf(high,y)
 if not is_finite(low):return Vector2.ZERO
 return Vector2(low,high)-Vector2.ONE*(a.y+Coast.GAP)

# Drop the skirt past the downhill edge. The level iron socket accepts an
# upright post, or bears directly against the stringer on a low boardwalk.
func seat(head:Vector3) -> Vector2:
 var ground:=limits(head,head,RADIUS)
 if ground.x>=-.008:return Vector2.ONE*head.y
 var top:=minf(.018,ground.y+.163)
 var depth:=top-ground.x+BURY
 var socket:=head+Vector3.UP*top
 shoes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.,depth,1.)),socket))
 if shade:
  shade.stamp(Vector2(head.x,head.z),Vector2.ONE*RADIUS,.38)
 return Vector2(socket.y-depth,socket.y)
