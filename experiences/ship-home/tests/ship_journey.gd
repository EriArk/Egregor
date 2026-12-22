# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Real station controls, boarding lift, pilot actions and approach advice.
var errors:Array[String]=[]
var out:=OS.get_environment("SHIP_CAPTURE_DIR")

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)

func button(code:int,down:bool) -> void:
 var e:=InputEventJoypadButton.new()
 e.button_index=code;e.pressed=down;root.push_input(e,true)

func press(code:int) -> void:
 button(code,true);button(code,false)

func key(code:Key) -> void:
 for down in [true,false]:
  var e:=InputEventKey.new()
  e.physical_keycode=code;e.pressed=down;root.push_input(e,true)

func frames(ticks:int) -> void:
 for i in ticks:await physics_frame

func shot(id:String) -> void:
 if out.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK,"Capture "+id)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://journey-"+str(Time.get_ticks_usec())
 home._load_profile("pilot");home._pause(false)
 var f=home.flight;var a=f.avionics;var menu=home.quick;var hud=home.instruments
 f.reset(0);await frames(6)
 var stock:Dictionary=home.avatar_client.inventory
 home.avatar_client.inventory={"queue":{"ready":{"pigment.rose":{}},"running":{"material.Empty":{}}}}
 press(JOY_BUTTON_BACK);await frames(4)
 check(menu.visible and menu.destinations.pilot.has_focus(),"Start at helm")
 # Up now leads to the splitter. The bottom row still leads to the lift.
 for i in 4:
  press(JOY_BUTTON_DPAD_DOWN);await frames(3)
 check(menu.exit_tile.has_focus() and menu.description.text.contains(f.NAMES[0]),"Offer exit to current port")
 check(menu.job_labels.refinery.visible and not menu.job_labels.workbench.visible,"Only finished orders light up")
 await shot("stations-ux")
 home.avatar_client.inventory=stock
 press(JOY_BUTTON_B)
 check(home.riding and home.ride_platform==home.studio.exit_lift,"Go straight to the boarding lift")
 await frames(112)
 check(home.outside and home._station()=="dock_lift" and not home.exit_ready(),"Arrive on the pier")
 press(JOY_BUTTON_X);await frames(112)
 check(not home.outside and home.exit_ready(),"Reboard from pier")
 press(JOY_BUTTON_BACK);await frames(3)
 await frames(14)
 check(not menu.job_labels.refinery.visible,"Ready badge clears after collection")
 press(JOY_BUTTON_DPAD_RIGHT);await frames(2)
 check(menu.destinations.computer.has_focus(),"Right from cockpit goes to computer")
 press(JOY_BUTTON_B);check(home.computer.visible,"Confirm opens computer")
 home.computer.close();await frames(2)
 press(JOY_BUTTON_BACK);await frames(3)
 check(menu.destinations.computer.has_focus(),"Last visited station remembered")
 press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_B);await frames(14)
 check(home.walker.seated and hud.next_action().contains("stand"),"Stand control on docked glass")
 await shot("helm-ux")
 press(JOY_BUTTON_DPAD_DOWN);await frames(2)
 check(hud.page=="Power","Power panel opened")
 button(JOY_BUTTON_A,true);await frames(40);button(JOY_BUTTON_A,false)
 check(hud.page=="" and home.walker.seated,"Holding Back on a panel does not leave the seat")
 button(JOY_BUTTON_A,true);await frames(23)
 check(hud.canopy.stand_fraction>0.4 and home.walker.seated,"Exit hold feedback")
 await shot("seat-ux")
 await frames(19);button(JOY_BUTTON_A,false)
 check(home.walker.helm_transfer.active,"Holding Back starts the exit")
 await preload("helm_wait.gd").settle(home.walker)
 check(not home.walker.seated,"Stand at the end of the move")
 f.mode=f.Mode.FLYING
 press(JOY_BUTTON_BACK);await frames(3)
 check(menu.visible and not menu.exit_tile.visible and not home.approach_station("dock_lift"),"No lift shortcut in flight")
 press(JOY_BUTTON_B);await frames(3)
 check(home.walker.seated,"Reseat")
 f.assisted=true;a.select(f.Regions.BERTH_CONTACT[1])
 var pad:Vector3=f.landing_point(1)
 f.location=pad+Vector3(0,65,260);f.attitude=Basis.IDENTITY
 f.velocity=Vector3.ZERO;f.sync_view()
 await frames(12)
 # Assisted offers to fly the approach. Simulation gives piloting cues
 # for the same pad. Landing assist is independent of that preference.
 check(f.guidance.simple and hud.next_action().contains("Autopilot") and hud.canopy.flight_symbol(a)=="pad","Assisted island approach")
 f.guidance.simple=false
 check(hud.next_action().contains("80 m") and hud.canopy.flight_symbol(a)=="pad","Island approach guides to the pad")
 await shot("approach-ux")
 f.location=pad+Vector3(0,150,45)
 check(hud.next_action().contains("Descend"),"Height instruction")
 f.location=pad+Vector3(0,-4,45)
 check(hud.next_action().contains("Climb"),"Below pad")
 f.location=pad+Vector3(0,30,45)
 check(hud.next_action().contains(f.landing.t("Landing options")),"Island needs no permission")
 press(JOY_BUTTON_B);check(hud.page=="Landing" and hud.raw_rows().size()==3,"Choose a landing method")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(f.mode==f.Mode.LANDING and f.landing.method=="auto","Start auto landing")
 press(JOY_BUTTON_B);check(f.mode==f.Mode.FLYING,"Abort auto landing")
 f.assisted=false
 check(hud.next_action().contains("8 m"),"Manual approach has tighter limits")
 f.location=pad+Vector3(0,4,5);f.velocity=Vector3(0,0,4)
 check(hud.next_action().contains("Slow"),"Brake before touchdown")
 f.velocity=Vector3.ZERO
 check(hud.next_action().contains(f.landing.t("Landing options")),"Manual touchdown")
 f.assisted=true;a.select(f.Regions.BERTH_CONTACT[0])
 f.location=f.landing_point(0)+Vector3(0,60,300)
 check(hud.next_action().contains("Request pad"),"Station permission first")
 press(JOY_BUTTON_B)
 check(a.permit==a.target and hud.next_action().contains("80 m"),"After clearance, close on station")
 f.guidance.simple=true
 check(hud.next_action().contains("Autopilot"),"Assisted approach after clearance")
 home._leave_pilot();await preload("helm_wait.gd").settle(home.walker);f.reset(1)
 a.world.expedition={"phase":"field","rover":{"cargo":"field"}}
 check(f.launch_blocker()!="" and not hud.next_action().contains("Launch"),"Retrieve buggy before offering launch")
 a.world.expedition={}
 # The integrated and standalone control sets bind Stations differently.
 for shortcut in InputMap.action_get_events("quick_ship"):
  if shortcut is InputEventKey:
   key(shortcut.physical_keycode);break
 await frames(3)
 check(menu.visible and menu.exit_tile.visible,"Keyboard stations at island")
 key(KEY_ESCAPE);check(not menu.visible and home.walker.walking,"Escape returns to cabin")
 home.queue_free();await process_frame
 print("SHIP JOURNEY: ","PASSED" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
