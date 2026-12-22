# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run with XDG_DATA_HOME pointing to a fresh test directory.
const Preferences=preload("res://scripts/ship_preferences.gd")
var failures:Array[String]=[]

func check(ok:bool,label:String) -> void:
 if not ok:
  push_error(label)
  failures.append(label)

func tap(button:JoyButton) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=down
  root.push_input(event,true)

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 if OS.get_environment("EGREGORE_TEST_DIR")!=OS.get_environment("XDG_DATA_HOME") or OS.get_environment("EGREGORE_TEST_DIR").is_empty():
  push_error("Select an isolated test directory")
  quit(1);return
 var bindings=load("res://title/bindings.gd")
 var profile:=ConfigFile.new()
 var foot:Array=bindings.new().defaults(0)
 var old:=foot.slice(0,-1)
 old[17]=KEY_I
 profile.set_value("bindings","version",2)
 profile.set_value("bindings","0",old)
 check(profile.save(bindings.FILE)==OK and bindings.new().slots[0]==foot,"Stock layout gains Inventory and moves Rations to U")
 old[0]=KEY_U
 old[17]=KEY_O
 old[4]=KEY_I
 profile.set_value("bindings","0",old)
 check(profile.save(bindings.FILE)==OK,"Write a personalised pre-inventory layout")
 var kept:Array=bindings.new().slots[0]
 check(kept.slice(0,-1)==old and not kept[-1] in old,"Keep custom I and U actions and choose a free inventory key")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(bindings.FILE))
 var title=load("res://title/main.tscn").instantiate()
 title.status_file="user://status.json"
 var file:=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string(JSON.stringify({"state":"signed_out","detail":"","ready":false}));file.close()
 root.add_child(title);current_scene=title
 await process_frame
 var s=title.settings
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 await process_frame
 check(s.visible and s.tab==0 and s.lines[0].has_focus(),"Open settings before sign-in")
 check(not title.flight and title.poster.visible,"The signed-out title has no 3D viewport")
 # The 3D preview is allocated on entering a connected profile. Keep the
 # panel open across that transition so the live preview checks use it.
 file=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string(JSON.stringify({"state":"connected","ready":true,"detail":"","busy":false,
  "needsName":false,"needsAvatar":false,"canPlay":true,"name":"Pilot"}));file.close()
 title._read()
 await process_frame
 if not title.flight:
  push_error("Missing connected pilot preview");quit(1);return
 check(title.flight.stretch_shrink==1 and title.flight.space.msaa_3d==Viewport.MSAA_4X,"Sharp 3D default")
 check(not s.display.values.Advanced and not s.tabs[4].visible,"Start with quick settings")
 s.lines[5].grab_focus();tap(JOY_BUTTON_B)
 check(s.tabs[4].visible and s.tabs[5].visible and s.display.values.Advanced,"Advanced unlocks both tabs")
 tap(JOY_BUTTON_RIGHT_SHOULDER);tap(JOY_BUTTON_DPAD_LEFT)
 check(s.tab==4 and is_equal_approx(title.flight.space.scaling_3d_scale,.85),"Live 3D preview")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_LEFT)
 check(root.msaa_3d==Viewport.MSAA_2X and title.flight.space.msaa_3d==Viewport.MSAA_2X,"Shared viewport AA")
 check(s.display.preset()=="Custom","Manual changes mark Custom")
 tap(JOY_BUTTON_LEFT_SHOULDER)
 s._step(5,1)
 check(not s.tabs[4].visible and s.display.preset()=="Custom" and root.msaa_3d==Viewport.MSAA_2X,"Folding Advanced preserves manual values")
 s._step(2,1)
 check(Engine.max_fps==90,"Frame cap")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(s.tab==1,"Audio tab")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_LEFT)
 check(s.prefs.values.Music==60 and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))),.6),"Music preview")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 s._step(0,1)
 for i in 8:s._step(3,-1)
 check(s.sticks.left==60 and s.sticks.right==100,"Independent travel")
 s._step(5,1)
 check(s.editing and s.section==0 and s.guide.visible,"Open bindings")
 s._step(0,1)
 var up:=InputEventKey.new()
 up.physical_keycode=KEY_U;up.keycode=KEY_U;up.pressed=true
 root.push_input(up,true)
 up.pressed=false;root.push_input(up,true)
 var mapping=s.mapping
 check(mapping.caption(0,0)=="U" and mapping.caption(1,12)=="W" and mapping.caption(1,13)=="S","Independent physical flight keys")
 s._turn(1);s._step(0,1)
 var mouse:=InputEventMouseButton.new()
 mouse.button_index=MOUSE_BUTTON_MIDDLE;mouse.pressed=true;root.push_input(mouse,true)
 mouse.pressed=false;root.push_input(mouse,true)
 check(mapping.caption(0,6)=="Middle" and s.guide.active==-103,"Mouse capture and keycap")
 s.guide.flash(KEY_U)
 check(s.guide.active==KEY_U,"Preview pressed key")
 s._section(2);s._step(0,1);tap(JOY_BUTTON_X)
 check(mapping.logical(2,JOY_BUTTON_X)==JOY_BUTTON_A and mapping.physical(2,JOY_BUTTON_X)==JOY_BUTTON_A,"Pad conflict swap")
 var stored=load("res://title/bindings.gd").new()
 check(stored.slots==mapping.slots and not mapping.bind(0,0,KEY_ESCAPE),"Reload keys and keep escape")
 s._close();s._page(0)
 s.display.choose("High")
 var light:=DirectionalLight3D.new();light.add_to_group("egregore_sun");root.add_child(light)
 var tree:=MultiMeshInstance3D.new();root.add_child(tree);tree.visibility_range_end=200
 await process_frame
 s._step(0,1)
 check(s.display.preset()=="Ultra" and not light.shadow_enabled,"No directional shadows inside")
 s.display.view_changed(true)
 check(light.shadow_enabled,"Directional shadows outdoors")
 s.display.view_changed(false)
 check(not light.shadow_enabled,"No exterior shadows at the helm")
 s.display.choose("Low")
 check(not light.shadow_enabled and light.light_specular==0 and tree.visibility_range_end==100,"Lower scene cost")
 s.display.choose("High",true)
 check(s.display.preset()=="High" and tree.visibility_range_end==200,"Restore original scene distance")
 light.queue_free();tree.queue_free()
 s._page(2)
 var id:="options-test"
 s.bind_profile(id.sha256_text())
 tap(JOY_BUTTON_RIGHT_SHOULDER);tap(JOY_BUTTON_DPAD_RIGHT)
 check(s.prefs.values["Flight mode"]=="Simulation","Select simulation")
 tap(JOY_BUTTON_A)
 check(not s.visible and title.settings_button.has_focus(),"Restore main focus")
 var saved:=Preferences.new()
 saved.read(id.sha256_text())
 check(saved.values["Look sensitivity"]==1.35 and saved.values["Frame limit"]==90,"Pilot settings persisted")
 title.queue_free()
 await process_frame
 var ship=load("res://main.tscn").instantiate()
 root.add_child(ship);current_scene=ship
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship._load_profile(id);ship._pause(false)
 await process_frame
 check(not ship.flight.guidance.simple and ship.walker.sticks.left==60 and ship.walker.look_sensitivity==1.35,"Imported on ship")
 check(ship.preferences.values.Music==60 and Engine.max_fps==90,"Ship audio and frame cap")
 var display=root.get_node("GameDisplay")
 check(display.ship==ship,"Monitor gameplay only")
 for enabled in [false,true]:
  ship.preferences.values["Nearby field fibres"]=enabled
  ship.preferences.apply(ship)
  check(ship.art.field_streams.visible==enabled and ship.flight.field_drift.visible==enabled,"Field visibility in flight")
 var next=display.values.duplicate()
 next["Adaptive resolution"]="60 fps";next["Performance meter"]="On"
 check(display.save(next),"Enable adaptive resolution")
 display._sample(30)
 check(display.percent==100,"Ignore short spikes")
 for i in 21:display._sample(40)
 check(display.percent==60 and display.values["Render scale"]==100,"Hold floor without overwriting the ceiling")
 for i in 5:display._sample(60)
 check(display.percent==60,"Wait before recovery")
 for i in 60:display._sample(60)
 check(display.percent==100 and is_equal_approx(root.scaling_3d_scale,1.0),"Restore resolution")
 display.choose("High",true)
 check(not display.is_processing(),"Stop measuring when disabled")
 check(mouse.is_action("interact") and mouse.is_action("field_interact"),"Interaction on mouse")
 check(up.is_action("walk_key_forward") and up.is_action("walk_forward"),"Movement aliases")
 var pad:=InputEventJoypadButton.new();pad.button_index=JOY_BUTTON_X
 check(pad.is_action("field_jump") and pad.is_action("suit_jump") and not pad.is_action("field_interact"),"Pad bound to jump")
 up.pressed=true;Input.parse_input_event(up.duplicate());Input.flush_buffered_events()
 var yaw:float=ship.walker.yaw
 ship.walker.mouse_look(Vector2(12,8))
 check(ship.walker.yaw!=yaw and ship.walker.sticks.move_stick().y<-.9,"Mouse look preserves movement")
 up.pressed=false;Input.parse_input_event(up.duplicate());Input.flush_buffered_events()
 check(ship.walker.sticks.move_stick().is_zero_approx(),"Keyboard release")
 var screen:=InputEventKey.new();screen.keycode=KEY_F11;screen.pressed=true
 check(not mapping.helm(ship,screen),"Fullscreen shortcut passes through helm")
 mapping.mouse_delta=Vector2(20,10)
 check(mapping.steer(.016,ship.walker).x>0 and mapping.steer(.016,ship.walker)==Vector2.ZERO,"Flight mouse movement consumed once")
 tap(JOY_BUTTON_START);tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 await process_frame
 var panel=ship.menu.desktop_settings
 check(paused and is_instance_valid(panel) and panel.visible,"Open the same panel in flight")
 if is_instance_valid(panel):
  panel._page(2);tap(JOY_BUTTON_DPAD_LEFT)
  check(ship.walker.look_sensitivity==1.0,"Change onboard")
  panel._page(0);panel._reset_page()
  check(Engine.max_fps==60 and root.msaa_3d==Viewport.MSAA_4X,"Graphics reset")
  check(ship.preferences.values.Music==60,"Reset only one tab")
  tap(JOY_BUTTON_A)
  check(ship.menu.page=="root" and ship.menu.items[1].has_focus(),"Return to game settings entry")
  tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
  await process_frame
  check(panel.guide.visible and panel.editing and panel.guide_only,"Pause controls open the binding diagram")
  tap(JOY_BUTTON_A)
  check(ship.menu.page=="root" and ship.menu.items[2].has_focus(),"Return from diagram")
  tap(JOY_BUTTON_START)
  check(not paused,"Resume")
 saved.read(id.sha256_text())
 check(saved.values["Look sensitivity"]==1.0,"Save onboard for next launch")
 ship.queue_free()
 await process_frame
 if failures.is_empty():print("PASS: presets, key, mouse and pad rebinds, held movement, desktop video, mixer, controller, first login, in-flight settings and persistence")
 quit(0 if failures.is_empty() else 1)
