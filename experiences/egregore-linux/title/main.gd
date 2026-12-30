# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const L=preload("res://scripts/game_language.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Transit=preload("res://assets/transit/transit.gd")
const Editor=preload("pilot.gd")
var status_file:=OS.get_environment("EGREGORE_TITLE")
var view:Dictionary={}
var flight
var poster:=TextureRect.new()
var news:=preload("news.gd").new()
var canvas:=Control.new()
var sheet:=Control.new()
var menu:=VBoxContainer.new()
var editor:=Editor.new()
var settings:=preload("res://scripts/game_settings.gd").new()
var settings_button:Button
var nick:=LineEdit.new()
var keys:=preload("res://scripts/link_keys.gd").new()
var key_layer:=Control.new()
var key_sheet:=Panel.new()
var pad:=preload("res://scripts/menu_pad.gd").new()
var restore_action:=""
var restore_mode:=""
var menu_height:=0.
var hint_key:=""
var detail:Label
var division:Label
var heading:Label
var footer:Label
var mode:=""
var previous:=""
var daily:=preload("res://scripts/daily_notice.gd").new()
var leaving:=false
var clock:=0.0
var quiet_time:=0.0

const Link=preload("res://addons/avatar/comms/fluxer_link.gd")
var access
var pair_code:Label
var copy_button:Button
var feedback_until:=0
const COPY_ACTION="Copy code     ·     Ctrl+C"
const SETTINGS_MODES=["welcome","profile","offline","new","retry","login_error","error"]

# Retain the original display strings across language changes. Never rebuild
# the menu, replay a host event or translate a pairing code or a typed name.
func _caption(widget:Control,source:String,fields:Dictionary={}) -> void:
 widget.set_meta("title_source",source)
 widget.set_meta("title_fields",fields)
 _translate_caption(widget)

func _translate_caption(widget:Control) -> void:
 if not widget.has_meta("title_source"):return
 var text:=L.t(widget.get_meta("title_source"),str(widget.get_meta("title_domain","title")))
 var fields:Dictionary=widget.get_meta("title_fields")
 widget.set("text",text if fields.is_empty() else text.format(fields))
 if widget==heading or widget==detail or widget==division:_fit_caption(widget as Label)
 if widget is Button and widget.has_meta("title_px"):
  var px:int=widget.get_meta("title_px")
  while px>16 and Paper.face().get_string_size(widget.text,0,-1,px).x>382:px-=1
  widget.add_theme_font_size_override("font_size",px)

func _fit_caption(label:Label) -> void:
 var px:=22 if label==heading else 19 if label==detail else 14
 var font:=Paper.face(800 if label==detail else 950)
 label.add_theme_font_override("font",font)
 if label==detail:
  while px>15 and font.get_multiline_string_size(label.text,0,448,px).y>label.size.y:px-=1
 else:
  while px>15 and font.get_string_size(label.text,0,-1,px).x>label.size.x:px-=1
 label.add_theme_font_size_override("font_size",px)

func refresh_language() -> void:
 if not is_instance_valid(heading):return
 Paper.stationery(menu,20)
 for label in [division,heading,detail]:_translate_caption(label)
 nick.placeholder_text=L.t("Pilot name","title")
 for button in menu.get_children():
  if button is Button:
   button.add_theme_font_override("font",Paper.face())
   _translate_caption(button)
 if keys.visible:_key_labels()
 var update:=menu.get_node_or_null("DailyUpdate") as Button
 if update:update.tooltip_text=news.update_title(daily.build,daily.title)
 news.refresh_language()
 _footer_hint()

func _copy_code() -> void:
 if mode!="pair" or not access or access.state!="pairing" or not pair_code.visible:return
 if access.code.is_empty() or access.code!=pair_code.text:return
 var copied:=false
 if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
  DisplayServer.clipboard_set(access.code)
  copied=DisplayServer.clipboard_get()==access.code
 _caption(copy_button,"Code copied" if copied else "Copy failed · Enter manually")
 feedback_until=Time.get_ticks_msec()+2000

func _code_pressed(event:InputEvent) -> void:
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  _copy_code()
  pair_code.accept_event()

func _start_login():
 if not Link.native_field():_send("login");return
 if not access:
  access=Link.new();add_child(access)
  access.changed.connect(_login_status)
 _menu("pair")
 access.link(true)

func _login_status():
 if mode!="pair":return
 if access.state=="offline":
  _menu("welcome")
  _caption(detail,access.detail)
  return
 var ready:bool=access.state=="pairing" and not access.code.is_empty()
 pair_code.text=access.code if ready else ""
 pair_code.visible=ready
 copy_button.visible=ready
 _arrange()
 _caption(detail,"Paste at fluxer.com/login?handoff=1 within five minutes. Approve only your own device." if ready else access.detail)
 if settings.title_picker.panel.visible or settings.title_picker.launch.has_focus():return
 if not menu.get_children().has(get_viewport().gui_get_focus_owner()) or (not ready and copy_button.has_focus()):
  menu.get_child(0 if ready else 1).grab_focus()

func _stop_login():
 _menu("welcome")
 access.reset()
 _caption(detail,"One approval connects your pilot, friends, chat and calls on this device.")

func _ready() -> void:
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 # Sign-in needs only the existing flight deck artwork. Keep the pilot's
 # live ship for the profile menu without compiling the sky at first launch.
 var base:=ColorRect.new();base.color=Color("080f20");base.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(base);base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var art:=AtlasTexture.new();art.atlas=preload("res://assets/transit/transit-boot.png")
 art.region=Rect2(530,0,750,720)
 poster.texture=art;poster.mouse_filter=MOUSE_FILTER_IGNORE
 poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 add_child(poster)
 get_window().size_changed.connect(_fit_flight)
 var shade:=TextureRect.new()
 var tex:=GradientTexture2D.new();tex.gradient=Gradient.new()
 tex.gradient.colors=PackedColorArray([Color("070d1d"),Color("080f20"),Color("07152600")])
 tex.gradient.offsets=PackedFloat32Array([0,.42,.60])
 shade.texture=tex;shade.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(shade);shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 add_child(canvas);canvas.size=Vector2(1280,720)
 resized.connect(_layout);_layout()
 var insignia:=preload("orbit.gd").new()
 insignia.mouse_filter=MOUSE_FILTER_IGNORE;canvas.add_child(insignia)
 # The original orbit, wordmark and transit art remain on the cover.
 division=_label("",145,69,14,Color("84ebdd"))
 division.size=Vector2(417,24);division.clip_text=true
 _caption(division,"O C T O F O X      /      F L I G H T   D I V I S I O N")
 var word:=_label("EGREGORE",76,105,78,Paper.CREAM)
 var font:=FontVariation.new();font.base_font=ThemeDB.fallback_font;font.spacing_glyph=5
 word.add_theme_font_override("font",font)
 sheet.size=canvas.size;sheet.mouse_filter=MOUSE_FILTER_IGNORE;canvas.add_child(sheet)
 sheet.draw.connect(_paper)
 heading=_label("",124,229,22,Paper.HEAD)
 heading.size=Vector2(406,36);heading.clip_text=true
 heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 detail=_label("",82,273,19,Paper.DARK);detail.size=Vector2(448,88)
 detail.clip_text=true
 detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 pair_code=_label("",82,271,35,Paper.HEAD)
 pair_code.size=Vector2(448,56)
 pair_code.add_theme_font_override("font",Paper.face())
 pair_code.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 pair_code.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 pair_code.add_theme_stylebox_override("normal",Paper.frame(Paper.SELECTED,Paper.SEA,8,2,16,2))
 pair_code.mouse_filter=MOUSE_FILTER_STOP
 pair_code.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 pair_code.gui_input.connect(_code_pressed)
 canvas.add_child(menu);menu.position=Vector2(82,369);menu.size.x=448
 Paper.stationery(menu,20)
 footer=_label("",54,661,17,Paper.CREAM)
 footer.add_theme_stylebox_override("normal",Paper.frame(Paper.HEAD,Paper.HEAD,21,6,22))
 footer.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 canvas.add_child(news)
 nick.max_length=24;nick.placeholder_text=L.t("Pilot name","title");nick.custom_minimum_size.y=53
 nick.add_theme_color_override("font_selected_color",Paper.DARK)
 nick.text_submitted.connect(func(_value):_name())
 key_layer.size=canvas.size;canvas.add_child(key_layer);key_layer.hide()
 key_layer.gui_input.connect(_outside_keys)
 key_sheet.position=Vector2(601,318);key_sheet.size=Vector2(613,231)
 Paper.panel(key_sheet);key_layer.add_child(key_sheet)
 keys.field=nick;keys.position=Vector2(23,24);key_sheet.add_child(keys)
 keys.finished.connect(_end_keys.bind(true))
 for item in keys.get_children():
  if item is Button:item.pressed.connect(_key_labels)
 editor.navigation=pad
 add_child(editor);editor.hide();editor.command.connect(_send)
 add_child(settings);settings.closed.connect(_resume)
 settings.bind_profile("")
 settings.connect_title(self)
 add_child(pad)
 _layout()
 _menu("loading")
 _read()
 RenderingServer.frame_post_draw.connect(_first_frame,CONNECT_ONE_SHOT)

func _first_frame() -> void:
 if OS.has_environment("EGREGORE_MANAGED_LAUNCH"):print("egregore/first-frame")
 # Warm only resources. No game nodes, profile reads or network admission.
 if not leaving and OS.has_environment("OCTOFOX_SHIP_LAUNCH"):Transit.prepare()

func _backdrop() -> void:
 if mode in ["profile","offline"] and not flight:
  flight=Transit.Flight.new()
  settings.flight=flight
  add_child(flight)
  _fit_flight()
  flight.set_process(false)
  var camera:Camera3D=flight.space.get_camera_3d()
  camera.fov=56
  camera.position=Vector3(8.0,7.3,20)
  camera.look_at(Vector3(-7.2,-3.5,2))
  flight.sky_material.set_shader_parameter("source_bearing",Vector3(-.44,-.27,-.88))
  flight.local_ship.rotation_degrees=Vector3(0,34,-11)
  move_child(flight,poster.get_index()+1)
  flight.space.msaa_3d=get_window().msaa_3d
  flight.space.scaling_3d_scale=get_window().scaling_3d_scale
 if flight:
  flight.visible=not editor.visible and view.get("state") in ["connected","offline"]
  flight.space.render_target_update_mode=SubViewport.UPDATE_ALWAYS if flight.visible else SubViewport.UPDATE_DISABLED
  poster.visible=not flight.visible

func _fit_flight() -> void:
 var fit:=maxf(size.x/1280.,size.y/720.)
 poster.size=Vector2(750,720)*fit
 poster.position=Vector2(size.x-poster.size.x,(size.y-poster.size.y)*.5)
 if not flight:return
 # The canvas uses logical coordinates. Keep the 3D buffer in display pixels.
 var pixels:=Vector2(get_window().size).max(Vector2.ONE)
 flight.size=pixels
 flight.scale=size/pixels

func _resume() -> void:
 canvas.show()
 _footer_hint()
 if is_instance_valid(settings_button):settings_button.grab_focus()
 elif menu.get_child_count():menu.get_child(0).grab_focus()

func _settings() -> void:
 canvas.hide()
 settings.open()

func _layout() -> void:
 _fit_flight()
 var fit:=minf(size.x/1280,size.y/720)
 canvas.scale=Vector2.ONE*fit;canvas.position=(size-canvas.size*fit)*.5
 if is_instance_valid(editor):
  editor.position=canvas.position;editor.scale=canvas.scale
  settings.position=canvas.position;settings.scale=canvas.scale

func _label(text:String,x:int,y:int,px:int,color:Color) -> Label:
 var label:=Label.new();label.text=text;label.position=Vector2(x,y)
 label.mouse_filter=MOUSE_FILTER_IGNORE
 label.add_theme_font_size_override("font_size",px);label.add_theme_color_override("font_color",color)
 canvas.add_child(label);return label

func _paper() -> void:
 Paper.card(sheet,Rect2(54,211,504,menu.position.y+menu_height+17-211),Paper.CREAM,32)
 var warning:=mode in ["error","login_error","retry","retry_avatar","signout","confirm"]
 Paper.pill(sheet,Rect2(81,230,34,34),Paper.PEACH if warning else Paper.SUN)
 var mark:="refresh" if mode in ["retry","retry_avatar"] else "back" if mode in ["confirm","signout"] else "user"
 Paper.Icons.draw(sheet,mark,Vector2(98,247),21,Paper.DARK)

func _action(text:String,symbol:String,handler:Callable,primary:=false,domain:="title") -> void:
 var b:=Button.new()
 b.set_meta("title_domain",domain)
 b.set_meta("title_px",22 if primary else 19)
 _caption(b,text)
 b.custom_minimum_size.y=53 if primary else 45
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT;menu.add_child(b)
 var danger:=text in ["Sign out","Quit game"]
 Paper.button(b,symbol,Paper.CREAM if primary else Paper.ROSE if danger else Paper.HEAD,16)
 b.clip_text=true
 if primary:
  for state in ["normal","hover","pressed","hover_pressed"]:
   var box:=b.get_theme_stylebox(state) as StyleBoxFlat
   box.bg_color=Paper.HEAD if state in ["normal","pressed"] else Paper.SEA
   box.border_color=Paper.HEAD
  for tint in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
   b.add_theme_color_override(tint,Paper.CREAM)
  var focus:=b.get_theme_stylebox("focus") as StyleBoxFlat
  focus.set_expand_margin_all(3)
 b.pressed.connect(handler)

func _board(training:bool) -> void:
 get_node("/root/GameDisplay").request_training=training
 _send("play")

func _send(action:String) -> void:
 print("egregore/"+action)

func _name() -> void:
 var value:=nick.text.strip_edges()
 if value.is_empty():_caption(detail,"Choose a pilot name to continue.");return
 var file:=FileAccess.open(status_file.get_base_dir()+"/name",FileAccess.WRITE)
 if not file:_caption(detail,"Could not save your name. Check available storage.");return
 file.store_string(value);file.close();_send("name")

# Reuse the game's composer with the real LineEdit as its only draft. Give
# its native buttons a closed focus loop, so Done cannot submit a name.
func _open_keys() -> void:
 if mode!="name" or keys.visible:return
 settings.title_picker.hide()
 key_layer.show();keys.show_keys()
 var buttons:=keys.get_children()
 for i in buttons.size():
  var b:=buttons[i] as Button
  b.focus_mode=FOCUS_ALL
  Paper.button(b,"",Paper.HEAD,2)
  b.add_theme_font_size_override("font_size",20 if i<33 else 17)
  var width:=11 if i<33 else 5
  var start:=i-i%11 if i<33 else 33
  var up:=22+2*(i-33) if i>=33 else i-11 if i>=11 else 33+mini(4,i/2)
  var down:=2*(i-33) if i>=33 else i+11 if i<22 else 33+mini(4,(i-22)/2)
  b.focus_neighbor_top=b.get_path_to(buttons[up])
  b.focus_neighbor_bottom=b.get_path_to(buttons[down])
  b.focus_neighbor_left=b.get_path_to(buttons[start+posmod(i-start-1,width)])
  b.focus_neighbor_right=b.get_path_to(buttons[start+(i-start+1)%width])
  b.focus_previous=b.get_path_to(buttons[posmod(i-1,buttons.size())])
  b.focus_next=b.get_path_to(buttons[(i+1)%buttons.size()])
 _key_labels()
 buttons[0].grab_focus()

func _key_labels() -> void:
 for i in 4:keys.get_child(34+i).text=L.t(["Shift","Space","Erase","Done"][i],"companion")
 Paper.selection(keys.get_child(34) as Button,keys.shift)

func _end_keys(done:=false) -> void:
 keys.hide();key_layer.hide()
 settings.title_picker.show()
 if mode=="name" and nick.is_visible_in_tree():
  if done and not nick.text.strip_edges().is_empty():menu.get_child(1).grab_focus()
  else:nick.grab_focus()

func _outside_keys(event:InputEvent) -> void:
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
  key_layer.accept_event();_end_keys()

func _ask_signout() -> void:
 previous=mode
 _menu("signout")

func _return_menu() -> void:
 _menu(previous)

func _arrange() -> void:
 var compact:=mode=="profile"
 var prompt:=mode in ["confirm","signout"]
 detail.visible=not prompt
 detail.position.y=335 if pair_code.visible else 265 if compact else 273
 detail.size=Vector2(448,30 if compact else 88)
 _fit_caption(detail)
 menu.position.y=280 if prompt else 432 if pair_code.visible else 300 if compact else 369
 var order:Array[Control]=[]
 for item in menu.get_children():
  if item.visible:order.append(item)
 var dense:=order.size()>=7
 var gap:=5 if dense else 7
 menu.add_theme_constant_override("separation",gap)
 menu_height=maxi(0,order.size()-1)*gap
 for b in order:
  if b is Button and b.custom_minimum_size.y<=45:b.custom_minimum_size.y=42 if dense else 45
  menu_height+=b.custom_minimum_size.y
 menu.size=Vector2(448,menu_height)
 sheet.queue_redraw()
 # The language picker owns Right. The news card is a normal stop in the
 # focus loop, including when its optional shortcut is unavailable.
 if news.tile.visible:order.append(news.tile)
 for i in order.size():
  var b:=order[i]
  b.focus_neighbor_top=b.get_path_to(order[posmod(i-1,order.size())])
  b.focus_neighbor_bottom=b.get_path_to(order[(i+1)%order.size()])
  b.focus_previous=b.focus_neighbor_top
  b.focus_next=b.focus_neighbor_bottom
 if news.tile.visible:
  news.tile.focus_neighbor_left=news.tile.get_path_to(order[0])
  news.tile.focus_neighbor_right=news.tile.get_path_to(settings.title_picker.launch)
 _footer_hint()

func _menu(next:String) -> void:
 if next==mode:return
 var restoring:=mode in ["confirm","signout"] and next==restore_mode
 if next in ["confirm","signout"]:
  var focus:=get_viewport().gui_get_focus_owner()
  restore_action=str(focus.get_meta("title_source","")) if focus else ""
  restore_mode=mode
 elif mode=="editor" and next in ["profile","new"]:
  restoring=true
  restore_action="Appearance" if next=="profile" else "Create character"
 if settings.title_picker.panel.visible:settings.title_picker.toggle()
 if news.overlay.visible:news.toggle()
 if keys.visible:_end_keys()
 pair_code.hide();pair_code.text="";feedback_until=0
 mode=next
 news.tile.visible=news.available and mode in SETTINGS_MODES
 if mode=="loading":quiet_time=0.
 for b in menu.get_children():
  menu.remove_child(b)
  if b!=nick:b.queue_free()
 settings_button=null
 _caption(heading,"PILOT ACCESS")
 match mode:
  "welcome":
   _action("Sign in with Fluxer","user",_start_login,true)
   if Link.native_field():_action("Pilot only · Browser","next",_send.bind("login"))
  "pair":
   _caption(heading,"FLUXER   /   SIGN-IN CODE")
   _action(COPY_ACTION,"copy",_copy_code,true)
   copy_button=menu.get_child(-1)
   copy_button.hide()
   _action("Open Fluxer","next",func():OS.shell_open(Link.APPROVE))
   _action("Cancel","back",_stop_login)
  "retry":
   _caption(heading,"CONNECTION INTERRUPTED")
   _action("Retry connection","refresh",_send.bind("login"),true)
  "offline":
   _caption(heading,"WELCOME, {name}",{"name":str(view.name).to_upper().left(24)})
   _action("Board offline","ship",_send.bind("play-offline"),true)
   _action("Retry connection","refresh",_send.bind("login"))
  "login_error":
   _caption(heading,"SIGN-IN FAILED")
   _action("Try sign-in again","refresh",_send.bind("login"),true)
  "retry_avatar":
   _caption(heading,"APPEARANCE NOT SAVED")
   _action("Retry save","refresh",_send.bind("retry-avatar"),true)
  "error":
   _caption(heading,"PILOT UNAVAILABLE")
   _action("Restart game","refresh",func():Transit.request_exit(72),true)
  "opening","waiting":
   _caption(heading,"WAITING FOR FLUXER")
   _action("Cancel sign-in","back",_send.bind("cancel"),true)
   if mode=="waiting":_action("Open browser again","next",_send.bind("browser"))
  "name":
   _caption(heading,"CREATE YOUR PILOT")
   menu.add_child(nick);_action("Continue","assigned",_name,true)
   _action("Keyboard","controller",_open_keys,false,"companion")
   _action("Sign out","back",_ask_signout)
  "profile","new":
   _caption(heading,"WELCOME, {name}",{"name":str(view.name).to_upper().left(24)})
   if mode=="profile":_action("Board ship","ship",_board.bind(false),true)
   _action("Create character" if mode=="new" else "Appearance","user",_send.bind("edit"),mode=="new")
   if mode=="profile":_action("Training","assigned",_board.bind(true))
   _action("Sign out","back",_ask_signout)
  "signout":
   _caption(heading,"SIGN OUT ON THIS PC?")
   _action("Stay signed in","user",_return_menu,true)
   _action("Sign out","back",_send.bind("logout"))
  "confirm":
   _caption(heading,"Quit game")
   _action("Keep playing","ship",_return_menu,true)
   _action("Quit game","back",Transit.request_exit)
 if mode in SETTINGS_MODES:
  _action("Settings","tune",_settings)
  settings_button=menu.get_child(-1)
  if mode in ["new","profile"]:menu.move_child(settings_button,menu.get_child_count()-2)
 if mode not in ["confirm","signout","pair"]:_action("Quit game","back",Transit.request_exit)
 _update_offer(false)
 _arrange()
 if mode!="loading" and not settings.visible:
  if restoring and restore_action!="":
   for item in menu.get_children():
    if item.get_meta("title_source","")==restore_action and item.visible:
     item.grab_focus();return
  menu.get_child(1 if mode=="pair" else 0).grab_focus()

func _update_offer(arrange:=true) -> void:
 if daily.build<=0 or mode not in ["welcome","profile","offline","new","login_error","retry"]:return
 # Append without rebuilding the menu. Do not steal focus from the current
 # choice, a text field, settings or an open release card.
 var b:=menu.get_node_or_null("DailyUpdate") as Button
 if not b:
  _action("","refresh",func():Transit.request_exit(daily.RESTART))
  b=menu.get_child(-1);b.name="DailyUpdate"
  menu.move_child(b,menu.get_child_count()-2)
 _caption(b,"Update and restart   ·   {build}",{"build":daily.build})
 b.tooltip_text=news.update_title(daily.build,daily.title)
 Paper.selection(b,true)
 if arrange:_arrange()

func _read() -> void:
 if leaving:return
 if not FileAccess.file_exists(status_file):
  _caption(detail,"The game service stopped. Restart Egregore to reconnect.");_menu("error");return
 var data=JSON.parse_string(FileAccess.get_file_as_string(status_file))
 if not data is Dictionary or not data.has("state") or data==view:return
 # Discard followed immediately by Play can leave a GLTF import in flight.
 # Poll the latest host state again rather than joining it on the render thread.
 if data.get("play",false) and editor.loader.worker.is_alive():
  editor.clear()
  return
 if data.get("state")!=view.get("state") or data.get("ready")!=view.get("ready") or data.get("savingAvatar")!=view.get("savingAvatar"):quiet_time=0.
 view=data
 if data.get("play",false):
  get_node("/root/GameDisplay").set_meta(&"boarding_call",{"key":data.get("settingsKey",""),"name":data.get("name","")})
  preload("model_loader.gd").board(get_node("/root/GameDisplay"),data)
  leaving=true
  if get_tree().change_scene_to_file("res://transit.tscn")!=OK:
   leaving=false
   _caption(detail,"Flight data missing. Reinstall the game.");_menu("error")
  return
 var editing:bool=data.get("editing",false) and data.get("ready",false)
 if data.get("ready",false):settings.bind_profile(data.get("settingsKey",""))
 elif data.state=="signed_out":settings.bind_profile("")
 canvas.visible=not editing and not settings.visible;editor.visible=editing
 if editing:
  if news.overlay.visible:news.toggle()
  mode="editor";_backdrop();editor.present(data);return
 editor.clear()
 var next:="loading"
 _caption(detail,str(data.detail))
 match data.state:
  "disabled":
   next="error"
   if str(data.detail).strip_edges()=="":_caption(detail,"Check that your account storage is available and restart.")
  "error","reconnecting":
   next="retry" if data.state=="reconnecting" else "login_error"
   if str(data.detail).strip_edges()=="":_caption(detail,"Check your network connection and try again.")
  "signed_out":
   next="welcome";nick.clear()
   _caption(detail,"One approval connects your pilot, friends, chat and calls on this device." if Link.native_field() else "Sign in with Fluxer to open your OctoFox profile.")
  "waiting","opening":
   next=data.state;_caption(detail,"Opening Fluxer in your browser…" if data.state=="opening" else "Finish in the latest Fluxer tab. Reopening starts a new sign-in.")
  "offline":
   if data.get("brokenAvatar",false):next="error"
   elif data.get("ready",false) and data.get("canPlay",false):
    next="offline"
    _caption(detail,"Solo progress stays on this device. To trade or play online, save and restart Egregore.")
   else:_caption(detail,"Loading your pilot…")
  "connected":
   if data.get("brokenAvatar",false):next="error"
   elif data.get("retryAvatar",false):
    next="retry_avatar";_caption(detail,"Your changes are waiting to upload. Retry now or stay here for an automatic retry.")
   elif data.get("savingAvatar",false):_caption(detail,"Saving your appearance…")
   elif data.busy:_caption(detail,"Synchronizing your pilot…")
   elif not data.ready and str(data.detail).is_empty():_caption(detail,"Loading your pilot…")
   elif data.ready:
    if data.needsName:
     next="name"
     if not data.detail.begins_with("Choose a single-line") and not data.detail.begins_with("Could not") and not data.detail.begins_with("Your profile changed"):_caption(detail,"Choose a display name for your OctoFox profile. You can use up to 24 characters.")
    elif data.needsAvatar:
     next="new";_caption(detail,"What’ll you wear through the portal? They’ll fit you for a training suit at the Academy.")
    elif data.canPlay:
     next="profile";_caption(detail,"Your OctoFox profile is ready.")
   if next=="loading" and mode=="name":return
 if mode=="confirm":
  previous=next
 elif mode=="signout" and next in ["profile","name","new"]:
  previous=next
 else:_menu(next)
 _backdrop()

func _process(delta:float) -> void:
 if feedback_until and Time.get_ticks_msec()>=feedback_until:
  feedback_until=0
  _caption(copy_button,COPY_ACTION)
 quiet_time+=delta
 if mode=="loading" and quiet_time>25:
  _caption(detail,"Sync is taking longer than expected. Check your connection or restart the game.")
  _menu("error")
 clock+=delta
 if clock>=.18:
  if daily.poll(clock):_update_offer()
  clock=0;_read()
  if leaving or not is_inside_tree():return
  _footer_hint()
 if flight and flight.visible:
  var t:=Time.get_ticks_msec()*.001
  flight.sky_material.set_shader_parameter("field_time",t)
  flight.local_ship.position.y=sin(t*.7)*.23
  flight.local_ship.rotation.y=.55+sin(t*.24)*.42

func _footer_hint() -> void:
 if not canvas.is_visible_in_tree():return
 var id:int=pad.last_pad
 var family:String=get_node("/root/GameDisplay").pad_family(id) if id>=0 else ""
 var key:=_news_button()
 var current:="%s/%s/%s/%d"%[L.current(),mode,family,key]
 if current==hint_key:return
 hint_key=current
 var shortcut:="F2"
 var back:="Esc"
 if id>=0:
  var south:bool=get_node("/root/GameDisplay").south_accept(id)
  var faces:Array={"nintendo":["B","A","Y","X"],"playstation":["×","○","□","△"]}.get(family,["A","B","X","Y"])
  back=faces[1 if south else 0]
  shortcut="" if key<0 else "L3" if key==JOY_BUTTON_LEFT_STICK else faces[key]
  footer.text=L.t("LS / D-pad    Navigate       {select}    Select       {back}    Back","title").format({"select":faces[0 if south else 1],"back":back})
 elif mode in SETTINGS_MODES:
  footer.text=L.t("↑ ↓    Navigate        Enter    Select        F1    Controls        F11    Fullscreen","title")
 else:
  footer.text=L.t("↑ ↓    Navigate        Enter    Select        F11    Fullscreen","title")
 news.pad_hint(shortcut,back)
 var font:=Paper.face(850)
 footer.add_theme_font_override("font",font)
 footer.size=Vector2(ceilf(font.get_string_size(footer.text,0,-1,17).x)+46,42)

func _news_button() -> int:
 # Never turn a remapped shortcut into a second action for Confirm, Back
 # or the pointer switch. The tile itself always works with ui_accept.
 if settings.mapping:
  var code:int=settings.mapping.physical(2,JOY_BUTTON_Y)
  return code if code in [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_LEFT_STICK] else -1
 return JOY_BUTTON_Y

func _toggle_news() -> void:
 news.toggle()

func _input(event:InputEvent) -> void:
 if editor.visible or settings.visible or settings.title_picker.panel.visible:return
 if keys.visible:
  if event.is_action_pressed("ui_cancel"):
   _end_keys();get_viewport().set_input_as_handled()
  return
 if mode=="name" and nick.has_focus():
  if event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
   _open_keys();get_viewport().set_input_as_handled();return
  if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
   menu.get_child(1 if event.is_action_pressed("ui_down") else -1).grab_focus()
   get_viewport().set_input_as_handled();return
 if mode=="pair" and event is InputEventKey and event.pressed and not event.echo and (event.ctrl_pressed or event.meta_pressed) and (event.keycode==KEY_C or event.physical_keycode==KEY_C):
  _copy_code();get_viewport().set_input_as_handled();return
 if news.tile.is_visible_in_tree():
  var shortcut:bool=(event is InputEventKey and event.keycode==KEY_F2 and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index==_news_button() and event.pressed)
  if shortcut or (news.overlay.visible and event.is_action_pressed("ui_cancel")):
   _toggle_news();get_viewport().set_input_as_handled();return
  if news.overlay.visible:
   if news.navigate(event):get_viewport().set_input_as_handled()
   return
  if news.tile.has_focus() and event.is_action_pressed("ui_cancel"):
   menu.get_child(0).grab_focus();get_viewport().set_input_as_handled();return
 if event is InputEventKey and event.keycode==KEY_F1 and event.pressed and not event.echo and mode in SETTINGS_MODES:
  _settings();settings.controls(false,false);get_viewport().set_input_as_handled();return
 if event.is_action_pressed("ui_cancel"):
  if mode=="pair":_stop_login()
  elif mode in ["opening","waiting"]:_send("cancel")
  elif mode in ["confirm","signout"]:_menu(previous)
  else:previous=mode;_menu("confirm")
  get_viewport().set_input_as_handled()

func _exit_tree() -> void:
 if not leaving:Transit.take_scene()
 if not nick.is_inside_tree() and not nick.get_parent():nick.free()
