# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Map:=preload("res://scripts/atlas_catalog.gd")
const R:=preload("res://scripts/egregore_regions.gd")
var failures:Array[String]=[]

func check(valid:bool,reason:String) -> void:
 if not valid:failures.append(reason)

func _initialize() -> void:
 var chart:=Map.new()
 var copy:=Map.new()
 check(chart.positions==copy.positions and chart.zones==copy.zones,"Deterministic geography")
 check(chart.zones.count(-1)==2000 and chart.positions.size()==2062,"2,000 wild and 62 settled")
 check(chart.centres.size()==10,"Ten separate population centres")
 for i in chart.centres.size():
  check(chart.zones.count(i) in [4,6,7] and chart.zones[chart.centres[i]]==i,"Small pockets")
 for i in R.NAMES.size():
  check(chart.ports.get(i,-1)==i and chart.positions[i]==R.CENTRES[i],"Preserve the flight atlas")
 var diameter:=0.
 for i in chart.positions.size():
  var p:=chart.positions[i]
  check(p.is_finite() and p.length()<=Map.RADIUS,"Within the ring")
  diameter=maxf(diameter,p.distance_to(chart.positions[chart.centres[3]]))
  if i==0:continue
  var gap:=INF
  for j in i:gap=minf(gap,p.distance_squared_to(chart.positions[j]))
  check(gap>=Map.GAP*Map.GAP,"No overlapping flight volumes")
  # An earlier point within range gives an inductive path to the Cradle.
  check(gap<=R.JUMP_RANGE*R.JUMP_RANGE,"No isolated locations")
 check(diameter>R.JUMP_RANGE*20.,"Large-scale geography")
 check(chart.ports.size()==R.NAMES.size() and not R.linked(0,2),"Chart cannot create flight shortcuts")
 print("ATLAS CATALOG: ","PASSED" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
