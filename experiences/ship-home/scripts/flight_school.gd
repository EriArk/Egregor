# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Runs while the real scene is paused. Only qualification is written back.
const Course=preload("academy_flight.gd")
const KEYS={"act":15,"cruise":16,"jump":17,"deploy":23,"contacts":24,"chart":26,"power":27,"lock":28}
const FALLBACK={KEY_F:"act",KEY_V:"cruise",KEY_J:"jump",KEY_T:"deploy",KEY_1:"contacts",KEY_3:"chart",KEY_4:"power",KEY_L:"lock"}
const BUTTONS={JOY_BUTTON_B:"act",JOY_BUTTON_BACK:"cruise",JOY_BUTTON_Y:"deploy",JOY_BUTTON_DPAD_LEFT:"contacts",JOY_BUTTON_DPAD_UP:"chart",JOY_BUTTON_DPAD_DOWN:"power"}
const DIRECTION={JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right"}
var menu
var mapping
var choice:String
var owner_id:String
var index:=0
var credited:=false
var delay:=0.
var modifier:=false
var neutral:=true
var held:=0.
var joy:=false
var focus_lost:=false
var model:Course
var view:=preload("academy_range.gd").new()
var glass:=preload("flight_glass.gd").new()

func start(host,id:String):
 menu=host;owner_id=menu.ship.profile;choice=id;mapping=menu.ship.desktop_input
 joy=menu.ship.prompts.gamepad
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 add_child(view)
 var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 add_child(image);image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 image.texture=view.get_texture()
 add_child(glass);glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 resized.connect(fit);fit()
 restart();Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func fit():
 if size.x>0 and size.y>0:view.size=Vector2i(size*minf(1.,1440./size.x))

func clear_controls():
 neutral=true;modifier=false;held=0.
 if mapping:mapping.mouse_delta=Vector2.ZERO

func restart():
 if credited:index=0
 delay=0.;credited=false;clear_controls()
 model=Course.new(Course.RUN[index] if choice=="sortie_sim" else choice,menu.ship.flight.guidance.simple)
 view.build(model);glass.queue_redraw()

func _exit_tree():
 clear_controls()

func _notification(what:int):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  focus_lost=true;clear_controls()
 elif what==NOTIFICATION_APPLICATION_FOCUS_IN and focus_lost:
  focus_lost=false;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func input(e:InputEvent):
 if e.is_action_pressed("pause_ship"):
  menu.close_course();return
 if e is InputEventMouseMotion:
  if e.relative.length()>1:joy=false
  if mapping and model.panel=="" and not model.frozen():mapping.mouse_delta+=e.screen_relative
  return
 if e is InputEventJoypadMotion:
  if absf(e.axis_value)>.4:joy=true
  return
 if e is InputEventJoypadButton:
  joy=true
  if e.button_index==JOY_BUTTON_LEFT_SHOULDER:
   modifier=e.pressed;return
 elif e is InputEventKey or e is InputEventMouseButton:joy=false
 else:return
 if not e.is_pressed() or e.is_echo():return
 var code:int=e.keycode if e is InputEventKey else -1
 var raw:int=e.button_index if joy else -1
 if code==KEY_ESCAPE:
  if model.panel!="":model.command("back")
  else:menu.close_course()
  return
 if model.panel!="":
  var pick:String=DIRECTION.get(raw,"")
  if raw in [JOY_BUTTON_A,JOY_BUTTON_B]:
   var p=menu.ship.prompts
   pick="ok" if p.button_name(raw)==p.menu_key(true) else "back"
  if not joy:
   pick={KEY_ENTER:"ok",KEY_KP_ENTER:"ok",KEY_DOWN:"down",KEY_UP:"up",KEY_LEFT:"left",KEY_RIGHT:"right",
    KEY_W:"up",KEY_S:"down",KEY_A:"left",KEY_D:"right"}.get(code,"")
  if pick!="":
   model.command(pick)
   if model.panel=="":clear_controls()
   return
 var key:int=mapping.logical(3,raw) if joy and mapping else raw
 if code==KEY_BACKSPACE or key==JOY_BUTTON_RIGHT_STICK:
  restart();return
 var command:=""
 if joy:
  command=BUTTONS.get(key,"")
  if modifier and key==JOY_BUTTON_BACK:command="jump"
  if modifier and key==JOY_BUTTON_X:command="lock"
 elif mapping:
  for action in KEYS:
   if e.is_action_pressed("helm_"+("action" if action=="act" else action)):command=action;break
 else:command=FALLBACK.get(code,"")
 if command!="":model.command(command)

func button(id:int) -> String:
 return menu.ship.prompts.button_name(mapping.physical(3,id) if mapping else id)

func prompt(action:String) -> String:
 var p=menu.ship.prompts
 match action:
  "":return ""
  "retry":return button(JOY_BUTTON_RIGHT_STICK) if joy else "Backspace"
  "select":
   var arrows:="↑ ↓" if model.panel=="contacts" else "← →"
   return arrows+"   "+(p.menu_key(true) if joy else "Enter")
  "edit":return "↑ ↓    ← →"
 if not joy:
  if action=="fly":return mapping.caption(1,12)+" + Mouse" if mapping else "] + WASD"
  if action=="brake":return mapping.caption(1,13) if mapping else "Tab"
  if action=="fire":return mapping.caption(1,18) if mapping else "LMB"
  return mapping.caption(1,KEYS[action]) if mapping else OS.get_keycode_string(FALLBACK.find_key(action))
 match action:
  "fly":return p.trigger(true)+" + RS" if model.assisted else p.trigger(true)+" + LS"
  "brake":return button(JOY_BUTTON_RIGHT_SHOULDER)
  "fire":return p.trigger(false)
  "chart":return "D-pad ↑"
  "contacts":return "D-pad ←"
  "power":return "D-pad ↓"
  "lock":return button(JOY_BUTTON_LEFT_SHOULDER)+" + "+button(JOY_BUTTON_X)
  "jump":return button(JOY_BUTTON_LEFT_SHOULDER)+" + "+button(JOY_BUTTON_BACK)
 return button(BUTTONS.find_key(action))

func _physics_process(dt:float):
 if not model or focus_lost or menu.ship.suspended_for_focus:return
 if owner_id!=menu.ship.profile:menu.close_course();return
 if delay>0:
  delay-=dt
  if delay<=0:index+=1;restart()
  return
 var pad:Dictionary=menu.ship.helm_sample(dt,modifier,neutral)
 neutral=pad.neutral
 held=held+dt if neutral else 0.
 if not mapping and not neutral and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):pad.fire=1.
 model.tick(dt,pad)
 view.update_pose(model,dt)
 if model.complete and not credited:
  if choice=="sortie_sim" and index+1<Course.RUN.size():delay=1.4
  else:
   menu.ship.training.certify(choice)
   credited=true
 glass.queue_redraw()
