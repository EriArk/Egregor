# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal closed
const L=preload("res://scripts/game_language.gd")
const Picker=preload("res://scripts/language_picker.gd")
var picker:Picker
var title_picker:Picker
var heading:=Label.new()
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Preferences=preload("res://scripts/ship_preferences.gd")
const Sound=preload("res://scripts/ship_sound.gd")
const Sticks=preload("res://scripts/stick_travel.gd")
const TABS:=["Graphics","Audio","Controls","Flight","Image","World"]
const SYMBOLS:=["terminal","radio","controller","ship","tune","ship"]
var fields:=[
 ["Graphics preset","Display mode","Frame limit","Adaptive resolution","Performance meter","Advanced"],
 ["Game volume","Music","Ambience","Effects"],
 ["Look sensitivity","Invert look Y","Camera distance","Left stick","Right stick","Bindings","Controller layout","On-foot view"],
 ["Flight mode","Landing assist","Full flight hints","Field brightness","Nearby field fibres","World"],
 ["Render scale","Anti-aliasing","Texture filtering","Vertical sync","Shadows","Lighting"],
 ["Scenery distance","Ground cover","Particles","Effect intensity","Glow","Ambient occlusion","Reflections"]]
const STICKS:=["Left stick","Right stick"]
const SAMPLES:={"Music":"music/sector","Ambience":"ambience/hull","Effects":"effects/ping","Game volume":"effects/toggle"}
const HELP:={
 "Controller layout":"Menu confirm / back    ·    PlayStation × / ○    ·    Xbox A / B    ·    Switch A / B (right / bottom).",
 "Advanced":"Show Image and World for manual tuning. Hiding these tabs keeps your choices.",
 "Texture filtering":"Keep textured surfaces clear at shallow angles, especially floors and wood.",
 "Ground cover":"Density of grass and reeds. Solid trees and harvestable plants stay in place.",
 "Particles":"Adjust stars, cabin dust, waterfall spray and marsh mist.",
 "Glow":"Soft light around bright surfaces and lamps.",
 "Ambient occlusion":"Darken contact edges in the scene. Uses screen-space ambient occlusion.",
 "Reflections":"Reflect visible objects on glossy surfaces. Off-screen objects use the sky.",
 "Bindings":"Change keys, mouse buttons and controller buttons for walking and flight.",
 "Adaptive resolution":"In play, lower 3D resolution when frames slow down. Recovers up to your chosen render scale.",
 "Performance meter":"Show frame rate, average frame time and current 3D resolution during play.",
 "Lighting":"Standard adds light shafts and sky reflections. Full adds finer ripples and metal highlights.",
 "Shadows":"Cabin keeps local shadows. Full also casts directional shadows outside.",
 "Scenery distance":"Controls distant vegetation, mesh detail and field particles. Navigation stays visible.",
 "Display mode":"F11 switches fullscreen at any time.",
 "Render scale":"Higher values sharpen the 3D scene. Text stays at native size.",
 "Anti-aliasing":"Smooths edges on hulls and scenery. Lower it for a faster frame rate.",
 "Vertical sync":"On waits for each refresh. Mailbox presents the newest frame. Unsupported displays may use On.",
 "Frame limit":"Limits rendering speed. Vertical sync may lower the actual rate.",
 "Effect intensity":"Adjusts engine trails and flight effects.",
 "Look sensitivity":"Changes how quickly the camera turns.",
 "Invert look Y":"Reverse the up and down directions when looking around.",
 "Camera distance":"Third-person distance behind the pilot.",
 "On-foot view":"On foot, use F2 or choose View on the gear wheel. The helm and vehicle cameras stay independent.",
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
var editing:=false
var listening:=-1
var section:=0
var page:=0
var flip:Array[Button]=[]
var arrows:Array[Button]=[]
var mapping
var guide
var guide_only:=false

func _ready() -> void:
 size=Vector2(1280,720)
 display=get_node("/root/GameDisplay")
 mapping=display.bindings
 if mapping:
  guide=load("res://title/control_guide.gd").new()
  add_child(guide)
 else:fields[0].erase("Display mode")
 if not display.forward_plus:
  fields[5].erase("Reflections");fields[5].erase("Ambient occlusion")
 display.changed.connect(_apply)
 display.save_failed.connect(_failed)
 add_child(speaker)
 add_child(limit);limit.one_shot=true;limit.timeout.connect(speaker.stop)
 var panel:=Panel.new()
 panel.position=Vector2(51,42);panel.size=Vector2(636,626)
 panel.add_theme_stylebox_override("panel",Deck.frame(Color("081c29ee"),Color("32616a"),0,0,22,2))
 add_child(panel)
 heading.position=Vector2(79,64)
 heading.add_theme_font_size_override("font_size",31);Deck.heading(heading,"tune");add_child(heading)
 device.position=Vector2(310,76);device.size=Vector2(345,24)
 device.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 device.add_theme_color_override("font_color",Deck.MUTED);add_child(device)
 for i in TABS.size():
  var b:=_button(TABS[i],SYMBOLS[i],Vector2(77+i*117,122),Vector2(113,43),_page.bind(i))
  b.add_theme_font_size_override("font_size",16)
  tabs.append(b)
 for i in 8:_make_row(i)
 help.position=Vector2(82,515);help.size=Vector2(574,61)
 help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 help.add_theme_color_override("font_color",Deck.MUTED);add_child(help)
 gauge.position=Vector2(83,537)
 gauge.add_theme_color_override("font_color",Deck.AQUA);add_child(gauge)
 sample=_button("Preview","play",Vector2(82,418),Vector2(185,44),_preview)
 back=_button("Back","back",Vector2(77,583),Vector2(135,46),_close)
 for n in [-1,1]:
  var b:=_button("","back" if n<0 else "next",Vector2(261 if n<0 else 377,583),Vector2(88,46),_turn.bind(n))
  flip.append(b);b.hide()
 reset=_button("Reset tab","refresh",Vector2(499,583),Vector2(157,46),_reset_page)
 hint.position=Vector2(76,679);hint.add_theme_color_override("font_color",Deck.INK)
 hint.add_theme_font_size_override("font_size",15);add_child(hint)
 resized.connect(_resolution)
 get_window().size_changed.connect(_resolution)
 hide()
 if mapping:
  picker=Picker.new()
  add_child(picker);picker.build(self,false)
  picker.changed.connect(_language_changed)
 _language_changed()

func connect_title(host:Control) -> void:
 title_picker=Picker.new()
 host.canvas.add_child(title_picker)
 title_picker.build(host,true)
 title_picker.changed.connect(_language_changed)
 L.apply_font(host)

func _t(source:String) -> String:
 return L.t(source,"settings") if mapping else source

func _language_changed() -> void:
 if title_picker:
  L.apply_font(title_picker.screen)
  title_picker.refresh()
  title_picker.screen.refresh_language()
 if picker:
  L.apply_font(self)
  picker.refresh()
 heading.text=_t("Settings" if mapping else "Graphics")
 sample.text=_t("Preview")
 back.text=_t("Back")
 if visible:
  _reset_caption()
  _tabs()
  _refresh()

func _reset_caption() -> void:
 reset.text=_t("Recommended" if tab==0 else "Reset tab")
 reset.position.x=463 if tab==0 else 499
 reset.size.x=194 if tab==0 else 157

func _fit_button(b:Button,width:float) -> void:
 var px:=16
 b.add_theme_font_size_override("font_size",px)
 while px>12 and b.get_combined_minimum_size().x>width:
  px-=1
  b.add_theme_font_size_override("font_size",px)
 b.size.x=width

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
 label.draw.connect(_face.bind(label,i))
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.mouse_filter=MOUSE_FILTER_IGNORE;label.add_theme_color_override("font_color",Deck.AQUA)
 label.add_theme_font_size_override("font_size",17);line.add_child(label);captions.append(label)
 for step in [-1,1]:
  var arrow:=_button("","back" if step<0 else "next",Vector2(337 if step<0 else 535,4),Vector2(41,41),_step.bind(i,step))
  Deck.button(arrow,"",Deck.AQUA,3)
  Deck.mark(arrow,"back" if step<0 else "next",Deck.AQUA,21,10)
  arrow.size=Vector2(41,41)
  arrows.append(arrow)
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
 var renderer:String={"gl_compatibility":"OpenGL","forward_plus":"Forward+","mobile":"Mobile"}.get(RenderingServer.get_current_rendering_method(),"")
 device.text="%s   ·   %d × %d"%[renderer,pixels.x,pixels.y]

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
 # Start may close the parent while this panel is still listening.
 editing=false;listening=-1;guide_only=false;problem=""
 _leave_mapping()
 show();_page(tab)

func controls(flying:bool,pad:bool) -> void:
 _page(2)
 _step(5,1)
 guide_only=true
 _section(int(flying)+2*int(pad))

func _leave_mapping() -> void:
 if guide:guide.hide()
 if picker:picker.show()
 for b in flip:b.hide()
 for b in arrows:b.show()
 _tabs()

func _visible_tabs() -> Array:
 var result:=[0]
 if display.values.Advanced:result.append_array([4,5])
 if mapping:result.append_array([1,2,3])
 return result

func _tabs() -> void:
 var shown:=_visible_tabs()
 var stride:=584.0/shown.size()
 for i in tabs.size():
  var b:=tabs[i]
  b.visible=i in shown
  if not b.visible:continue
  b.text=_t(TABS[i] if mapping or i!=0 else "Overview")
  b.position.x=77+shown.find(i)*stride
  b.add_theme_font_size_override("font_size",16)
  # Compact tabs have room for the caption only. The active edge stays visible.
  if shown.size()>4:
   if b.has_meta("deck_mark"):b.set_meta("deck_mark",["",Deck.AQUA,0,0])
   Deck.button(b,"",Deck.AQUA,4)
  else:Deck.button(b,SYMBOLS[i])
  _fit_button(b,stride-4)
  b.set_meta("deck_active",-1)
  Deck.selection(b,i==tab,Deck.AQUA)

func _cycle(step:int) -> void:
 if editing:_section(section+step);return
 var shown:=_visible_tabs()
 _page(shown[posmod(shown.find(tab)+step,shown.size())])

func _close() -> void:
 if editing:
  editing=false;listening=-1
  _leave_mapping()
  if not guide_only:
   _page(2);lines[5].grab_focus();return
 speaker.stop();hide();closed.emit()

func _page(index:int) -> void:
 if editing:_section(index);return
 tab=index if index in _visible_tabs() else 0
 speaker.stop();_tabs()
 _reset_caption()
 sample.visible=tab==1
 gauge.visible=false;help.position.y=515
 help.remove_theme_font_size_override("font_size")
 var compact:bool=fields[tab].size()>6
 var dense:bool=fields[tab].size()==8
 for i in lines.size():
  lines[i].visible=i<fields[tab].size()
  lines[i].position.y=181+i*(42 if dense else (47 if compact else 55))
  lines[i].size.y=40 if dense else (44 if compact else 49)
  captions[i].size.y=lines[i].size.y
  for j in 2:
   arrows[i*2+j].position.y=0 if dense else (1 if compact else 4)
   arrows[i*2+j].size.y=40 if dense else 41
 selection=0
 _refresh();lines[0].grab_focus()

func _shortcut() -> void:
 var pad:=not Input.get_connected_joypads().is_empty()
 var shortcut:="L1 / R1" if pad else "Q / E"
 var adjust:="LS / D-pad" if pad else "← →"
 var close:=("○" if display.pad_family()=="playstation" else "B") if pad else "Esc"
 hint.text=(shortcut+"    "+_t("Tabs")+"        " if _visible_tabs().size()>1 else "")+adjust+"    "+_t("Adjust")+"        "+close+"    "+_t("Back")

func _process(_dt:float) -> void:
 if not is_visible_in_tree():return
 if tab!=2 or editing:return
 var pads:=Input.get_connected_joypads()
 if pads.is_empty():
  if gauge.visible:help.remove_theme_font_size_override("font_size")
  gauge.hide();help.position.y=515;gauge.text=""
  return
 var raw:=Vector2.ZERO
 for pad in pads:
  raw=raw.max(Vector2(Sticks.physical(pad,false),Sticks.physical(pad,true)))
 var show_gauge:=selection in [3,4] and not editing
 if gauge.visible!=show_gauge:
  gauge.visible=show_gauge
  gauge.position.y=515
  help.position.y=537 if gauge.visible else 515
  if gauge.visible:help.add_theme_font_size_override("font_size",14)
  else:help.remove_theme_font_size_override("font_size")
 gauge.text=_t("Physical travel     L  %d%%       R  %d%%")%[roundi(raw.x*100),roundi(raw.y*100)]

func _focus(index:int) -> void:
 selection=index
 if editing:guide.present(mapping,section,page*6+selection,prefs.values.get("Flight mode","Assisted")=="Assisted")
 for i in lines.size():Deck.selection(lines[i],i==index)
 _explain()

func _explain() -> void:
 help.text=_t(_explanation())

func _explanation() -> String:
 if editing:
  if problem!="":return problem
  return "Press a button now. Esc cancels." if listening>=0 else ("Choose a face button or stick click. Assignments swap automatically." if section>=2 else "Select an action, then press a key or mouse button. Conflicts swap. Esc, P and F11 stay fixed.")
 var key:String=fields[tab][selection]
 if problem!="":return problem
 if display.compatibility and (key in display.OPTIONS or key=="Graphics preset"):
  return "Compatibility mode uses temporary video settings. Your normal settings are unchanged."
 elif key=="World":
  match prefs.values[key]:
   "Public":return "Any pilot can join your region. Invite friends from Field link."
   "Friends":return "Only mutual Fluxer friends can join. You play solo while Fluxer is offline."
   "Solo":return "Fly alone. Your region stays private. Field link chat and calls stay available."
 elif key=="Graphics preset":return _t("Recommended for this device   ·   %s\nAdvanced opens manual image and world settings.")%_t(display.recommended)
 elif key=="Render scale" and display.values[key]==display.AUTO_SCALE:return "Starts at 75%. Adaptive resolution can raise it to 100% or lower it to 60%. Text stays sharp."
 elif key=="On-foot view" and KEY_F2 in mapping.slots[0]:
  return "Choose View on the gear wheel. F2 is assigned to another action."
 elif key in STICKS:return "Stick travel for full input. At 60%, moving the stick 60% gives full speed."
 elif key in SAMPLES:return "Adjust a channel to hear it. Preview plays the selected channel for a few seconds."
 elif key=="Flight mode":
  return "Right stick steers. The ship handles roll and approach speed." if prefs.values[key]=="Assisted" else "Right stick rolls. Hold L1 to steer. Manage approach speed manually."
 return HELP.get(key,"")

func _value(key:String):
 if key=="Bindings":return "Edit"
 if key=="Graphics preset":return display.preset()
 if key in STICKS:return sticks.left if key==STICKS[0] else sticks.right
 if key in display.OPTIONS:return display.values[key]
 return prefs.values[key]

func _refresh() -> void:
 if editing:_rows();return
 _shortcut()
 for i in fields[tab].size():
  var key:String=fields[tab][i]
  var v=_value(key)
  lines[i].text=_t(key)
  for j in 2:arrows[i*2+j].visible=key!="Advanced"
  captions[i].queue_redraw()
  if key=="Advanced":captions[i].text=""
  elif key=="Render scale" and v==display.AUTO_SCALE:captions[i].text="Auto"
  elif key=="Frame limit":captions[i].text=_t("%d fps")%v
  elif key=="Camera distance":captions[i].text=_t("%.1f m")%v
  elif v is String:captions[i].text=v
  elif v is bool:captions[i].text="On" if v else "Off"
  else:captions[i].text=Preferences.describe(key,v)
  captions[i].text=_t(captions[i].text)
  meters[i].visible=key in SAMPLES or key in STICKS
  if meters[i].visible:meters[i].value=v
 _focus(selection)

func _step(i:int,delta:int) -> void:
 if editing:
  listening=page*6+i;problem="";_rows();lines[i].grab_focus();return
 var key:String=fields[tab][i]
 lines[i].grab_focus()
 problem=""
 if key=="Bindings":
  picker.hide()
  editing=true
  for b in arrows:b.hide()
  for j in tabs.size():
   tabs[j].visible=j<mapping.PAGES.size()
   if tabs[j].visible:
    tabs[j].text=L.t(mapping.PAGES[j],"controls");tabs[j].position.x=77+j*146;tabs[j].size.x=140
    Deck.button(tabs[j],["next","ship","controller","controller"][j]);tabs[j].set_meta("deck_active",-1)
    _fit_button(tabs[j],140)
  _section(0);return
 if key=="Graphics preset":
  var presets:Array=display.profiles.keys()
  var old:=presets.find(display.preset())
  display.choose(presets[posmod((old if old>=0 else presets.find(display.recommended))+delta,presets.size())]);return
 if key in STICKS:
  if sticks.set_travel(key==STICKS[1],_value(key)+delta*5)!=OK:_failed()
 else:
  var video:bool=key in display.OPTIONS
  var options:Array=display.OPTIONS[key] if video else Preferences.choices(key)
  var offset:=options.find(_value(key))+delta
  var next=(display.values if video else prefs.values).duplicate()
  next[key]=options[clampi(offset,0,options.size()-1) if key=="Render scale" or options[0] is int or options[0] is float else posmod(offset,options.size())]
  if video:
   if display.save(next) and key=="Advanced":_tabs();_shortcut()
   return
  elif prefs.save(next)!=OK:_failed()
  elif profile=="":pending[key]=next[key]
 _apply()
 if key in SAMPLES:_preview()

func _preview() -> void:
 var key:String=fields[tab][selection]
 if key not in SAMPLES:return
 speaker.stop()
 speaker.bus=Sound.VOLUMES[key]
 speaker.stream=load(Sound.ROOT+SAMPLES[key]+".ogg")
 speaker.volume_db=-12
 speaker.play()
 limit.start(3.5)

func _reset_page() -> void:
 if editing:
  if not mapping.save(section,mapping.defaults(section)):_failed()
  _rows();return
 problem=""
 var next:=prefs.values.duplicate()
 for key in fields[tab]:
  if key=="Controller layout":
   var changed:Dictionary=display.values.duplicate();changed[key]="Auto";display.save(changed)
  elif key in STICKS:
   if sticks.set_travel(key==STICKS[1],100)!=OK:_failed()
  elif key in Preferences.OPTIONS:
   next[key]=Preferences.DEFAULTS[Preferences.OPTIONS.keys().find(key)]
   if profile=="":pending[key]=next[key]
 if tab==0:
  if not display.choose(display.recommended,true):return
  _tabs();_shortcut()
 elif tab in [4,5]:
  var graphics=display.values.duplicate()
  var defaults=display.defaults()
  for key in fields[tab]:
   if key in defaults:graphics[key]=defaults[key]
  if not display.save(graphics):return
 if prefs.save(next)!=OK:_failed()
 speaker.stop();_apply()

func _failed() -> void:
 problem="Could not save this setting. Check available storage."
 help.text=_t(problem)

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree() or (is_instance_valid(ship) and ship.suspended_for_focus):return
 if editing and listening<0 and event.is_pressed():
  if section>=2 and event is InputEventJoypadButton:guide.flash(event.button_index)
  elif section<2 and event is InputEventKey:guide.flash(event.physical_keycode)
  elif section<2 and event is InputEventMouseButton:guide.flash(mapping.MOUSE-event.button_index)
 if editing and listening>=0:
  if event is InputEventMouseMotion or event is InputEventJoypadMotion:return
  get_viewport().set_input_as_handled()
  if not event.is_pressed() or event.is_echo():return
  if event is InputEventKey and event.keycode==KEY_ESCAPE:
   listening=-1;_rows();return
  var code:=-1
  if section>=2 and event is InputEventJoypadButton:code=event.button_index
  elif section<2 and event is InputEventKey:code=event.physical_keycode if event.physical_keycode else event.keycode
  elif section<2 and event is InputEventMouseButton:code=mapping.MOUSE-event.button_index
  if not mapping.allowed(section,code):
   problem="Use a face button or stick click." if section>=2 else "Reserved input. Try another key or mouse button."
   _explain();return
  problem=""
  if not mapping.bind(section,listening,code):_failed()
  listening=-1;_rows();return
 var key:int=event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
 var pad:int=event.button_index if event is InputEventJoypadButton and event.pressed else -1
 if event.is_action_pressed("ui_cancel") or (is_instance_valid(ship) and event.is_action_pressed("cancel_ship")):_close()
 elif key==KEY_Q or pad==JOY_BUTTON_LEFT_SHOULDER:_cycle(-1)
 elif key==KEY_E or pad==JOY_BUTTON_RIGHT_SHOULDER:_cycle(1)
 elif editing and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):_turn(-1 if event.is_action_pressed("ui_left") else 1)
 elif lines.has(get_viewport().gui_get_focus_owner()) and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
  _step(selection,-1 if event.is_action_pressed("ui_left",true) else 1)
 else:return
 get_viewport().set_input_as_handled()

func _section(index:int) -> void:
 section=posmod(index,mapping.PAGES.size())
 for i in tabs.size():Deck.selection(tabs[i],section==i,Deck.AQUA)
 page=0;gauge.hide();help.position.y=515
 help.remove_theme_font_size_override("font_size")
 _turn(0)

func _turn(step:int) -> void:
 var count:int=mapping.MAP[section].size()/6
 page=posmod(page+step,count);selection=0;listening=-1;problem=""
 for b in flip:b.visible=count>1
 hint.text="L1 / R1   ·   Q / E      %s              ←  →      %s   %d / %d              Esc      %s"%[_t("Tabs"),_t("Page"),page+1,count,_t("Back")]
 _rows();lines[0].grab_focus()

func _rows() -> void:
 lines[6].hide();lines[7].hide()
 for i in 6:
  var index:=page*6+i
  lines[i].show();meters[i].hide()
  lines[i].text=L.t(mapping.MAP[section][index][0],"controls")
  captions[i].text=_t("Press…") if listening==index else ("" if section>=2 and mapping.slots[section][index]<4 else L.t(mapping.caption(section,index),"controls"))
  captions[i].queue_redraw()
 _focus(selection)

func _face(label:Label,i:int) -> void:
 if not editing and i<fields[tab].size() and fields[tab][i]=="Advanced":
  var center:=label.size*.5
  var box:=Rect2(center-Vector2(12,12),Vector2(24,24))
  label.draw_rect(box,Deck.AQUA if display.values.Advanced else Deck.LINE,true)
  label.draw_rect(box,Deck.AQUA,false,1.5)
  if display.values.Advanced:
   label.draw_polyline(PackedVector2Array([center+Vector2(-7,0),center+Vector2(-2,5),center+Vector2(7,-5)]),Deck.BG,3.,true)
  return
 if not editing or section<2 or listening==i:return
 var code:int=mapping.slots[section][i]
 if code<4:guide.faces(label,label.size*.5,code,Deck.AQUA)
