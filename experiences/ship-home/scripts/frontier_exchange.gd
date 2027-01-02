# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One occupied hall per landing. Both doors and the reader are measured in
## the hall's local frame. The campaign always saves a safe orbital anchor.
const Atrium=preload("frontier_atrium.gd")

static func enter(v)->void:
 if v.room or v.entry.kind!="station" or v.nearby()!="desk":return
 v.close_menu()
 var room:=Atrium.new()
 v.shore.add_child(room)
 room.position=Atrium.OFFSET
 room.build(v.entry,v.Shore.FLOOR,v.ship.art)
 v.Shore.layer(room)
 v.room=room
 v.shore.budget.enclose(v.shore.child)
 v.guide="exchange"
 place(v,room.position+room.spawn,room.yaw)
 v.ship.sound.cue("lift",-8.,.94)

static func place(v,point:Vector3,yaw:float)->void:
 var w=v.ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO
 w.global_position=v.ORIGIN+point
 w.yaw=yaw;w.pitch=-.085;w.require_neutral=true
 if w.get(&"visual"):w.visual.rotation.y=yaw+PI
 w.reset_physics_interpolation()
 v.ship.foot.reset();v.ship.prompts.clear_world()
 v.ship.prompts.actions([])
 v.decay=0.;v.message=""
 v.lift_time=.38

static func drop(v)->void:
 if not v.room:return
 v.shore.budget.release()
 v.room.hide()
 v.room.queue_free()
 v.room=null;v.guide="";v.lift_time=0.

static func leave(v)->void:
 if not v.room or v.nearby()!="lift":return
 v.close_menu()
 drop(v)
 # Step out on the safe side of the flight office facing the ship.
 var p:=Vector3(v.shore.desk.x-1.85,.08,v.shore.desk.z)
 var heading:Vector3=p-v.shore.gate
 v.guide="ship"
 place(v,p,atan2(heading.x,heading.z))
 v.ship.sound.cue("lift",-8.,1.08)

static func nearby(v,point:Vector3)->String:
 var local:Vector3=point-v.room.position
 if local.distance_to(v.room.gate)<2.06:return "lift"
 if local.distance_to(v.room.desk)<2.43:return "exchange"
 return ""

static func tick(v,dt:float,point:Vector3)->bool:
 var local:Vector3=point-v.room.position
 if local.y< -1.12 or local.y>9. or absf(local.x)>10. or absf(local.z)>10.:return false
 v.room.tick(dt,local)
 return true

static func open_counter(v)->void:
 var book=v.ship.store.frontier
 var rows:=[]
 book.freight.rows(v,rows,"exchange")
 v.Shops.station(v,rows)
 v.trade_rows(book,rows)
 v.loader_call(rows)
 rows.append(["exit_sign",book.t("Show the way to the lift")])
 rows.append(["close",book.t("Back")])
 v.open_menu(rows,"exchange")
