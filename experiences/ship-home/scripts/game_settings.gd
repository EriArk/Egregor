# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
signal closed
const L=preload("res://scripts/game_language.gd")
const Picker=preload("res://scripts/language_picker.gd")
var picker:Picker
var title_picker:Picker
var heading:=Label.new()
const Paper=preload("res://scripts/world_paper.gd")
const Preferences=preload("res://scripts/ship_preferences.gd")
const Sound=preload("res://scripts/ship_sound.gd")
const Sticks=preload("res://scripts/stick_travel.gd")
const TABS:=["Graphics","Audio","Controls","Flight","Image","World"]
const SYMBOLS:=["terminal","radio","controller","ship","tune","ship"]
const ROWS:=6
const LEFT:=74.
const WIDE:=768.
const NARROW:=588.
const TOP:=162.
const PITCH:=56.
const HEIGHT:=50.
var fields:=[
 ["Graphics preset","Display mode","Frame limit","Adaptive resolution","Performance meter","Advanced"],
 ["Game volume","Music","Ambience","Effects","Character voices","Dialogue speed"],
 ["Look sensitivity","Invert look Y","Camera distance","Left stick","Right stick","Bindings","Controller layout","On-foot view","Menu pointer","Pointer speed","Pointer deadzone"],
 ["Flight mode","Landing assist","Full flight hints","Field brightness","Nearby field fibres","World"],
 ["Render scale","Anti-aliasing","Texture filtering","Vertical sync","Shadows","Lighting"],
 ["Scenery distance","Ground cover","Particles","Effect intensity","Glow","Ambient occlusion","Reflections"]]
const STICKS:=["Left stick","Right stick"]
const SAMPLES:={"Music":"music/particles","Ambience":"ambience/hull","Effects":"effects/ping","Game volume":"effects/toggle"}
const SAMPLE_SECONDS:=3.5
const MUSIC_GAIN:=.445 # Normal deck gain before the Music and Master faders.
const HELP:={
 "Character voices":"Adjust the murmurs of travellers and residents. Text remains visible at zero volume.",
 "Dialogue speed":"While someone is speaking, confirm to reveal the whole line. Confirm again for the next line.",
 "Pointer speed":"How fast the pointer moves when you tilt the right stick in menus.",
 "Pointer deadzone":"How far to tilt the right stick before the pointer moves. Raise this if it drifts.",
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
var line_preview:=preload("moorings/dialogue.gd").new()
var limit:=Timer.new()
var _sample_key:=""
var _music_sources:Array[Node]=[]
var _last_music_step:=-1000
var _focused:=true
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
var counter:=Label.new()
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
var remembered:Dictionary={}
var pad_hints:=false
var pad_id:=-1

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
 process_priority=70 # Check the score and the room musicians after their faders.
 add_child(speaker)
 add_child(limit);limit.one_shot=true;limit.ignore_time_scale=true
 limit.timeout.connect(_stop_preview.bind(true))
 speaker.finished.connect(_stop_preview)
 visibility_changed.connect(_preview_visibility)
 auto_translate_mode=AUTO_TRANSLATE_MODE_DISABLED
 heading.position=Vector2(LEFT,46);heading.size=Vector2(260,48)
 heading.add_theme_font_size_override("font_size",29);add_child(heading)
 device.position=Vector2(333,47);device.size=Vector2(245,46)
 device.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 device.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 device.add_theme_font_size_override("font_size",17)
 device.add_theme_color_override("font_color",Paper.MUTED);add_child(device)
 for i in TABS.size():
  var b:=_button("","",Vector2(LEFT,105),Vector2(120,46),_page.bind(i))
  b.focus_mode=FOCUS_NONE
  tabs.append(b)
 for i in fields[2].size():_make_row(i)
 help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 help.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 help.mouse_filter=MOUSE_FILTER_IGNORE;add_child(help)
 gauge.position=Vector2(LEFT+17,505);gauge.size=Vector2(WIDE-34,26)
 gauge.add_theme_font_size_override("font_size",17)
 gauge.add_theme_color_override("font_color",Paper.HEAD);add_child(gauge)
 sample=_button("","play",Vector2(LEFT+(WIDE-222)*.5,598),Vector2(222,50),_preview)
 back=_button("","back",Vector2(LEFT,598),Vector2(154,50),_close)
 for n in [-1,1]:
  var b:=_button("","",Vector2(0,598),Vector2(64,50),_turn.bind(n))
  Paper.mark(b,"back" if n<0 else "next",Paper.HEAD,24,20)
  flip.append(b);b.hide()
 counter.position.y=598;counter.size=Vector2(82,50)
 counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 counter.add_theme_color_override("font_color",Paper.HEAD)
 counter.add_theme_font_size_override("font_size",19);add_child(counter)
 reset=_button("","refresh",Vector2(0,598),Vector2(200,50),_reset_page)
 hint.position=Vector2(LEFT,650);hint.size=Vector2(WIDE,38)
 hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 hint.add_theme_color_override("font_color",Paper.HEAD);add_child(hint)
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

func _draw() -> void:
 var width:=NARROW if editing else WIDE
 Paper.card(self,Rect2(LEFT-24,27,width+48,664))
 Paper.pill(self,Rect2(device.position,device.size),Paper.PAPER)
 Paper.row(self,Rect2(LEFT,504,width,82),false,false,problem!="",19)

func _t(source:String) -> String:
 var local:=L.t(source,"pointer-options")
 return L.t(source,"settings") if local==source else local

func _language_changed() -> void:
 _stop_preview()
 if title_picker:
  L.apply_font(title_picker.screen)
  title_picker.refresh()
  title_picker.screen.refresh_language()
 if picker:picker.refresh()
 Paper.stationery(self,18)
 Paper.heading(heading,"tune")
 heading.text=_t("Settings" if mapping else "Graphics")
 sample.text=_preview_title()
 back.text=_t("Back")
 for b in lines+arrows+flip+[back,reset,sample]:
  b.add_theme_font_override("font",Paper.face())
 if visible:
  _reset_caption()
  _tabs()
  _refresh()

func _reset_caption() -> void:
 sample.text=_preview_title()
 reset.text=_t("Recommended" if tab==0 else "Reset tab")
 var width:=NARROW if editing else WIDE
 reset.position.x=LEFT+width-(177 if editing else 212)
 _fit_button(reset,LEFT+width-reset.position.x)
 _fit_button(back,154)
 _fit_button(sample,222)
 device.position.x=LEFT+width-device.size.x if editing or not picker else 333
 hint.size.x=width
 queue_redraw()

func _fit_button(b:Button,width:float,px:=19) -> void:
 b.add_theme_font_size_override("font_size",px)
 while px>14 and b.get_combined_minimum_size().x>width:
  px-=1
  b.add_theme_font_size_override("font_size",px)
 b.size.x=width

func _button(text:String,icon:String,pos:Vector2,extent:Vector2,callback:Callable) -> Button:
 var b:=Button.new()
 b.text=text;b.position=pos;b.size=extent
 b.add_theme_font_size_override("font_size",19)
 Paper.button(b,icon);b.pressed.connect(callback);add_child(b)
 return b

func _make_row(i:int) -> void:
 var pos:=Vector2(LEFT,TOP+(i%ROWS)*PITCH)
 var line:=_button("","",pos,Vector2(WIDE,HEIGHT),_step.bind(i,1))
 line.alignment=HORIZONTAL_ALIGNMENT_LEFT
 line.focus_entered.connect(_focus.bind(i));lines.append(line)
 line.gui_input.connect(func(e:InputEvent):
  if e is InputEventMouseMotion and not e.relative.is_zero_approx() and listening<0 and not (picker and picker.panel.visible):
   line.grab_focus())
 var label:=Label.new();label.clip_text=true;label.size=Vector2(192,HEIGHT)
 label.draw.connect(_face.bind(label,i))
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.mouse_filter=MOUSE_FILTER_IGNORE;label.add_theme_color_override("font_color",Paper.HEAD)
 line.add_child(label);captions.append(label)
 for step in [-1,1]:
  var arrow:=Button.new()
  Paper.button(arrow,"",Paper.HEAD,2)
  Paper.mark(arrow,"back" if step<0 else "next",Paper.HEAD,22,14)
  arrow.position=Vector2(WIDE-300 if step<0 else WIDE-54,3)
  arrow.size=Vector2(50,44)
  arrow.focus_mode=FOCUS_NONE
  arrow.pressed.connect(_step.bind(i,step))
  line.add_child(arrow);arrows.append(arrow)
 var bar:=ProgressBar.new();bar.show_percentage=false;bar.size=Vector2(146,10);bar.position=Vector2(299,20)
 bar.mouse_filter=MOUSE_FILTER_IGNORE;Paper.meter(bar);line.add_child(bar);meters.append(bar)

func _format_row(i:int) -> void:
 var line:=lines[i]
 var value:=captions[i]
 var available:=NARROW-242 if editing else (277. if meters[i].visible else WIDE-330)
 var px:=20
 var font:=Paper.face()
 while px>15 and font.get_string_size(line.text,0,-1,px).x>available:px-=1
 line.add_theme_font_size_override("font_size",px)
 line.size=Vector2(NARROW if editing else WIDE,HEIGHT)
 value.position.x=NARROW-210 if editing else WIDE-249
 px=19
 while px>14 and font.get_string_size(value.text,0,-1,px).x>value.size.x:px-=1
 value.add_theme_font_override("font",font)
 value.add_theme_font_size_override("font_size",px)
 line.accessibility_name=line.text+"   "+value.text
 value.queue_redraw()

func bind_profile(key:String) -> void:
 if key==profile and not prefs.values.is_empty():return
 if key!="" and (key.length()!=64 or not key.is_valid_hex_number(false)):return
 _stop_preview()
 remembered.clear();selection=0;listening=-1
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
 remembered.clear()
 pad_hints=ship.prompts.gamepad if is_instance_valid(ship) else not Input.get_connected_joypads().is_empty()
 _leave_mapping()
 show();_page(tab)

func controls(flying:bool,pad:bool) -> void:
 if not mapping:return
 _page(2)
 _step(fields[2].find("Bindings"),1)
 guide_only=true
 _section(int(flying)+2*int(pad))

func _leave_mapping() -> void:
 if guide:guide.hide()
 if picker:picker.show()

func _visible_tabs() -> Array:
 var result:=[0]
 if display.values.Advanced:result.append_array([4,5])
 if mapping:result.append_array([1,2,3])
 return result

func _tabs() -> void:
 var shown:Array=range(mapping.PAGES.size()) if editing else _visible_tabs()
 var span:=NARROW if editing else WIDE
 for i in tabs.size():
  var b:=tabs[i]
  b.visible=i in shown
  if not b.visible:continue
  b.text=L.t(mapping.PAGES[i],"controls") if editing else _t(TABS[i] if mapping or i!=0 else "Overview")
  var rect:=Paper.tab_area(Vector2(LEFT,105.),span,shown.size(),shown.find(i))
  b.position=rect.position
  var icon:String=["next","ship","controller","controller"][i] if editing else SYMBOLS[i]
  var room:=rect.size.x
  if Paper.face().get_string_size(b.text,0,-1,16).x+48>room:
   icon=""
  Paper.tab_button(b,i==(section if editing else tab),icon)
  _fit_button(b,room,18)
  b.size.y=rect.size.y

func _cycle(step:int) -> void:
 if editing:_section(section+step);return
 var shown:=_visible_tabs()
 _page(shown[posmod(shown.find(tab)+step,shown.size())])

func _close() -> void:
 if listening>=0:
  listening=-1;problem="";_rows();lines[selection].grab_focus();return
 if editing:
  editing=false
  _leave_mapping()
  if not guide_only:
   _page(2);return
 _stop_preview();hide();closed.emit()

func _page(index:int) -> void:
 if editing:_section(index);return
 tab=index if index in _visible_tabs() else 0
 _stop_preview();_tabs()
 _reset_caption()
 sample.visible=tab==1 or _can_watch()
 gauge.hide()
 selection=clampi(remembered.get(tab,0),0,fields[tab].size()-1)
 _refresh();lines[selection].grab_focus()

func _pages() -> int:
 var count:int=mapping.MAP[section].size() if editing else fields[tab].size()
 return ceili(float(count)/ROWS)

func _window() -> void:
 var total:=_pages()
 var current:=page if editing else floori(float(selection)/ROWS)
 var width:=NARROW if editing else WIDE
 if not editing:
  # MenuPad uses page as part of the input owner, including ordinary options.
  page=current
  for i in lines.size():lines[i].visible=i<fields[tab].size() and i>=current*ROWS and i<(current+1)*ROWS
 for j in 2:
  flip[j].visible=total>1
  flip[j].position.x=LEFT+width*.5-122+j*154
  flip[j].accessibility_name=_t("Previous page" if j==0 else "Next page")
 counter.visible=total>1
 counter.position.x=flip[0].position.x+68
 counter.text="%d / %d"%[current+1,total]

func _shortcut() -> void:
 var shortcut:="Q / E"
 var close:="Esc"
 if pad_hints:
  if is_instance_valid(ship):
   shortcut=ship.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+" / "+ship.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
   close=ship.prompts.menu_key(false)
  else:
   var family:String=display.pad_family(pad_id)
   shortcut={"xbox":"LB / RB","steam":"LB / RB","nintendo":"L / R"}.get(family,"L1 / R1")
   close="○" if family=="playstation" else "B"
 var adjust:="← →   "+_t("Page" if editing else "Adjust")
 if not editing and _pages()>1 and not pad_hints:adjust+="     PgUp / PgDn   "+_t("Page")
 hint.text=(shortcut+"   "+_t("Tabs")+"        " if _visible_tabs().size()>1 else "")+adjust+"        "+close+"   "+_t("Back")
 if listening>=0:hint.text="Esc  /  Start     "+_t("Cancel")
 var px:=17
 while px>14 and Paper.face(850).get_string_size(hint.text,0,-1,px).x>hint.size.x:px-=1
 hint.add_theme_font_size_override("font_size",px)

func _preview_visibility() -> void:
 if not is_visible_in_tree():_stop_preview()

func _notification(what:int) -> void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  _focused=true
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  _focused=false
  _stop_preview()
 elif what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_EXIT_TREE]:
  _stop_preview()

func _preview_ready() -> bool:
 if not _focused or not is_visible_in_tree() or editing or tab!=1 or problem!="":return false
 if is_instance_valid(ship):
  return ship.paused and ship.menu.page=="desktop" and ship.cabin_ready and not ship.suspended_for_focus \
     and not ship.closing and not ship.transit_locked and not ship.sound.silent
 if title_picker:
  var host=title_picker.screen
  if host.leaving or host.mode not in host.SETTINGS_MODES:return false
 return not get_tree().paused

func _process(_dt:float) -> void:
 if not is_visible_in_tree():return
 if line_preview.active() or _sample_key!="":
  if not _preview_ready():_stop_preview()
  elif _sample_key!="":_sample_tick()
 if line_preview.active():
  line_preview.step(_dt,prefs.values)
  help.text=line_preview.visible()
 if tab!=2 or editing or fields[tab][selection] not in STICKS:return
 var pads:=Input.get_connected_joypads()
 if gauge.visible==pads.is_empty():
  gauge.visible=not pads.is_empty()
  _explain()
 if pads.is_empty():return
 var raw:=Vector2.ZERO
 for pad in pads:
  raw=raw.max(Vector2(Sticks.physical(pad,false),Sticks.physical(pad,true)))
 gauge.text=_t("Physical travel     L  %d%%       R  %d%%")%[roundi(raw.x*100),roundi(raw.y*100)]

func _focus(index:int) -> void:
 if tab==1 and index!=selection:_stop_preview()
 selection=index
 if editing:guide.present(mapping,section,page*ROWS+selection,prefs.values.get("Flight mode","Assisted")=="Assisted")
 else:remembered[tab]=index
 _window()
 if editing or fields[tab][selection] not in STICKS:gauge.hide()
 for i in lines.size():Paper.selection(lines[i],i==index)
 _explain()

func _explain() -> void:
 var width:=NARROW if editing else WIDE
 help.position=Vector2(LEFT+17,530 if gauge.visible else 505)
 help.size=Vector2(width-34,54 if gauge.visible else 80)
 help.add_theme_color_override("font_color",Paper.ROSE if problem!="" else Paper.DARK)
 help.text=_t(_explanation())
 var px:=19
 while px>15 and Paper.face(850).get_multiline_string_size(help.text,0,help.size.x,px).y>help.size.y:px-=1
 help.add_theme_font_size_override("font_size",px)
 queue_redraw()

func _explanation() -> String:
 if editing:
  if problem!="":return problem
  if listening>=0:return "Press a face button or click a stick." if section>=2 else "Press a key or mouse button."
  return "Choose a face button or stick click. Assignments swap automatically." if section>=2 else "Select an action, then press a key or mouse button. Conflicts swap. Esc, P and F11 stay fixed."
 var key:String=fields[tab][selection]
 if problem!="":return problem
 if display.compatibility and (key in display.OPTIONS or key=="Graphics preset"):
  return "Compatibility mode uses temporary video settings. Your normal settings are unchanged."
 elif key=="World":
  match prefs.values[key]:
   "Public":return "Any pilot can join your region. Invite friends from Field link."
   "Friends":return "Only mutual Fluxer friends can join. You play solo while Fluxer is offline."
   "Solo":return "Fly alone. Your region stays private. Field link chat and calls stay available."
 elif key=="Menu pointer":
  match prefs.values[key]:
   "Auto":return "Move the right stick in a menu to bring up the pointer."
   "Focus":return "The pointer stays off. Use the left stick or D-pad to select an item."
   "Pointer":return "Prefer the pointer when opening menus. The left stick and D-pad still work."
 elif key=="Graphics preset":return _t("Recommended for this device   ·   %s\nAdvanced opens manual image and world settings.")%_t(display.recommended)
 elif key=="Render scale" and display.values[key]==display.AUTO_SCALE:return "Starts at 75%. Adaptive resolution can raise it to 100% or lower it to 60%. Text stays sharp."
 elif key=="On-foot view" and mapping and KEY_F2 in mapping.slots[0]:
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
  for j in 2:
   var arrow:=arrows[i*2+j]
   arrow.visible=key not in ["Advanced","Bindings"]
   arrow.accessibility_name=lines[i].text+"   "+_t("Previous value" if j==0 else "Next value")
  if key=="Advanced":captions[i].text=""
  elif key=="Render scale" and v==display.AUTO_SCALE:captions[i].text="Auto"
  elif key=="Frame limit":captions[i].text=_t("%d fps")%v
  elif key=="Camera distance":captions[i].text=_t("%.1f m")%v
  elif v is String:captions[i].text=v
  elif v is bool:captions[i].text="On" if v else "Off"
  else:captions[i].text=Preferences.describe(key,v)
  captions[i].text=_t(captions[i].text)
  meters[i].visible=key in SAMPLES or key in STICKS or key=="Character voices"
  if meters[i].visible:meters[i].value=v
  _format_row(i)
 _focus(selection)

func _step(i:int,delta:int) -> void:
 if editing:
  if i>=_row_count():return
  listening=page*ROWS+i;problem="";selection=i;_rows();lines[i].grab_focus();return
 var key:String=fields[tab][i]
 _select_row(i)
 problem=""
 if key=="Bindings":
  picker.hide()
  editing=true
  for b in arrows:b.hide()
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
 if problem=="" and (key in SAMPLES or key in ["Character voices","Dialogue speed"]):_preview(true)

func _stop_preview(expired:=false)->void:
 speaker.stop()
 speaker.stream=null
 limit.stop()
 line_preview.dismiss()
 if _sample_key=="Music" and is_inside_tree() and get_tree().node_added.is_connected(_watch_source):
  get_tree().node_added.disconnect(_watch_source)
 _music_sources.clear()
 _sample_key=""
 # A held arrow must not start the next excerpt at the time limit.
 # Closing, muting or changing rows ends that run of adjustments.
 if not expired:_last_music_step=-1000

func _sample_allowed(bus:StringName) -> bool:
 var index:=AudioServer.get_bus_index(bus)
 return index>0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index) \
    and prefs.values.get("Game volume",0)>0 and prefs.values.get(String(bus),0)>0

func _watch_source(node:Node) -> void:
 if node!=speaker and (node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D):
  _music_sources.append(node)

func _playing_music(player) -> bool:
 return is_instance_valid(player) and player.is_inside_tree() and player.playing and not player.stream_paused \
    and player.bus==&"Music" and player.volume_db>=-80.

func _music_live() -> bool:
 # An outgoing deck can be the only audible one. Names and program also
 # survive silent intervals, and a room can park a running deck at -100 dB.
 if is_instance_valid(ship):
  for deck in ship.sound.score.decks:
   if _playing_music(deck):return true
 for player in _music_sources:
  if _playing_music(player):return true
 return false

func _sample_tick() -> void:
 if not _sample_allowed(speaker.bus) or not speaker.playing:
  _stop_preview()
  return
 if _sample_key!="Music":return
 if _music_live():
  _stop_preview()
  return
 # Allow a newly unmuted deck to enter before lifting the preview.
 var left:=limit.time_left
 speaker.volume_linear=MUSIC_GAIN*smoothstep(.10,.42,SAMPLE_SECONDS-left)*smoothstep(0.,.45,left)

func _can_watch() -> bool:
 return not editing and tab==0 and is_instance_valid(ship) and ship.paused and get_parent()==ship.menu \
     and is_instance_valid(ship.menu) and ship.menu.has_method("replay_intro")

func _preview_title() -> String:
 return L.t("Replay intro","watch-controls") if _can_watch() else _t("Preview")

func _preview(adjusting:=false) -> void:
 if _can_watch():
  _stop_preview()
  ship.menu.replay_intro()
  return
 if not _preview_ready():
  _stop_preview()
  return
 var key:String=fields[tab][selection]
 if key=="Music":
  if not _sample_allowed(&"Music"):
   _stop_preview()
   return
  var now:=Time.get_ticks_msec()
  if _sample_key=="Music" or (adjusting and now-_last_music_step<500):
   _last_music_step=now
   if _sample_key=="Music":_sample_tick()
   return
 _stop_preview()
 if key=="Character voices" or key=="Dialogue speed":
  if not is_instance_valid(line_preview.voice):
   line_preview.voice=line_preview.Murmur.new()
   # This unbound voice belongs to Settings, including the paused menu.
   if is_instance_valid(ship):
    line_preview.voice.process_mode=Node.PROCESS_MODE_ALWAYS
    line_preview.voice._in_replay=true
   add_child(line_preview.voice)
  line_preview.identity="settings"
  line_preview.mood="pleased"
  line_preview.locale=L.current()
  line_preview.body=_t(_explanation())
  line_preview.read(prefs.values)
  return
 if key not in SAMPLES:return
 # A master adjustment uses a real effect, with both channel faders intact.
 var bus:StringName=Sound.VOLUMES["Effects" if key=="Game volume" else key]
 if not _sample_allowed(bus):return
 _sample_key=key
 if key=="Music":
  if _music_live():
   _stop_preview()
   return
  # Also cover the title screen, player piano and local 3D performances.
  # Enumerate once per excerpt, then watch for players added mid-sample.
  for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
   for node in get_tree().root.find_children("*",kind,true,false):_watch_source(node)
  get_tree().node_added.connect(_watch_source)
  if _music_live():
   _stop_preview()
   return
 var path:String=Sound.ROOT+SAMPLES[key]+".ogg"
 var clip:AudioStream=load(path) as AudioStream if ResourceLoader.exists(path) else null
 if not clip:
  _stop_preview()
  return
 speaker.bus=bus
 speaker.stream=clip
 if key=="Music":
  _last_music_step=Time.get_ticks_msec()
  speaker.volume_linear=0.
  speaker.play(minf(12.,maxf(0.,clip.get_length()-SAMPLE_SECONDS)))
 else:
  speaker.volume_db=-12.
  speaker.play()
 limit.start(SAMPLE_SECONDS)

func _reset_page() -> void:
 problem=""
 if editing:
  if not mapping.save(section,mapping.defaults(section)):_failed()
  _rows();return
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
 _stop_preview();_apply()

func _failed() -> void:
 problem="Could not save this setting. Check available storage."
 _stop_preview()
 _explain()

func _row_count() -> int:
 if editing:return mini(ROWS,mapping.MAP[section].size()-page*ROWS)
 return fields[tab].size()

func _select_row(i:int) -> void:
 if not lines[i].visible:_focus(i)
 lines[i].grab_focus()

func _move(vertical:int,horizontal:int) -> bool:
 var focus:=get_viewport().gui_get_focus_owner()
 var footer:Array[Button]=[back]
 for b in [sample,flip[0],flip[1],reset]:
  if b.visible:footer.append(b)
 if footer.has(focus):
  if horizontal:footer[posmod(footer.find(focus)+horizontal,footer.size())].grab_focus()
  else:_select_row(selection if vertical<0 else 0)
 elif lines.has(focus):
  if horizontal:
   if editing:
    if _pages()>1:_turn(horizontal)
   else:_step(selection,horizontal)
  elif editing and selection+vertical<0 and page>0:
   _turn(-1);_select_row(_row_count()-1)
  elif editing and selection+vertical>=_row_count() and page+1<_pages():_turn(1)
  elif selection+vertical<0:back.grab_focus()
  elif selection+vertical>=_row_count():
   if sample.visible:sample.grab_focus()
   else:back.grab_focus()
  else:_select_row(selection+vertical)
 else:return false
 return true

func _capture(event:InputEvent) -> void:
 # MenuPad yields the raw stream here. Both face buttons can be assigned.
 get_viewport().set_input_as_handled()
 if event is InputEventMouseMotion or event is InputEventJoypadMotion:return
 if not event.is_pressed() or event.is_echo():return
 if (event is InputEventKey and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE)) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START):
  _close();return
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_LEFT and back.get_rect().has_point(make_input_local(event).position):
   _close();return
  if event.device==InputEvent.DEVICE_ID_EMULATION:return
 if event is InputEventScreenTouch:
  if back.get_rect().has_point(make_input_local(event).position):_close()
  return
 var code:=-1
 if section>=2 and event is InputEventJoypadButton:code=event.button_index
 elif section<2 and event is InputEventKey:code=event.physical_keycode if event.physical_keycode else event.keycode
 elif section<2 and event is InputEventMouseButton:code=mapping.MOUSE-event.button_index
 if not mapping.allowed(section,code):
  problem="Use a face button or stick click." if section>=2 else "Reserved input. Try another key or mouse button."
  _explain();return
 problem=""
 if not mapping.bind(section,listening,code):_failed()
 listening=-1;_rows()

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree() or (is_instance_valid(ship) and ship.suspended_for_focus):return
 if picker and picker.panel.visible:return
 if editing and listening>=0:
  _capture(event);return
 if event.is_pressed():
  if event is InputEventJoypadButton and (not pad_hints or pad_id!=event.device):
   pad_hints=true;pad_id=event.device;_shortcut()
  elif pad_hints and event is InputEventKey:
   pad_hints=false;_shortcut()
  if editing:
   if section>=2 and event is InputEventJoypadButton:guide.flash(event.button_index)
   elif section<2 and event is InputEventKey:guide.flash(event.physical_keycode)
   elif section<2 and event is InputEventMouseButton:guide.flash(mapping.MOUSE-event.button_index)
 var key:int=event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
 var pad:int=event.button_index if event is InputEventJoypadButton and event.pressed else -1
 var vertical:=int(event.is_action_pressed("ui_down",true))-int(event.is_action_pressed("ui_up",true))
 var horizontal:=int(event.is_action_pressed("ui_right",true))-int(event.is_action_pressed("ui_left",true))
 if event.is_action_pressed("ui_cancel") or (is_instance_valid(ship) and event.is_action_pressed("cancel_ship")):_close()
 elif key==KEY_Q or pad==JOY_BUTTON_LEFT_SHOULDER:_cycle(-1)
 elif key==KEY_E or pad==JOY_BUTTON_RIGHT_SHOULDER:_cycle(1)
 elif key in [KEY_PAGEUP,KEY_PAGEDOWN] and _pages()>1:_turn(-1 if key==KEY_PAGEUP else 1)
 elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and _pages()>1:
  var width:=NARROW if editing else WIDE
  if not Rect2(LEFT,TOP,width,PITCH*ROWS).has_point(make_input_local(event).position):return
  _turn(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
 elif (vertical or horizontal) and _move(vertical,horizontal):pass
 else:return
 get_viewport().set_input_as_handled()

func _section(index:int) -> void:
 section=posmod(index,mapping.PAGES.size())
 _tabs();_reset_caption()
 page=0;gauge.hide()
 _turn(0)

func _turn(step:int) -> void:
 if not editing:
  var next:=posmod(floori(float(selection)/ROWS)+step,_pages())
  _select_row(next*ROWS);return
 page=posmod(page+step,_pages());selection=0;listening=-1;problem=""
 _rows();lines[0].grab_focus()

func _rows() -> void:
 var count:=_row_count()
 back.text=_t("Cancel" if listening>=0 else "Back")
 _shortcut()
 for i in lines.size():
  lines[i].visible=i<count
  if i>=count:continue
  var index:=page*ROWS+i
  meters[i].hide()
  lines[i].text=L.t(mapping.MAP[section][index][0],"controls")
  captions[i].text=_t("Press…") if listening==index else ("" if section>=2 and mapping.slots[section][index]<4 else L.t(mapping.caption(section,index),"controls"))
  _format_row(i)
  if captions[i].text.is_empty():lines[i].accessibility_name+=mapping.caption(section,index)
 _focus(selection)

func _face(label:Label,i:int) -> void:
 if not editing and i<fields[tab].size() and fields[tab][i]=="Advanced":
  var center:=label.size*.5
  var box:=Rect2(center-Vector2(13,13),Vector2(26,26))
  Paper.pill(label,box,Paper.HEAD if display.values.Advanced else Paper.CREAM,Paper.HEAD,2)
  if display.values.Advanced:
   label.draw_polyline(PackedVector2Array([center+Vector2(-7,0),center+Vector2(-2,5),center+Vector2(7,-5)]),Paper.CREAM,3.,true)
  return
 var index:=page*ROWS+i
 if not editing or section<2 or listening==index or i>=_row_count():return
 var code:int=mapping.slots[section][index]
 if code<4:guide.faces(label,label.size*.5,code,Paper.HEAD)
