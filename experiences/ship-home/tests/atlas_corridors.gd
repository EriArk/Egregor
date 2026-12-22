# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Full route planner, including recharge fixes in empty space, in both directions.
const Trip=preload("res://scripts/atlas_expedition.gd")

func _initialize()->void:
 var c:=Trip.Chart.new()
 var count:=0
 var routes:=0
 var longest:=0.
 for id in c.positions.size():
  if c.ports.has(id):continue
  for reverse in [false,true]:
   var start:=c.positions[id if reverse else 0]
   var end:=c.positions[0 if reverse else id]
   var path:=Trip.path(c,start,end)
   if path[0]!=start or path[-1]!=end or path.size()!=Trip.legs(start,end)+1:
    push_error("Broken route to %d"%id);quit(1);return
   for j in range(1,path.size()):
    var span:=path[j].distance_to(path[j-1])
    longest=maxf(span,longest)
    if span>Trip.R.JUMP_RANGE+.001 or span<.001:
     push_error("Invalid hop %d to %d (reverse %s): %f"%[j,id,reverse,span]);quit(1);return
    count+=1
   routes+=1
 print("Atlas corridors PASS · %d routes · %d hops · longest %.6f"%[routes,count,longest])
 quit()
