# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One lift on the existing passenger pier. The saved clearance count
## survives leaving, switching a profile and a failed final handover.
const Logbook=preload("ledger.gd")
const Gate=preload("gate.gd")
const Room=preload("watch.gd")
const Pilotage=preload("pilotage.gd")
const Desk=preload("dispatch.gd")
const LIFT:="sky_lift"
const LABELS:={"sky_lift":"Lift to the shipyard","sky_signal":"Signal desk","sky_officer":"Harbourmaster",
 "sky_map":"Island relief map","sky_door":"Back to the apron"}
var room:Room
var flight:=Pilotage.new()
var assisted:=false
var detail:=false
var error:=""
var close_timer:=0.
var mark_timer:=0.
var mark_lane:=-1
var _tail
var _outside:=""
var _port:=-1
var _yard
var _last_cursor:=-1

static func t(key:String)->String:return Logbook.t(key)
static func label(key:String)->String:return t(LABELS.get(key,"Shipyard"))
func inside()->bool:return is_instance_valid(room) and not room.is_queued_for_deletion()
func book(v)->Logbook:return v.ship.store.frontier.berths

func attach(v)->void:
 book(v).terminal.arrived(v.ship.store.frontier,v.id)
 if v.entry.kind!="station":return
 _yard=v.shore.child.get_node_or_null("Keel")
 if not _yard:return
 _port=v.id
 Gate.install(v.shore,Room.Port.distant_style(v.entry))
 if v.ship.store.tracked_job==Logbook.key(v.id) or tracked_return(v):guide(v)

func tracked_return(v)->bool:
 return v.ship.store.tracked_job==Logbook.Terminal.key(v.id) and book(v).terminal.phase(v.id)==Logbook.Terminal.FITTED

func terminal_rows(v,rows:Array,where:String)->void:
 Desk.Branch.island(v,rows,where)

func ready(v)->bool:
 return _port==v.id and _port>=0 and is_instance_valid(_yard) and not inside() and not v.room and not v.garden.room and not v.hydro.inside()

func guide(v)->void:
 if inside():v.guide=next(v)
 elif ready(v):v.guide=LIFT

func next(v)->String:
 if tracked_return(v):return "sky_map"
 if book(v).incoming(v.id)>=0:return "sky_signal"
 return "sky_door" if book(v).line(v.id)>=0 else "sky_officer"

func goal(v)->String:
 if not inside():return LIFT
 return v.guide if Room.SPOTS.has(v.guide) else next(v)

func on_plate(v,at:Vector3)->bool:
 return ready(v) and at.distance_squared_to(Gate.CENTRE)<Gate.REACH*Gate.REACH

func location(key:String)->Vector3:
 return Gate.CENTRE if key==LIFT or not inside() else room.point(key)

func nearby(v)->String:return room.nearby(v) if inside() else ""

func _prepare(v)->void:
 var orders:=book(v)
 var stop:=orders.incoming(v.id)
 var active:=orders.line(v.id)
 var plan:Dictionary=_yard.get_script().layout(v.entry,Room.Port.distant_style(v.entry))
 flight.prepare(v.id,stop if stop>=0 else active,orders.lit(v.id),int(plan.hand),stop<0 and active>=0)
 mark_lane=-1;mark_timer=0.;_last_cursor=-1
 error="";assisted=false;detail=false

func enter(v)->void:
 if not ready(v) or v.nearby()!=LIFT:return
 if not v.ship.store.frontier.available(v.ship):
  v.notify(v.t("Solo flight required"));return
 var watch:=Room.new()
 if not watch.prepare():
  watch.free();v.notify(v.t("Check the current assignment"));return
 _finish_audio()
 _outside=v.guide if v.guide!=LIFT else ""
 v.close_menu();v.abort_contacts()
 _prepare(v)
 room=watch
 v.shore.add_child(watch)
 watch.mount(v,_yard,flight)
 v.guide=next(v)
 if v.guide=="sky_door":v.guide="sky_signal"
 v.notify(label(v.guide))

func shut(v)->void:
 if not inside():return
 room.release(v)
 assisted=false;detail=false;error="";mark_timer=0.;mark_lane=-1
 _last_cursor=-1

func abort(v)->void:
 if not inside():return
 assisted=false
 if flight.moving() and flight.hold(true):
  # Focus loss may happen while a finger is on Hold. Preserve selection,
  # camera and confirmation, but show the action that can now be taken.
  if v.contact=="sky_signal" and not v.confirm:
   for row:Array in v.menu:
    if row[0]=="sky_hold":row[1]=t("Resume approach")

func _finish_audio()->void:
 if is_instance_valid(_tail):
  _tail.drop();_tail.queue_free()
 _tail=null;close_timer=0.

func fade(dt:float)->void:
 if close_timer<=0.:return
 close_timer-=dt
 if close_timer<=0.:_finish_audio()

func drop(v,soft:=false)->void:
 _finish_audio()
 if not inside():return
 _tail=room.drop(v,soft)
 if _tail:close_timer=.44
 room=null;flight=Pilotage.new()
 v.guide=_outside
 _outside=""
 assisted=false;detail=false;error="";mark_timer=0.;mark_lane=-1

func release(v)->void:
 drop(v)
 _port=-1;_yard=null

func leave(v)->void:
 if not inside() or nearby(v)!="sky_door":return
 v.close_menu();drop(v,true)
 var delta:Vector3=Gate.CENTRE-v.shore.spawn
 v.Exchange.place(v,Gate.CENTRE+Vector3.UP*.04,atan2(delta.x,delta.z))

func use(v,key:String)->void:
 if key==LIFT:enter(v);return
 if not inside() or nearby(v)!=key:return
 if key=="sky_door":leave(v);return
 if not Room.SPOTS.has(key):return
 error="";detail=false;_last_cursor=-1
 if key=="sky_map":room.song.touch("chart")
 Desk.open(v,self,key)

func routes(v,rows:Array)->void:
 if not ready(v) or rows.size()>=8:return
 rows.insert(mini(2,rows.size()),["sky_show",label(LIFT),v.id,LIFT])

func options(v)->void:
 var rows:=[]
 for spot:String in ["sky_officer","sky_map","sky_signal","sky_door"]:
  rows.append(["sky_show",label(spot),v.id,spot])
 rows.append_array([["recover",v.t("Back to pad")],["leave",v.t("Return to helm")],["close",v.t("Back")]])
 v.open_menu(rows,"",false)
 v.panel.reset()

func refresh(v)->void:
 if v.contact=="sky_signal" and not v.confirm:Desk.signal_view(v,self)

func tick(v,dt:float)->void:
 if not room.contains(v):
  v.reset_position();v.notify(v.t("Back on the landing pad"));return
 if v.contact!="" and nearby(v)!=v.contact:v.close_menu()
 flight.advance(dt)
 var refresh_mark:=false
 for cue:String in flight.events:
  if cue in ["mark","berth"]:refresh_mark=true
  elif cue=="light":room.song.touch(cue,Pilotage.CALLS[flight.sequence][flight.step-1])
  else:room.song.touch(cue)
 flight.events.clear()
 if mark_timer>0.:
  mark_timer=maxf(0.,mark_timer-dt)
  if mark_timer==0.:mark_lane=-1;error=""
 if refresh_mark:
  detail=false
  if assisted and flight.phase==Pilotage.WAIT and v.contact=="sky_signal" and not v.confirm:
   if Desk.clear_leg(v,self,flight.wanted()):refresh_mark=false
  if flight.phase==Pilotage.BERTH:assisted=false
  if refresh_mark:refresh(v)
  if v.contact=="":v.guide="sky_signal"
 if v.contact=="sky_signal" and _last_cursor!=v.cursor and v.cursor>=0 and v.cursor<v.menu.size():
  _last_cursor=v.cursor
  var row:Array=v.menu[v.cursor]
  if row[0]=="sky_light":room.song.touch("select",row[4])
 room.tick(v,flight,dt)

