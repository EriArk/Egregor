# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"

func capture(id:String)->void:
 var dir:=OS.get_environment("ATLAS_FLIGHT_SHOTS")
 if dir=="" or DisplayServer.get_name()=="headless":return
 for i in 8:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(dir.path_join(id+".jpg"),.96)==OK,id)

func run():
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 var s=home.store
 s.directory="user://splitter-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 for i in 8:await physics_frame
 var a=home.flight.avionics
 var slots=a.world.devices
 var pc=home.computer
 var panel=pc.splitter
 var systems:=["computer","fuel-loop","switchboard"]
 for id in systems:check(slots.exchange(home,id,"")=="","Disconnect "+id)
 a.fuel=0.;s.drift.stock.ice=3;s.bloom_pack[0]=2
 home._open_quick();home.quick.splitter.grab_focus()
 await capture("shortcut")
 press(JOY_BUTTON_B)
 await tick()
 check(pc.visible and panel.visible,"Independent lower-deck chamber via shortcut")
 if not panel.visible:
  print("Station: ",home._station());quit(1);return
 check(not slots.online() and panel.entries.size()==1,"Only personal supplies while offline")
 press(JOY_BUTTON_B)
 check(panel.armed and a.fuel==0. and s.bloom_pack[0]==2,"Review spends nothing "+panel.note)
 press(JOY_BUTTON_A)
 check(not panel.armed and panel.visible and s.bloom_pack[0]==2,"Back cancels")
 panel.apply();panel.apply()
 check(a.fuel==1. and s.bloom_pack[0]==1 and s.drift.stock.ice==3,"Emergency battery "+panel.note)
 panel.cancel();check(not pc.visible,"Back to deck")
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 a=home.flight.avionics;slots=a.world.devices
 check(a.fuel==1. and s.bloom_pack[0]==1,"Saved consumption and fuel")
 for id in systems+["cargo"]:check(slots.exchange(home,id,slots.FACTORY[id])=="","Restore "+id)
 a.fuel=6.
 pc.open(1)
 var index:int=pc.items.find_custom(func(row):return row.get("salvage","")=="ice")
 check(index>=0,"Ice in cargo")
 if index<0:quit(1);return
 pc.select(index);pc.activate()
 check(panel.visible and panel.entries[panel.selected].sku=="ice","Open chamber with ice selected")
 panel.fill_to(22);panel.apply()
 check(panel.armed and panel.units==2 and panel.quote.after==22. and a.fuel==6.,"Preview")
 await capture("splitter")
 s.drift.stock.ice=4
 panel.apply()
 check(not panel.armed and a.fuel==6. and s.drift.stock.ice==4,"Stale offer refused")
 panel.apply();home.rows.append({});panel.apply();home.rows.pop_back()
 check(a.fuel==6. and s.drift.stock.ice==4 and panel.note.begins_with("Save failed"),"Save failure rollback")
 panel.apply();panel.apply();panel.apply()
 check(a.fuel==22. and s.drift.stock.ice==2,"Single confirmed transaction")
 panel._process(2.);a.fuel=a.TANK-2;panel.pick(panel.selected,8)
 check(panel.units==1 and panel.quote.after==a.TANK,"Cap at remaining space")
 panel.apply();panel.apply()
 check(a.fuel==a.TANK and s.drift.stock.ice==1 and panel.blocker()=="Tank full","Full tank")
 panel.cancel()
 check(pc.visible and pc.sheet.visible and not panel.visible and pc.page==1,"Back to cargo")
 pc.close()
 check(home.approach_station("splitter") and home._station()=="splitter","Reach physical chamber")
 a.fuel=0.
 home.galley.life.meals.greens=2
 s.locker.held["meal/greens"]=1
 s.locker.held["bloom/1"]=2
 press(JOY_BUTTON_X)
 await tick()
 check(pc.visible and panel.visible,"Use at chamber")
 for pair in [["meal",false],["meal",true],["bloom",true]]:
  var which:int=panel.entries.find_custom(func(item):return item.kind==pair[0] and item.hold==pair[1])
  check(which>=0,"Available source "+str(pair))
  if which<0:continue
  panel.pick(which)
  panel.apply();panel.apply();panel._process(2.)
 check(a.fuel==5. and home.galley.life.meals.greens==1 and not s.locker.held.has("meal/greens") and s.locker.count("bloom","1")==1,"Consume only selected stack")
 pc.close()
 var bay:Node3D=home.studio.machines.panels["fuel-loop"]
 await shot("chamber",true,bay.to_global(Vector3(.48,1.42,2.8)),bay.to_global(Vector3(.46,1.06,0)))
 print("FUEL SPLITTER: ", "PASSED" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
