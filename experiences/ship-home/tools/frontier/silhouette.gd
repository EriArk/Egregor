# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep a deck visible from above and supports visible from either side.
## Offline alone, before packing. The runtime sees regular mesh LOD sets.
const SIDE:=24
const FLOOR:=67

static func shade(points:PackedVector2Array,indices:PackedInt32Array)->PackedByteArray:
 var result:=PackedByteArray()
 result.resize(SIDE*SIDE)
 for j in range(0,indices.size(),3):
  var a:=points[indices[j]]
  var b:=points[indices[j+1]]
  var c:=points[indices[j+2]]
  if absf((b-a).cross(c-a))<.00001:continue
  var start:=a.min(b).min(c).ceil()
  var stop:=a.max(b).max(c).floor()
  if stop.x<start.x or stop.y<start.y:continue
  for y in range(maxi(0,int(start.y)),mini(SIDE,int(stop.y)+1)):
   for x in range(maxi(0,int(start.x)),mini(SIDE,int(stop.x)+1)):
    var n:=y*SIDE+x
    if result[n]:continue
    var point:=Vector2(x,y)
    var side:=(b-a).cross(point-a)>0.
    if ((c-b).cross(point-b)>0.)==side and ((a-c).cross(point-c)>0.)==side:result[n]=1
 return result

static func measure(xyz:PackedVector3Array,extent:AABB,levels:Array)->Array:
 var scores:=[]
 for i in levels.size():scores.append(Vector3i(100,100,100))
 for axis in 3:
  var s:=(axis+1)%3
  var t:=(axis+2)%3
  if minf(extent.size[s],extent.size[t])<.001:continue
  var points:=PackedVector2Array()
  var step:=Vector2(SIDE/extent.size[s],SIDE/extent.size[t])
  for p in xyz:
   var d:=p-extent.position
   points.append(Vector2(d[s],d[t])*step-Vector2(.47,.53))
  var full:=shade(points,levels[0])
  var cover:=full.count(1)
  if cover<28:continue
  for i in range(1,levels.size()):
   var mask:=shade(points,levels[i])
   var kept:=0
   for n in full.size():kept+=full[n]&mask[n]
   scores[i][axis]=roundi(100.*kept/cover)
 return scores.slice(1)

static func acceptable(score:Vector3i,minimum:=FLOOR)->bool:
 return mini(score.x,mini(score.y,score.z))>=minimum

static func trim(points:PackedVector3Array,base:PackedInt32Array,reduced:Dictionary)->void:
 if reduced.is_empty():return
 var extent:=AABB(points[0],Vector3.ZERO)
 for p in points:extent=extent.expand(p)
 var keys:=reduced.keys()
 keys.sort()
 var levels:=[base]
 for key in keys:levels.append(reduced[key])
 var coverage:=measure(points,extent,levels)
 for i in keys.size():
  if acceptable(coverage[i]):continue
  # Never switch to a still coarser reduction after the silhouette fails.
  for drop in range(i,keys.size()):reduced.erase(keys[drop])
  return
