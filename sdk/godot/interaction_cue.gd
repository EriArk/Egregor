# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Shared on-foot affordance. Games decide what is actionable and dispatch input.
## A release belongs only to the target that was under the original press.
signal used(station:String)
signal secondary_used(station:String)
signal device_changed
const INK:=Color("#173136")
const PAPER:=Color("#f4efdd")
const GOLD:=Color("#edd099")
const USE_BUTTON:=JOY_BUTTON_X
const JUMP_BUTTON:=JOY_BUTTON_A
const USE_KEY:=KEY_F
var gamepad:=false
var touch:=false
var family:="nintendo"
var configured_family:=""
var active_pad:=-1
var bubble:=Button.new()
var secondary:=Button.new()
var tail:=Polygon2D.new()
var station:=""
var pressed_station:=""
var pressed_button:Button
var footprint:=Vector2.ZERO

# Draw the four shapes even on exports whose system font has no controller glyphs.
class Badge extends Control:
 var text:=""
 var rounded:=false
 var tapping:=false
 func update_icon(symbol:String,pad:bool,finger:bool) -> void:
  if text==symbol and rounded==pad and tapping==finger:return
  text=symbol;rounded=pad;tapping=finger;queue_redraw()

 func _draw() -> void:
  if rounded or tapping:draw_circle(Vector2(13,13),13,GOLD,true,-1,true)
  else:
   var cap:=StyleBoxFlat.new();cap.bg_color=GOLD;cap.set_corner_radius_all(4)
   draw_style_box(cap,Rect2(0,0,26,26))
  if tapping:
   draw_arc(Vector2(13,10),6,0,TAU,24,INK,1.6,true)
   draw_line(Vector2(13,10),Vector2(13,21),INK,3.5,true)
   return
  match text:
   "○":draw_arc(Vector2(13,13),7,0,TAU,32,INK,2.3,true)
   "□":draw_rect(Rect2(7,7,12,12),INK,false,2.3,true)
   "△":draw_polyline(PackedVector2Array([Vector2(13,5),Vector2(21,19),Vector2(5,19),Vector2(13,5)]),INK,2.2,true)
   "×":
    draw_line(Vector2(7,7),Vector2(19,19),INK,2.5,true)
    draw_line(Vector2(19,7),Vector2(7,19),INK,2.5,true)
   _:
    var font:=get_theme_default_font()
    var points:=13 if text.length()>1 else 17
    var baseline:=13+(font.get_ascent(points)-font.get_descent(points))*.5
    draw_string(font,Vector2(0,roundf(baseline)),text,HORIZONTAL_ALIGNMENT_CENTER,26,points,INK)

var mark:=Badge.new()
var alt_mark:=Badge.new()

func read_family() -> Dictionary:
 var path:=OS.get_environment("XDG_RUNTIME_DIR").path_join("traineros-shell-input.json")
 if FileAccess.file_exists(path):
  var state=JSON.parse_string(FileAccess.get_file_as_string(path))
  if state is Dictionary:
   configured_family=str(state.get("family",""))
   if configured_family!="":family=configured_family
   return state
 return {}

func _select_pad(id:int) -> void:
 active_pad=id
 if configured_family!="":return
 var device:=Input.get_joy_name(id).to_lower()
 if "playstation" in device or "dualshock" in device or "dualsense" in device:family="playstation"
 elif "switch" in device or "nintendo" in device or "joy-con" in device:family="nintendo"
 elif "xbox" in device or not OS.has_feature("arm64"):family="xbox"
 else:family="nintendo"

func action_symbol() -> String:
 return button_name(USE_BUTTON) if gamepad else OS.get_keycode_string(USE_KEY)

func _connection_changed(id:int,connected:bool) -> void:
 if connected or id!=active_pad:return
 active_pad=-1
 var pads:=Input.get_connected_joypads()
 if not pads.is_empty():_select_pad(pads[0])
 else:gamepad=false
 device_changed.emit()

func _input(event:InputEvent) -> void:
 var pad:bool=event is InputEventJoypadButton and event.pressed
 if event is InputEventJoypadMotion:
  pad=event.axis_value>.35 if event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT] else absf(event.axis_value)>.35
 var finger:bool=event is InputEventScreenTouch and event.pressed
 var keyboard:bool=event is InputEventKey and event.pressed
 if event.device!=InputEvent.DEVICE_ID_EMULATION:
  keyboard=keyboard or event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.relative.length_squared()>4
 if not (pad or finger or keyboard):return
 if gamepad==pad and touch==finger and (not pad or active_pad==event.device):return
 if pad:_select_pad(event.device)
 gamepad=pad;touch=finger
 device_changed.emit()

func button_name(index:int) -> String:
 var faces:Array={"playstation":["×","○","□","△"],"nintendo":["B","A","Y","X"],"generic":["↓","→","←","↑"]}.get(family,["A","B","X","Y"])
 if index>=0 and index<4:return faces[index]
 if index==JOY_BUTTON_DPAD_LEFT:return "◀"
 if index==JOY_BUTTON_DPAD_RIGHT:return "▶"
 if index==JOY_BUTTON_RIGHT_STICK:return "R3"
 if index==JOY_BUTTON_BACK:return {"playstation":"Share","xbox":"View","steam":"View"}.get(family,"Select")
 if index==JOY_BUTTON_LEFT_SHOULDER:return {"xbox":"LB","steam":"LB","nintendo":"L"}.get(family,"L1")
 if index==JOY_BUTTON_RIGHT_SHOULDER:return {"xbox":"RB","steam":"RB","nintendo":"R"}.get(family,"R1")
 return "Start" if index==JOY_BUTTON_START else ""

static func skin(color:Color,radius:int,horizontal:int,vertical:int) -> StyleBoxFlat:
 var style:=StyleBoxFlat.new();style.bg_color=color;style.set_corner_radius_all(radius)
 style.content_margin_left=horizontal;style.content_margin_right=horizontal
 style.content_margin_top=vertical;style.content_margin_bottom=vertical
 return style

func _ready() -> void:
 set_anchors_and_offsets_preset(PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_IGNORE
 read_family()
 var pads:=Input.get_connected_joypads()
 gamepad=not pads.is_empty()
 if gamepad:_select_pad(pads[0])
 Input.joy_connection_changed.connect(_connection_changed)
 tail.polygon=PackedVector2Array([Vector2(-7,-1),Vector2(7,-1),Vector2(0,7)])
 tail.color=INK;tail.hide();add_child(tail)
 _prepare(bubble,mark);_prepare(secondary,alt_mark)

func _prepare(button:Button,icon:Badge) -> void:
 button.focus_mode=FOCUS_NONE;button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 for state in ["normal","hover","pressed"]:
  var base:=skin({"normal":INK,"hover":Color("#245053"),"pressed":Color("#346662")}[state],10,14,8)
  base.content_margin_left=45;base.shadow_color=Color(0,0,0,0.25);base.shadow_size=2
  button.add_theme_stylebox_override(state,base)
 for key in ["font_color","font_hover_color","font_pressed_color"]:button.add_theme_color_override(key,PAPER)
 button.add_theme_font_size_override("font_size",18)
 button.custom_minimum_size.y=44;button.hide();add_child(button)
 icon.mouse_filter=MOUSE_FILTER_IGNORE;icon.position=Vector2(10,9);icon.size=Vector2(26,26);button.add_child(icon)
 button.button_down.connect(func():pressed_station=station;pressed_button=button)
 button.pressed.connect(_activate.bind(button))

func _activate(button:Button) -> void:
 if station=="" or station!=pressed_station or pressed_button!=button or not button.is_visible_in_tree():return
 pressed_station=""
 if button==bubble:used.emit(station)
 else:secondary_used.emit(station)

func clear_world() -> void:
 station="";pressed_station="";bubble.hide();secondary.hide();tail.hide()

func present(id:String,caption:String,camera:Camera3D,at:Vector3,character:Vector3,symbol:String,alt_caption:="",alt_symbol:="") -> void:
 if id!=station or caption!=bubble.text or alt_caption!=secondary.text:
  pressed_station=""
  bubble.text=caption;bubble.reset_size()
  secondary.text=alt_caption;secondary.reset_size()
  footprint=bubble.size
  if alt_caption!="":footprint.x+=secondary.size.x+6
 station=id
 mark.update_icon(symbol,gamepad,touch)
 if alt_caption!="":alt_mark.update_icon(alt_symbol,gamepad,touch)
 var safe:=Rect2(Vector2.ZERO,size).grow(-10)
 var factor:=minf(1.0,maxf(1.0,safe.size.x)/footprint.x)
 var span:=footprint*factor
 var head:=Vector2.INF if camera.is_position_behind(character) else camera.unproject_position(character)
 for point in [at,character]:
  if camera.is_position_behind(point):continue
  var tip:=camera.unproject_position(point)
  if not safe.has_point(tip) or tip.y-span.y-8<safe.position.y:continue
  var left:=clampf(tip.x-span.x/2,safe.position.x,safe.end.x-span.x)
  # At close range a low target (e.g. a seat) can project directly onto the visitor.
  if head.x>=left-20 and head.x<=left+span.x+20 and head.y<tip.y and head.y-span.y-8>=safe.position.y:
   tip.y=head.y
  bubble.scale=Vector2.ONE*factor
  bubble.position=Vector2(left,tip.y-span.y-8).round()
  secondary.visible=alt_caption!=""
  if secondary.visible:
   secondary.scale=bubble.scale;secondary.position=bubble.position+Vector2((bubble.size.x+6)*factor,0)
  var tip_x:=clampf(tip.x,bubble.position.x+10,bubble.position.x+bubble.size.x*factor-10)
  tail.position=Vector2(tip_x,bubble.position.y+span.y)
  bubble.show();tail.show();return
 clear_world()
