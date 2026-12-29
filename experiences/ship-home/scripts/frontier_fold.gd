# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local observation only. The shore owns landing, transforms, HUD, save
## transactions, ship admission and the avatar, including its sole shadow.
const Language=preload("game_language.gd")
const Circuit=preload("folds/circuit.gd")
const Deck=preload("folds/deck.gd")
const ArrayRig=preload("folds/instruments.gd")
const SignalField=preload("folds/disturbance.gd")
const Sound=preload("folds/resonance.gd")
const DONE:=63
var trail:=Circuit.new()
var targets:Dictionary[String,int]={}
var spawn:=Circuit.START+Vector3.UP*.1
var gate:=Circuit.GATE
var yaw:=PI-.06
var riding:=false
var feedback:=""
var progress:=0
var rig:=ArrayRig.new()
var field:=SignalField.new()
var tones:=Sound.new()
var _age:=0.
var _writing:=false

static func t(source:String)->String:
 return Language.t(source,"frontier-fold")

static func valid(entry:Dictionary,saved:int)->bool:
 if entry.get("kind","") not in ["tear","knot"]:return false
 var identity=entry.get("key")
 if not identity is String or identity.is_empty():return false
 if saved==DONE or saved==0:return true
 if saved<0 or saved>15:return false
 var total:=Circuit.detents(identity)
 return (saved&3)<=total.x and (saved>>2)<=total.y

func build(entry:Dictionary,floor_layer:int,saved:int)->void:
 if not targets.is_empty() or not valid(entry,saved):return
 trail.generate(entry)
 trail.frame=self
 for id:String in ["a","b","focus"]:targets[id]=trail.stops[id]
 progress=saved
 Deck.new().build(self,trail,floor_layer)
 field.build(self,trail)
 rig.build(self,trail)
 tones.build(self,trail)
 _show(true)

func title()->String:
 return t("Spatial rift") if trail.torn else t("Fluctuation")

func complete()->bool:return progress==DONE

func outside(at:Vector3)->bool:
 return not at.is_finite() or at.y< -1.12 or at.y>20. or at.length_squared()>82.*82.

func _steps()->Vector2i:
 return trail.limits if complete() else Vector2i(progress&3,(progress>>2)&3)

func _locked()->Vector2i:
 var n:=_steps()
 return Vector2i(int(n.x==trail.limits.x),int(n.y==trail.limits.y))

func _goal(at:Vector3)->int:
 return trail.goal(at,_locked(),complete())

func point(index:int)->Vector3:
 if index<0 or index>=trail.nodes.size():return Vector3.INF
 return trail.nodes[index].p

func nearby(at:Vector3)->int:
 if not at.is_finite() or absf(at.y)>1.32:return -1
 for index:int in targets.values():
  var d:=at-point(index)
  if d.x*d.x+d.z*d.z<=trail.nodes[index].r**2:return index
 return -1

func next_goal(at:Vector3)->Vector3:
 if targets.is_empty() or not at.is_finite():return gate
 return trail.waypoint(at,_goal(at))

func status()->String:
 if complete():return t("Observation complete")
 var ready:=_locked()
 if ready==Vector2i.ONE:return _final_action()
 return (t("Mirrors · %d/2") if trail.torn else t("Resonators · %d/2"))%(ready.x+ready.y)

func _final_action()->String:
 return t("Focus the beams") if trail.torn else t("Combine the tones")

func _turn(side:int)->String:
 var arm:="A" if side==0 else "B"
 var n:=_steps()
 if n[side]==trail.limits[side]:
  return t("Mirror %s aligned")%arm if trail.torn else t("Resonator %s tuned")%arm
 return (t("Turn mirror %s · %d/%d") if trail.torn else t("Tune resonator %s · %d/%d"))%[arm,n[side],trail.limits[side]]

func caption(index:int)->String:
 if targets.is_empty():return ""
 if index==trail.focus:
  if complete():return t("Observation complete")
  if _locked()==Vector2i.ONE:return _final_action()
  return t("Check alignment") if trail.torn else t("Check resonance")
 var side:=trail.arm(index)
 return "" if side<0 else _turn(side)

func hint(at:Vector3)->String:
 if targets.is_empty() or complete():return t("Return to ship")
 return caption(_goal(at))

func activate(index:int,avatar,write:Callable)->String:
 feedback=""
 if _writing or targets.is_empty() or index<0:return ""
 if not is_instance_valid(avatar) or not avatar is Node3D:return ""
 if nearby(to_local(avatar.global_position))!=index:return ""
 if complete():return t("Observation complete")
 var side:=trail.arm(index)
 var next:=DONE
 if side>=0:
  if _locked()[side]:return _turn(side)
  next=progress+(1<<(side*2))
 elif _locked()!=Vector2i.ONE:
  feedback="warn"
  return t("Align both mirrors first") if trail.torn else t("Tune both resonators first")
 _writing=true
 var receipt=write.call(next) if write.is_valid() else false
 var accepted:=receipt is bool and bool(receipt)
 _writing=false
 if not accepted:
  feedback="warn"
  return t("Could not save · Try again")
 progress=next
 _show(false)
 tones.strike(side,_steps(),trail.limits)
 feedback="clear" if complete() else "relay"
 if complete():return t("Observation complete")
 if _locked()==Vector2i.ONE:return _final_action()
 return _turn(side)

func _show(immediate:bool)->void:
 var n:=_steps()
 rig.configure(n,complete(),immediate)
 field.configure(n,complete(),immediate)

func tick(dt:float,_avatar)->void:
 if targets.is_empty() or dt<=0. or not is_finite(dt):return
 _age+=dt
 rig.tick(dt,_age)
 field.tick(dt,_age)

func _notification(what:int)->void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
  tones.stop()

func cancel(_avatar)->void:
 feedback=""
 if targets.is_empty():return
 tones.stop()
 _show(true)
