# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Line=preload("res://scripts/public_line.gd")
var shots:=OS.get_environment("SHIFT_SHOTS")
var issues:=0
var h
var pc
var w

func check(ok:bool,why:String) -> void:
 if not ok:issues+=1;push_error(why)

func snap(label:String) -> void:
 if shots=="":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,"Screenshot "+label)

func inspect_port(site:int) -> void:
 var choice:int=pc.items.find_custom(func(r):return r.get("traffic",-1)==site)
 check(choice>=0,"Port in live timetable")
 if choice<0:return
 pc.select(choice)
 check(pc.description.text!="" and not pc.action.visible,"Local traffic panel without extra action")
 pc.activate()
 check(pc.page==pc.WORKS and pc.captain_freight.ticket=="","Read-only row never sends an order")

func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://worker-"+str(Time.get_ticks_usec())
 h._load_profile("local");h._pause(false)
 await process_frame
 var f=h.flight
 f.reset(1);h.store.berth=1
 pc=h.computer;w=f.avionics.world
 w.corridor="local";h.sync_corridor()
 w.advance(10-w.now,0)
 var first:Dictionary=w.transit.assigned(19)
 check(not first.is_empty(),"Shift generated on Reed")
 var identity:String=w.transit.person_id(first)+"/0"
 var reed=h.lines[1]
 h.step_onto_pier(1);reed.tick(false)
 check(reed.guests.any(func(n):return n.get_meta("traveller")==identity and n.get_meta("speech").contains("Linden")),"Registry worker has connection details")
 w.advance(305-w.now,0)
 var boat=h.lines[Line.LINK]
 h.walker.global_position=boat.gate_world(15);boat.tick(false)
 check(boat.guests.any(func(n):return n.get_meta("traveller")==identity),"Same rider on Linden")
 check(boat.guests.size()==3 and w.commuters.is_empty(),"Rider uses a regular seat")
 if shots!="":
  var lens:=Camera3D.new();boat.add_child(lens);lens.fov=61.
  lens.position=Vector3(-1.69,1.28,0.08);lens.look_at(boat.to_global(Vector3(.65,.92,-.21)))
  lens.make_current();h.game_hud.hide();await snap("cabin")
  h.walker.camera.make_current();h.game_hud.show();lens.queue_free()
 w.advance(399-w.now,0)
 pc.open(pc.WORKS,0)
 inspect_port(19)
 check(pc.description.text.contains("Linden"),"Shows current commuter connection")
 await snap("crossing")
 w.advance(645-w.now,0)
 pc.update_dispatch()
 check(pc.description.text.contains("on duty") and pc.description.text.contains("Parts × 1") and w.transit.incoming(19,1)==1,"Live arrival and through delivery")
 await snap("registry")
 var visitor:Dictionary=w.transit.present(15)
 check(not visitor.is_empty(),"Worker reaches the biostation")
 var room=f.station_rooms[6]
 room.sync_teams(w,true)
 check(room.crew_groups.has("working") and room.crew_groups.working.get_child(0).get_meta("traveller")==w.transit.person_id(visitor)+"/0","Arrival at the lab bench")
 w.advance(932-w.now,0)
 inspect_port(15)
 await snap("lab")
 pc.close()
 h._load_profile("next")
 check(f.avionics.world.transit.snapshot().is_empty(),"Cleared on profile change")
 w=f.avionics.world
 w.corridor="local";h.sync_corridor();f.reset(1)
 pc.open(pc.WORKS,0)
 var index:int=pc.items.find_custom(func(r):return r.get("traffic",-1)==1)
 if index>=0:
  pc.select(index)
  check(pc.action.visible and pc.action.text.begins_with("View order"),"Direct link for a local buyer")
  await snap("order")
  pc.activate()
  check(pc.page==pc.BOARD and pc.items[pc.index].id=="freight-1" and w.jobs["1"].phase=="open","Inspect without claiming")
  pc.close()
 else:check(false,"Missing Orchard")
 h._load_profile("cleanup")
 if not issues:print("PASS: same commuter on two ferries, live transfer, receipt and lab shift")
 h._finish_exit(1 if issues else 0)
