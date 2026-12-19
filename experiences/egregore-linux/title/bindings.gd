# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bind physical inputs by context. Navigation and the pause escape hatch stay fixed.
const FILE:="user://bindings.cfg"
const MOUSE:=-100
const PAGES:=["On foot","Flight","Foot · pad","Helm · pad"]
const MAP:=[
 [
  ["Forward",KEY_W,"walk_forward","walk_key_forward"],["Back",KEY_S,"walk_back","walk_key_back"],
  ["Left",KEY_A,"walk_left","walk_key_left"],["Right",KEY_D,"walk_right","walk_key_right"],
  ["Sprint",KEY_SHIFT,"run_key"],["Jump",KEY_SPACE,"field_jump","suit_jump"],
  ["Interact",KEY_E,"field_interact","interact"],["Crouch / slide",KEY_CTRL,"field_crouch","suit_crouch"],
  ["Jetpack",KEY_J,"field_jet","suit_jet"],["Shield",KEY_V,"suit_ward"],
  ["Use tool",MOUSE-1,"field_use"],["Aim",MOUSE-2,"field_aim"],
  ["Previous tool",KEY_Q,"field_prev"],["Next tool",KEY_C,"field_next"],
  ["Swap tool",KEY_Z,"field_swap"],["Use tool · alternate",KEY_G,"field_use"],
  ["Quick menu",KEY_TAB,"quick_ship"],["Rations",KEY_U,"field_rations"],
  ["Melee",KEY_F,"foot_strike"],["Heavy strike",MOUSE-3,"foot_heavy"],
  ["Reload / tune",KEY_R,"foot_reload"],["Ability 3",KEY_3,"foot_three"],
  ["Ability 4",KEY_4,"foot_four"],["Decorate",KEY_B,"decorate"],
  ["Inventory",KEY_I,"personal_inventory"]],
 [
  ["Pitch down",KEY_UP,"pilot_pitch_down"],["Pitch up",KEY_DOWN,"pilot_pitch_up"],
  ["Yaw left",KEY_LEFT,"pilot_yaw_left"],["Yaw right",KEY_RIGHT,"pilot_yaw_right"],
  ["Roll left",KEY_Q,"roll_left"],["Roll right",KEY_E,"roll_right"],
  ["Strafe left",KEY_A,"fly_left"],["Strafe right",KEY_D,"fly_right"],
  ["Lift",KEY_SPACE,"fly_up"],["Descend",KEY_CTRL,"fly_down"],
  ["Throttle down",KEY_BRACKETLEFT,"throttle_down"],["Throttle up",KEY_BRACKETRIGHT,"throttle_up"],
  ["Thrust",KEY_W,"pilot_thrust"],["Brake",KEY_S,"pilot_brake"],["Boost",KEY_SHIFT,"helm_boost"],
  ["Pilot action",KEY_F,"helm_action"],["Cruise / services",KEY_R,"helm_cruise"],["Jump region",KEY_J,"helm_jump"],
  ["Fire",MOUSE-1,"pilot_fire"],["Free look",MOUSE-2,"helm_look"],["Target / panels",MOUSE-3,"helm_target"],
  ["Scope",KEY_V,"helm_scope"],["Cycle group",KEY_G,"helm_group"],["Deploy / stow",KEY_T,"helm_deploy"],
  ["Contacts",KEY_1,"helm_contacts"],["Systems",KEY_2,"helm_ship"],["Atlas",KEY_3,"helm_chart"],
  ["Power",KEY_4,"helm_power"],["Lock target",KEY_X,"helm_lock"],["Fire / interact",KEY_ENTER,"helm_use"]],
 [
  ["Jump",JOY_BUTTON_A,"field_jump","suit_jump"],["Melee",JOY_BUTTON_B],["Interact",JOY_BUTTON_X,"field_interact"],
  ["Swap / hold tools",JOY_BUTTON_Y,"field_swap"],["Sprint",JOY_BUTTON_LEFT_STICK],["Heavy strike",JOY_BUTTON_RIGHT_STICK]],
 [
  ["Steady / stand",JOY_BUTTON_A],["Pilot action",JOY_BUTTON_B],["Target / hold actions",JOY_BUTTON_X],
  ["Deploy / stow",JOY_BUTTON_Y],["Boost",JOY_BUTTON_LEFT_STICK],["Scope",JOY_BUTTON_RIGHT_STICK]]]
# Older builds wrote every page when even one key was edited. Only migrate
# untouched defaults, never reconstruct a personalised row one key at a time.
const OLD_KEYS:=[
 [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_SPACE,KEY_F,KEY_CTRL,KEY_J,KEY_V,MOUSE-1,MOUSE-2,KEY_Q,KEY_E,KEY_Z,KEY_G,KEY_M,KEY_I,KEY_B,KEY_H,KEY_R,KEY_3,KEY_4,KEY_TAB],
 [KEY_W,KEY_S,KEY_A,KEY_D,KEY_Q,KEY_E,KEY_Z,KEY_X,KEY_R,KEY_C,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_SPACE,KEY_TAB,KEY_SHIFT,KEY_ENTER,KEY_M,KEY_J,MOUSE-1,MOUSE-2,KEY_Y,KEY_V,KEY_G,KEY_T,KEY_1,KEY_2,KEY_3,KEY_4,KEY_L,KEY_F]]
var slots:Array=[]
var revision:=0
var mouse_delta:=Vector2.ZERO
var attached:=false

func _init() -> void:
 var cfg:=ConfigFile.new()
 var found:=cfg.load(FILE)==OK
 for i in MAP.size():
  var row:=defaults(i)
  if found:
   var values=cfg.get_value("bindings",str(i),[])
   if i==0 and values is Array and values.size()==row.size()-1:
    if not cfg.has_section_key("bindings","version") and values==OLD_KEYS[0]:values=row.duplicate()
    else:
     # Append the new action without replacing a custom I or U assignment.
     if values[17]==KEY_I and not KEY_U in values:values[17]=KEY_U
     for key in [KEY_I,KEY_U,KEY_O,KEY_K]+range(KEY_A,KEY_Z+1):
      if key not in values:values.append(key);break
   if values is Array and values.size()==row.size():
    var valid:=true
    for index in values.size():
     if not values[index] is int or not allowed(i,values[index]) or values.find(values[index])!=index:
      valid=false;break
    var migrate:bool=i<2 and not cfg.has_section_key("bindings","version") and values==OLD_KEYS[i]
    if valid and not migrate:row=values
  slots.append(row)

func defaults(group:int) -> Array:
 return MAP[group].map(func(item):return item[1])

func allowed(group:int,code:int) -> bool:
 if group>=2:return code in defaults(group)
 if code<0:return MOUSE-code in [1,2,3,8,9]
 return code>0 and code<KEY_UNKNOWN and code not in [KEY_ESCAPE,KEY_P,KEY_F11,KEY_META,KEY_ALT,KEY_F4,KEY_PRINT]

func caption(group:int,index:int) -> String:
 var code:int=slots[group][index]
 if group>=2:return {0:"A / Cross",1:"B / Circle",2:"X / Square",3:"Y / Triangle",7:"L3",8:"R3"}.get(code,"")
 if code<0:return {1:"LMB",2:"RMB",3:"Middle",8:"Mouse 4",9:"Mouse 5"}[MOUSE-code]
 return OS.get_keycode_string(code)

func bind(group:int,index:int,code:int) -> bool:
 if not allowed(group,code):return false
 var row:Array=slots[group].duplicate()
 var conflict:=row.find(code)
 if conflict>=0:row[conflict]=row[index]
 row[index]=code
 return save(group,row)

func save(group:int,row:Array) -> bool:
 var cfg:=ConfigFile.new()
 cfg.set_value("bindings","version",2)
 for i in slots.size():cfg.set_value("bindings",str(i),row if i==group else slots[i])
 if cfg.save(FILE+".tmp")!=OK or DirAccess.rename_absolute(FILE+".tmp",FILE)!=OK:return false
 slots[group]=row;revision+=1
 if attached:apply()
 return true

func apply() -> void:
 # Keep analogue axes, menu bindings and connected controllers intact.
 attached=true
 for group in MAP.size():
  var cleared:={}
  for i in MAP[group].size():
   var code:int=slots[group][i]
   var event:InputEvent
   if group>=2:
    event=InputEventJoypadButton.new();event.device=-1;event.button_index=code
   elif code<0:
    event=InputEventMouseButton.new();event.button_index=MOUSE-code
   else:
    event=InputEventKey.new();event.physical_keycode=code
   for action in MAP[group][i].slice(2):
    if not InputMap.has_action(action):InputMap.add_action(action)
    if not cleared.has(action):
     for old in InputMap.action_get_events(action):
      if (group>=2 and old is InputEventJoypadButton) or (group<2 and (old is InputEventKey or old is InputEventMouseButton)):
       InputMap.action_erase_event(action,old)
     cleared[action]=true
    InputMap.action_add_event(action,event)

func logical(group:int,button:int) -> int:
 var index:int=slots[group].find(button)
 return MAP[group][index][1] if index>=0 else button

func physical(group:int,button:int) -> int:
 var index:=defaults(group).find(button)
 return slots[group][index] if index>=0 else button

func steer(dt:float,walker) -> Vector2:
 var motion:=mouse_delta
 mouse_delta=Vector2.ZERO
 return (Vector2(motion.x,-motion.y*walker.look_y_sign)*walker.look_sensitivity/(maxf(dt,.001)*850.)).limit_length()

func helm(ship,event:InputEvent) -> bool:
 var hud=ship.instruments
 var a=ship.flight.avionics
 if event is InputEventJoypadButton or event is InputEventJoypadMotion:return false
 if event is InputEventKey and event.keycode==KEY_F11:return false
 if hud.page!="":
  if event.is_action_released("helm_target"):
   hud.y_down=false;hud.chord=false;return true
  return false
 if event is InputEventMouse and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
  if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and ship.get_window().has_focus():
   Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
  return true
 if event is InputEventMouseMotion:
  if hud.y_down:return true
  if Input.is_action_pressed("helm_look") or ship.flight.mode!=ship.flight.Mode.FLYING:
   ship.walker.mouse_look(event.screen_relative)
  else:mouse_delta+=event.screen_relative
  return true
 if event.is_action_released("helm_look"):
  ship.walker.yaw=0.;ship.walker.pitch=-.055;return true
 if event.is_action_pressed("helm_action"):ship._pilot_interact()
 elif event.is_action_pressed("helm_boost"):a.boost_drive()
 elif event.is_action_pressed("helm_cruise"):
  if ship.computer.freight_port()>=0 and not ship.flight.remote_helm:ship._show_dock()
  else:a.toggle_cruise()
 elif event.is_action_pressed("helm_jump"):a.jump()
 elif event.is_action_pressed("helm_scope"):hud.open("Scope")
 elif event.is_action_pressed("helm_deploy"):a.hardpoints()
 elif event.is_action_pressed("helm_lock"):a.acquire()
 elif event.is_action_pressed("helm_contacts"):hud.open("Contacts")
 elif event.is_action_pressed("helm_ship"):hud.open("Ship")
 elif event.is_action_pressed("helm_chart"):hud.open("Chart")
 elif event.is_action_pressed("helm_power"):hud.open("Power")
 elif event.is_action_pressed("helm_use"):
  if hud.y_down:hud.chord=true;a.intercept()
  elif ship.flight.mode==ship.flight.Mode.FLYING and a.deployed:a.fire()
  else:ship._pilot_interact()
 elif event.is_action_pressed("helm_group"):
  if hud.y_down:hud.chord=true;a.cycle_mount()
  else:a.cycle_group()
 elif event.is_action_pressed("helm_target"):hud.y_down=true;hud.chord=false
 elif event.is_action_released("helm_target"):
  if hud.y_down and not hud.chord:a.nose_contact()
  hud.y_down=false;hud.chord=false
 elif hud.y_down and event is InputEventKey and event.pressed:
  var page:String={KEY_LEFT:"Contacts",KEY_RIGHT:"Ship",KEY_UP:"Chart",KEY_DOWN:"Power"}.get(event.keycode,"")
  if page!="":hud.chord=true;hud.open(page)
 else:return not (event.is_action("pause_ship") or event.is_action("cancel_ship"))
 return true
