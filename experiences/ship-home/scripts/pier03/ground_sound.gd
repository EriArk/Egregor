# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sound underfoot is independent of the ambient mix. Only the five
## constructed parts of the garden play the hard-surface footstep set.
const Plan=preload("plan.gd")
const Wharf=preload("wharf/footprints.gd")
const CAMP_FLOOR:=Rect2(-44.5,51.2,4.,3.6)
const WAREHOUSE:=Rect2(-26.,60.93,17.03,3.29)
const STORE:=Rect2(-15.1,64.2,6.18,2.39)

static func hard(here:Vector3,with_office:bool)->bool:
 var p:=Vector2(here.x,here.z)
 if p.distance_squared_to(Plan.APRON)<81. or CAMP_FLOOR.has_point(p):return true
 if p.y>59.5:
  if Wharf.on_deck(Plan.LOCAL.affine_inverse()*here):return true
  if with_office and (WAREHOUSE.has_point(p) or STORE.has_point(p)):return true
 if Plan.MAIN_STREET.has_point(p):
  for i in range(1,Plan.lanes.size()):
   var a:=Plan.lanes[i-1];var b:=Plan.lanes[i]
   if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z)))<.66:return true
 for v:Vector4 in Plan.Map.PAVILIONS:
  if p.distance_squared_to(Vector2(v.x,v.z))<4.47:return true
 return false
