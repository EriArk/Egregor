# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Channel=preload("field_channel.gd")
const Ring=preload("action_ring.gd")
const Cue=preload("res://addons/avatar/interaction_cue.gd")
## Context for the character only. Stations, editors and the cockpit own their own pad.
var ship
var dial:=Ring.new()
var wheel:=false
const ICONS={"View":"camera","Wand":"wand","Hands":"user","Scanner":"scan","Rod":"fish","Pulse":"charge","Prism":"modules","Decorate":"modules","Rations":"tea"}
var choices:Array[String]=[]
var selection:=-1
var ability:=0
var ability_held:=false
var ability_used:=false
var choices_art:Array=[]
var owner_key:=-1
var owner_press:=Vector2i(-1,-1)
var release_only:={}
var jump_guard:=false
var keyboard_choice:=false
var swap_time:=-1.0
var used_stick:=false
var mouse_axis:=Vector2.ZERO
var touch_id:=-1
var mark_time:=-1.0
var marker:Label3D
var power_time:=0.
const POWERS:=["Shield pulse","Jetpack","Arc","Frost"]
const BUTTONS:=[JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_Y,JOY_BUTTON_B]

func _ready() -> void:
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 mouse_filter=MOUSE_FILTER_IGNORE
 hide()

func available() -> bool:
 return ship._on_deck() or ship.kit.available()

# The outside lift can be above a berth. It still belongs to the walker,
# not to the surface scanner or the pilot's flight controls.
func _airborne() -> bool:
 return ship.get("footing")!=null and ship.outside and not ship.paused and not ship.riding \
  and ship.walker.can_explore() and ship.Footing.airborne(ship) and ship.Footing._walking(ship)

# The lesson checks the live owner and carried focus, even away from school.
# Field powers additionally require the same location as EchoEncounter.
func _wand_available() -> bool:
 return ship!=null and ship.get("study")!=null and ship.study.wand_available()

func can_cast() -> bool:
 return _wand_available() and ship.get("weapons")!=null and ship.weapons.allows_magic()

func reset() -> void:
 wheel=false;owner_key=-1;touch_id=-1;ability_held=false;ability_used=false;swap_time=-1;mark_time=-1
 owner_press=Vector2i(-1,-1);release_only.clear();jump_guard=false;selection=-1
 if is_instance_valid(ship) and is_instance_valid(ship.walker):
  ship.walker.gear_open=false;ship.walker.pad_overlay=false;ship.walker.pad_jet=false;ship.walker.pad_crouch_time=-1
  ship.walker.pad_roll=false;ship.walker.pad_dash=false;ship.walker.pad_drop=false;ship.walker.field_sprinting=false
 hide()

func clear_marker() -> void:
 if is_instance_valid(marker):marker.queue_free()
 marker=null

func mark() -> void:
 clear_marker()
 marker=Label3D.new();marker.text="◇";marker.modulate=Color("ffd78e");marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 marker.pixel_size=.008;marker.outline_size=5
 var parent:Node3D=ship.flight if ship.outside else ship.cabin
 parent.add_child(marker)
 var camera:Camera3D=ship.walker.camera
 var origin:=camera.global_position
 var end:=origin-camera.global_basis.z*25.0
 var query:=PhysicsRayQueryParameters3D.create(origin,end,ship.walker.collision_mask,[ship.walker.get_rid()])
 var hit:=camera.get_world_3d().direct_space_state.intersect_ray(query)
 marker.global_position=hit.get("position",end)+Vector3.UP*.16

func power_name(index:int) -> String:
 if index==0:return Ring.L.t("Shield","controls")
 return Channel.t(POWERS[index]) if index==1 else Ring.L.t(POWERS[index],"school-range")

func power_detail(index:int,wait:float) -> String:
 if wait>0.:return Channel.t("%.1f s")%wait
 if index==1:return Channel.t("Hold to fly")
 var cost:=int(ship.walker.WARD_COST) if index==0 else int(Channel.Combat.MOVES[&"arc" if index==2 else &"frost"].mana)
 return Channel.t("%d mana")%cost

func power(index:int) -> bool:
 if index<0 or index>=POWERS.size() or (index>=2 and not can_cast()):return false
 # Jet thrust is a momentary chord, never a latched ability.
 if index!=1:ability=index
 ship.walker.pad_jet=index==1
 if index==0:ship.walker.recharge_shield()
 if index>=2:ship.echoes.magic(index)
 queue_redraw()
 return true

func strike(heavy:bool) -> bool:
 if heavy and ship.kit.available() and ship.kit.slot==ship.kit.WAND:
  if not _wand_available():return false
  ship.kit.tune(0)
 elif heavy and ship.kit.available() and ship.kit.slot==3:ship.kit.fire_pulse(true)
 else:ship.echoes.melee(heavy)
 return true

func caption(key:String)->String:
 return Ring.L.t(key,"field-tools")

func open_gear(key:=JOY_BUTTON_DPAD_DOWN,press:=Vector2i(-1,-1)) -> void:
 if wheel or ability_held or not available():return
 ship.kit.cancel_use()
 dial.begin(ship.walker.sticks.move_stick(),ship.walker.sticks.look_stick())
 owner_key=key;touch_id=-1;mouse_axis=Vector2.ZERO;used_stick=false
 owner_press=press if press.y>=0 else Vector2i(0,key)
 keyboard_choice=false
 swap_time=0;mark_time=-1;ship.walker.pad_crouch_time=-1
 choices.assign(ship.kit.quick_names() if ship.outside else ["Hands","Wand"])
 if key!=JOY_BUTTON_Y:
  if not ship.outside:choices.assign(["Decorate","Wand","Hands"])
  choices.append("Rations");choices.append("View")
 if not _wand_available():choices.erase("Wand")
 choices_art.clear()
 for entry in choices:
  var item:int=ship.kit.NAMES.find(entry)
  if item<0:choices_art.append({"label":caption(entry),"icon":ICONS[entry]})
  else:choices_art.append({"label":caption(entry),"texture":ship.kit.ICONS[item]})
 wheel=true;selection=-1;ship.walker.gear_open=true;ship.walker.pad_overlay=true
 show();queue_redraw()

func point(axis:Vector2):
 var next:=Ring.sector(axis,choices.size(),selection)
 if next>=0:used_stick=true
 if next!=selection:selection=next;queue_redraw()

func finish_gear(cancelled:=false) -> void:
 if not wheel:return
 var entry:="" if selection<0 else choices[selection]
 var tap:=owner_key==JOY_BUTTON_Y and not used_stick and swap_time>=0 and swap_time<.22
 if owner_key!=-1 and (used_stick or cancelled):
  ship.walker.require_neutral=true
  # Do not reuse the last filtered left-stick sample as a walking command.
  ship.walker.sticks.clear_history()
 wheel=false;owner_key=-1;owner_press=Vector2i(-1,-1);touch_id=-1;swap_time=-1;selection=-1
 ship.walker.gear_open=false;ship.walker.pad_overlay=jump_guard;hide()
 if cancelled or not available() or ship.walker.parkour.mode!="":return
 if tap:
  if not ship.outside and not _wand_available():return
  ship.kit.swap();return
 if entry=="Wand" and not _wand_available():return
 if entry=="View":toggle_view()
 elif entry=="Rations":ship._open_galley(true)
 elif entry=="Decorate":ship._edit(true)
 elif entry!="":ship.kit.select_slot(ship.kit.NAMES.find(entry))

func _centred_on_release() -> bool:
 # The last motion and button-up can arrive between physics samples.
 # Check the selecting stick only, without choosing a new, unseen sector.
 if dial.source<0 or keyboard_choice:return false
 var sticks=ship.walker.sticks
 var right:=dial.source==1
 var axis:Vector2
 if owner_press.x in Input.get_connected_joypads():
  axis=sticks.calibrate(sticks.axes(owner_press.x,right),right,.20 if right else sticks.INNER)
 else:axis=sticks.look_stick() if right else sticks.move_stick()
 return Ring.sector(axis,choices.size(),selection)<0

func _wheel_button(e:InputEventJoypadButton,press:Vector2i) -> bool:
 if e.button_index==JOY_BUTTON_START:return false
 if press==owner_press:
  if not e.pressed:finish_gear(_centred_on_release())
  return true
 if not e.pressed:return true
 # The ring receives raw menu faces. Only the tool shortcut follows foot bindings.
 var key:int=ship.desktop_input.logical(2,e.button_index) if ship.desktop_input else e.button_index
 if key==Cue.JUMP_BUTTON:jump_guard=true
 if owner_key!=-1 and e.device!=owner_press.x:return true
 var back:int=JOY_BUTTON_B if get_node("/root/GameDisplay").south_accept(e.device) else JOY_BUTTON_A
 var cancel:=e.button_index==back
 if cancel or (owner_key==JOY_BUTTON_DPAD_DOWN and key==JOY_BUTTON_Y and "Wand" in choices and _wand_available()):
  release_only[press]=true
  if owner_key!=-1:release_only[owner_press]=true
  if not cancel:selection=choices.find("Wand")
  finish_gear(cancel)
 return true

# Both the field and the training deck use the same press, hold and release edges.
static func movement(w:ShipWalker,key:int,down:bool) -> bool:
 if w.parkour.mode!="":
  if key!=JOY_BUTTON_LEFT_SHOULDER:return false
  if down:w.pad_drop=true
  w.pad_crouch_moving=false
  w.pad_crouch_time=0. if down else -1.
  return true
 match key:
  JOY_BUTTON_LEFT_STICK:
   if down:
    if w.field_controls and not w.is_on_floor():w.pad_dash=true
    else:w.field_sprinting=not w.field_sprinting
  JOY_BUTTON_LEFT_SHOULDER:
   if down:w.pad_crouch_time=0;w.pad_crouch_moving=w.motor.actual_speed>.15
   else:
    w.pad_roll=w.pad_crouch_moving and w.pad_crouch_time>=0 and w.pad_crouch_time<.18
    w.pad_crouch_time=-1
  _:return false
 return true

func toggle_view():
 if ship.preferences.change(ship,"On-foot view",1)!=OK:
  ship.notify("Could not save camera preference")
  return
 ship.notify(ship.preferences.values["On-foot view"])

func route(e:InputEvent) -> bool:
 if e is InputEventJoypadButton:
  var press:=Vector2i(e.device,e.button_index)
  if release_only.has(press):
   if not e.pressed:release_only.erase(press)
   return true
  if wheel:return _wheel_button(e,press)
 if wheel and (e is InputEventKey or owner_key!=-1):
  if e is InputEventKey and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship")):
   if owner_key!=-1:release_only[owner_press]=true
   finish_gear(true);return true
  # Preserve Start and let the kit unlatch a trigger held before entry.
  return not (e.is_action("pause_ship") or e.is_action_released("field_use") or e.is_action_released("field_aim"))
 # The field kit is unavailable while the hands support the body.
 # Still accept the physical crouch shoulder, including its release.
 if ship.walker.parkour.mode!="":
  return e is InputEventJoypadButton and movement(ship.walker,e.button_index,e.pressed)
 var in_air:=not available()
 if in_air:
  if not _airborne():return false
  if not e is InputEventJoypadButton:
   if not ability_held and (e.is_action_pressed("field_interact") or e.is_action_pressed("interact")) and ship.Footing.airlock(ship):
    ship._use_nearby()
    return true
   return false
 if not wheel and not ability_held and e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode==KEY_F2 or e.keycode==KEY_F2):
  if not e.get_modifiers_mask() and (not ship.desktop_input or KEY_F2 not in ship.desktop_input.slots[0]):
   toggle_view();return true
 if ship.desktop_input and not e is InputEventJoypadButton and not wheel and not ability_held:
  if e.is_action_pressed("foot_strike") or e.is_action_pressed("foot_heavy"):
   return strike(e.is_action_pressed("foot_heavy"))
  if ship.kit.available():
   if e.is_action_pressed("foot_three") or e.is_action_pressed("foot_four"):
    return power(2 if e.is_action_pressed("foot_three") else 3)
   if e.is_action_pressed("foot_reload"):
    if ship.kit.slot==ship.kit.WAND and _wand_available():ship.kit.tune(1);return true
    if ship.kit.slot==3:ship.kit.reload_pulse();return true
 elif e is InputEventKey and e.pressed and not e.echo and not wheel and not ability_held:
  var code:int=e.physical_keycode if e.physical_keycode else e.keycode
  if code in [KEY_B,KEY_H]:return strike(code==KEY_H)
  if ship.kit.available():
   if code in [KEY_3,KEY_4]:return power(2 if code==KEY_3 else 3)
   if code==KEY_R and ship.kit.slot==ship.kit.WAND and _wand_available():ship.kit.tune(1);return true
   if code==KEY_R and ship.kit.slot==3:ship.kit.reload_pulse();return true
 if wheel and owner_key==-1:
  if e is InputEventScreenTouch or e is InputEventScreenDrag:
   if e.index!=touch_id:return true
   if e is InputEventScreenTouch and e.pressed:return true
   point((e.position-size*.5)/145.)
   if e is InputEventScreenTouch:finish_gear(e.canceled)
  elif e is InputEventMouseMotion:
   mouse_axis=(mouse_axis+e.screen_relative/94.).limit_length();point(mouse_axis)
  elif e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:finish_gear(e.canceled)
  return not e.is_action("pause_ship")
 if not e is InputEventJoypadButton:return false
 var key:int=ship.desktop_input.logical(2,e.button_index) if ship.desktop_input else e.button_index
 var w:ShipWalker=ship.walker
 if key==JOY_BUTTON_RIGHT_SHOULDER:
  if e.pressed:
   swap_time=-1;mark_time=-1;w.pad_crouch_time=-1;w.pad_roll=false
   ship.kit.cancel_cast()
   ability_held=true;power_time=0;ability_used=false;w.pad_overlay=true;show();queue_redraw()
  elif ability_held:
   if not ability_used and ability!=1 and power_time<.25:power(ability)
   ability_held=false;w.pad_overlay=false;w.pad_jet=false;hide()
  return true
 if ability_held:
  if key in BUTTONS:
   ability_used=true
   if e.pressed:power(BUTTONS.find(key))
   elif key==JOY_BUTTON_A:w.pad_jet=false
  return key!=JOY_BUTTON_START
 if movement(w,key,e.pressed):return true
 if in_air:
  if key!=Cue.USE_BUTTON:return false
  if e.pressed and ship.Footing.airlock(ship):ship._use_nearby()
  return true
 match key:
  Cue.JUMP_BUTTON:pass # Jump is sampled by the physics step.
  JOY_BUTTON_B,JOY_BUTTON_RIGHT_STICK:
   if e.pressed:return strike(key==JOY_BUTTON_RIGHT_STICK)
  Cue.USE_BUTTON:
   if e.pressed:ship.kit.context_action()
  JOY_BUTTON_Y,JOY_BUTTON_DPAD_DOWN:
   if key==JOY_BUTTON_Y and not ship.outside and not _wand_available():return false
   if e.pressed:open_gear(key,Vector2i(e.device,e.button_index))
  JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT:
   if e.pressed:
    if ship.kit.available() and ship.kit.slot==ship.kit.WAND and _wand_available():
     ship.kit.tune(-1 if key==JOY_BUTTON_DPAD_LEFT else 1)
     return true
    var cycle:=[0,2,3] if can_cast() else [0]
    ability=cycle[posmod(cycle.find(ability)+(-1 if key==JOY_BUTTON_DPAD_LEFT else 1),cycle.size())]
    ship.notify(Channel.t(POWERS[0]) if ability==0 else power_name(ability))
  JOY_BUTTON_DPAD_UP:
   if e.pressed:mark_time=0
   elif mark_time>=0:mark();mark_time=-1
  _:return false
 return true

func _physics_process(dt:float) -> void:
 # Walker polls just_pressed independently, even for a Back tap between ticks.
 if jump_guard:
  jump_guard=false
  if not wheel and not ability_held:ship.walker.pad_overlay=false
 if not available() and not _airborne():
  if wheel or ability_held or swap_time>=0 or mark_time>=0:reset()
  return
 if ability>=2 and not wheel and not can_cast():
  ability=0
  # Losing access during a chord must not spend a shield pulse on release.
  if ability_held:ability_used=true
 if wheel:swap_time+=dt
 if mark_time>=0:
  mark_time+=dt
  if mark_time>=.45:clear_marker();mark_time=-1
 if wheel:
  if owner_key==-1:return
  var axis:=dial.aim(ship.walker.sticks.move_stick(),ship.walker.sticks.look_stick())
  # Digital movement keys can be released before Down. A stick returning
  # to centre, on the other hand, must clear the highlighted sector.
  if owner_key==JOY_BUTTON_DPAD_DOWN:
   if dial.source<0 and keyboard_choice:return
   keyboard_choice=dial.source==0 and InputMap.has_action("walk_key_left") and not Input.get_vector(
    "walk_key_left","walk_key_right","walk_key_forward","walk_key_back",0.).is_zero_approx()
  point(axis)
 elif ability_held:
  power_time+=dt
  queue_redraw()

func _draw() -> void:
 var font:=Ring.L.font_for(Ring.L.current())
 var center:=size*.5
 if wheel:
  var hint:=Channel.t("LS / RS   ·   Centre to cancel")
  if owner_key==-1:hint=Channel.t("Drag to choose")
  var hand:=caption("In hand · %s")%caption(ship.kit.NAMES[ship.kit.slot])
  Ring.paint(self,choices_art,selection,caption("Gear" if owner_key==JOY_BUTTON_DPAD_DOWN else "Tools"),hand,hint,true)
 elif ability_held:
  var total:=4 if can_cast() else 2
  for i in total:
   var at:=Vector2(center.x+(i-(total-1)*.5)*171,size.y-97)
   var active:bool=ship.walker.pad_jet if i==1 else ability==i and not ship.walker.pad_jet
   var wait:float=ship.echoes.moves.cooldowns.get(&"arc" if i==2 else &"frost",0.) if i>=2 else 0.
   var tone:=Deck.GOLD if active else Deck.INK
   if wait>0:tone=Deck.MUTED
   var shape:=Deck.frame(Color("0c2039ee"),tone,9,4,2,0)
   shape.skew=Vector2(-.13,0);shape.border_width_bottom=2
   draw_style_box(shape,Rect2(at-Vector2(82,28),Vector2(164,56)))
   var key:int=ship.desktop_input.physical(2,BUTTONS[i]) if ship.desktop_input else BUTTONS[i]
   Deck.Icons.pad_button(self,ship.prompts.button_name(key),at-Vector2(60,0),tone,Deck.BG)
   var detail:=power_detail(i,wait)
   Deck.Icons.draw(self,["shield","boost","charge","modules"][i],at+Vector2(63,8),18,Deck.AQUA)
   draw_string(font,at+Vector2(-39,0),power_name(i),HORIZONTAL_ALIGNMENT_LEFT,119,17,tone)
   draw_string(font,at+Vector2(-39,18),detail,HORIZONTAL_ALIGNMENT_LEFT,92,14,Deck.AQUA)
