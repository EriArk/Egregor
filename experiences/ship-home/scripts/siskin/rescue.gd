# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local projections only. The incident owns progress and passenger custody.
const G=preload("../drift_generator.gd")
const L=preload("../game_language.gd")
const Fixtures=preload("fixtures.gd")
const CELLS:=[Vector3i(0,0,-2),Vector3i(-1,0,-1),Vector3i(1,0,-1),Vector3i(0,1,-2),Vector3i(1,1,-2)]
const TITLES:=["Burnt module","Breaker","Reserve battery","Recorder","Rescue pod","Rescue radio"]
const CUES:=["Inspect damage","Isolate circuit","Hold Mender on jumper","Play recording","Take both aboard","Call rescuers"]
const GOALS:=["Inspect the melted module","Cut power at the switchboard","Bridge the battery with Mender","Listen to the recorder","Pod to board · Radio for rescue"]
const SYMBOLS:=["scan","work","work","radio","user","radio"]
const FULL:="Need two seats · Use radio on right"
var rig:Fixtures
var warning:=""
var direction:=""
var alternate:=Vector3.INF

static func t(line:String) -> String:
 return L.t(line,"siskin-rescue")

static func point(slot:int) -> Vector3:
 return G.ENTRY+Vector3(CELLS[mini(slot,4)])*G.STEP+Vector3(2.4 if slot==5 else 0.,0,-4.22)

static func in_range(e,centre:Vector3) -> bool:
 for slot in TITLES.size():
  var pos:Vector3=e.home.flight.to_global(centre+point(slot))
  if pos.distance_to(e.HATCH)>e.LIMIT:return false
 return true

func mount(field) -> void:
 var f=field.home.flight
 rig=Fixtures.new();field.add_child(rig)
 rig.transform=Transform3D(f.global_basis,f.to_global(field.centre))
 var targets:Array=field.detail.targets
 for slot in TITLES.size():
  var index:=mini(slot,4)
  var task:={"siskin":true,"slot":slot,"step":index,"tender":slot==5,
   "at":rig.to_global(point(slot)),"radius":0.,"title":t(TITLES[slot]),
   "symbol":SYMBOLS[slot],"cue":t(CUES[slot]),"family":"rescue" if index==4 else "override"}
  if slot==2:task.id="siskin-jumper"
  targets.append(task)
  rig.install(field.home.art,point(slot),slot,task.title)

func blocked(field) -> String:
 var h=field.home
 var f=h.flight
 var a=f.avionics
 var w=a.world
 if h.crew.bridge.guest or f.remote_helm:return t("Return to your own airlock")
 if not h.store.writable:return t("Saving unavailable · Reel in")
 if f.autopilot.active() or a.cruise or a.charge>0 or a.transit>0:return t("Disengage autopilot and cruise")
 if f.velocity.length()>1.:return t("Brake to a stop first")
 if a.sector!=0 or not w.siskin.stranded() or not w.siskin.known() or not w.siskin.boarding \
  or not is_instance_valid(field.model) or not field.model.is_visible_in_tree() \
  or a.bodies.get(w.R.SISKIN)!=field.model or not a.position_of(w.R.SISKIN).is_equal_approx(field.centre) \
  or not field.model.global_transform.is_equal_approx(rig.global_transform):
  return t("Contact lost · Reel in")
 return ""

func update(field,cell:Vector3i) -> void:
 var e=field.home.eva
 var a=field.home.flight.avionics
 var w=a.world
 var route=field.detail
 var book:Dictionary=w.siskin.book
 var index:int=int(book.get("step",0))
 var crew:String=book.get("crew","")
 route.step={};route.guide=Vector3.INF;alternate=Vector3.INF;direction=""
 warning=blocked(field)
 if warning!="":
  route.hint=warning
  return
 if route.last_done!=index:
  route.last_done=index
  field.model.track(a.range_to(w.R.SISKIN),true,index)
 rig.sync(index,crew!="",int(book.get("recorder",0))>0,e.clock)
 if index>=CELLS.size() or (index==4 and crew!=""):
  route.hint=t("Take both to Lantern Station") if crew=="aboard" else t("Rescue to Lantern Station · Reel in")
  return
 var targets:Array=route.targets
 var slot:=index
 if index<2 and cell==CELLS[2]:warning=t("Live circuit · Isolate before repair")
 if index==4 and w.seat_limit-w.passengers()<2:
  slot=5
  warning=t(FULL)
 route.hint=warning if warning!="" else t(GOALS[index])
 route.step=targets[slot]
 route.guide=route.step.at
 route.guide_to(field,cell,CELLS[index])
 if not field.zone.plan.rooms.has(cell):
  direction=t("Entry")
  if e.at.distance_to(field.exit_point)<2.5:route.guide=rig.to_global(G.ENTRY)
 elif cell!=CELLS[index]:
  # Aim just through the next opening, even when coming from a far corner.
  var start:=G.ENTRY+Vector3(cell)*G.STEP
  var next:=rig.to_local(route.guide)
  if absf(next.y-start.y)>1.:direction=t("Up" if next.y>start.y else "Down")
  route.guide=rig.to_global(start.lerp(next,.53))
 if cell==CELLS[4] and slot==4:alternate=targets[5].at
 rig.highlight(slot,alternate.is_finite(),e.clock)

# A console has one face. Check the suit AND the camera so the shoulder
# view cannot operate a switch through a bulkhead or from behind the panel.
func visible_from(e,action:Dictionary) -> bool:
 var p:Vector3=action.at
 var offset:Vector3=p-e.at
 if offset.dot(rig.global_basis.z)>-.12 or offset.length()>e.APPROACH:return false
 if -e.camera.global_basis.z.dot(offset.normalized())<.6:return false
 if not e.camera.is_position_in_frustum(p):return false
 return e.ray(e.at,p).is_empty() and e.ray(e.camera.global_position,p).is_empty()

func offer(e,list:Array) -> void:
 var route=e.field.detail
 if route.step.is_empty():return
 if route.step.tender:
  # With no seats the pod has no action. Do not switch a press aimed
  # at that pod to the radio just because both are within arm's reach.
  var lens:Camera3D=e.camera
  var pod:Vector3=route.targets[4].at
  var forward:Vector3=-lens.global_basis.z
  if forward.dot(lens.global_position.direction_to(pod))>=forward.dot(lens.global_position.direction_to(route.step.at)):return
  if visible_from(e,route.step):list.append(route.step)
  return
 for action:Dictionary in route.targets:
  if action.step==route.step.step and visible_from(e,action):list.append(action)

func clear_beam(e,origin:Vector3) -> bool:
 var p:Vector3=e.task.at
 return (origin-p).dot(rig.global_basis.z)>0. and e.ray(origin,p).is_empty()

func complete(e,action:Dictionary) -> void:
 var home=e.home
 var field=e.field
 var w=home.flight.avionics.world
 var slot:int=action.get("slot",-1)
 if e.phase!=e.Phase.SPACE or home.paused or not e.in_space() or not is_instance_valid(e.suit) or not e.suit.sealed():return
 if slot<0 or slot>=field.detail.targets.size() or not is_same(action,field.detail.targets[slot]) or not is_same(e.task,action):return
 var index:int=action.step
 if int(w.siskin.book.get("step",0))!=index or (index==4 and w.siskin.book.get("crew","")!=""):return
 if e.at.distance_to(e.HATCH)>e.LIMIT or e.at.distance_to(action.at)>e.REACH or not visible_from(e,action):return
 e.message_time=3.
 e.message=blocked(field)
 if e.message!="":return
 if index==2:
  var tool:Node3D=e.equipment.equipped_model()
  if not tool or e.equipment.definition!=e.Mender or e.progress<1. or not e.beam.visible \
   or not clear_beam(e,tool.to_global(Vector3(0,.098,-.242))):
   e.message=t("Aim Mender at the jumper")
   return
 if slot==4 and w.seat_limit-w.passengers()<2:
  e.message=t(FULL)
  return
 var before:Dictionary=w.snapshot()
 if not w.siskin.work(w,index,action.tender):
  e.message=t("Panel locked · Check the circuit")
  return
 # No orbital proof, payment, route change or local repair on this path.
 if not home.computer.save_order():
  w.restore(before);home.store.region_state=before
  e.message=t("Save failed · Try the panel again")
  e.refresh()
  return
 e.speed=Vector3.ZERO
 if index!=2:e.reaching=.62
 e.message_time=5. if index>=2 else 3.
 match index:
  0:e.message=t("Insulation melted · Circuit live")
  1:e.message=t("Breaker open · Safe to bridge")
  2:e.message=t("Backup power · Full repair at yard")
  3:
   preload("../ticket_punch.gd").ring(home)
   e.message=t("Ticket punch clicks. “Left window seat.”")
  4:e.message=t("Crew with rescuers · Medic by the yard") if w.siskin.book.get("crew","")=="service" else t("Both aboard · Medic by Lantern yard")
 e.refresh()
