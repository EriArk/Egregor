# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal command(text:String)
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
const GROUPS=[[0,1,7,8,9],[2,3,4,5,6],[10,11,12,13,14]]
const LABELS=["Features","Outfit","Colours"]
var tabs:Array[Button]=[]
var fields:Array[Button]=[]
var swatches:=HBoxContainer.new()
var viewport:=SubViewport.new()
var camera:=Camera3D.new()
var character:Node3D
var model_hash:=""
var group:=0
var slot:=0
var rows:Array=[]
var save:Button
var message:=Label.new()
var turn:=0.0
var focused:=false

func _ready() -> void:
 size=Vector2(1280,720)
 var bg:=ColorRect.new();bg.size=size;bg.color=Color("071529df");add_child(bg)
 var heading:=Label.new();heading.text="Pilot appearance";heading.position=Vector2(62,48)
 heading.add_theme_font_size_override("font_size",34);Deck.heading(heading,"user");add_child(heading)
 var display:=SubViewportContainer.new();display.position=Vector2(35,105);display.size=Vector2(526,504);add_child(display)
 viewport.size=Vector2i(display.size);viewport.transparent_bg=true;viewport.own_world_3d=true
 viewport.msaa_3d=Viewport.MSAA_4X;display.add_child(viewport)
 viewport.add_child(camera);camera.fov=32
 for spec in [[Vector3(-25,-30,5),1.5],[Vector3(-18,152,10),1.0],[Vector3(10,40,0),.45]]:
  var light:=DirectionalLight3D.new()
  light.rotation_degrees=spec[0];light.light_energy=spec[1];viewport.add_child(light)
 var panel:=Panel.new();Deck.panel(panel);panel.position=Vector2(565,70);panel.size=Vector2(652,572);add_child(panel)
 for i in 3:
  var b:=_button(LABELS[i],Vector2(588+205*i,94),Vector2(196,48),["user","wardrobe","paint"][i],_group.bind(i))
  tabs.append(b)
 for i in 5:
  var y:=166+i*63
  _button("",Vector2(588,y),Vector2(52,53),"back",_step.bind(i,-1))
  var b:=_button("",Vector2(649,y),Vector2(484,53),"",_step.bind(i,1))
  b.focus_entered.connect(_focus.bind(i))
  fields.append(b)
  _button("",Vector2(1141,y),Vector2(52,53),"next",_step.bind(i,1))
 swatches.position=Vector2(589,486);add_child(swatches)
 _button("Discard",Vector2(588,558),Vector2(223,59),"back",_send.bind("discard"))
 save=_button("Save appearance",Vector2(823,558),Vector2(370,59),"assigned",_send.bind("save"))
 _button("Turn left",Vector2(110,612),Vector2(173,44),"back",_turn.bind(-1))
 _button("Turn right",Vector2(298,612),Vector2(173,44),"next",_turn.bind(1))
 message.position=Vector2(590,656);message.add_theme_color_override("font_color",Deck.MUTED);add_child(message)

func _send(text:String) -> void:command.emit(text)

func _button(text:String,pos:Vector2,extent:Vector2,icon:String,action:Callable) -> Button:
 var b:=Button.new();add_child(b);b.text=text;b.position=pos;b.size=extent
 Deck.button(b,icon);b.pressed.connect(action)
 b.add_theme_stylebox_override("focus",Deck.frame(Color.TRANSPARENT,Deck.GOLD,4,4,10,2))
 return b

func _group(index:int) -> void:
 group=posmod(index,3);_focus(0);fields[0].grab_focus()

func _turn(direction:int) -> void:turn+=direction*PI/4

func _focus(index:int) -> void:
 slot=index
 if rows.is_empty():return
 for i in 3:Deck.selection(tabs[i],group==i)
 for i in 5:
  var row:Dictionary=rows[GROUPS[group][i]]
  var text:=str(row.detail).replace("-"," ").capitalize()
  if not row.colour.is_empty():text="%d / %d"%[row.choices.find(row.detail)+1,row.choices.size()]
  fields[i].text=row.title+"     ·     "+text
  Deck.selection(fields[i],slot==i)
 for child in swatches.get_children():swatches.remove_child(child);child.queue_free()
 var field:int=GROUPS[group][slot]
 var current:Dictionary=rows[field]
 if not current.colour.is_empty():
  for shade in current.choices:
   var btn:=Button.new();btn.custom_minimum_size=Vector2(48,43);btn.focus_mode=FOCUS_NONE
   for state in ["normal","hover","pressed"]:
    btn.add_theme_stylebox_override(state,Deck.frame(Color(shade),Deck.INK if current.detail==shade else Deck.LINE,2,2,12,4 if current.detail==shade else 1))
   btn.pressed.connect(_choose.bind(field,shade));swatches.add_child(btn)
 var close:=group==0
 camera.position=Vector3(0,.77 if close else .5,1.09 if close else 2.04)

func _choose(index:int,value:String) -> void:
 save.disabled=true
 _send("choose %d %s"%[index,value])

func _step(index:int,direction:int) -> void:
 if rows.is_empty():return
 _focus(index)
 var key:int=GROUPS[group][index]
 var row:Dictionary=rows[key]
 _choose(key,row.choices[posmod(row.choices.find(row.detail)+direction,row.choices.size())])

func present(data:Dictionary) -> void:
 rows=data.rows;_focus(slot)
 if not focused:focused=true;fields[0].grab_focus()
 var spec:Dictionary=data.preview
 var next:=str(spec.get("sha256",""))
 if next!="" and next!=model_hash:
  var model:=Presenter.from_descriptor(spec)
  if model:
   if is_instance_valid(character):character.queue_free()
   character=model;viewport.add_child(model);model_hash=next
 save.disabled=data.rendering or data.busy or next=="" or model_hash!=next
 message.text="Updating preview…" if data.rendering else "← →   Change      ·      Q / E   Category      ·      Drag to turn"
 if not Input.get_connected_joypads().is_empty():message.text="D-pad   Change     ·     L1 / R1   Category     ·     Right stick   Turn"
 if save.disabled and not data.rendering:message.text="Waiting for your pilot…"

func clear() -> void:
 if is_instance_valid(character):character.queue_free();character=null
 model_hash="";group=0;slot=0;focused=false;turn=0

func _process(delta:float) -> void:
 if not visible or not is_instance_valid(character):return
 for pad in Input.get_connected_joypads():
  var axis:=Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X)
  if absf(axis)>.18:turn+=axis*delta*3
 character.rotation.y=turn

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree():return
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT and event.position.x<global_position.x+size.x*.44*scale.x:
  turn+=event.relative.x*.012;return
 var key:int=event.keycode if event is InputEventKey and event.pressed else 0
 var pad:int=event.button_index if event is InputEventJoypadButton and event.pressed else -1
 if event.is_action_pressed("ui_cancel"):_send("discard")
 elif key==KEY_Q or pad==JOY_BUTTON_LEFT_SHOULDER:_group(group-1)
 elif key==KEY_E or pad==JOY_BUTTON_RIGHT_SHOULDER:_group(group+1)
 elif fields.has(get_viewport().gui_get_focus_owner()) and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
  _step(slot,-1 if event.is_action_pressed("ui_left",true) else 1)
 else:return
 get_viewport().set_input_as_handled()
