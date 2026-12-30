# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only deliberate, sighted Pulse shots at the extra adult count. No area
## damage, orphaned calves, loot from a packet or double pantry writes.
const REACH:=18.
const Words=preload("game_language.gd")
var pending:=Vector3.INF
var claim:=""
var caption:=""
var action:=""

func focus(h)->int:
 var land=h.wildlife.ranges
 if not land or land.herd.is_empty():return -1
 var camera:Camera3D=h.walker.camera
 var ray:=camera.get_camera_transform()
 var best:=-1
 var error:=INF
 for i in land.herd.size():
  var a=land.herd[i]
  if not a.visible:continue
  var pos:Vector3=a.get_meta("aim").global_position
  var delta:=pos-ray.origin
  var z:float=-delta.dot(ray.basis.z)
  if z<=0. or h.walker.global_position.distance_to(pos)>REACH:continue
  var offset:=delta.cross(ray.basis.z).length()
  if offset>clampf(z*(.048 if h.prompts.gamepad else .032),.28,.58) or offset>=error:continue
  if not h.kit.obstruction(ray.origin,pos).is_empty():continue
  if not h.kit.obstruction(h.walker.global_position+Vector3.UP*.95+camera.global_basis.x*.25,pos).is_empty():continue
  best=i;error=offset
 return best

func reason(h,i:int)->String:
 var land=h.wildlife.ranges
 if not land.herd[i].get_meta("adult"):return "Young · protected"
 var m=land.model
 if i!=1:return "Hold fire. It guards the herd."
 if m.hunt.stock<m.hunt.FULL:return "Let the herd graze and recover."
 if not h.kit.known(land.herd[i].genes.key) and not h.kit.known("herd-trail"):return "Scan animal or herd tracks"
 var w=h.flight.avionics.world
 if w.life.pantry.get("game",0)>=w.life.CAP:return "Galley full"
 if w.PORTS.has(land.contact) and w.life.town(land.contact).herd<3:return "The local herd’s too small to hunt."
 if not h.store.writable:return "Cannot save hunt"
 var work=h.region_session.shore.work
 if work.reserved.has(work.GAME):return "You’ll have to wait a bit to hunt."
 return ""

func cue(h)->void:
 action="";caption=""
 var i:=focus(h)
 if i<0:return
 caption=Words.t(reason(h,i),"field-day")
 if caption:return
 if not h.walker.field_aiming:
  action="field_aim";caption=Words.t("Aim at adult","field-day")
 elif h.kit.pulses>0 and h.kit.recharge<=0.:
  action="tool_primary";caption=Words.t("Hunt · Wild steak","field-day")

func shoot(h)->Vector3:
 if not h.walker.field_aiming or h.kit.slot!=3:return Vector3.INF
 var i:=focus(h)
 if i<0:return Vector3.INF
 var problem:=reason(h,i)
 if problem:
  h.notify(Words.t(problem,"field-day"))
  return Vector3.INF
 var land=h.wildlife.ranges
 var work=h.region_session.shore.work
 var pos:Vector3=land.herd[i].get_meta("aim").global_position
 if work.kind:return Vector3.INF
 claim=land.model.key;pending=pos
 if work.request(work.GAME):collect(h)
 return pos

func collect(h)->void:
 var work=h.region_session.shore.work
 var land=h.wildlife.ranges
 var at:=pending
 pending=Vector3.INF
 if not land or land.model.key!=claim or not at.is_finite() or not work.confirm(work.GAME):return
 var m=land.model
 var w=h.flight.avionics.world
 var life=w.life
 if not h.store.writable or life.pantry.get("game",0)>=life.CAP or m.source<0:return
 if w.PORTS.has(land.contact) and life.town(land.contact).herd<3:return
 if h.walker.global_position.distance_to(at)>REACH+3. or land.to_global(m.along(m.travelled)).distance_to(at)>7. or m.hunt.stock!=m.hunt.FULL:
  h.notify(Words.t("Herd moved on","field-day"))
  return
 var before:Dictionary=life.snapshot()
 var flight:float=m.flight
 if not m.hunt.harvest(m):return
 life.pantry.game=life.pantry.get("game",0)+1
 if w.PORTS.has(land.contact):life.harvest(land.contact,true,6)
 if not h.store.save(h.rows):
  m.hunt.stock=m.hunt.FULL;m.flight=flight;life.restore(before)
  h.notify(Words.t("Could not save hunt","field-day"))
  return
 work.finish(work.GAME)
 h.finds.add("game","bag","Wild meat","Galley  /  Pantry","Salt the wild steak in the galley and sear it on both sides.")
 h.crew.bridge.field.record(h.crew.bridge.field.TRACK)
 h.notify(Words.t("Wild game +1 · Ship galley","field-meals"))

# Only the local winner writes food. The island leader mirrors the newly
# closed reservation once, checking the shooter's last shared shore pose.
func mirror(h,id:String)->void:
 var shore=h.region_session.shore
 var land=h.wildlife.ranges
 if shore.me!=shore.lead or shore.me==id or not land or not land.initialized:return
 var m=land.model
 var at:Vector3=shore.point(id)
 if m.source>=0 and at.is_finite() and land.to_local(at).distance_to(m.along(m.travelled))<REACH+7.:
  m.hunt.harvest(m)
