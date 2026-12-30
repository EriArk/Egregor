# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A captain leaves the second escapement clutched to the outside lenses.
## The experiment survives leaving the chamber or handing over the helm.
## No number of menus, clocks visited or photographs can finish a reading.
const Sight=preload("sightline.gd")
const Line=Sight.Line
const PASS:="during"
const QUIET:="after"
const ENTRIES:=["armed","number","in_ms","out_ms","quiet","checked"]
const MAX_TIME:=2147483647

static func arm(now:int,prediction:String)->Dictionary:
 if prediction not in [PASS,QUIET] or now<0 or now>MAX_TIME-2*Line.LEG:return {}
 var watch:=Sight.next(now)
 return {"armed":now,"prediction":prediction,"number":watch.number,
  "in_ms":0,"out_ms":0,"quiet":0,"checked":now,"lost":false}

static func complete(note:Dictionary)->bool:
 return not note.is_empty() and not note.lost and note.quiet==Sight.CONTROL

static func running(note:Dictionary)->bool:
 return not note.is_empty() and not note.lost and note.quiet<Sight.CONTROL

static func length_ms(note:Dictionary)->int:
 return note.out_ms-note.in_ms if note.get("out_ms",0)>0 else 0

static func _interrupt(note:Dictionary)->void:
 note.lost=true
 note.quiet=0
 note.in_ms=0
 note.out_ms=0

static func tick(note:Dictionary,now:int,ticket:Dictionary)->void:
 if not running(note):return
 if now!=note.checked+1:
  _interrupt(note)
  return
 note.checked=now
 # Riding a boat with an unconfirmed landing keeps its physical deck
 # at the pier. Never read a departure while that hull is immobilised.
 if Line.travelling(ticket) and Line.route(ticket)==Sight.LINE and now>Line.arrival(ticket):
  _interrupt(note)
  return
 if now<note.number*Line.LEG+Line.DWELL:return
 var run:=Sight.service(now)
 if run.number!=note.number or run.riders<1:
  _interrupt(note)
  return
 var before:=Sight.inside(Sight.hull(run,now-1.))
 var present:=Sight.inside(Sight.hull(run,now))
 if note.out_ms>0:
  if before or present:_interrupt(note)
  else:note.quiet+=1
 elif before and not present and note.in_ms>0:
  note.out_ms=Sight.edge(run,now,false)
 elif not before and present and not note.in_ms:
  note.in_ms=Sight.edge(run,now,true)
 elif before!=present or present!=(note.in_ms>0):
  _interrupt(note)

static func valid(note:Variant,now:int)->bool:
 if not note is Dictionary:return false
 if note.is_empty():return true
 if note.size()!=8 or not note.get("lost") is bool or note.get("prediction") not in [PASS,QUIET]:return false
 for key in ENTRIES:
  if not Line.whole(note.get(key)) or note[key]<0 or note[key]>MAX_TIME*1000:return false
 if note.armed>now or note.checked<note.armed or note.checked>now or note.quiet>Sight.CONTROL:return false
 var watch:=Sight.next(int(note.armed))
 if watch.number!=note.number:return false
 if note.lost:
  # Inconclusive readings never grant a window or an empty control.
  return note.quiet==0 and note.in_ms==0 and note.out_ms==0
 var checked:=int(note.checked)
 var open_at:=ceili(watch.enter*.001)
 var shut_at:=ceili(watch.leave*.001)
 if checked!=mini(now,shut_at+Sight.CONTROL):return false
 if checked<open_at:
  if note.in_ms!=0:return false
 elif absi(int(note.in_ms)-int(watch.enter))>2:return false
 if checked<shut_at:return note.out_ms==0 and note.quiet==0
 return absi(int(note.out_ms)-int(watch.leave))<=2 and note.quiet==checked-shut_at

static func restore(saved:Dictionary)->Dictionary:
 if saved.is_empty():return {}
 var note:=saved.duplicate()
 for key in ENTRIES:note[key]=int(saved[key])
 return note
