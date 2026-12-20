# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)

func pad(button:int,down:bool) -> void:
 var event:=InputEventJoypadButton.new()
 event.button_index=button;event.pressed=down;root.push_input(event,true)

func tap(button:int) -> void:
 pad(button,true);pad(button,false)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 # This suite covers the compact handheld controls, even in a PC bundle.
 ProjectSettings.set_setting("application/egregore/desktop",false)
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship._load_profile("pause-check");ship._pause(false)
 ship.walker.position=Vector3(0,0.08,-2.4);tap(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(ship.walker)
 ship.flight.mode=ship.flight.Mode.FLYING;ship.flight.throttle=0.42
 tap(JOY_BUTTON_START)
 var menu=ship.menu
 # A real connected controller can override the fallback handheld layout.
 var confirm:=JOY_BUTTON_A if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_B
 var back:=JOY_BUTTON_B if confirm==JOY_BUTTON_A else JOY_BUTTON_A
 check(ship.prompts.menu_key(true)==ship.prompts.button_name(confirm),"Menu confirms with the displayed face")
 check(ship.prompts.menu_key(false)==ship.prompts.button_name(back),"Menu cancels with the displayed face")
 check(paused and menu.items.size()>=7 and menu.items[6].text=="Encyclopedia" and menu.items[0].has_focus(),"Start offers Encyclopedia with Continue focused")
 var position:Vector3=ship.flight.location
 for i in 8:await physics_frame
 check(ship.flight.location==position and ship.flight.throttle==0.42,"Pause freezes simulation while retaining throttle")
 tap(JOY_BUTTON_DPAD_DOWN);tap(confirm)
 check(menu.page=="settings","Settings via D-pad")
 check(menu.items[0].text.contains("Assisted"),"Default mode is the first setting")
 tap(JOY_BUTTON_DPAD_RIGHT)
 check(not ship.flight.guidance.simple,"Select Simulation from the paused cockpit")
 tap(JOY_BUTTON_DPAD_LEFT)
 check(ship.flight.guidance.simple,"Return to Assisted")
 tap(JOY_BUTTON_DPAD_DOWN)
 var sens:float=ship.walker.look_sensitivity
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_RIGHT)
 check(sens!=ship.walker.look_sensitivity,"Setting updates live")
 var updated:float=ship.walker.look_sensitivity
 ship.preferences.load_for(ship);check(ship.walker.look_sensitivity==updated,"Setting survives reload")
 menu.build("optics")
 var intensity=ship.instruments.effect_gain
 menu.setting_buttons["Effect intensity"].pressed.emit()
 check(ship.instruments.effect_gain!=intensity,"Flight effects change on the live helm")
 ship.preferences.load_for(ship)
 check(ship.instruments.effect_gain==ship.preferences.values["Effect intensity"]/100.0,"Optics persist through preference reload")
 tap(back);check(menu.page=="settings" and menu.items[menu.highlighted].text=="Flight display","Returns to the display settings entry")
 tap(back);check(menu.highlighted==1,"Restores settings focus")
 tap(JOY_BUTTON_DPAD_DOWN);tap(confirm);check(menu.guide.context==1,"Flight guide at helm")
 pad(JOY_BUTTON_LEFT_SHOULDER,true);check(menu.guide.alternate and not ship.modifier,"Guide owns modifier")
 pad(JOY_BUTTON_LEFT_SHOULDER,false);check(not menu.guide.alternate,"Release returns base mapping")
 tap(back);tap(JOY_BUTTON_DPAD_DOWN);tap(confirm)
 check(menu.page=="photo" and menu.photo.camera.current,"Photo camera owns viewport")
 menu.zoom(-5);check(menu.photo.camera.fov!=ship.walker.pilot_camera.fov,"Photo zoom independent")
 tap(JOY_BUTTON_START)
 check(not paused and not menu.visible and ship.walker.pilot_camera.current,"Start resumes directly from Photo mode and restores the pilot camera")
 tap(JOY_BUTTON_START)
 ship._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);ship._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 check(paused and ship.paused,"System Home does not resume paused simulation")
 tap(JOY_BUTTON_START);check(not paused and not menu.visible,"Start resumes from root")
 ship.instruments.open("Power");ship.instruments.cursor=2
 tap(JOY_BUTTON_START);tap(JOY_BUTTON_DPAD_DOWN);tap(confirm)
 check(menu.page=="settings","Open settings over the helm panel")
 tap(JOY_BUTTON_START)
 check(not paused and ship.instruments.page=="Power" and ship.instruments.cursor==2,"Power tab and selection survive pause")
 ship.instruments.clear();ship._leave_pilot()
 await preload("helm_wait.gd").settle(ship.walker)
 ship._open_quick();tap(JOY_BUTTON_START);tap(JOY_BUTTON_START)
 check(ship.quick.is_visible_in_tree(),"Station chooser restored")
 ship._close_quick();ship.queue_free();await process_frame
 print("SHIP START: ","PASS" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
