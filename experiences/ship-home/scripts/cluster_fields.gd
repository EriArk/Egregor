# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
## The fold is a reward, never an edge in the walking graph. The independent
## controls reset on departure. Only actual field scans restore discoveries.
const Clusters=preload("regional_clusters.gd")
const HUB=Vector3(0,0,153)
const RADIUS:=8.0
const U=Vector3.UP
const Z=Vector3.BACK
const LABELS:=["Low gravity","Tail current"]
const L=Words.Language
var _note_locale:=""
var age:int
var purpose:int
var biome:String
var laws:Array[int]=[]
var enabled:=[true,true]
var traces:Array[String]=[]
var fields:Array[Node3D]=[]
var gates:Array[Node3D]=[]
var relic:Node3D
var clock:=0.
var progress:=-1
var bounds_id:=-1
var food:Array[Vector3]=[]
var habitat:int

func generate(spec:Dictionary)->void:
 key=spec.key;seed_key=spec.stream;decks=1
 age=spec.age;purpose=spec.purpose;biome=spec.biome
 var profile:Array=Clusters.PURPOSES[purpose]
 station("Dock",Vector3.ZERO,"pad",0)
 station("Threshold",Z*(63.+sample("threshold")*15.),"gate",0)
 var swap:=int(spec.mirror)
 for j in 2:
  var s:=str(j)
  var angle:=(1.-2.*j)*(.39+sample("angle"+s)*.22)*PI
  var p:=HUB+Z.rotated(U,angle)*(63.+sample("span"+s)*35.)
  circuit.append(station(profile[j+1],p,"layer"+s,0,j))
  laws.append(j^swap)
  traces.append(key+"-"+s)
 traces.append(key+"-core")
 station("Resonator",HUB+Z*(67.+sample("depth")*26.),"crown",0)
 habitat=circuit[int(sample("garden")>.5)]
 for n in 6:food.append(Z.rotated(U,n*TAU/6.)*2.8-outward(habitat)*2.6)
 bridge(stops.pad,stops.gate)
 for id in circuit:
  bridge(stops.gate,id)
  bridge(id,stops.crown)
 sync({})

func bridge(a:int,b:int)->void:
 var path:=PackedVector3Array()
 var p:Vector3=nodes[a].p;var q:Vector3=nodes[b].p
 var steps:=ceili(p.distance_to(q)/2.)
 for j in steps+1:path.append(p.lerp(q,float(j)/steps))
 link(a,b,path,"pier")

func navigable()->bool:
 if spans.size()!=5:return false
 for id in nodes.size():
  if guide.get_point_path(0,id).is_empty() or guide.get_point_path(id,0).is_empty():return false
 for span in spans:
  var p:Vector3=nodes[span.a].p;var q:Vector3=nodes[span.b].p
  if absf(p.y-q.y)>.01 or Geometry3D.get_closest_point_to_segment(HUB,p,q).distance_to(HUB)<31.:return false
 return true

func project(p:Vector3)->Vector2:return Vector2(p.x,-p.z)
func outward(id:int)->Vector3:return HUB.direction_to(nodes[id].p)
func marker(id:int)->Vector3:return nodes[id].p+outward(id)*3.65+U*1.53
func complete()->bool:return progress==7
func connected(i:int)->bool:return i in circuit and (progress & (1<<nodes[i].glyph))!=0
func next_layer()->int:
 for j in 2:
  if not connected(circuit[j]):return circuit[j]
 return stops.crown

func sync(records:Dictionary)->void:
 var mask:=0
 for j in traces.size():
  if records.has(traces[j]):mask|=1<<j
 if progress==mask:return
 progress=mask
 var found:=int(connected(circuit[0]))+int(connected(circuit[1]))
 _describe_dig(found)
 if relic:relic.visible=found==2
 for ring in gates:ring.visible=complete()

func _instrument_note(id:int)->String:
 if connected(id):return L.t("Reading saved.","relic")
 return L.t("Scan the instrument at the outer edge of the platform.","relic")

func _describe_dig(found:int)->void:
 _note_locale=L.current()
 var next:String=L.t("Fold open","frontier-relic") if complete() else L.t("Scan %s","frontier-relic")%nodes[next_layer()].name
 title=L.t("Strata  %d / 2","relic")%found+"  ·  "+next
 places.pad=L.t("Both stone paths stay open. Follow the pier back to your ship.","relic")
 if complete():
  places.gate=L.t("The gate takes you straight to the resonator.","relic")
  places.crown=L.t("The gate takes you back to the pier.","relic")
 elif found==2:
  places.gate=L.t("Both readings are in. The resonator’s core is in sight.","relic")
  places.crown=L.t("Aim at the floating core and hold the scan button.","relic")
 else:
  places.gate=L.t("There’s an instrument on each path. Scan both to reveal the resonator.","relic")
  places.crown=L.t("The resonator needs a reading from each stratum. You can start with either one.","relic")
 for j in 2:
  var id:=circuit[j]
  var law:=L.t(LABELS[laws[j]],"frontier-relic")
  places[nodes[id].kind]=L.t("%d cycles  ·  %s  ·  %s","relic")%[age*100-j*70,law,_instrument_note(id)]

func caption(i:int)->String:
 var j:int=nodes[i].glyph
 if j>=0:return ("Dampen " if enabled[j] else "Restore ")+LABELS[laws[j]].to_lower()
 if complete():return "Cross to pier" if i==stops.crown else "Cross to resonator"
 if i==stops.crown and next_layer()==i:return "Aim at the core"
 return "Trace "+nodes[next_layer()].name

func activate(h,i:int)->void:
 var p:=frame.to_local(h.walker.global_position)
 if i==0 or h.riding or p.distance_squared_to(nodes[i].p)>=5.5:return
 sync(h.store.field_scans)
 var j:int=nodes[i].glyph
 if j>=0:
  enabled[j]=not enabled[j]
  fields[j].visible=enabled[j]
  var law:=L.t(LABELS[laws[j]],"frontier-relic")
  var status:String=L.t("%s on" if enabled[j] else "%s off","frontier-relic")%law
  h.notify(status+"  ·  "+_instrument_note(i))
 elif complete():
  var to:int=stops.crown if i==stops.gate else stops.gate
  h.walker.stop_maneuvers();h.walker.velocity=Vector3.ZERO
  h.walker.global_position=frame.to_global(nodes[to].p+U*.06)
  h.walker.reset_physics_interpolation()
  direct(stops.pad if to==stops.gate else -1,nodes[to].p)
  h.notify(Words.crossed(nodes[to].name))
 else:
  if i==next_layer():
   h.kit.select_slot(1)
   h.notify(L.t("Aim at the floating core and hold the scan button.","relic"))
  else:
   direct(next_layer(),p)
   h.notify("Scanner  ·  "+nodes[next_layer()].name)

func inside(p:Vector3)->int:
 if p.y<-.25 or p.y>6.:return -1
 for j in 2:
  var offset:Vector3=p-nodes[circuit[j]].p
  if enabled[j] and offset.x*offset.x+offset.z*offset.z<RADIUS*RADIUS:return j
 return -1

func leave()->void:
 bounds_id=-1
 for j in 2:
  enabled[j]=true;fields[j].show()

func tick(h,dt:float)->void:
 var p:=frame.to_local(h.walker.global_position)
 if _note_locale!=L.current():
  _describe_dig(int(connected(circuit[0]))+int(connected(circuit[1])))
 sync(h.store.field_scans)
 clock=fmod(clock+dt,TAU*10.)
 for j in 2:
  if laws[j]==0:fields[j].rotation.y=clock*.5
  else:fields[j].position.y=.06+.05*cos(clock*3.)
 if relic:relic.position.y=.12*sin(clock*2.)
 var id:=inside(p)
 if id>=0:
  if laws[id]==0:h.walker.field_gravity=.42
  else:h.walker.field_current=frame.global_basis*Z
  if bounds_id!=id:h.notify(L.t("Low gravity  ·  Higher jumps" if laws[id]==0 else "Tail current  ·  Faster to core","frontier-relic"))
 bounds_id=id
