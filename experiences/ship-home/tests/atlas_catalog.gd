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
 check(chart.signatures==copy.signatures and chart.distortion==copy.distortion,"Stable field readings")
 check(chart.signatures.has(Map.Signature.RIFT) and chart.signatures.has(Map.Signature.KNOT),"Both anomalies occur")
 check(chart.field_strength(Vector3.ZERO)>.99,"Maximum distortion at the Cradle")
 var ridge:=chart.currents[0].sample_baked(350.)
 var still:=Vector3.UP*ridge.length()
 check(chart.field_strength(ridge)>chart.field_strength(still)+.2,"Current changes distortion at the same radius")
 var unseen:Dictionary={}
 var diameter:=0.
 for i in chart.positions.size():
  var p:=chart.positions[i]
  check(p.is_finite() and p.length()<=Map.RADIUS,"Within the field")
  diameter=maxf(diameter,p.distance_to(chart.positions[chart.centres[3]]))
  if chart.zones[i]>=0:
   check(p.x< -150. and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),chart.sectors[chart.zones[i]]),"Settlement inside its rim sector")
   check(chart.signatures[i]==Map.Signature.QUIET,"No rifts at settlements")
  if i==0:continue
  unseen[i]=true
  var gap:=INF
  for j in i:gap=minf(gap,p.distance_squared_to(chart.positions[j]))
  check(gap>=Map.GAP*Map.GAP,"No overlapping flight volumes")
 # Settlement IDs are stable, so paths may pass through later entries.
 var pending:Array[int]=[0]
 while not pending.is_empty():
  var next:int=pending.pop_back()
  for id:int in unseen.keys():
   if chart.positions[next].distance_squared_to(chart.positions[id])<=R.JUMP_RANGE*R.JUMP_RANGE:
    pending.append(id)
    unseen.erase(id)
 check(unseen.is_empty(),"Entire field connected at jump scale")
 check(diameter>R.JUMP_RANGE*20.,"Large-scale geography")
 check(chart.ports.size()==R.NAMES.size() and not R.linked(0,2),"Chart cannot create flight shortcuts")
 print("ATLAS CATALOG: ","PASSED" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
