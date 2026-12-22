# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"
## Committing the lot, looking at it and closing the panel are independent.
## On a display, also check that the physical pilot cannot cover the monitor.
const Chamber=preload("res://scripts/split_chamber.gd")
const SIZE:=Vector2i(432,243)

func run():
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 var s=home.store
 s.directory="user://split-view-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 var file:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if file:check(home.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(file)),"captain"),"Mount full pilot")
 var a=home.flight.avionics
 var machines=home.studio.machines
 var c:Chamber=machines.chamber
 var pc=home.computer
 var panel=pc.splitter
 a.fuel=6.;s.bloom_pack[0]=2;s.drift.stock.ice=2
 var slots=a.world.devices
 if not slots.online():check(slots.exchange(home,"cargo",slots.FACTORY.cargo)=="","Install a local cargo board")
 check(machines.split_view(SIZE)==null and not c.screen,"No permanent auxiliary viewport")
 check(not (home.walker.camera.cull_mask&c.MONITOR_LAYER) and not (home.art.sun.light_cull_mask&c.MONITOR_LAYER),"Private camera layer")
 var wave:=Chamber.Cycle.sample(c.SPAN)
 check(absf(wave.get_length()-c.SPAN)<.001 and wave.loop_mode==AudioStreamWAV.LOOP_DISABLED,"One matching local sound")
 check(wave.data.decode_s16(0)==0 and wave.data.decode_s16(wave.data.size()-2)==0,"Silent endpoints")
 await tick()
 check(home.approach_station("splitter"),"Reach lower-deck receiver")
 press(JOY_BUTTON_X);await tick()
 check(pc.visible and panel.visible,"Open near the tray")
 var ice:int=panel.entries.find_custom(func(item):return item.sku=="ice")
 var bloom:int=panel.entries.find_custom(func(item):return item.kind=="bloom")
 check(ice>=0 and bloom>=0,"Mixed personal and cargo supplies")
 if ice<0 or bloom<0:quit(1);return
 panel.pick(ice);panel.change(2);panel.focus_item(bloom);panel.change(1)
 panel.apply()
 check(panel.armed and not c.is_processing() and not c.motor.playing,"No sample during review")
 home.rows.append({});panel.apply();home.rows.pop_back()
 check(a.fuel==6. and not c.is_processing() and c.feed.get_child_count()==0 and not c.motor.playing,"A failed save cannot start the chamber")
 var original:=root.get_camera_3d()
 panel.apply();panel.apply();panel.apply()
 check(a.fuel==23. and s.bloom_pack[0]==1 and s.drift.stock.ice==0,"One payment for the confirmed lot")
 check(c.feed.get_child_count()==2 and c.colours.size()==2 and c.colours[0]!=c.colours[1],"Two distinct physical specimens")
 check(c.tray.position.z>.5 and c.feed.visible and not c.pane.visible,"Drawer first")
 check(c.motor.playing==home.sound.enabled,"One local sound in an active mix, silent on a dummy driver")
 check(is_equal_approx(c.meter.scale.y,.06),"Gauge starts at the pre-payment level")
 var screen:=c.screen
 if DisplayServer.get_name()=="headless":
  check(machines.split_view(SIZE)==null and not c.screen,"Headless simulation creates no render target")
 else:
  check(panel.view and c.shown and c.lens.cull_mask==c.MONITOR_LAYER and screen.world_3d==home.get_world_3d(),"Dedicated view in the same world")
  check(c.meter.layers&c.MONITOR_LAYER and c.blade.layers&c.MONITOR_LAYER,"Physical gauge and shutter on screen")
  for mesh in home.walker.find_children("*","GeometryInstance3D",true,false):
   check(not (mesh.layers&c.MONITOR_LAYER),"No pilot mesh in the monitor")
  for repeat in 4:
   check(machines.split_view(SIZE)==panel.view and c.screen==screen and root.get_camera_3d()==original,"Keep one viewport and the walking camera")
 var locked:=false;var breaking:=false;var flow:=false;var filling:=false
 for i in 240:
  await process_frame
  if c.remaining<=0.:break
  locked=locked or (c.pane.visible and c.blade.position.y<.87 and c.tray.position.z<.39)
  breaking=breaking or (c.flakes.visible and c.laser.visible and c.feed.scale.x<.98)
  flow=flow or (not c.feed.visible and c.packets.any(func(bead):return bead.visible))
  filling=filling or (c.meter.scale.y>.065 and c.meter.scale.y<.225)
 check(locked and breaking and flow and filling,"Visible shutter, fracture, pipe flow and gradual fill while computer is open")
 await tick()
 check(c.remaining==0. and not c.is_processing() and not c.shown and not c.feed.get_child_count(),"Cycle releases all samples")
 check(c.observed.is_empty() and not (c.blade.layers&c.MONITOR_LAYER) and (not screen or screen.render_target_update_mode==SubViewport.UPDATE_DISABLED),"Release temporary layer and suspend the lens")
 check(is_equal_approx(c.meter.scale.y,a.fuel/a.TANK) and c.lamp.light_energy==0. and not c.flakes.visible,"Same ship gauge and no persistent flare")
 panel.apply();panel.apply()
 check(c.remaining>0. and c.screen==screen and a.fuel==24.,"Second lot reuses the viewport")
 panel.cancel();await process_frame;await process_frame
 check(not pc.visible and not c.shown and c.remaining>0. and a.fuel==24.,"Leaving the panel cannot reverse the payment")
 home._load_profile("captain");await process_frame;await process_frame
 check(not c.motor.playing and c.remaining==0. and not c.is_processing() and a.fuel==24.,"Reload stops motion, preserves fuel")
 print("SPLIT CHAMBER: ","PASSED" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
