# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## One helix of landings. The circuit order is independent of the walking order.
## Save only a prefix of valid connections, never bodies, timers or node indices.
const Catalog=preload("res://scripts/relic_catalog.gd")
const Words=preload("relic_words.gd")
var _label_locale:=""
const CORE:=Vector3(0,42,153)
const GLYPHS:=["Diamond","Halo"]
var archive:bool
var decks:int
var floors:Array[PackedInt32Array]=[]
var circuit:Array[int]=[]
var lifts:Dictionary={}
var hulls:Array[AABB]=[]
var power:=-1
var rotors:Array[Node3D]=[]
var lights:Array[Node3D]=[]
var focus_lights:Array[Node3D]=[]
var corona:ShaderMaterial
var fold_light:Node3D
var plate:AnimatableBody3D
var scan_at:Vector3

func station(label:String,point:Vector3,kind:String,deck:int,glyph:=-1) -> int:
 var id:=add_node(label,point,2.35,kind)
 nodes[id].merge({"deck":deck,"glyph":glyph})
 if not kind.begins_with("down"):places[kind]=""
 return id

func generate(spec:Dictionary) -> void:
 key=spec.key;archive=spec.style=="archive";decks=spec.decks
 seed_key="relic/%d/"%Catalog.REVISION+key
 var sense:float=-1. if archive else 1.
 var start:=Vector3(0,0,80)
 var pad:=station("Dock",Vector3.ZERO,"pad",0)
 var fold:=station("Fold gate",Vector3(0,0,30),"gate",0)
 var first:=station("Ignition",Vector3(0,0,55),"ignite",0,0)
 circuit.append(first)
 var prev:=station("Lift 1",start,"up1",0)
 floors.append(PackedInt32Array([pad,fold,first,prev]))
 for deck in range(1,decks):
  var tag:=str(deck)
  var height:=roundf(21.+sample("rise/"+tag)*9.)
  var p:=start+Vector3.UP*height
  var theta:=sense*deck*(1.41 if archive else 1.63)
  var radius:=46.+sample("reach/"+tag)*17.
  var q:=Vector3(radius*sin(theta),p.y,CORE.z-radius*cos(theta))
  var down:=station("Return",p,"down"+tag,deck)
  lifts[prev]=down;lifts[down]=prev
  var ids:=PackedInt32Array([down])
  for i in 2:
   ids.append(station(GLYPHS[i]+" "+tag,p.lerp(q,(1.+i)/3.),"relay"+tag+str(i),deck,i))
  var swap:=sample("pair/"+tag)>.5
  circuit.append(ids[2 if swap else 1]);circuit.append(ids[1 if swap else 2])
  var last:=deck==decks-1
  prev=station("Crown" if last else "Lift "+str(deck+1),q,"crown" if last else "up"+str(deck+1),deck)
  ids.append(prev);floors.append(ids)
  start=q
 # Bind all named points before adding intermediate path vertices.
 for i in range(1,nodes.size()):
  var a:Vector3=nodes[i-1].p
  var b:Vector3=nodes[i].p
  var rise:=b.y>a.y
  var path:=PackedVector3Array([a])
  var steps:=1 if rise else ceili(a.distance_to(b)/4.)
  for j in range(1,steps+1):path.append(a.lerp(b,float(j)/steps))
  link(i-1,i,path,"lift" if rise else "bridge")
 scan_at=start+start.direction_to(nodes[-2].p).cross(Vector3.UP)*2.9+Vector3.UP*1.65
 sync({})

func sync(records:Dictionary) -> void:
 power=int(records.get(key,{}).get("links",0))
 _refresh_labels()
 for i in lights.size():lights[i].visible=i<power
 for i in focus_lights.size():focus_lights[i].visible=i==power
 if corona:corona.set_shader_parameter("power",float(power)/circuit.size())
 if fold_light:fold_light.visible=complete()

func _refresh_labels() -> void:
 _label_locale=Words.Language.current()
 Words.refresh(self,GLYPHS)

func complete() -> bool:return power==circuit.size()
func unlocked(deck:int) -> bool:return power>=2*deck+1
func connected(i:int) -> bool:return nodes[i].glyph>=0 and circuit.find(i)<power

func order(deck:int) -> String:
 return Words.order(self,deck)

func nearby(pos:Vector3) -> String:
 var at:=frame.to_local(pos)
 for i in range(1,nodes.size()):
  if at.distance_squared_to(nodes[i].p)<5.5:return "machine/"+nodes[i].kind
 return ""

func point(id:String) -> int:return stops[id.trim_prefix("machine/")]

func caption(i:int) -> String:
 return Words.caption(self,i)

func direct(i:int,p:Vector3) -> void:
 destination=i;update_guide(p)

func activate(h,i:int) -> void:
 var n:=nodes[i]
 var at:Vector3=frame.to_local(h.walker.global_position)
 if i==0 or at.distance_squared_to(n.p)>=5.5 or h.riding:return
 if lifts.has(i) and (lifts[i]<i or unlocked(n.deck)):
  var target:=nodes[lifts[i]]
  plate.position=n.p;plate.visible=true
  h.walker.stop_maneuvers()
  h._ride(plate,target.p.y)
  if lifts[i]>i and not complete() and nodes[circuit[power]].deck==target.deck:
   direct(circuit[power],target.p)
  return
 if n.kind in ["gate","crown"] and complete():
  var to:int=stops.crown if n.kind=="gate" else stops.gate
  h.walker.stop_maneuvers();h.walker.velocity=Vector3.ZERO
  h.walker.global_position=frame.to_global(nodes[to].p+Vector3.UP*.06)
  h.walker.reset_physics_interpolation()
  direct(stops.pad if to==stops.gate else -1,nodes[to].p)
  h.notify(Words.crossed(nodes[to].name));return
 if n.glyph<0 or connected(i) or circuit[power]!=i:
  var next:int=floors[n.deck][3] if unlocked(n.deck) else circuit[power]
  direct(next,at)
  h.notify(Words.follow(nodes[next].name));return
 connect_relay(h,i,h.store.save.bind(h.rows))

# A manual touch and a remote bridge share the exact same prefix transition.
# The latter passes the pilot's normal equipment commit. Stage the new prefix
# for that one save and only light the arch and change the route on success.
func connect_relay(h,i:int,commit:Callable) -> bool:
 if complete() or circuit[power]!=i or h.riding or not commit.is_valid():return false
 var before:Dictionary=h.store.relics
 if int(before.get(key,{}).get("links",0))!=power:return false
 h.store.relics=before.duplicate()
 h.store.relics[key]={"revision":Catalog.REVISION,"links":power+1}
 if not commit.call():
  h.store.relics=before
  if h.store.error!="":h.notify(h.store.error)
  return false
 sync(h.store.relics)
 var n:=nodes[i]
 var next:int=floors[n.deck][3] if unlocked(n.deck) else circuit[power]
 direct(next,frame.to_local(h.walker.global_position))
 h.notify(Words.linked(n.name,nodes[next].name,complete()))
 return true

func advance(dt:float) -> void:
 if not frame.is_visible_in_tree():return
 if _label_locale!="" and _label_locale!=Words.Language.current():_refresh_labels()
 for i in rotors.size():
  var rate:float=(.018+i*.009)*(-1. if i%2 else 1.)
  rotors[i].rotate_object_local(Vector3.BACK,dt*rate*(1.+power*.21))
