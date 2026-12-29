# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal command(text:String)
const L=preload("res://scripts/game_language.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Pointer=preload("res://scripts/menu_pointer.gd")
const FlightSet=preload("res://addons/avatar/items/pressure_outfit.gd")
const Parts=preload("res://scripts/look_parts.gd")
const GROUPS=[[0,1,7,8,9],[2,3,4,5,6],[],[10,11,12,13,14]]
const SETS:=2
const SET_IDS=["eva-dawn","eva-tide","racing-suit","rose-racing-suit","sundress","reef-suit","reef-set","aloha-shorts","sunset-shorts"]
const SET_NAMES=["EVA · Dawn","EVA · Tide","Circuit","Rose circuit","Sundress","Reef suit","Reef duo","Aloha","Sunset"]
var set_tiles:Array[Button]=[]
var set_note:=Label.new()
var owner_key:=""
var suit_id:=""
var piece_controls:Array[Button]=[]
const LABELS=["Features","Outfit","Sets","Colours"]
var language:=""
var captions:Dictionary={}
var tabs:Array[Button]=[]
var fields:Array[Button]=[]
var swatches:=HBoxContainer.new()
var palette:=ScrollContainer.new()
var turns:Array[Button]=[]
var discard:Button
var heading:=Label.new()
var picked:=[0,0,0,0]
var navigation
var last_hint:=""
var hint_device:=-1
var viewport:=SubViewport.new()
var camera:=Camera3D.new()
var character:Node3D
var model_hash:=""
# Retain just the last two looks in this editing session. A model is only
# reused after a confirmed descriptor, never from a speculative row change.
var previous:Node3D
var previous_hash:=""
var loader:=preload("model_loader.gd").new()
var decoding:=""
var save_busy:=false
var group:=0
var slot:=0
var rows:Array=[]
var save:Button
var message:=Label.new()
var turn:=0.0
var focused:=false
var request:=0
var pending:=0
var wait_started:=0
var retrying:=false
const PREVIEW_TIMEOUT:=12000

func _ready() -> void:
 add_child(loader);loader.finished.connect(_decoded)
 size=Vector2(1280,720)
 var bg:=ColorRect.new();bg.size=size;bg.color=Color(Paper.DARK,.54);add_child(bg)
 var mat:=Panel.new();mat.position=Vector2(28,27);mat.size=Vector2(534,659)
 mat.add_theme_stylebox_override("panel",Paper.paper(Paper.FERN,31));add_child(mat)
 captions[heading]="Pilot appearance";heading.position=Vector2(62,48)
 heading.add_theme_font_size_override("font_size",32);add_child(heading)
 var display:=SubViewportContainer.new();display.position=Vector2(35,105);display.size=Vector2(526,504);add_child(display)
 viewport.size=Vector2i(display.size);viewport.transparent_bg=true;viewport.own_world_3d=true
 viewport.msaa_3d=Viewport.MSAA_4X;display.add_child(viewport)
 viewport.add_child(camera);camera.fov=32
 for spec in [[Vector3(-25,-30,5),1.5],[Vector3(-18,152,10),1.0],[Vector3(10,40,0),.45]]:
  var light:=DirectionalLight3D.new()
  light.rotation_degrees=spec[0];light.light_energy=spec[1];viewport.add_child(light)
 var panel:=Panel.new();Paper.panel(panel);panel.position=Vector2(578,27);panel.size=Vector2(674,659);add_child(panel)
 for i in LABELS.size():
  var b:=_button(LABELS[i],Vector2(602+158*i,50),Vector2(151,52),["user","wardrobe","modules","paint"][i],_group.bind(i))
  tabs.append(b)
 for i in SET_IDS.size():
  var b:=_button(SET_NAMES[i],Vector2(602+(i%3)*211,119+floori(i/3.)*124),Vector2(203,116),"",_select_set.bind(i))
  b.icon=Parts.icon_for(SET_IDS[i]);b.expand_icon=true
  b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
  b.add_theme_font_size_override("font_size",17)
  b.focus_entered.connect(_tile_focus.bind(i))
  set_tiles.append(b)
 _note(set_note,489,59)
 for i in 5:
  var y:=126+i*67
  piece_controls.append(_button("",Vector2(602,y),Vector2(56,56),"back",_step.bind(i,-1)))
  var b:=_button("",Vector2(667,y),Vector2(495,56),"",_step.bind(i,1))
  b.focus_entered.connect(_focus.bind(i))
  fields.append(b)
  piece_controls.append(_button("",Vector2(1171,y),Vector2(56,56),"next",_step.bind(i,1)))
 for b in piece_controls:
  b.focus_mode=FOCUS_NONE
  Paper.mark(b,"back" if b.position.x<650 else "next",Paper.HEAD,24,16)
 palette.position=Vector2(602,473);palette.size=Vector2(625,72)
 palette.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 palette.follow_focus=true
 add_child(palette);palette.add_child(swatches)
 swatches.add_theme_constant_override("separation",7)
 discard=_button("Discard",Vector2(602,555),Vector2(231,57),"back",_send.bind("discard"))
 save=_button("Save appearance",Vector2(845,555),Vector2(382,57),"assigned",_send.bind("save"))
 Paper.selection(save,true)
 turns.append(_button("Turn left",Vector2(65,611),Vector2(223,51),"back",_turn.bind(-1)))
 turns.append(_button("Turn right",Vector2(300,611),Vector2(223,51),"next",_turn.bind(1)))
 _note(message,618,60)
 captions[set_note]="Select again to take off. Flight sets are also in the airlock."
 _refresh_captions()

func _note(label:Label,y:int,height:int) -> void:
 label.position=Vector2(602,y);label.size=Vector2(625,height)
 label.add_theme_color_override("font_color",Paper.HEAD)
 label.add_theme_font_size_override("font_size",17)
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 label.mouse_filter=MOUSE_FILTER_IGNORE;add_child(label)

func _fit(b:Button,px:int,inset:int) -> void:
 while px>15 and Paper.face().get_string_size(b.text,0,-1,px).x>b.size.x-inset:px-=1
 b.add_theme_font_size_override("font_size",px)

# The editor exists before the pilot can pick a language on the title screen.
func _refresh_captions() -> void:
 if language==L.current():return
 language=L.current()
 Paper.stationery(self,19)
 Paper.heading(heading,"user")
 for node in captions:node.text=L.t(captions[node],"pilot")
 for b in tabs+set_tiles+fields+piece_controls+turns+[save,discard]:
  b.add_theme_font_override("font",Paper.face())
 for b in tabs+turns+[save,discard]:_fit(b,19,49)
 # Keep every outfit on the same grid, including longer suit names.
 for tile in set_tiles:_fit(tile,18,18)

func _send(text:String) -> void:
 if text=="save" and retrying:
  pending=0
  _waiting()
  command.emit("retry-preview")
  return
 if text=="save" and save.disabled:return
 if text=="save" and FlightSet.worn(owner_key)!=suit_id and not FlightSet.save(owner_key,suit_id):
  message.text=L.t("Could not save the flight set. Check free space and retry.","pilot");return
 command.emit(text)

func _selected_set() -> String:
 if suit_id!="":return suit_id
 if rows.is_empty():return ""
 if rows[2].detail=="reef-top" and rows[3].detail=="reef-shorts":return "reef-set"
 return rows[2].detail

func _select_set(i:int) -> void:
 var id:String=SET_IDS[i]
 if id in FlightSet.IDS:
  set_tiles[i].grab_focus()
  suit_id="" if suit_id==id else id
  _focus(0)
 else:
  if _selected_set()==id:
   _choose(2,"everyday-tee")
   if id=="reef-set":_choose(3,"denim-breeches")
  elif id=="reef-set":
   _choose(2,"reef-top");_choose(3,"reef-shorts")
  else:_choose(2,id)

func _set_visibility() -> void:
 var visible_set:=group==SETS
 for b in piece_controls:b.visible=not visible_set
 for b in fields:b.visible=not visible_set
 for i in set_tiles.size():
  set_tiles[i].visible=visible_set
  Paper.selection(set_tiles[i],_selected_set()==SET_IDS[i])
 set_note.visible=visible_set
 if visible_set:palette.hide()
 if is_instance_valid(character):FlightSet.dress(character,suit_id if visible_set else "")

func _button(text:String,pos:Vector2,extent:Vector2,icon:String,action:Callable) -> Button:
 var b:=Button.new();add_child(b);b.position=pos;b.size=extent
 if text!="":captions[b]=text
 Paper.button(b,icon,Paper.ROSE if text=="Discard" else Paper.HEAD,8)
 b.clip_text=true
 b.pressed.connect(action)
 return b

func _group(index:int) -> void:
 group=posmod(index,LABELS.size())
 _focus(0 if group==SETS else picked[group])
 if group==SETS:set_tiles[picked[group]].grab_focus()
 else:fields[slot].grab_focus()

func _tile_focus(index:int) -> void:
 picked[SETS]=index
 _navigation()

func _navigation() -> void:
 var entry:Button=set_tiles[picked[SETS]] if group==SETS else fields[slot]
 var finish:=discard if save.disabled else save
 for i in tabs.size():
  var tab:=tabs[i]
  tab.focus_neighbor_top="."
  tab.focus_neighbor_left=tab.get_path_to(tabs[posmod(i-1,tabs.size())])
  tab.focus_neighbor_right=tab.get_path_to(tabs[(i+1)%tabs.size()])
  tab.focus_neighbor_bottom=tab.get_path_to(entry)
 if group==SETS:
  for i in set_tiles.size():
   var tile:=set_tiles[i]
   tile.focus_neighbor_top=tile.get_path_to(tabs[group] if i<3 else set_tiles[i-3])
   tile.focus_neighbor_bottom=tile.get_path_to(finish if i>=6 else set_tiles[i+3])
   tile.focus_neighbor_left=tile.get_path_to(set_tiles[i+2 if i%3==0 else i-1])
   tile.focus_neighbor_right=tile.get_path_to(set_tiles[i-2 if i%3==2 else i+1])
 else:
  for i in fields.size():
   var b:=fields[i]
   b.focus_neighbor_top=b.get_path_to(tabs[group] if i==0 else fields[i-1])
   b.focus_neighbor_bottom=b.get_path_to(finish if i==fields.size()-1 else fields[i+1])
  for shade in swatches.get_children():
   shade.focus_neighbor_bottom=shade.get_path_to(finish)
 var actions:Array[Button]=[turns[0],turns[1],discard]
 if not save.disabled:actions.append(save)
 for i in actions.size():
  var action:=actions[i]
  action.focus_neighbor_left=action.get_path_to(actions[posmod(i-1,actions.size())])
  action.focus_neighbor_right=action.get_path_to(actions[(i+1)%actions.size()])
  action.focus_neighbor_top=action.get_path_to(entry)
  action.focus_neighbor_bottom="."

func _turn(direction:int) -> void:turn+=direction*PI/4

func _focus(index:int) -> void:
 slot=index
 if rows.is_empty():return
 if group!=SETS:picked[group]=slot
 for i in tabs.size():Paper.selection(tabs[i],group==i)
 _set_visibility()
 _navigation()
 if last_hint!="" and message.text==last_hint:_controls_hint()
 if group==SETS:
  camera.position=Vector3(0,.5,2.04);return
 for i in 5:
  var row:Dictionary=rows[GROUPS[group][i]]
  # Keep the host's recipe and values intact, including workshop items on returning pilots.
  var text:String
  if row.colour.is_empty():text=L.t(str(row.detail).replace("-"," ").capitalize(),"pilot")
  else:text="%d / %d"%[row.choices.find(row.detail)+1,row.choices.size()]
  fields[i].text=L.t(row.title,"pilot")+"     ·     "+text
  _fit(fields[i],20,22)
  Paper.selection(fields[i],slot==i)
 var focus:=get_viewport().gui_get_focus_owner()
 var in_palette:=focus!=null and focus.get_parent()==swatches
 for child in swatches.get_children():swatches.remove_child(child);child.queue_free()
 var field:int=GROUPS[group][slot]
 var current:Dictionary=rows[field]
 palette.visible=not current.colour.is_empty()
 if palette.visible:
  for shade in current.choices:
   var btn:=Button.new();btn.custom_minimum_size=Vector2(47,48)
   btn.size_flags_vertical=SIZE_SHRINK_BEGIN
   btn.accessibility_name=fields[slot].text.get_slice("     ·     ",0)+" "+str(swatches.get_child_count()+1)
   Paper.button(btn,"",Paper.HEAD,2)
   for state in ["normal","hover","pressed","hover_pressed"]:
    var edge:=Paper.SEA if state!="normal" else Paper.DARK if current.detail==shade else Paper.LINE
    btn.add_theme_stylebox_override(state,Paper.frame(Color(shade),edge,2,2,14,4 if current.detail==shade else 2))
   btn.pressed.connect(_choose.bind(field,shade));swatches.add_child(btn)
   btn.focus_neighbor_top=btn.get_path_to(fields[slot])
   btn.focus_neighbor_bottom=btn.get_path_to(discard if save.disabled else save)
   if current.detail==shade:
    if in_palette:btn.grab_focus()
    _reveal.call_deferred(btn)
 var close:=group==0
 camera.position=Vector3(0,.77 if close else .5,1.09 if close else 2.04)

func _reveal(btn:Button) -> void:
 if is_instance_valid(btn) and btn.get_parent()==swatches and palette.is_visible_in_tree():
  palette.ensure_control_visible(btn)

func _choose(index:int,value:String) -> void:
 if index in [2,3,4,5,6]:suit_id=""
 _forget_decode()
 request+=1
 pending=request
 wait_started=0
 rows[index].detail=value
 _focus(slot)
 _waiting()
 _send("choose %d %s %d"%[index,value,request])

func _waiting() -> void:
 if wait_started==0:wait_started=Time.get_ticks_msec()+1
 retrying=false
 save.disabled=true
 _navigation()
 save.text=L.t("Save appearance","pilot")
 message.text=L.t("Updating preview…","pilot")

func _forget_decode():
 decoding="";loader.cancel()

func _offer_retry(reason:String) -> void:
 _forget_decode()
 wait_started=0
 retrying=true
 save.disabled=false
 _navigation()
 save.text=L.t("Retry preview","pilot")
 message.text=L.t(reason,"pilot")

func _step(index:int,direction:int) -> void:
 if rows.is_empty() or group==SETS:return
 if not fields[index].has_focus():fields[index].grab_focus()
 var key:int=GROUPS[group][index]
 var row:Dictionary=rows[key]
 _choose(key,row.choices[posmod(row.choices.find(row.detail)+direction,row.choices.size())])

func _install(digest:String,prepared:Node3D=null) -> bool:
 if digest.is_empty():return false
 if digest==model_hash and is_instance_valid(character):return true
 var reuse:=digest==previous_hash and is_instance_valid(previous)
 var model:Node3D=previous if reuse else prepared
 if not model:return false
 if not reuse:
  if is_instance_valid(previous):previous.queue_free()
  viewport.add_child(model)
 previous=character;previous_hash=model_hash
 if is_instance_valid(previous):
  previous.hide();previous.process_mode=Node.PROCESS_MODE_DISABLED
 character=model;model_hash=digest
 character.process_mode=Node.PROCESS_MODE_INHERIT;character.show()
 character.rotation.y=turn
 _set_visibility()
 return true

func present(data:Dictionary) -> void:
 _refresh_captions()
 if focused and data.get("settingsKey","")!=owner_key:clear()
 if not focused:
  owner_key=data.get("settingsKey","")
  suit_id=FlightSet.worn(owner_key)
  if suit_id!="":group=SETS
 if pending and data.get("previewRequest",0)!=pending:return
 pending=0
 rows=data.rows.duplicate(true);_focus(slot)
 if not focused:
  focused=true
  picked[SETS]=maxi(0,SET_IDS.find(_selected_set()))
  _group(group)
 if data.rendering:
  _forget_decode()
  _waiting()
  return
 wait_started=0
 if data.get("previewError",false):
  _offer_retry("Could not build preview. Retry or choose another look.")
  return
 var spec:Dictionary=data.preview
 save_busy=data.busy
 var digest:=str(spec.get("sha256",""))
 if digest=="":
  _offer_retry("Preview unavailable. Retry or choose another look.")
 elif _install(digest):
  _forget_decode()
  _shown()
 else:
  _waiting()
  if decoding!=digest:
   decoding=digest
   loader.start(spec)

func _decoded(model:Node3D):
 var digest:=decoding
 decoding=""
 if not focused or digest.is_empty() or pending!=0:
  if model:model.free()
  return
 if not _install(digest,model):
  _offer_retry("Preview unavailable. Retry or choose another look.")
  return
 _shown()

func _shown():
 wait_started=0
 retrying=false
 save.text=L.t("Save appearance","pilot")
 save.disabled=save_busy
 _navigation()
 if save.disabled:message.text=L.t("Waiting for your pilot…","pilot")
 else:_controls_hint()

func _controls_hint() -> void:
 hint_device=navigation.last_pad if navigation else -1
 message.text=L.t("← →   Change      ·      Q / E   Category      ·      Drag to turn","pilot")
 if hint_device>=0:
  var family:String=get_node("/root/GameDisplay").pad_family(hint_device)
  var shoulders:String={"playstation":"L1 / R1","nintendo":"L / R"}.get(family,"LB / RB")
  message.text=L.t("D-pad   Change     ·     L1 / R1   Category     ·     Right stick   Turn","pilot").replace("L1 / R1",shoulders)
 if group==SETS:message.text=L.t("Select a set to try it on. Save appearance to wear it.","pilot")
 elif suit_id!="":message.text=L.t("%s equipped. Changing a piece removes the set.","pilot")%L.t(SET_NAMES[SET_IDS.find(suit_id)],"pilot")
 if hint_device>=0 and navigation.pointer.shared and navigation.pointer.mode!="Focus":
  message.text+="     R3   "+L.t("Pointer","pointer-options")
 last_hint=message.text

func clear() -> void:
 _forget_decode()
 if is_instance_valid(previous):previous.queue_free()
 previous=null;previous_hash=""
 if is_instance_valid(character):character.queue_free();character=null
 wait_started=0;pending=0;retrying=false
 model_hash="";group=0;slot=0;focused=false;turn=0;owner_key="";suit_id=""
 picked.fill(0)
 last_hint=""

func _process(delta:float) -> void:
 if not visible:return
 if wait_started and Time.get_ticks_msec()-wait_started>=PREVIEW_TIMEOUT:
  _offer_retry("Preview is taking longer than usual. Retry or change your look.")
 if not is_instance_valid(character):return
 if navigation and navigation.last_pad!=hint_device and last_hint!="" and message.text==last_hint:_controls_hint()
 if not Pointer.steering():
  for pad in Input.get_connected_joypads():
   var axis:=Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X)
   if absf(axis)>.18:turn+=axis*delta*3
 character.rotation.y=turn

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree():return
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
  var local:=make_input_local(event) as InputEventMouseMotion
  if Rect2(35,105,526,504).has_point(local.position):turn+=local.relative.x*.012
  return
 var key:int=event.keycode if event is InputEventKey and event.pressed else 0
 var pad:int=event.button_index if event is InputEventJoypadButton and event.pressed else -1
 var focus:=get_viewport().gui_get_focus_owner()
 if event.is_action_pressed("ui_cancel"):
  if focus and focus.get_parent()==swatches:fields[slot].grab_focus()
  else:_send("discard")
 elif key==KEY_Q or pad==JOY_BUTTON_LEFT_SHOULDER:_group(group-1)
 elif key==KEY_E or pad==JOY_BUTTON_RIGHT_SHOULDER:_group(group+1)
 elif fields.has(focus) and palette.visible and event.is_action_pressed("ui_accept") and swatches.get_child_count()>0:
  var current:Dictionary=rows[GROUPS[group][slot]]
  swatches.get_child(maxi(0,current.choices.find(current.detail))).grab_focus()
 elif fields.has(focus) and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
  _step(slot,-1 if event.is_action_pressed("ui_left",true) else 1)
 else:return
 get_viewport().set_input_as_handled()
