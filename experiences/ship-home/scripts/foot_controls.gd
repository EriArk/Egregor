# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Cue=preload("res://addons/avatar/interaction_cue.gd")
## Context for the character only. Stations, editors and the cockpit own their own pad.
var ship
var wheel:=false
const ICONS={"Hands":"user","Scanner":"scan","Rod":"fish","Pulse":"charge","Decorate":"modules","Rations":"tea"}
var choices:Array[String]=[]
var selection:=-1
var ability:=0
var ability_held:=false
var ability_used:=false
var swap_time:=-1.0
var mark_time:=-1.0
var marker:Label3D
var last_hit:=-1000
const POWERS:=["Shield pulse","Jetpack"]

func _ready() -> void:
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 mouse_filter=MOUSE_FILTER_IGNORE
 hide()

func available() -> bool:
 return ship._on_deck() or ship.kit.available()

func reset() -> void:
 wheel=false;ability_held=false;ability_used=false;swap_time=-1;mark_time=-1
 if is_instance_valid(ship) and is_instance_valid(ship.walker):
  ship.walker.gear_open=false;ship.walker.pad_overlay=false;ship.walker.pad_jet=false;ship.walker.pad_crouch_time=-1
  ship.walker.pad_roll=false;ship.walker.field_sprinting=false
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

func power(index:int) -> void:
 ability=index
 if index==0:ship.walker.recharge_shield()
 else:ship.walker.pad_jet=true
 queue_redraw()

func strike(heavy:bool) -> void:
 var now:=Time.get_ticks_msec()
 if now<last_hit:return
 last_hit=now+(600 if heavy else 330)
 var w:ShipWalker=ship.walker
 if w.motion:w.motion.action("Punch_Cross" if heavy else "Punch_Jab")
 if ship.outside and ship.hare.is_visible_in_tree() and ship.hare.animal.visible:
  var delta:Vector3=ship.hare.animal.global_position-w.global_position
  if delta.length()<2 and delta.dot(-w.camera.global_basis.z)>0:ship.hare.spook()

func open_gear() -> void:
 choices.assign(ship.kit.NAMES if ship.outside else ["Decorate"])
 choices.append("Rations");wheel=true;selection=-1;ship.walker.gear_open=true;ship.walker.pad_overlay=true
 show();queue_redraw()

func finish_gear() -> void:
 var entry:="" if selection<0 else choices[selection]
 wheel=false;ship.walker.gear_open=false;ship.walker.pad_overlay=false;hide()
 if entry=="Rations":ship._open_galley(true)
 elif entry=="Decorate":ship._edit(true)
 elif selection>=0:ship.kit.select_slot(selection)

func route(e:InputEvent) -> bool:
 if not available():return false
 if not e is InputEventJoypadButton:return false
 var key:int=e.button_index
 var w:ShipWalker=ship.walker
 if wheel:
  if key==JOY_BUTTON_DPAD_DOWN and not e.pressed:finish_gear()
  return key!=JOY_BUTTON_START
 if key==JOY_BUTTON_RIGHT_SHOULDER:
  if e.pressed:
   ability_held=true;ability_used=false;w.pad_overlay=true;show();queue_redraw()
  elif ability_held:
   if not ability_used:
    if ability==0:power(0)
   ability_held=false;w.pad_overlay=false;w.pad_jet=false;hide()
  return true
 if ability_held:
  if key in [JOY_BUTTON_A,JOY_BUTTON_X]:
   ability_used=true
   if e.pressed:power(0 if key==JOY_BUTTON_A else 1)
   elif key==JOY_BUTTON_X:w.pad_jet=false
  return key!=JOY_BUTTON_START
 match key:
  JOY_BUTTON_LEFT_STICK:
   if e.pressed:w.field_sprinting=not w.field_sprinting
  JOY_BUTTON_LEFT_SHOULDER:
   if e.pressed:w.pad_crouch_time=0;w.pad_crouch_moving=w.motor.actual_speed>.15
   else:
    w.pad_roll=w.pad_crouch_moving and w.pad_crouch_time>=0 and w.pad_crouch_time<.18
    w.pad_crouch_time=-1
  Cue.JUMP_BUTTON:pass # Jump is sampled by the physics step.
  JOY_BUTTON_B,JOY_BUTTON_RIGHT_STICK:
   if e.pressed:
    if key==JOY_BUTTON_RIGHT_STICK and ship.outside and ship.kit.slot==3:ship.kit.fire_pulse(true)
    else:strike(key==JOY_BUTTON_RIGHT_STICK)
  Cue.USE_BUTTON:
   if e.pressed:ship.kit.context_action()
  JOY_BUTTON_Y:
   if ship.outside:
    if e.pressed:swap_time=0
    elif swap_time>=0:
     ship.kit.select_slot(ship.kit.last_device if ship.kit.slot==3 else 3);swap_time=-1
  JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT:
   if e.pressed:
    ability=posmod(ability+(-1 if key==JOY_BUTTON_DPAD_LEFT else 1),POWERS.size());ship.notify(POWERS[ability])
  JOY_BUTTON_DPAD_UP:
   if e.pressed:mark_time=0
   elif mark_time>=0:mark();mark_time=-1
  JOY_BUTTON_DPAD_DOWN:
   if e.pressed:open_gear()
  _:return false
 return true

func _physics_process(dt:float) -> void:
 if not available():
  if wheel or ability_held or swap_time>=0 or mark_time>=0:reset()
  return
 if swap_time>=0:
  swap_time+=dt
  if swap_time>=.38:ship.kit.select_slot(0);swap_time=-1
 if mark_time>=0:
  mark_time+=dt
  if mark_time>=.45:clear_marker();mark_time=-1
 if wheel:
  var axis:Vector2=ship.walker.sticks.look_stick()
  if axis.length()<.4:axis=ship.walker.sticks.move_stick()
  if axis.length()>.4:
   var next:=posmod(roundi((axis.angle()+PI/2)*choices.size()/TAU),choices.size())
   if next!=selection:selection=next;queue_redraw()
 elif ability_held and ability==1 and not ability_used:ship.walker.pad_jet=true

func _draw() -> void:
 var font:=ThemeDB.fallback_font
 var center:=size*.5
 if wheel:
  draw_circle(center,153,Color(Deck.BG,.96),true,-1,true)
  draw_arc(center,152,0,TAU,80,Deck.LINE,2,true)
  for i in choices.size():
   var angle:=TAU*i/choices.size()
   var offset:=Vector2.UP.rotated(angle)
   var p:=center+offset*95
   if i==selection:
    draw_circle(p,44,Deck.SELECTED,true,-1,true)
    draw_arc(center,149,angle-PI*.5-.24,angle-PI*.5+.24,16,Deck.GOLD,4,true)
   Deck.Icons.draw(self,ICONS.get(choices[i],"bag"),p-Vector2(0,11),27,Deck.GOLD if i==selection else Deck.AQUA)
   draw_string(font,p+Vector2(-50,24),choices[i],HORIZONTAL_ALIGNMENT_CENTER,100,17,Deck.GOLD if i==selection else Deck.INK)
  Deck.Icons.draw(self,"bag",center,25,Deck.MUTED)
 elif ability_held:
  var keys=ship.prompts
  draw_rect(Rect2(center.x-194,size.y-95,388,37),Color(Deck.BG,.96))
  for i in 2:
   var at:=Vector2(center.x-164+i*188,size.y-76)
   Deck.Icons.pad_button(self,keys.button_name(JOY_BUTTON_A if i==0 else JOY_BUTTON_X),at,Deck.GOLD,Deck.BG)
   draw_string(font,at+Vector2(22,6),"Shield pulse" if i==0 else "Hold jetpack",HORIZONTAL_ALIGNMENT_LEFT,150,18,Deck.INK)
