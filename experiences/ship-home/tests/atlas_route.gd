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

func tap_key(key:Key) -> void:
 for down:bool in [true,false]:
  var event:=InputEventKey.new()
  event.keycode=key;event.physical_keycode=key;event.pressed=down
  Input.parse_input_event(event);Input.flush_buffered_events()

func trigger(value:float) -> void:
 var event:=InputEventJoypadMotion.new()
 event.axis=JOY_AXIS_TRIGGER_LEFT;event.axis_value=value
 Input.parse_input_event(event);Input.flush_buffered_events()

func capture(name:String) -> void:
 if shots.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(shots.path_join(name+".jpg"),0.92)==OK,"Capture "+name)

func touch(chart,index:int,p:Vector2,pressed:bool) -> void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.pressed=pressed
 event.position=p*chart.ui_scale()+chart.ui_offset()
 chart.pointer(event)

func drag(chart,index:int,p:Vector2) -> void:
 var event:=InputEventScreenDrag.new()
 event.index=index;event.position=p*chart.ui_scale()+chart.ui_offset()
 chart.pointer(event)

func explore_field(helm,nav) -> void:
 var c=helm.chart
 var atlas=c.scene.catalog
 check(c.goal==c.OVERVIEW and atlas.ports.size()==4,"Open at the entire field")
 nav.plot(12)
 var original:int=nav.target
 press(JOY_BUTTON_X)
 check(c.places and c.directory.chosen=="r0" and not c.scene.visible,"Separate directory focuses the active region")
 press(JOY_BUTTON_DPAD_DOWN)
 check(c.directory.chosen=="p0","First known station")
 press(JOY_BUTTON_B)
 check(not c.places and helm.page=="Local" and c.focus==0 and nav.target==original and nav.arrival_target==12,"Reveal a place without changing destination")
 tap_key(KEY_TAB)
 check(c.places and c.directory.chosen=="p0","Tab returns to the same station")
 tap_key(KEY_UP)
 tap_key(KEY_ENTER)
 check(c.places and c.directory.chosen=="r0" and not c.directory.open.has("r0"),"Enter folds a populated region")
 tap_key(KEY_TAB)
 check(not c.places and helm.page=="Local" and c.focus==0,"Switch back without losing station focus")
 press(JOY_BUTTON_A)
 touch(c,0,c.PLACES_TAB.get_center(),true);touch(c,0,c.PLACES_TAB.get_center(),false)
 check(c.places,"Touch opens Places")
 if c.places:
  for i in c.directory.rows.size():
   if c.directory.rows[i].key=="c1":c.directory.select(i);break
  for i in 4:press(JOY_BUTTON_DPAD_RIGHT)
  check(c.directory.chosen=="r96","Coalition to sector to remote region")
  press(JOY_BUTTON_B)
  check(not c.places and c.remote==96 and nav.target==original,"Directory focuses a remote region for inspection")
  var dot:Vector2=c.row(0).get_center()
  touch(c,0,dot,true);touch(c,0,dot,false)
  check(c.sounding!=null and c.sounding.plan.settled,"Touch opens civil signals")
  if c.sounding:
   tap_key(KEY_TAB)
   check(c.places and not c.scene.visible,"Places hides projections")
   c.directory.reveal(c)
   check(c.sounding==null and c.remote==96,"Reveal restores remote context")
 c.overview()
 for i in 32:c.update_view(.025)
 var angle:float=c.yaw
 Input.action_press("walk_key_right")
 c.update_view(.03)
 Input.action_release("walk_key_right")
 check(c.yaw>angle and c.candidate<0,"Keyboard orbit works without moving the pointer")
 var yaw:float=c.yaw
 touch(c,0,Vector2(330,225),true);drag(c,0,Vector2(424,210))
 touch(c,1,Vector2(554,210),true);drag(c,1,Vector2(610,210))
 touch(c,0,Vector2(424,210),false);touch(c,1,Vector2(610,210),false)
 check(c.remote<0 and c.yaw!=yaw and c.goal<c.OVERVIEW,"Touch rotation and pinch do not select a point")
 c.overview()
 for i in 32:c.update_view(.025)
 var id:int=atlas.centres[2]
 var at:Vector2=c.project(atlas.positions[id])
 check(c.nearest(at,6.)==id,"Projection picks a settled pocket after rotation")
 touch(c,0,at,true);touch(c,0,at,false)
 check(c.remote==id and not c.controls().has("Plot route"),"Survey places outside the active network")
 c.zoom(-6.)
 for i in 32:c.update_view(.025)
 check(helm.page=="Chart" and c.pivot.distance_to(atlas.positions[id])<1.,"Remote zoom stays on that region")
 press(JOY_BUTTON_LEFT_STICK)
 check(c.remote<0 and c.goal==c.OVERVIEW,"Recenter without leaving the map")
 for i in 32:c.update_view(.025)
 var wild:=452
 at=c.project(atlas.positions[wild])
 c.aim((at-c.PLOT.get_center())/405.,1.)
 check(c.candidate==wild and atlas.zones[wild]<0,"Stick pointer resolves a wild region")
 press(JOY_BUTTON_B)
 check(c.remote==wild and nav.target==original and nav.route==1 and nav.arrival_target==12,"Inspect preserves the two-leg course")
 var saved_distance:float=c.goal
 press(JOY_BUTTON_B)
 check(c.sounding!=null and not c.scene.field.visible and not c.sounding.plan.settled,"Gamepad survey of wild region")
 if c.sounding:
  var s=c.sounding
  for j in 12:c.update_view(.025)
  for mesh in s.meshes:check(mesh.mesh!=null and mesh.mesh.get_aabb().size.is_finite(),"Survey geometry")
  press(JOY_BUTTON_DPAD_RIGHT)
  check(s.selected==1,"Select next signal")
  tap_key(KEY_ENTER)
  check(s.goal==s.NEAR,"Inspect without plotting")
  var old_yaw:float=s.yaw
  touch(c,0,Vector2(276,268),true);drag(c,0,Vector2(347,310));touch(c,0,Vector2(347,310),false)
  check(s.yaw!=old_yaw,"Drag turns only the projection")
  press(JOY_BUTTON_A)
  check(c.sounding==null and c.scene.field.visible and c.remote==wild and c.goal==saved_distance,"Return restores the same selected point and scale")
  check(nav.target==original and nav.route==1 and nav.arrival_target==12,"Survey preserves the active route")
 press(JOY_BUTTON_A)
 check(c.remote<0 and helm.page=="Chart","Back from a survey returns to the field")
 var wheel:=InputEventMouseButton.new()
 wheel.pressed=true;wheel.button_index=MOUSE_BUTTON_WHEEL_UP
 c.pointer(wheel)
 check(c.goal<c.OVERVIEW and c.goal>c.VICINITY,"Mouse wheel can zoom between scales")
 c.tap(c.HOME.get_center())
 check(c.goal==c.VICINITY and c.region==nav.sector,"My ship restores the live region")
 nav.clear_course()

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
 await preload("helm_wait.gd").settle(home.walker)
 check(home.walker.seated,"Take the helm")
 # Set a different active contact before previewing the island.
 press(JOY_BUTTON_DPAD_UP)
 check((helm.chart.camera.cull_mask & home.art.field_stars.layers)==0,"Atlas excludes the flight star background")
 check(helm.chart.camera.environment!=home.art.sky_environment,"Chart and flight have independent skies")
 explore_field(helm,nav)
 press(JOY_BUTTON_B)
 check(helm.page=="Local" and nav.route==-1,"First confirm explores the home cluster")
 press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_B)
 check(nav.target==0,"Track the departure station")
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_B);press(JOY_BUTTON_DPAD_RIGHT)
 await frames(50)
 check(helm.chart.focus==1 and nav.target==0,"Browsing an island preserves the active target")
 await capture("orchard-atlas")
 press(JOY_BUTTON_B);await frames(8)
 check(helm.page=="" and home.walker.pilot_camera.current and home.walker.walking,"Confirm returns camera and control to the pilot")
 check(nav.target==1 and flight.destination==1 and helm.faces.place.contains("Echo Orchard"),"Selected island is on the bridge before launch")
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
 check(helm.page=="Landing" and flight.mode==flight.Mode.FLYING,"Offer landing methods at the island")
 press(JOY_BUTTON_B)
 check(flight.mode==flight.Mode.LANDING,"Confirm starts the island approach without radio clearance")
 for i in 630:
  if flight.mode==flight.Mode.BERTH:break
  await physics_frame
 check(flight.mode==flight.Mode.BERTH and flight.berth==1,"Touch down at the selected island")
 print("ATLAS ROUTE: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
