# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal closed
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Preferences=preload("res://scripts/ship_preferences.gd")
const Sound=preload("res://scripts/ship_sound.gd")
const Sticks=preload("res://scripts/stick_travel.gd")
const TABS:=["Graphics","Audio","Controls","Flight"]
const SYMBOLS:=["terminal","radio","controller","ship"]
const FIELDS:=[
 ["Display mode","Render scale","Anti-aliasing","Vertical sync","Frame limit","Effect intensity"],
 ["Game volume","Music","Ambience","Effects"],
 ["Look sensitivity","Invert look Y","Camera distance","Left stick","Right stick"],
 ["Flight mode","Landing assist","Full flight hints","Field brightness","Nearby field fibres","World"]]
const STICKS:=["Left stick","Right stick"]
const SAMPLES:={"Music":"music/sector","Ambience":"ambience/hull","Effects":"effects/ping","Game volume":"effects/toggle"}
const HELP:={
 "Display mode":"F11 switches fullscreen at any time.",
 "Render scale":"Higher values sharpen the 3D scene. Text stays at native size.",
 "Anti-aliasing":"Smooths edges on hulls and scenery. Lower it for a faster frame rate.",
 "Vertical sync":"Matches the display refresh rate to reduce tearing.",
 "Frame limit":"Limits rendering speed. Vertical sync may lower the actual rate.",
 "Effect intensity":"Adjusts engine trails and flight effects.",
 "Look sensitivity":"Changes how quickly the camera turns.",
 "Invert look Y":"Reverse the up and down directions when looking around.",
 "Camera distance":"Sets the distance behind your pilot when walking.",
 "Landing assist":"Helps the ship settle on approach.",
 "Full flight hints":"Show the full list of helm commands on the glass.",
 "Field brightness":"Sets the brightness of the Egregore sky.",
 "Nearby field fibres":"Show moving energy threads around the ship.",
 "World":"Choose who can join your region when you board."}
var prefs:=Preferences.new()
var sticks:=Sticks.new()
var speaker:=AudioStreamPlayer.new()
var limit:=Timer.new()
var ship
var display
var flight
var profile:=""
var pending:Dictionary={}
var tab:=0
var tabs:Array[Button]=[]
var lines:Array[Button]=[]
var captions:Array[Label]=[]
var meters:Array[ProgressBar]=[]
var help:=Label.new()
var device:=Label.new()
var hint:=Label.new()
var back:Button
var reset:Button
var sample:Button
var gauge:=Label.new()
var selection:=0
var problem:=""

func _ready() -> void:
 size=Vector2(1280,720)
 display=get_node("/root/GameDisplay")
 display.changed.connect(_apply)
 display.save_failed.connect(_failed)
 add_child(speaker)
 add_child(limit);limit.one_shot=true;limit.timeout.connect(speaker.stop)
 var panel:=Panel.new()
 panel.position=Vector2(51,42);panel.size=Vector2(636,626)
 panel.add_theme_stylebox_override("panel",Deck.frame(Color("081c29ee"),Color("32616a"),0,0,22,2))
 add_child(panel)
 var title:=Label.new();title.text="Settings";title.position=Vector2(79,64)
 title.add_theme_font_size_override("font_size",31);Deck.heading(title,"tune");add_child(title)
 device.position=Vector2(310,76);device.size=Vector2(345,24)
 device.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 device.add_theme_color_override("font_color",Deck.MUTED);add_child(device)
 for i in TABS.size():
  var b:=_button(TABS[i],SYMBOLS[i],Vector2(77+i*147,122),Vector2(140,43),_page.bind(i))
  tabs.append(b)
 for i in 6:_make_row(i)
 help.position=Vector2(82,515);help.size=Vector2(574,61)
 help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 help.add_theme_color_override("font_color",Deck.MUTED);add_child(help)
 gauge.position=Vector2(83,470)
 gauge.add_theme_color_override("font_color",Deck.AQUA);add_child(gauge)
 sample=_button("Preview","play",Vector2(82,418),Vector2(185,44),_preview)
 back=_button("Back","back",Vector2(77,583),Vector2(135,46),_close)
 reset=_button("Reset tab","refresh",Vector2(499,583),Vector2(157,46),_reset_page)
 hint.position=Vector2(76,679);hint.add_theme_color_override("font_color",Deck.INK)
 hint.add_theme_font_size_override("font_size",15);add_child(hint)
 resized.connect(_resolution)
 get_window().size_changed.connect(_resolution)
 hide()

func _button(text:String,icon:String,pos:Vector2,extent:Vector2,callback:Callable) -> Button:
 var b:=Button.new()
 b.text=text;b.position=pos;b.size=extent
 b.add_theme_font_size_override("font_size",17)
 Deck.button(b,icon);b.pressed.connect(callback);add_child(b)
 return b

func _make_row(i:int) -> void:
 var pos:=Vector2(77,181+i*55)
 var line:=_button("","",pos,Vector2(580,49),_step.bind(i,1))
 line.alignment=HORIZONTAL_ALIGNMENT_LEFT
 line.add_theme_font_size_override("font_size",18)
 line.focus_entered.connect(_focus.bind(i));lines.append(line)
 var label:=Label.new();label.position=Vector2(378,0);label.size=Vector2(156,49)
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.mouse_filter=MOUSE_FILTER_IGNORE;label.add_theme_color_override("font_color",Deck.AQUA)
 label.add_theme_font_size_override("font_size",17);line.add_child(label);captions.append(label)
 for step in [-1,1]:
  var arrow:=_button("","back" if step<0 else "next",Vector2(337 if step<0 else 535,4),Vector2(41,41),_step.bind(i,step))
  Deck.button(arrow,"",Deck.AQUA,3)
  Deck.mark(arrow,"back" if step<0 else "next",Deck.AQUA,21,10)
  arrow.size=Vector2(41,41)
  arrow.reparent(line,false);arrow.focus_mode=FOCUS_NONE
 var bar:=ProgressBar.new();bar.show_percentage=false;bar.size=Vector2(162,7);bar.position=Vector2(155,21)
 bar.mouse_filter=MOUSE_FILTER_IGNORE;Deck.meter(bar);line.add_child(bar);meters.append(bar)

func bind_profile(key:String) -> void:
 if key==profile and not prefs.values.is_empty():return
 if key!="" and (key.length()!=64 or not key.is_valid_hex_number(false)):return
 profile=key
 prefs.read(profile if profile!="" else "starter")
 if profile!="":
  var next:=prefs.values.duplicate()
  if not FileAccess.file_exists(prefs.path):
   var starter:=Preferences.new();starter.read("starter")
   next=starter.values.duplicate()
  next.merge(pending,true)
  if next!=prefs.values and prefs.save(next)!=OK:_failed()
  else:pending.clear()
 _apply()

func _apply() -> void:
 if prefs.values.is_empty():return
 if is_instance_valid(ship):prefs.apply(ship)
 else:
  Sound.set_levels(prefs.values)
  Engine.max_fps=prefs.values["Frame limit"]
 if is_instance_valid(flight):
  flight.space.msaa_3d=get_window().msaa_3d
  flight.space.scaling_3d_scale=get_window().scaling_3d_scale
 _resolution()
 if visible:_refresh()

func _resolution() -> void:
 var pixels:=get_window().size
 device.text="%d × %d   ·   %d fps limit"%[pixels.x,pixels.y,prefs.values.get("Frame limit",60)]

func open_aboard(cabin) -> void:
 ship=cabin
 profile=ship.store.owner.sha256_text()
 prefs=ship.preferences
 sticks=ship.walker.sticks
 # The cockpit can toggle the assist independently.
 prefs.values["Landing assist"]=ship.flight.assisted
 if not get_parent().resized.is_connected(_fit):get_parent().resized.connect(_fit)
 _fit();_resolution();open()

func _fit() -> void:
 var bounds:Vector2=get_parent().size
 scale=Vector2.ONE*minf(bounds.x/size.x,bounds.y/size.y)
 position=(bounds-size*scale)*.5

func open() -> void:
 show();_page(tab)

func _close() -> void:
 speaker.stop();hide();closed.emit()

func _page(index:int) -> void:
 tab=posmod(index,TABS.size());speaker.stop()
 for i in tabs.size():Deck.selection(tabs[i],tab==i,Deck.AQUA)
 sample.visible=tab==1
 gauge.visible=tab==2
 for i in lines.size():lines[i].visible=i<FIELDS[tab].size()
 hint.text="L1 / R1    Tabs        D-pad    Adjust        B    Back" if not Input.get_connected_joypads().is_empty() else "Q / E    Tabs        ← →    Adjust        Esc    Back"
 selection=0
 _refresh();lines[0].grab_focus()

func _process(_dt:float) -> void:
 if not is_visible_in_tree() or tab!=2:return
 var pads:=Input.get_connected_joypads()
 if pads.is_empty():
  gauge.text="Connect a controller to see stick travel."
  return
 var raw:=Vector2.ZERO
 for pad in pads:
  raw=raw.max(Vector2(Sticks.physical(pad,false),Sticks.physical(pad,true)))
 gauge.text="Physical travel     L  %d%%       R  %d%%"%[roundi(raw.x*100),roundi(raw.y*100)]

func _focus(index:int) -> void:
 selection=index
 for i in lines.size():Deck.selection(lines[i],i==index)
 _explain()

func _explain() -> void:
 var key:String=FIELDS[tab][selection]
 if problem!="":help.text=problem
 elif key in STICKS:help.text="Stick travel for full input. At 60%, moving the stick 60% gives full speed."
 elif key in SAMPLES:help.text="Adjust a channel to hear it. Preview plays the selected channel for a few seconds."
 elif key=="Flight mode":
  help.text="Right stick steers. The ship handles roll and approach speed." if prefs.values[key]=="Assisted" else "Right stick rolls. Hold L1 to steer. Manage approach speed manually."
 else:help.text=HELP.get(key,"")

func _value(key:String):
 if key in STICKS:return sticks.left if key==STICKS[0] else sticks.right
 if key in display.OPTIONS:return display.values[key]
 return prefs.values[key]

func _refresh() -> void:
 for i in FIELDS[tab].size():
  var key:String=FIELDS[tab][i]
  var v=_value(key)
  lines[i].text=key
  if key in ["Display mode","Anti-aliasing"]:captions[i].text=v
  elif key=="Vertical sync":captions[i].text="On" if v else "Off"
  else:captions[i].text=Preferences.describe(key,v)
  meters[i].visible=key in SAMPLES or key in STICKS
  if meters[i].visible:meters[i].value=v
 _focus(selection)

func _step(i:int,delta:int) -> void:
 var key:String=FIELDS[tab][i]
 lines[i].grab_focus()
 problem=""
 if key in STICKS:
  if sticks.set_travel(key==STICKS[1],_value(key)+delta*5)!=OK:_failed()
 else:
  var video:bool=key in display.OPTIONS
  var options:Array=display.OPTIONS[key] if video else Preferences.choices(key)
  var offset:=options.find(_value(key))+delta
  var next=(display.values if video else prefs.values).duplicate()
  next[key]=options[clampi(offset,0,options.size()-1) if options[0] is int or options[0] is float else posmod(offset,options.size())]
  if video:display.save(next)
  elif prefs.save(next)!=OK:_failed()
  elif profile=="":pending[key]=next[key]
 _apply()
 if key in SAMPLES:_preview()

func _preview() -> void:
 var key:String=FIELDS[tab][selection]
 if key not in SAMPLES:return
 speaker.stop()
 speaker.bus=Sound.VOLUMES[key]
 speaker.stream=load(Sound.ROOT+SAMPLES[key]+".ogg")
 speaker.volume_db=-12
 speaker.play()
 limit.start(3.5)

func _reset_page() -> void:
 problem=""
 var next:=prefs.values.duplicate()
 for key in FIELDS[tab]:
  if key in STICKS:
   if sticks.set_travel(key==STICKS[1],100)!=OK:_failed()
  elif key in Preferences.OPTIONS:
   next[key]=Preferences.DEFAULTS[Preferences.OPTIONS.keys().find(key)]
   if profile=="":pending[key]=next[key]
 if tab==0:display.save(display.DEFAULTS.duplicate())
 if prefs.save(next)!=OK:_failed()
 speaker.stop();_apply()

func _failed() -> void:
 problem="Could not save this setting. Check available storage."
 help.text=problem

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree() or (is_instance_valid(ship) and ship.suspended_for_focus):return
 var key:int=event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
 var pad:int=event.button_index if event is InputEventJoypadButton and event.pressed else -1
 if event.is_action_pressed("ui_cancel") or (is_instance_valid(ship) and event.is_action_pressed("cancel_ship")):_close()
 elif key==KEY_Q or pad==JOY_BUTTON_LEFT_SHOULDER:_page(tab-1)
 elif key==KEY_E or pad==JOY_BUTTON_RIGHT_SHOULDER:_page(tab+1)
 elif lines.has(get_viewport().gui_get_focus_owner()) and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
  _step(selection,-1 if event.is_action_pressed("ui_left",true) else 1)
 else:return
 get_viewport().set_input_as_handled()
