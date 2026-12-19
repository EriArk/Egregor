# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal command(text:String)
const L=preload("res://scripts/game_language.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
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
 var bg:=ColorRect.new();bg.size=size;bg.color=Color("071529df");add_child(bg)
 var heading:=Label.new();captions[heading]="Pilot appearance";heading.position=Vector2(62,48)
 heading.add_theme_font_size_override("font_size",34);Deck.heading(heading,"user");add_child(heading)
 var display:=SubViewportContainer.new();display.position=Vector2(35,105);display.size=Vector2(526,504);add_child(display)
 viewport.size=Vector2i(display.size);viewport.transparent_bg=true;viewport.own_world_3d=true
 viewport.msaa_3d=Viewport.MSAA_4X;display.add_child(viewport)
 viewport.add_child(camera);camera.fov=32
 for spec in [[Vector3(-25,-30,5),1.5],[Vector3(-18,152,10),1.0],[Vector3(10,40,0),.45]]:
  var light:=DirectionalLight3D.new()
  light.rotation_degrees=spec[0];light.light_energy=spec[1];viewport.add_child(light)
 var panel:=Panel.new();Deck.panel(panel);panel.position=Vector2(565,70);panel.size=Vector2(652,572);add_child(panel)
 for i in LABELS.size():
  var b:=_button(LABELS[i],Vector2(588+153*i,94),Vector2(146,48),["user","wardrobe","modules","paint"][i],_group.bind(i))
  tabs.append(b)
 for i in SET_IDS.size():
  var b:=_button(SET_NAMES[i],Vector2(588+(i%3)*204,158+floori(i/3.)*118),Vector2(196,111),"",_select_set.bind(i))
  b.icon=Parts.icon_for(SET_IDS[i]);b.expand_icon=true
  b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
  b.add_theme_font_size_override("font_size",17)
  set_tiles.append(b)
 set_note.position=Vector2(590,520);set_note.add_theme_color_override("font_color",Deck.MUTED);add_child(set_note)
 for i in 5:
  var y:=166+i*63
  piece_controls.append(_button("",Vector2(588,y),Vector2(52,53),"back",_step.bind(i,-1)))
  var b:=_button("",Vector2(649,y),Vector2(484,53),"",_step.bind(i,1))
  b.focus_entered.connect(_focus.bind(i))
  fields.append(b)
  piece_controls.append(_button("",Vector2(1141,y),Vector2(52,53),"next",_step.bind(i,1)))
 swatches.position=Vector2(589,486);add_child(swatches)
 _button("Discard",Vector2(588,558),Vector2(223,59),"back",_send.bind("discard"))
 save=_button("Save appearance",Vector2(823,558),Vector2(370,59),"assigned",_send.bind("save"))
 _button("Turn left",Vector2(110,612),Vector2(173,44),"back",_turn.bind(-1))
 _button("Turn right",Vector2(298,612),Vector2(173,44),"next",_turn.bind(1))
 message.position=Vector2(590,656);message.add_theme_color_override("font_color",Deck.MUTED);add_child(message)
 message.size.x=626;message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 captions[set_note]="Select again to take off. Flight sets are also in the airlock."
 _refresh_captions()

# The editor exists before the pilot can pick a language on the title screen.
func _refresh_captions() -> void:
 if language==L.current():return
 language=L.current()
 for node in captions:node.text=L.t(captions[node],"pilot")
 # Keep every outfit on the same grid, including longer suit names.
 for tile in set_tiles:
  tile.add_theme_font_size_override("font_size",17)
  if tile.get_combined_minimum_size().x>196:tile.add_theme_font_size_override("font_size",16)
  tile.size.x=196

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
  Deck.selection(set_tiles[i],_selected_set()==SET_IDS[i])
 set_note.visible=visible_set
 swatches.visible=not visible_set
 if is_instance_valid(character):FlightSet.dress(character,suit_id if visible_set else "")

func _button(text:String,pos:Vector2,extent:Vector2,icon:String,action:Callable) -> Button:
 var b:=Button.new();add_child(b);b.position=pos;b.size=extent
 if text!="":captions[b]=text
 Deck.button(b,icon);b.pressed.connect(action)
 b.add_theme_stylebox_override("focus",Deck.frame(Color.TRANSPARENT,Deck.GOLD,4,4,10,2))
 return b

func _group(index:int) -> void:
 group=posmod(index,LABELS.size());_focus(0)
 if group==SETS:set_tiles[maxi(0,SET_IDS.find(_selected_set()))].grab_focus()
 else:fields[0].grab_focus()

func _turn(direction:int) -> void:turn+=direction*PI/4

func _focus(index:int) -> void:
 slot=index
 if rows.is_empty():return
 for i in tabs.size():Deck.selection(tabs[i],group==i)
 _set_visibility()
 if group==SETS:
  camera.position=Vector3(0,.5,2.04);return
 for i in 5:
  var row:Dictionary=rows[GROUPS[group][i]]
  # Keep the host's recipe and values intact, including workshop items on returning pilots.
  var text:String
  if row.colour.is_empty():text=L.t(str(row.detail).replace("-"," ").capitalize(),"pilot")
  else:text="%d / %d"%[row.choices.find(row.detail)+1,row.choices.size()]
  fields[i].text=L.t(row.title,"pilot")+"     ·     "+text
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
 save.text=L.t("Save appearance","pilot")
 message.text=L.t("Updating preview…","pilot")

func _forget_decode():
 decoding="";loader.cancel()

func _offer_retry(reason:String) -> void:
 _forget_decode()
 wait_started=0
 retrying=true
 save.disabled=false
 save.text=L.t("Retry preview","pilot")
 message.text=L.t(reason,"pilot")

func _step(index:int,direction:int) -> void:
 if rows.is_empty() or group==SETS:return
 _focus(index)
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
 if not focused:focused=true;_group(group)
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
 message.text=L.t("← →   Change      ·      Q / E   Category      ·      Drag to turn","pilot")
 if not Input.get_connected_joypads().is_empty():message.text=L.t("D-pad   Change     ·     L1 / R1   Category     ·     Right stick   Turn","pilot")
 if group==SETS:message.text=L.t("Select a set to try it on. Save appearance to wear it.","pilot")
 elif suit_id!="":message.text=L.t("%s equipped. Changing a piece removes the set.","pilot")%L.t(SET_NAMES[SET_IDS.find(suit_id)],"pilot")
 if save.disabled:message.text=L.t("Waiting for your pilot…","pilot")

func clear() -> void:
 _forget_decode()
 if is_instance_valid(previous):previous.queue_free()
 previous=null;previous_hash=""
 if is_instance_valid(character):character.queue_free();character=null
 wait_started=0;pending=0;retrying=false
 model_hash="";group=0;slot=0;focused=false;turn=0;owner_key="";suit_id=""

func _process(delta:float) -> void:
 if not visible:return
 if wait_started and Time.get_ticks_msec()-wait_started>=PREVIEW_TIMEOUT:
  _offer_retry("Preview is taking longer than usual. Retry or change your look.")
 if not is_instance_valid(character):return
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
