# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures:Array[String]=[]
var shots:=OS.get_environment("ATLAS_ROUTE_SHOTS")

func check(ok:bool,reason:String) -> void:
 if not ok:
  failures.append(reason)
  push_error(reason)

func frames(count:int) -> void:
 for i in count:await physics_frame

func button(code:int,pressed:bool) -> void:
 var event:=InputEventJoypadButton.new()
 event.button_index=code;event.pressed=pressed
 Input.parse_input_event(event);Input.flush_buffered_events()

func press(code:int) -> void:
 button(code,true);button(code,false)

func trigger(value:float) -> void:
 var event:=InputEventJoypadMotion.new()
 event.axis=JOY_AXIS_TRIGGER_LEFT;event.axis_value=value
 Input.parse_input_event(event);Input.flush_buffered_events()

func capture(name:String) -> void:
 if shots.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(shots.path_join(name+".jpg"),0.92)==OK,"Capture "+name)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://route-test-"+str(Time.get_ticks_usec())
 home._load_profile("navigator")
 var flight=home.flight
 var helm=home.instruments
 var nav=flight.avionics
 await frames(52)
 home._pause(false)
 home.walker.position=Vector3(0,0.08,-2.4)
 press(JOY_BUTTON_X);await frames(3)
 check(home.walker.seated,"Take the helm")
 # Set a different active contact before previewing the island.
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_B)
 check(helm.page=="Local" and nav.route==-1,"First confirm explores the home cluster")
 press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_B)
 check(nav.target==0,"Track the departure station")
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_B);press(JOY_BUTTON_DPAD_RIGHT)
 await frames(50)
 check(helm.chart.focus==1 and nav.target==0,"Browsing an island preserves the active target")
 await capture("orchard-atlas")
 press(JOY_BUTTON_B);await frames(8)
 check(helm.page=="" and home.walker.pilot_camera.current and home.walker.walking,"Confirm returns camera and control to the pilot")
 check(nav.target==1 and flight.destination==1 and helm.gauges[0].text.contains("Echo Orchard"),"Selected island is on the bridge before launch")
 press(JOY_BUTTON_B);await frames(102)
 check(flight.mode==flight.Mode.FLYING,"Launch without reopening a panel")
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_B);press(JOY_BUTTON_DPAD_RIGHT)
 trigger(0.6);await frames(2)
 press(JOY_BUTTON_A);press(JOY_BUTTON_A);await frames(7)
 check(helm.page=="" and nav.target==1 and is_zero_approx(flight.throttle),"Backing out keeps the course and a held atlas trigger cannot thrust")
 trigger(0);await frames(2);press(JOY_BUTTON_BACK)
 trigger(1)
 var initial:float=nav.range_to(1)
 await frames(115)
 check(flight.throttle>0.9 and nav.cruise and nav.range_to(1)<initial-50,"A fresh analogue trigger moves the ship toward the plotted island in cruise")
 await capture("orchard-flight")
 for i in 600:
  if nav.range_to(1)<68:break
  await physics_frame
 press(JOY_BUTTON_B);trigger(0);await frames(1)
 check(flight.mode==flight.Mode.LANDING,"Confirm starts the island approach without radio clearance")
 for i in 630:
  if flight.mode==flight.Mode.BERTH:break
  await physics_frame
 check(flight.mode==flight.Mode.BERTH and flight.berth==1,"Touch down at the selected island")
 print("ATLAS ROUTE: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
