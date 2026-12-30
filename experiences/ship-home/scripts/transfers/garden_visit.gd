# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The lift leads to the real position of the glazed roof above this port.
## The rest of the quay remains visible through the windows. Only a pilot's
## own invitation brings a specialist to the check-in table.
const Hall:=preload("../departure_hall/hall.gd")
const Rider:=preload("../riders/guest.gd")
const Ledger:=preload("manifest.gd")
const TOUR:=8.
var room:Hall
var visitor:Rider
var target:=-1
var touring:=false
var clock:=0.
var dome:Node3D
var exterior:=false

static func t(key:String)->String:return Ledger.garden(key)

static func waiting(v)->int:
 var record=v.ship.store.frontier.passengers
 if record.express() and not record.arrived and record.origin==v.id:return record.target
 return -1

func offer(v,rows:Array)->void:
 var id:=waiting(v)
 var up:=["garden_enter",t("Lift to the garden")]
 if id>=0:
  up[1]+="  ·  "+Ledger.person(id)
  rows.push_front(up)
 else:rows.append(up)

func enter(v)->void:
 if room or v.room or v.entry.kind!="station" or v.nearby()!="desk" or v.contact!="desk":return
 v.close_menu()
 dome=v.shore.child.get_node_or_null("SkyGarden")
 if dome:
  exterior=dome.visible
  dome.hide()
 room=Hall.new()
 v.shore.add_child(room)
 room.position=Hall.OFFSET
 room.build(v.entry,v.Shore.FLOOR,v.ship.art)
 target=waiting(v)
 if target>=0:
  visitor=Rider.new()
  room.add_child(visitor)
  visitor.transform=room.guest
  visitor.build(Ledger.identity(target),Ledger.role(v.ship.store.frontier,target),false)
 v.Shore.layer(room)
 v.guide="garden"
 v.Exchange.place(v,room.position+room.spawn,room.yaw)
 v.ship.sound.cue("lift",-8.,1.06)

func drop(v)->void:
 if not room:return
 resume(v)
 if dome:dome.visible=exterior
 dome=null
 room.hide();room.queue_free();room=null
 visitor=null;target=-1
 v.guide="";v.lift_time=0.

func leave(v)->void:
 if not room or v.nearby()!="lift":return
 v.close_menu()
 drop(v)
 var p:=Vector3(v.shore.desk.x-1.85,.08,v.shore.desk.z)
 var heading:Vector3=p-v.shore.gate
 v.guide="ship"
 v.Exchange.place(v,p,atan2(heading.x,heading.z))
 v.ship.sound.cue("lift",-8.,.94)

func at_desk(v)->bool:
 if not room or touring or room.is_queued_for_deletion():return false
 var p:Vector3=v.local()-room.position
 return p.distance_to(room.desk)<2.43 or (visitor!=null and p.distance_to(room.guest.origin)<2.43)

func nearby(v)->String:
 if not room or touring:return ""
 if (v.local()-room.position).distance_to(room.gate)<2.06:return "lift"
 return "garden" if at_desk(v) else ""

func location(p:Vector3,key:String)->Vector3:
 return room.position+room.turn(p-room.position,key=="lift")

func tick(v,dt:float,feet:Vector3)->bool:
 var p:=feet-room.position
 if room.outside(p):return false
 room.tick(dt,p)
 if visitor:visitor.tick(dt,v.contact=="garden",false)
 if touring:
  clock+=dt
  if clock>=TOUR:resume(v)
  else:v.shore.lens.global_transform=room.global_transform*room.lookout(clock/TOUR)
 return true

func options(v)->void:
 var book=v.ship.store.frontier
 v.open_menu([["garden_find",t("Meet the passenger") if visitor else t("Departure garden")],
  ["garden_exit",book.t("Show the way to the lift")],["garden_view",t("View the harbour")],
  ["recover",book.t("Back to pad")],["leave",book.t("Return to helm")],["close",book.t("Back")]])

func lens(v,frame:Transform3D,fov:float)->void:
 var eye:Camera3D=v.shore.lens
 v.shot=eye.transform;v.angle=eye.fov;v.portrait_far=eye.far
 eye.global_transform=room.global_transform*frame
 eye.fov=fov
 eye.reset_physics_interpolation();eye.make_current()

func resume(v)->void:
 if not touring:return
 touring=false;clock=0.
 v.Shops.release_portrait(v)
 v.ship.walker.walking=true;v.ship.walker.stationary=false;v.ship.walker.require_neutral=true
 v.abort_contacts();v.ship.foot.reset();v.ship.prompts.clear_world()

func counter(v)->void:
 if v.nearby()!="garden":return
 var book=v.ship.store.frontier
 var rows:=[]
 if visitor and waiting(v)==target:
  rows.append(["garden_board",t("Take %s aboard")%Ledger.person(target),target])
  rows.append(["garden_decline",t("Withdraw the request"),target])
  lens(v,room.portrait,50.)
 rows.append(["garden_view",t("View the harbour")])
 rows.append(["garden_exit",book.t("Show the way to the lift")])
 rows.append(["close",book.t("Back")])
 v.open_menu(rows,"garden")

func hint(v,row:Array)->String:
 match row[0]:
  "garden_board":return t("You’ll be flying this passenger to the village.")
  "garden_decline":return Ledger.t("They will wait for another trip.")
  "garden_enter":
   var id:=waiting(v)
   return Ledger.caption(v.ship.store.frontier,id) if id>=0 else t("Walk through the garden under glass to the observation gallery.")
  "garden_exit":return t("Follow the aisle to the lift")
  "garden_view":return t("Look out over the harbour from the garden")
 return t("Departure garden")

func choose(v,row:Array)->void:
 var action:String=row[0]
 if action=="garden_enter":enter(v);return
 if not room or touring:return
 var book=v.ship.store.frontier
 if action in ["garden_exit","garden_find"]:
  v.close_menu()
  v.guide="lift" if action=="garden_exit" else "garden"
  return
 if action=="garden_view":
  v.close_menu();v.abort_contacts()
  var w=v.ship.walker
  w.stop_maneuvers();w.walking=false;w.stationary=true
  touring=true;clock=0.
  lens(v,room.lookout(0.),64.)
  return
 if action not in ["garden_board","garden_decline"]:return
 if not visitor or waiting(v)!=target or row[2]!=target or v.contact!="garden" or v.nearby()!="garden":
  v.close_menu();return
 if not v.confirm:
  v.open_menu([["close",book.t("Back")],row],"garden")
  v.confirm=true;v.panel.reset()
  return
 var record=book.passengers
 var issue:String=record.change(v.ship,action,target)
 v.close_menu()
 if not issue.is_empty():
  v.notify(issue);v.ship.sound.cue("warn",-12.,.9)
  return
 if action=="garden_board":
  if v.ship.store.tracked_job==Ledger.key(target):record.mark(v.ship,target)
  v.notify(record.direction(v.ship,target));v.ship.sound.cue("moor",-9.,1.04)
 else:
  v.notify(Ledger.t("Reservation cancelled"));v.ship.sound.cue("clear",-8.)
 visitor.hide();visitor.queue_free();visitor=null;target=-1
 v.guide="lift"
