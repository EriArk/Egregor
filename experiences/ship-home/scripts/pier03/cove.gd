# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Refine the seaward fringe of the existing polar mesh during the coast
## bake. A constant split along the shared edge keeps neighbouring cells
## watertight. All other parcels use their original vertices unchanged.
const Plan=preload("plan.gd")
const SPLITS:=12

static func affected(corners:Array)->bool:
 var bounds:=Rect2(Vector2(corners[0].x,corners[0].z),Vector2.ZERO)
 for p:Vector3 in corners:bounds=bounds.expand(Vector2(p.x,p.z))
 if bounds.intersects(Plan.MAIN_STREET):return true
 if bounds.grow(11.).has_point(Plan.APRON):return true
 if bounds.intersects(Plan.COVE) or bounds.intersects(Plan.CLEARING):return true
 for v:Vector4 in Plan.Map.PAVILIONS:
  if bounds.grow(4.9).has_point(Vector2(v.x,v.z)):return true
 return false

static func patch(pen:SurfaceTool,corners:Array,colors:Array)->void:
 # Interpolate over the identical original diagonal, including the part
 # abutting the unsplit triangles. This also forms the walking collider.
 var pos:=PackedVector3Array()
 var tints:=PackedColorArray()
 var steps:=SPLITS+1
 for j in steps:
  var u:=float(j)/SPLITS
  for k in steps:
   var v:=float(k)/SPLITS
   var p:Vector3=corners[0]*(1.-maxf(u,v))+corners[2]*minf(u,v)+corners[1 if u>v else 3]*absf(u-v)
   var tint:Color=colors[0]*(1.-maxf(u,v))+colors[2]*minf(u,v)+colors[1 if u>v else 3]*absf(u-v)
   p.y=Plan.ground(Vector2(p.x,p.z),p.y)
   pos.append(p);tints.append(tint)
 var shading:=PackedVector3Array()
 for i in pos.size():
  var a:=pos[i+steps] if i+steps<pos.size() else pos[i]
  var b:=pos[i-steps] if i>=steps else pos[i]
  var c:=pos[i+1] if i%steps<SPLITS else pos[i]
  var d:=pos[i-1] if i%steps>0 else pos[i]
  shading.append((c-d).cross(a-b).normalized())
 for j in SPLITS:
  for k in SPLITS:
   var base:=j*steps+k
   for i:int in [base,base+steps,base+steps+1,base,base+steps+1,base+1]:
    var p:=pos[i]
    pen.set_normal(shading[i])
    pen.set_uv(Vector2(p.z-64.,1.))
    pen.set_color(tints[i])
    pen.add_vertex(p)
