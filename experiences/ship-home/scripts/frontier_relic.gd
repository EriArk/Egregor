# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One private landing on the exact graph used for the Atlas projection.
## Vectors are deck-local except the live walker. Only write(code) may commit.
const AtlasRegionPlan=preload("atlas_region_plan.gd")
const Machine=AtlasRegionPlan.Machine
const Ark=AtlasRegionPlan.Ark
const Dig=AtlasRegionPlan.Dig
const Language=preload("game_language.gd")
const Landing=preload("relic_expedition/landing.gd")
const Guide=preload("relic_expedition/guide.gd")
const Dial=preload("relic_expedition/dial.gd")
const DONE:=63
const RIDE_TIME:=1.75
const STEP:=Vector3.UP*.06
const SCANS:=["trace0","trace1","core"]

var spawn:=Vector3(1.55,.1,8.25)
var gate:=Vector3(5.85,0,3.85)
var yaw:=PI-.06
var trail:Machine
var targets:Dictionary[String,int]={}
var progress:=0
var feedback:=""
var riding:=false
var remaining:=0. # Metres along the path to hint(), updated by next_goal().
var _label:String
var _ark:Ark
var _dig:Dig
var _guide:Guide
var _core:CollisionShape3D
var _departure:int
var _arrival:int
var _elapsed:float
var _observe:=-1
var _saving:=false
var _readable:=true

static func t(text:String)->String:return Language.t(text,"frontier-relic")

# The log stores a circuit prefix, independent deck bits or two stratum bits.
# 63 is the common terminal state, including on a six-deck ark.
static func valid(entry:Dictionary,saved:int)->bool:
 if entry.get("kind")!="relic" or saved<0 or saved>DONE:return false
 if not entry.get("decks") is int:return false
 var levels:int=entry.decks
 match entry.get("style"):
  "excavation":return levels==1 and (saved<=3 or saved==DONE)
  "canopy","reef":return levels>=2 and levels<=6 and (saved<(1<<levels)-1 or saved==DONE)
  "orrery","archive":return levels>=2 and levels<=6 and (saved<2*levels-1 or saved==DONE)
 return false

func build(entry:Dictionary,walk_layer:int,saved:int)->void:
 _label=entry.label
 trail=AtlasRegionPlan.topology(entry)
 _ark=trail as Ark
 _dig=trail as Dig
 targets=trail.stops.duplicate()
 if _dig:
  for i in SCANS.size():targets[SCANS[i]]=trail.nodes.size()+i
 _core=Landing.assemble(self,trail,walk_layer,gate)
 if not _ark and not _dig:
  targets.dial=trail.nodes.size()
  Dial.build(trail)
 _readable=valid(entry,saved)
 _sync(saved if _readable else 0)
 _guide=Guide.new()
 add_child(_guide)
 _guide.mount(trail,spawn,gate)
 next_goal(spawn)

func _sync(value:int)->void:
 progress=value
 if _dig:
  var found:={}
  var bits:=7 if complete() else value
  for j in _dig.traces.size():
   if bits&(1<<j):found[_dig.traces[j]]=true
  _dig.sync(found)
  _core.disabled=not _dig.relic.visible
 elif _ark:
  _ark.sync({trail.key:{"habitats":(1<<trail.decks)-1 if complete() else value}})
 else:
  trail.sync({trail.key:{"links":trail.circuit.size() if complete() else value}})

func complete()->bool:return progress==DONE
func title()->String:return t(_label)

func status()->String:
 # Fields still affect jumps and speed when returning to a solved site.
 if _dig and _dig.bounds_id>=0:
  return t("Low gravity  ·  Higher jumps" if _dig.laws[_dig.bounds_id]==0 else "Tail current  ·  Faster to core")
 if complete():return t("Fold open")
 if _dig:
  if progress==3:return t("Core exposed  ·  2 / 3")
  return t("Scans  %d / 3")%int(progress>0)
 if _ark:return t("Habitats  %d / %d")%[trail.power,trail.decks]
 return t("Circuit  %d / %d")%[trail.power,trail.circuit.size()]

func outside(at:Vector3)->bool:
 return not at.is_finite() or at.y< -1.12 or at.y>485. or at.length_squared()>355.*355.

func _exhibit(j:int)->int:
 return _dig.circuit[j] if j<2 else trail.stops.crown

func point(index:int)->Vector3:
 if index==0:return gate
 if index<0:return Vector3.INF
 if index<trail.nodes.size():return trail.nodes[index].p
 if index==targets.get("dial",-1):return Dial.POINT
 var j:=index-trail.nodes.size()
 if _dig and j>=0 and j<SCANS.size():
  var marker:=_dig.marker(_exhibit(j))
  return Vector3(marker.x,0.,marker.z)
 return Vector3.INF

func nearby(at:Vector3)->int:
 if riding or _saving or outside(at):return -1
 # The field switches are in the floor. Survey the actual exhibits at
 # their plinths, 3.65 m farther out, with a separate interaction.
 var best:=5.5
 var closest:=-1
 for i in range(1,targets.size()):
  if i<trail.nodes.size() and trail.nodes[i].kind=="court":continue
  if _dig and i==targets.core and progress!=3:continue
  var d:=at.distance_squared_to(point(i))
  if d<best:
   best=d;closest=i
 return closest

func _floor(at:Vector3)->int:
 var closest:=0
 for deck in range(1,trail.decks):
  var below:float=trail.nodes[trail.floors[deck-1][0]].p.y
  var above:float=trail.nodes[trail.floors[deck][0]].p.y
  if at.y<(below+above)*.5:break
  closest=deck
 return closest

# Return an actionable stop on the current deck, even after a shortcut,
# an early descent, a fall onto a lower walk or a partially restored save.
func _objective(at:Vector3)->int:
 if riding:return _arrival
 if _dig:
  if complete():
   return trail.stops.crown if at.z>Dig.HUB.z else 0
  if progress==3:return targets.core
  return targets.trace1 if progress==1 else targets.trace0
 var deck:=_floor(at)
 var target:int
 if _observe>=0:target=_observe
 elif complete():
  target=trail.stops.crown if deck*2>=trail.decks else 0
 elif _ark:
  # A player can climb the whole ark before restoring any tier.
  target=-1
  for distance in trail.decks:
   var up:=deck+distance
   var down:=deck-distance
   if up<trail.decks and not _ark.live(up):
    target=trail.circuit[up];break
   if down>=0 and not _ark.live(down):
    target=trail.circuit[down];break
 else:target=trail.circuit[trail.power]
 var level:int=trail.nodes[target].deck
 if level==deck:return target
 return trail.floors[deck][3 if level>deck else 0]

func next_goal(at:Vector3)->Vector3:
 if riding or outside(at):
  remaining=0.
  return at
 var id:=_objective(at)
 var marker:=_guide.mark(at,id,point(id))
 remaining=_guide.remaining(at,marker)
 return marker

func _name(index:int)->String:
 if index==0:return t("Ship")
 if index>=trail.nodes.size():
  var j:=index-trail.nodes.size()
  return t("Resonator") if j==2 else t(trail.nodes[_exhibit(j)].name)
 var n:=trail.nodes[index]
 if trail.lifts.has(index):
  var to:Dictionary=trail.nodes[trail.lifts[index]]
  return t("Lift ↑ %d" if to.deck>n.deck else "Lift ↓ %d")%(to.deck+1)
 if index==trail.stops.crown:return t("Return gate")
 if index==trail.stops.gate:return t("Ship")
 if _ark:
  if n.glyph==1:return t("Nursery" if _ark.reef else "Orchard")
  return t("Tide lock" if _ark.reef else "Solar vane")
 if index==trail.stops.ignite:return t("Ignition")
 return t("Diamond" if n.glyph==0 else "Halo")

func hint(at:Vector3)->String:
 return _name(_objective(at))

func _law(j:int)->String:
 return t("Low gravity" if _dig.laws[j]==0 else "Tail current")

func caption(index:int)->String:
 if index<=0 or index>=targets.size():return ""
 if index==targets.get("dial",-1):return t("Read circuit")
 if index>=trail.nodes.size():
  var j:=index-trail.nodes.size()
  if j==2 and progress!=3:return ""
  return t("Read record") if _dig.progress&(1<<j) else t("Scan %s")%_name(index)
 var node:=trail.nodes[index]
 if node.kind=="court":return ""
 if node.kind in ["gate","crown"]:
  if not complete():return t("Find the next signal")
  return t("Cross to crown" if node.kind=="gate" else "Cross to dock")
 if trail.lifts.has(index):
  if trail.lifts[index]>index and not trail.unlocked(node.deck):return t("Lift locked")
  return _name(index)
 if _dig:
  return t("Dampen  ·  %s" if _dig.enabled[node.glyph] else "Restore  ·  %s")%_law(node.glyph)
 if _ark:
  if node.glyph==1:
   if not _ark.live(node.deck):return t("Locate %s")%_name(_ark.tier[node.deck].pump)
   return t("Call a sailfin" if _ark.reef else "Call a lantern moth")
  if _ark.live(node.deck):return t("Locate %s")%_name(_ark.tier[node.deck].nest)
  return t("Release tide lock" if _ark.reef else "Open solar vane")
 if trail.connected(index):return t("Linked")
 return t("Start ignition") if node.kind=="ignite" else t("Link %s")%_name(index)

func _reading(j:int)->String:
 var line:String=Dig.Clusters.PURPOSES[_dig.purpose][j+3]
 return t("%d cycles  ·  %s")%[_dig.age*100-j*70,t(line)]

func _lift_caption(index:int)->String:
 var nameplate:=_name(index)
 var floor_id:int=trail.nodes[trail.lifts[index]].deck
 if _ark or floor_id==0 or trail.unlocked(floor_id) or trail.lifts[index]<index:return nameplate
 var first:=2*floor_id-1
 return nameplate+"   ·   "+_name(trail.circuit[first])+" → "+_name(trail.circuit[first+1])

func _redirect(at:Vector3)->String:
 feedback="warn"
 return t("Next  ·  %s")%hint(at)

func activate(index:int,avatar,write:Callable)->String:
 feedback=""
 if index<=0 or not is_instance_valid(avatar):return ""
 var at:=to_local(avatar.global_position)
 if nearby(at)!=index:return ""
 if index==targets.get("dial",-1):
  feedback="relay"
  if complete():return t("Fold open  ·  Crown ↔ dock")
  var sequence:=PackedStringArray()
  var stop:=maxi(2,trail.power+(trail.power%2))
  for j in range(trail.power,stop+1):sequence.append(_name(trail.circuit[j]))
  return t("Next  ·  %s")%" → ".join(sequence)
 if index>=trail.nodes.size():
  var j:=index-trail.nodes.size()
  if _dig.progress&(1<<j):return _reading(j)
  return _commit(DONE if j==2 else progress|(1<<j),at,write,j)
 var n:=trail.nodes[index]
 if trail.lifts.has(index):
  if trail.lifts[index]>index and not trail.unlocked(n.deck):return _redirect(at)
  _lift(avatar,index)
  return _lift_caption(index)
 if n.kind in ["gate","crown"]:
  _observe=-1
  if not complete():return _redirect(at)
  var outward:bool=n.kind=="gate"
  var to:int=trail.stops.crown if outward else trail.stops.gate
  avatar.stop_maneuvers()
  avatar.velocity=Vector3.ZERO
  avatar.global_position=to_global(point(to)+STEP)
  if not outward:avatar.yaw=0.
  avatar.reset_physics_interpolation()
  feedback="clear"
  return t("At the crown" if outward else "Follow the pier to your ship")
 if _dig:
  var j:int=n.glyph
  _dig.enabled[j]=not _dig.enabled[j]
  _dig.fields[j].visible=_dig.enabled[j]
  _field(at,avatar)
  feedback="relay"
  return t("%s on" if _dig.enabled[j] else "%s off")%_law(j)
 if _ark:
  _observe=-1
  if n.glyph==1:
   if not _ark.live(n.deck):return _redirect(at)
   _ark.biology.call_to_perch(n.deck)
   feedback="relay"
   return t("Watch just above the perch")
  if _ark.live(n.deck):
   _observe=_ark.tier[n.deck].nest
   feedback="relay"
   return t("The lights lead to %s")%_name(_observe)
  var bits:int=progress|(1<<n.deck)
  return _commit(DONE if bits==(1<<trail.decks)-1 else bits,at,write)
 if trail.connected(index):return t("Linked")
 if trail.circuit[trail.power]!=index:return _redirect(at)
 return _commit(DONE if progress+1==trail.circuit.size() else progress+1,at,write)

func _commit(code:int,at:Vector3,write:Callable,scan:=-1)->String:
 # Never light a socket, bloom or core before the ledger has accepted it.
 _saving=true
 var ok:bool=_readable and write.is_valid() and write.call(code)==true
 _saving=false
 if not ok:
  feedback="warn"
  return t("Save failed. Try again here.")
 _sync(code)
 feedback="clear" if complete() else "relay"
 if complete():return t("Fold open  ·  Crown ↔ dock")
 if _dig:return _reading(scan)
 if _ark:return t("The coral is feeding  ·  The nursery stirs" if _ark.reef else "Sunlight returns  ·  The orchard blooms")
 return t("Linked  ·  %s")%hint(at)

func _lift(avatar,index:int)->void:
 _observe=-1
 _departure=index
 _arrival=trail.lifts[index]
 _elapsed=0.
 riding=true
 feedback="lift"
 trail.plate.position=point(index)
 trail.plate.show()
 avatar.stop_maneuvers()
 avatar.velocity=Vector3.ZERO
 avatar.stationary=true
 avatar.global_position=to_global(point(index)+STEP)
 avatar.reset_physics_interpolation()

func _release(avatar)->void:
 riding=false
 trail.plate.hide()
 avatar.stationary=false
 avatar.require_neutral=true

func cancel(avatar)->void:
 _observe=-1
 if riding:
  if to_local(avatar.global_position).distance_squared_to(trail.plate.position)<5.5:
   avatar.global_position=to_global(point(_departure)+STEP)
   avatar.reset_physics_interpolation()
  _release(avatar)
 if _dig:
  avatar.field_gravity=1.
  avatar.field_current=Vector3.ZERO
  _dig.leave()

func _ride(dt:float,avatar)->void:
 # An external return to the ship must never be undone on the next tick.
 if to_local(avatar.global_position).distance_squared_to(trail.plate.position)>=5.5:
  _release(avatar)
  return
 _elapsed=minf(_elapsed+dt,RIDE_TIME)
 var phase:=smoothstep(0.,RIDE_TIME,_elapsed)
 trail.plate.position=point(_departure).lerp(point(_arrival),phase)
 avatar.stationary=true
 avatar.global_position=trail.plate.global_position+STEP
 if _elapsed>=RIDE_TIME:_release(avatar)

func _field(at:Vector3,avatar)->void:
 var j:=_dig.inside(at)
 _dig.bounds_id=j
 avatar.field_gravity=.42 if j>=0 and _dig.laws[j]==0 else 1.
 avatar.field_current=global_basis*Dig.Z if j>=0 and _dig.laws[j]==1 else Vector3.ZERO

func tick(dt:float,avatar)->void:
 if riding:_ride(dt,avatar)
 var at:=to_local(avatar.global_position)
 if outside(at):return
 if _ark:
  if _observe>=0 and at.distance_squared_to(point(_observe))<5.5:_observe=-1
  _ark.habitat_tick(dt,avatar.global_position)
 elif _dig:
  # Same bounded, optional fields as ClusterFields. The ordinary tick also
  # reads home scanner records, which do not belong to an Atlas landing.
  _field(at,avatar)
  _dig.clock=fmod(_dig.clock+dt,TAU*10.)
  for j in 2:
   if _dig.laws[j]==0:_dig.fields[j].rotation.y=_dig.clock*.5
   else:_dig.fields[j].position.y=.06+.05*cos(_dig.clock*3.)
  _dig.relic.position.y=.12*sin(_dig.clock*2.)
 else:trail.advance(dt)
 _guide.visible=not riding
 if not riding:
  next_goal(at)
  _guide.advance(dt,at)
