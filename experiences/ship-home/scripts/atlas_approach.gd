# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short burns around a formation's safety sphere. Only route within one atlas
## region. No drive jumps, discovery, supply or service-berth state here.
const PAD:=46.
const STOP:=55.
const LIMIT:=24

static func course(start:Vector3,echoes:Array[Dictionary],bounds:Array[float],target:int)->PackedVector3Array:
 var route:=PackedVector3Array()
 var at:=start
 var goal:Vector3=echoes[target].p
 # A pilot may engage from just outside an obstruction. Move out to the
 # tangent surface radially before trying to go around its limb.
 for i in bounds.size():
  if i==target:continue
  var centre:Vector3=echoes[i].p
  var radius:float=bounds[i]+PAD
  if at.distance_squared_to(centre)<radius*radius:
   at=centre+centre.direction_to(at)*(radius+1.)
   route.append(at)
 for step in LIMIT:
  var first:=-1
  var nearest:=INF
  for i in bounds.size():
   if i==target:continue
   var centre:Vector3=echoes[i].p
   var near:=Geometry3D.get_closest_point_to_segment(centre,at,goal)
   var r:float=bounds[i]+PAD
   if near.distance_squared_to(centre)>=r*r:continue
   var d:=near.distance_squared_to(at)
   if d<nearest:nearest=d;first=i
  if first<0:return route
  var centre:Vector3=echoes[first].p
  var r:float=bounds[first]+PAD+1.
  var left:=centre.direction_to(at)
  var right:=centre.direction_to(goal)
  var normal:=left.cross(right)
  if normal.length_squared()<.0000001:
   normal=left.cross(Vector3.UP if absf(left.y)<.9 else Vector3.RIGHT)
  normal=normal.normalized()
  # Intersection of the two tangent lines in the plane of the course.
  # The far endpoint is another formation, at least 8.4 km away.
  var a:=acos(minf(1.,r/at.distance_to(centre)))
  var b:=left.angle_to(right)-acos(minf(1.,r/goal.distance_to(centre)))
  var bisector:=left.rotated(normal,(a+b)*.5)
  at=centre+bisector*(r/cos((b-a)*.5))
  route.append(at)
 return route
