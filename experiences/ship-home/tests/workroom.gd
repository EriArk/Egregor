# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var shots:="" if DisplayServer.get_name()=="headless" else OS.get_environment("MILL_SHOTS")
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

const Fleet=preload("res://scripts/fleet.gd")
func pick(key:String,execute:=false) -> bool:
 var i:int=pc.items.find_custom(func(r):return r.id==key)
 if i<0:
  check(false,"Missing "+key+" / "+str(pc.items.map(func(r):return r.id)));return false
 pc.select(i)
 check(pc.action.visible and not pc.action.disabled,"Blocked "+key+" "+pc.notice.text)
 if execute:pc.activate()
 return true

func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://workroom-"+str(Time.get_ticks_usec())
 h._load_profile("local");h._pause(false)
 await process_frame
 h.training.dismiss_intro()
 var f=h.flight
 f.reset(11);h.store.berth=11;h._outside(true)
 pc=h.computer;w=f.avionics.world
 var shop=w.company
 var room=f.workrooms[11]
 h.walker.global_position=room.parent.to_global(Vector3(0,.06,-1.61))
 h.walker.velocity=Vector3.ZERO
 h._shore_sky()
 for i in 6:await physics_frame
 check(h._station()=="workroom","Walk up to the metal works")
 h.store.parked.bison=Fleet.build_order(h.store,4)
 w.pay_local(11,60)
 h._interact()
 check(pc.visible and pc.page==pc.COMPANY,"Direct entry")
 if not pick("open/1",true):h._finish_exit(1);return
 pick("hand",true);pick("pilot",true)
 pick("Deposit",true);pick("Deposit",true)
 w.advance(30-w.now,2);pc.refresh()
 if not pick("supply/17"):h._finish_exit(1);return
 await snap("contract")
 pc.activate()
 check(shop.reserved()=="bison" and shop.assigned()=="","Committed ship at the yard")
 check(not h.store.valid_assignment({}),"Missing hull blocked before launch")
 check("company" in Fleet.switch_block(pc,"bison"),"Cannot fly the reserved ship")
 if not shop.book.has("agreement"):h._finish_exit(1);return
 pc.close()
 for i in 13:await physics_frame
 check(room.packer.visible and room.pilot.visible and room.parcel.visible,"Both workers and lot outside")
 check(room.pilot.model==shop.person("pilot").portrait and room.packer.model==shop.person("hand").portrait,"Faces match roster")
 var stamp:Vector3=room.parcel.position
 room.animate(w.now+2.)
 check(room.parcel.position!=stamp,"Live conveyor")
 if shots!="":
  h.walker.global_position=room.parent.to_global(Vector3(-4,.05,-2.5))
  var lens:=Camera3D.new();room.parent.add_child(lens)
  h.game_hud.hide();lens.make_current()
  lens.fov=48.;lens.position=Vector3(-1.47,1.37,-4.90);lens.look_at(room.parent.to_global(Vector3(.0,1.337,0)))
  await snap("workshop")
  lens.position=Vector3(.45,1.35,-2.73);lens.fov=43.;lens.look_at(room.parent.to_global(Vector3(.08,.98,.18)))
  await snap("workers")
  h.walker.camera.make_current();h.game_hud.show();lens.queue_free()
  h.walker.global_position=room.parent.to_global(Vector3(0,.06,-1.61))
 w.advance(shop.book.order.due-w.now+1,2)
 for i in 13:await physics_frame
 check(shop.assigned()=="bison" and not room.pilot.visible and room.packer.visible,"Pilot leaves for pickup")
 h._interact()
 check(pc.page==pc.COMPANY and pc.items[0].id=="flight","Review live flight")
 w.advance(shop.book.flight.duration*2+45,2)
 pc.refresh()
 pick("stop")
 await snap("progress")
 pick("stop",true)
 check(not shop.book.has("agreement"),"Supply stopped")
 pc.close()
 h._outside(false)
 check(not room.packer.visible and not room.pilot.visible,"No workers processed aboard")
 h._load_profile("cleanup")
 if not issues:print("PASS: physical workroom, crew, press, active contract, ship reservation and stop")
 h._finish_exit(1 if issues else 0)
