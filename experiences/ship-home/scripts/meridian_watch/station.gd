# SPDX-License-Identifier: GPL-3.0-or-later
extends "dial.gd"
const Owner=preload("../supper/receipt.gd")
const Save=preload("../yard_work/desk.gd")
const SUBJECT:="meridian/regulator"
var _writing:=-1

func follow(h,drive:float)->void:
 super.follow(h,drive)
 var note:Dictionary=h.flight.avionics.world.record.escapement
 if _writing>=0 and note.get("armed",-1)==_writing and Probe.complete(note):
  # The spring and the forecast are already durable. Keep the finished
  # trace on the very next tick too, even if the pilot just watches it.
  _writing=-1
  if Owner.owner(h) and h.store.writable:
   if not Save.save_campaign(h):h.notify(h.store.error)
   elif not h.flight.avionics.world.record.watch_reel.is_empty():
    h.notify(preload("lettering.gd").t("mailbox"))
 _writing=int(note.armed) if Probe.running(note) else -1

func _present(h,stamp:Dictionary)->bool:
 if not is_inside_tree() or not is_visible_in_tree() or not is_instance_valid(h) or not Owner.owner(h):return false
 if h.profile!=stamp.profile or h.store.pilot.get_instance_id()!=stamp.actor:return false
 var room=h.fold_space
 return h.outside and room and room.watch==self and room.active==0 and not room.turning \
  and h.passage_site()==Words.port() and room.at(h.walker.global_position)==room.regulator \
  and h.store.pilot.world==h.flight.avionics.world

func _can_wait(h)->bool:
 return not h.region_session.link.linked and not h.region_session.link.admitted \
  and h.crew.group=="" and not h.crew.net.linked and h.store.writable \
  and not Sight.Line.travelling(h.flight.avionics.world.passage)

func _until(w)->int:
 var note:Dictionary=w.record.escapement
 if not Probe.running(note) or note.in_ms!=0:return 0
 return maxi(0,floori(Sight.next(note.armed).enter*.001-w.now-w.fraction-3.))

func examine(h)->void:
 if h.speech.visible or not Owner.owner(h) or not h.walker.is_on_floor():return
 var stamp:={"profile":h.profile,"actor":h.store.pilot.get_instance_id()}
 if not _present(h,stamp):return
 h.walker.acknowledge(get_node("Face").global_position)
 _show(h,stamp)

func _choice(k:String)->Dictionary:return {"id":k,"title":Words.t(k)}

func _show(h,stamp:Dictionary,state:="")->void:
 if not _present(h,stamp):return
 var w=h.flight.avionics.world
 var note:Dictionary=w.record.escapement
 var lines:=[]
 var choices:=[]
 var field=h.fold_space
 var reading:=Probe.complete(note)
 stamp.armed=note.get("armed",-1)
 if state=="error":
  lines=[Words.t("error")]
 elif reading:
  if state=="compare":
   var reel:Dictionary=w.record.watch_reel
   lines=[Words.find_ors(w) if reel.is_empty() else Words.t("reel")%reel.lead_ms]
  else:
   lines=[Words.t("hit" if note.prediction==Probe.PASS else "miss"),Words.t("measure")%Words.duration(note)]
   choices=[_choice("compare"),_choice("look")]
 elif Probe.running(note):
  var ahead:=_until(w)
  if state=="spring":lines=[Words.t("start")]
  elif note.out_ms>0:lines=[Words.t("clear")]
  elif note.in_ms>0:lines=[Words.t("live")]
  else:lines=[Words.t("running")%maxi(1,ceili(Sight.next(note.armed).enter*.001-w.now-w.fraction))]
  if ahead>0 and _can_wait(h):choices.append(_choice("wait"))
  choices.append(_choice("leave"))
 elif not field.chambers[0].joined or field.travel>0.:
  lines=[Words.t("off")]
 else:
  lines=[Words.t("plain" if note.is_empty() else "returning"),Words.t("glass")]
  choices=[_choice("first"),_choice("last")]
 var opts:={"alive":_present.bind(h,stamp),"done":_answer.bind(h,stamp),
  "height":0.,"range":3.6,"blocked":true,"shop_front":global_basis.z}
 if not choices.is_empty():opts.choices=choices
 h.speech.begin(SUBJECT,Words.t("name"),lines,get_node("Face"),opts)

func _answer(key:String,h,stamp:Dictionary)->void:
 if key=="" or not _present(h,stamp):return
 var w=h.flight.avionics.world
 var prior:Dictionary=w.record.escapement
 if stamp.armed!=prior.get("armed",-1):return
 match key:
  "first","last":
   var field=h.fold_space
   if field.travel>0. or not field.chambers[0].joined or not (prior.is_empty() or prior.lost):return
   var note:=Probe.arm(w.now,Probe.PASS if key=="first" else Probe.QUIET)
   if note.is_empty() or not h.store.writable:_show(h,stamp,"error");return
   w.record.escapement=note
   if not Save.save_campaign(h):
    w.record.escapement=prior
    _show(h,stamp,"error")
    return
   bell.sound("clutch")
   _show(h,stamp,"spring")
  "wait":
   if not _can_wait(h):return
   var seconds:=_until(w)
   if seconds<=0:return
   var before:Dictionary=w.snapshot().duplicate(true)
   w.advance(seconds,h.flight.avionics.sector)
   if not Save.save_campaign(h):
    w.restore(before)
    _show(h,stamp,"error")
    return
   h.flight.avionics.orbit_time=w.now+w.fraction
  "compare":
   if Probe.complete(prior):_show(h,stamp,"compare")
  "leave":
   if Probe.running(prior):h.notify(Words.t("armed"))
