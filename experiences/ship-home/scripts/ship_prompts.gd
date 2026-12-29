# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/interaction_cue.gd"
const Paper=preload("world_paper.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
# Preserve the last non-touch bindings on a decision strip. Tapping a
# blank area or handing off between pad and screen cannot hide the help.
var _pad_before_touch:=false

func legend_pad()->bool:
 return gamepad or (touch and _pad_before_touch)

func _input(e:InputEvent):
 if e is InputEventMouse and e.device==preload("menu_pointer.gd").DEVICE:return
 if not touch and e is InputEventScreenTouch and e.pressed:_pad_before_touch=gamepad
 super(e)

var bindings
var strip:=PanelContainer.new()
var commands:=HBoxContainer.new()
var last_actions:Array=[]
var strip_pad:=false

func _ready() -> void:
 super()
 var display=get_node("/root/GameDisplay")
 display.shell_family=configured_family
 display.changed.connect(_refresh_layout)
 _refresh_layout()
 process_mode=Node.PROCESS_MODE_ALWAYS
 device_changed.connect(func():last_actions=[])
 strip.mouse_filter=MOUSE_FILTER_IGNORE;strip.add_theme_stylebox_override("panel",Deck.frame(Color(Deck.BG,.96),Deck.LINE,12,6,10))
 add_child(strip);strip.hide()
 commands.mouse_filter=MOUSE_FILTER_IGNORE;commands.add_theme_constant_override("separation",18);strip.add_child(commands)

# The prompt belongs to the current activity. Restore the existing deck
# colours in flight and at engineering controls, even after a paper overlay.
var technical:=true
const PROMPT_STATES:=["normal","hover","pressed","hover_pressed"]
var _originals:={}
var _light:={}

func instrument(active:bool)->void:
 if technical==active:return
 technical=active
 if _originals.is_empty():
  _originals.strip=strip.get_theme_stylebox("panel")
  _light.strip=Paper.paper(Paper.SURFACE,16,true,12,6)
  for state in PROMPT_STATES:
   var ship_style:=bubble.get_theme_stylebox("pressed" if state=="hover_pressed" else state)
   _originals[state]=ship_style
   var tint:=Paper.SURFACE if state=="normal" else Paper.FERN if state=="hover" else Paper.SELECTED
   var skin_paper:=Paper.frame(tint,Paper.LINE if state=="normal" else Paper.HONEY,14,8,19,1 if state=="normal" else 2)
   skin_paper.content_margin_left=45
   skin_paper.shadow_color=Color("15292840")
   skin_paper.shadow_offset=Vector2(0,3);skin_paper.shadow_size=3
   _light[state]=skin_paper
 var styles:=_originals if technical else _light
 tail.color=INK if technical else Paper.SURFACE
 for key in [bubble,secondary]:
  for state in PROMPT_STATES:
   key.add_theme_stylebox_override(state,styles[state])
   key.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",PAPER if technical else Paper.INK)
  if technical:key.remove_theme_font_override("font")
  else:key.add_theme_font_override("font",Paper.face(900))
 strip.add_theme_stylebox_override("panel",styles.strip)
 last_actions=[]

func status_chip(label:Label)->void:
 label.mouse_filter=MOUSE_FILTER_IGNORE
 label.add_theme_stylebox_override("normal",Paper.paper(Paper.SURFACE,17,true,14,8))
 label.add_theme_color_override("font_color",Paper.INK)
 label.add_theme_font_override("font",Paper.face(850))
 label.add_theme_font_size_override("font_size",18)
 label.autowrap_mode=TextServer.AUTOWRAP_OFF
 label.max_lines_visible=4
 label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func status_text(label:Label,value:String)->void:
 # Label.reset_size() with autowrap measures the old (initially zero)
 # width. Shape once at the actual safe width, then let the unwrapped
 # label shrink in both dimensions, even on the first frame of a notice.
 var available:=clampf(size.x-48.,120.,640.)
 var locale:=preload("game_language.gd").current()
 if label.text!="" and label.get_meta(&"notice","")==value and label.get_meta(&"span",0.)==available and label.get_meta(&"language","")==locale:return
 label.set_meta(&"notice",value);label.set_meta(&"span",available);label.set_meta(&"language",locale)
 var font:=Paper.face(850)
 label.add_theme_font_override("font",font)
 var block:=TextParagraph.new()
 block.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
 block.width=available-label.get_theme_stylebox("normal").get_minimum_size().x-4.
 block.add_string(value,font,label.get_theme_font_size("font_size"),locale)
 var lines:=PackedStringArray()
 var width:=0.
 for i in block.get_line_count():
  width=maxf(width,ceilf(block.get_line_size(i).x))
  var span:=block.get_line_range(i)
  lines.append(value.substr(span.x,span.y-span.x).strip_edges())
 label.custom_minimum_size.x=minf(available,width+available-block.width)
 label.text="\n".join(lines)
 label.reset_size()

func _refresh_layout():
 var next:String=get_node("/root/GameDisplay").pad_family(active_pad)
 if family!=next:
  family=next;device_changed.emit()

func _select_pad(id:int)->void:
 active_pad=id
 family=get_node("/root/GameDisplay").pad_family(id)

func menu_key(confirm:bool)->String:
 var south:bool=family in ["xbox","steam","playstation"]
 return button_name(JOY_BUTTON_A if south==confirm else JOY_BUTTON_B)

func action_symbol() -> String:
 if not bindings:return super()
 return button_name(bindings.physical(2,USE_BUTTON)) if gamepad else bindings.caption(0,6)

func glyph(action:String) -> String:
 if action=="field_interact":return action_symbol()
 if action=="field_swap" and not bindings:return button_name(JOY_BUTTON_Y) if gamepad else "Z"
 if action=="field_swap" and bindings:
  return button_name(bindings.physical(2,JOY_BUTTON_Y)) if gamepad else bindings.caption(0,14)
 if action=="tool_primary":
  if gamepad:return trigger(false)
  return bindings.caption(0,10) if bindings else "LMB"
 if action=="tune_tool":return "↔" if gamepad else (bindings.caption(0,20) if bindings else "R")
 if action=="heavy_tool":
  if gamepad:return button_name(bindings.physical(2,JOY_BUTTON_RIGHT_STICK) if bindings else JOY_BUTTON_RIGHT_STICK)
  return bindings.caption(0,19) if bindings else "H"
 if action=="eva_boost":
  if gamepad:return button_name(bindings.physical(2,JOY_BUTTON_LEFT_STICK) if bindings else JOY_BUTTON_LEFT_STICK)
  return bindings.caption(0,4) if bindings else "Shift"
 if action=="eva_back":return button_name(JOY_BUTTON_A) if gamepad else glyph("cancel_ship")
 if action in ["field_jump","field_crouch"]:
  var jump:=action=="field_jump"
  if gamepad:
   var key:=JUMP_BUTTON if jump else JOY_BUTTON_LEFT_SHOULDER
   return button_name(bindings.physical(2,key) if bindings else key)
  if bindings:return bindings.caption(0,5 if jump else 7)
 if action in ["kite_boost","kite_mark","kite_recall","kite_fire","kite_group"]:
  var i:=["kite_boost","kite_mark","kite_recall","kite_fire","kite_group"].find(action)
  if gamepad:
   if i==3:return trigger(false)
   var key:int=[JOY_BUTTON_LEFT_STICK,JOY_BUTTON_X,JOY_BUTTON_B,-1,JOY_BUTTON_Y][i]
   return button_name(bindings.physical(3,key) if bindings else key)
  return bindings.caption(1,[14,20,15,18,22][i]) if bindings else ["Shift","T","Enter","F / LMB","G"][i]
 if gamepad:
  if action in ["ui_accept","interact","confirm_place"]:return menu_key(true)
  if action in ["ui_cancel","cancel_ship"]:return menu_key(false)
 if bindings and not gamepad:
  if action=="quick_ship":return bindings.caption(0,16)
  if action=="kite_power":return bindings.caption(1,12)
  if action=="kite_brake":return bindings.caption(1,13)
  if action=="field_aim":return bindings.caption(0,11)
  if action=="field_use":return bindings.caption(0,15)+" / "+bindings.caption(0,10)
  if action in ["interact","field_interact"]:return action_symbol()
 match action:
  "kite_power":return trigger(true) if gamepad else "[ ]"
  "kite_brake":return button_name(JOY_BUTTON_RIGHT_SHOULDER) if gamepad else "Tab"
  "field_aim":return trigger(true) if gamepad else "RMB"
  "field_use":return trigger(false) if gamepad else "G / LMB"
  "activity_use":return glyph("interact") if gamepad else "LMB / Space"
  "activity_select":return "↔" if gamepad else "A D / Wheel"
  "fish_release":return glyph("pick_item") if gamepad else "X"
  "fish_reel":return trigger(false) if gamepad else "LMB / Space"
  "fish_hook":return trigger(true) if gamepad else "RMB / R"
  "fish_angle":return "LS / RS" if gamepad else "Mouse / A D"
  "vertical":return "↕"
  "ui_up":return "↑"
  "horizontal":return "↔"
  "grid":return "↔ ↕"
  "turn":return "RS"
  "throttle":return trigger(true)+" "+button_name(JOY_BUTTON_RIGHT_SHOULDER) if gamepad else "[ ]"
  "next_item":return button_name(JOY_BUTTON_RIGHT_SHOULDER) if gamepad else "]"
  "tab_pair":return button_name(JOY_BUTTON_LEFT_SHOULDER)+"  "+button_name(JOY_BUTTON_RIGHT_SHOULDER) if gamepad else "[ ]"
  "decor_offset":return glyph("category_pair") if gamepad else "R / C"
  "category_pair":return trigger(true)+"  "+trigger(false) if gamepad else ", ."
  "rotation":return "← →" if gamepad else "Q E"
 for event in InputMap.action_get_events(action):
  if gamepad and event is InputEventJoypadButton:
   return button_name(event.button_index)
  if not gamepad and event is InputEventKey:
   return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode).replace("Escape","Esc")
 return ""

func badge(label:Label,action:String) -> void:
 var symbol:=glyph(action)
 label.text=symbol;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.custom_minimum_size=Vector2(26,26)
 label.add_theme_font_size_override("font_size",16);label.add_theme_color_override("font_color",INK)
 var is_face:=gamepad and (symbol in ["A","B","X","Y","×","○","□","△"] or (symbol in Deck.Icons.FACE_DIRECTIONS and action!="ui_up"))
 var icon:Badge=label.get_node_or_null("FaceIcon")
 if is_face:
  if not icon:
   icon=Badge.new();icon.name="FaceIcon";icon.mouse_filter=MOUSE_FILTER_IGNORE
   label.add_child(icon);icon.set_anchors_preset(PRESET_CENTER)
   icon.offset_left=-13;icon.offset_right=13;icon.offset_top=-13;icon.offset_bottom=13
  icon.show();icon.update_icon(symbol,true,false)
  label.text="";label.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
 else:
  if icon:icon.hide()
  label.add_theme_stylebox_override("normal",skin(GOLD,5,6,1))
 label.reset_size()

func button_hint(b:Button,action:String) -> void:
 var key:=Label.new();b.add_child(key);key.mouse_filter=MOUSE_FILTER_IGNORE
 for state in ["normal","hover","pressed","disabled","hover_pressed"]:
  var shape:=b.get_theme_stylebox(state).duplicate()
  shape.content_margin_left=47
  b.add_theme_stylebox_override(state,shape)
 var update:=func():
  badge(key,action);key.visible=not touch
  if action=="quick_ship":
   var left:=6 if touch else ceili(key.size.x)+14
   for state in ["normal","hover","pressed","disabled","hover_pressed"]:
    b.get_theme_stylebox(state).content_margin_left=left
  key.position=Vector2(5 if action=="quick_ship" else 23-key.size.x*.5,(b.size.y-key.size.y)*.5).round()
 device_changed.connect(update)
 b.resized.connect(update)
 update.call()

func show_world(id:String,caption:String,camera:Camera3D,at:Vector3,character:Vector3,action:="interact") -> void:
 if focus_id!="":clear_world()
 present(id,caption,camera,at,character,glyph(action))

func show_rest(w,anchor:Node3D,field:bool) -> void:
 var tip:=anchor.global_position+Vector3.UP*(.65 if w.resting_in_bed else 1.06)
 var caption:String=w.rest_caption()
 var body:Vector3=w.position+Vector3.UP
 if w.campus_rest:
  caption=preload("game_language.gd").t(caption,"campus-break")
  if w.resting_in_bed:tip+=anchor.global_basis.x*.45
  body=tip-Vector3.UP*.25
 show_world("stand",caption,w.camera,tip,body,"field_interact" if gamepad or field else "interact")
 actions([])

func actions(rows:Array) -> void:
 strip.visible=not rows.is_empty()
 if rows.is_empty():return
 if rows!=last_actions or strip_pad!=gamepad:
  last_actions=rows.duplicate();strip_pad=gamepad
  for node in commands.get_children():commands.remove_child(node);node.queue_free()
  for row in rows:
   var pair:=HBoxContainer.new();pair.mouse_filter=MOUSE_FILTER_IGNORE;pair.add_theme_constant_override("separation",6)
   var keys:Array=row[0] if row[0] is Array else [row[0]]
   for action in keys:
    if pair.get_child_count():
     var plus:=Label.new();plus.text="+";plus.add_theme_color_override("font_color",PAPER if technical else Paper.INK);pair.add_child(plus)
    var key:=Label.new();badge(key,action);pair.add_child(key)
   var caption:=Label.new();caption.text=row[1];caption.add_theme_font_size_override("font_size",17);caption.add_theme_color_override("font_color",PAPER if technical else Paper.INK)
   if not technical:caption.add_theme_font_override("font",Paper.face(850))
   pair.add_child(caption)
   commands.add_child(pair)
  strip.reset_size()
 var factor:=minf(1.0,maxf(1.0,size.x-24)/strip.size.x)
 strip.scale=Vector2.ONE*factor
 strip.position=(size-strip.size*factor-Vector2(18,12)).round()

# A steady target above the controls for actions performed while aiming.
# The world bubble already owns the current input family and face icons.
var focus_id:=""
var hold_required:=false
var pointer_id:=-1
var pointer_target:=""
const MOUSE_POINTER:=-2

func cancel_pointer() -> void:
 pointer_id=-1;pointer_target=""

func clear_world() -> void:
 focus_id=""
 cancel_pointer()
 super()

func show_focus(id:String,caption:String,action:String,hold:=false) -> void:
 if focus_id!=id or hold_required!=hold:
  cancel_pointer();pressed_station=""
 focus_id=id;station=id;hold_required=hold
 var symbol:=glyph(action)
 # Wide custom bindings must never get clipped in a 26 px keycap.
 if not gamepad and not touch and symbol.length()>3:
  caption=symbol+"   ·   "+caption
  symbol="·"
 if bubble.text!=caption:
  bubble.text=caption;bubble.reset_size()
 footprint=bubble.size
 tail.hide();secondary.hide()
 mark.update_icon(symbol,gamepad,touch)
 var factor:=minf(1.,maxf(1.,size.x-32.)/bubble.size.x)
 bubble.scale=Vector2.ONE*factor
 bubble.position=Vector2((size.x-bubble.size.x*factor)*.5,size.y-70.-bubble.size.y*factor).round()
 bubble.show()

func holding(id:String) -> bool:
 return hold_required and id!="" and pointer_target==id and focus_id==id and bubble.is_visible_in_tree()

# Gameplay consumes input before GUI dispatch (including touch on EVA).
# Capture a single contact. Releasing over a new object cannot activate it.
func pointer(event:InputEvent) -> bool:
 if focus_id=="" or not bubble.is_visible_in_tree():return false
 var finger:=event is InputEventScreenTouch or event is InputEventScreenDrag
 var mouse:=event is InputEventMouseButton or event is InputEventMouseMotion
 if not finger and not mouse:return false
 if mouse and (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or event.device==InputEvent.DEVICE_ID_EMULATION):return false
 if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:return false
 var index:int=event.index if finger else MOUSE_POINTER
 var inside:=bubble.get_global_rect().has_point(event.position)
 if event is InputEventScreenDrag or event is InputEventMouseMotion:
  if index!=pointer_id:return false
  if not inside:cancel_pointer()
  return true
 if event.pressed:
  if not inside or pointer_id!=-1:return false
  pointer_target=focus_id;pointer_id=index
  return true
 if index!=pointer_id:return false
 var commit:bool=inside and not event.canceled and not hold_required and pointer_target==focus_id
 cancel_pointer()
 if commit:used.emit(focus_id)
 return true

func show_pickup(id:String,caption:String,camera:Camera3D,at:Vector3,character:Vector3) -> void:
 if focus_id!=id:cancel_pointer()
 # A close-up may put both world anchors behind the helmet. Keep the
 # fallback still while the finger is down, even if the camera pans.
 if (pointer_target==id and not tail.visible) or (not gamepad and action_symbol().length()>3):
  show_focus(id,caption,"field_interact");return
 present(id,caption,camera,at,character,action_symbol())
 if bubble.visible:
  focus_id=id;hold_required=false
 else:show_focus(id,caption,"field_interact")
