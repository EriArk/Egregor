# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const L=preload("res://scripts/game_language.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Transit=preload("res://assets/transit/transit.gd")
const Editor=preload("pilot.gd")
var status_file:=OS.get_environment("EGREGORE_TITLE")
var view:Dictionary={}
var flight
var poster:=TextureRect.new()
var news:=preload("news.gd").new()
var canvas:=Control.new()
var menu:=VBoxContainer.new()
var editor:=Editor.new()
var settings:=preload("res://scripts/game_settings.gd").new()
var settings_button:Button
var nick:=LineEdit.new()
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
 var text:=L.t(widget.get_meta("title_source"),"title")
 var fields:Dictionary=widget.get_meta("title_fields")
 widget.set("text",text if fields.is_empty() else text.format(fields))

func refresh_language() -> void:
 if not is_instance_valid(heading):return
 for label in [division,heading,detail]:_translate_caption(label)
 nick.placeholder_text=L.t("Pilot name","title")
 for button in menu.get_children():
  if button is Button:_translate_caption(button)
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
 detail.position.y=346 if ready else 273
 menu.position.y=435 if ready else 373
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
 division=_label("",145,69,14,Deck.AQUA)
 _caption(division,"O C T O F O X      /      F L I G H T   D I V I S I O N")
 var word:=_label("EGREGORE",76,105,78,Deck.INK)
 var font:=FontVariation.new();font.base_font=ThemeDB.fallback_font;font.spacing_glyph=5
 word.add_theme_font_override("font",font)
 _label("✦",81,242,18,Deck.GOLD)
 heading=_label("",110,242,17,Deck.GOLD)
 detail=_label("",82,273,17,Deck.INK);detail.size=Vector2(410,82)
 detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 pair_code=_label("",82,272,39,Deck.INK)
 pair_code.size=Vector2(368,62)
 pair_code.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 pair_code.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 pair_code.add_theme_stylebox_override("normal",Deck.frame(Color("092037"),Deck.AQUA,8,2,10,2))
 pair_code.mouse_filter=MOUSE_FILTER_STOP
 pair_code.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 pair_code.gui_input.connect(_code_pressed)
 canvas.add_child(menu);menu.position=Vector2(82,373);menu.size.x=368;menu.add_theme_constant_override("separation",10)
 footer=_label("",82,666,14,Deck.MUTED)
 canvas.add_child(news)
 nick.max_length=24;nick.placeholder_text=L.t("Pilot name","title");nick.custom_minimum_size.y=48
 nick.add_theme_stylebox_override("normal",Deck.frame(Deck.BG,Deck.LINE))
 nick.text_submitted.connect(func(_value):_name())
 add_child(editor);editor.hide();editor.command.connect(_send)
 add_child(settings);settings.closed.connect(_resume)
 settings.bind_profile("")
 settings.connect_title(self)
 add_child(preload("res://scripts/menu_pad.gd").new())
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
 label.add_theme_font_size_override("font_size",px);label.add_theme_color_override("font_color",color)
 canvas.add_child(label);return label

func _action(text:String,symbol:String,handler:Callable,primary:=false) -> void:
 var b:=Button.new();_caption(b,text);b.custom_minimum_size.y=55 if primary else 43
 b.add_theme_font_size_override("font_size",19 if primary else 17)
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT;menu.add_child(b)
 for state in ["normal","hover","pressed","focus"]:
  var fill:=Color("12314275") if not primary else Deck.AQUA
  if state=="hover":fill=fill.lightened(.14)
  var style:=Deck.frame(Color.TRANSPARENT if state=="focus" else fill,Deck.GOLD if state=="focus" else Color(Deck.AQUA,.21),58,6,8,2)
  if not primary and state!="focus":
   style.set_border_width_all(0);style.border_width_left=2
   style.corner_radius_top_left=0;style.corner_radius_bottom_left=0
  if state=="focus" and primary:
   style.set_expand_margin_all(4);style.set_corner_radius_all(11)
  b.add_theme_stylebox_override(state,style)
  b.add_theme_color_override("font_"+state+"_color",Deck.BG if primary else Deck.INK)
 b.add_theme_color_override("font_color",Deck.BG if primary else Deck.INK)
 Deck.mark(b,symbol,Deck.BG if primary else Deck.AQUA,24,18)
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

func _ask_signout() -> void:
 previous=mode
 _menu("signout")

func _menu(next:String) -> void:
 if next==mode:return
 if settings.title_picker.panel.visible:settings.title_picker.toggle()
 if news.overlay.visible:news.toggle()
 pair_code.hide();pair_code.text="";feedback_until=0
 detail.position.y=273
 mode=next
 news.tile.visible=news.available and mode in SETTINGS_MODES
 if mode=="loading":quiet_time=0.
 for b in menu.get_children():
  menu.remove_child(b)
  if b!=nick:b.queue_free()
 menu.add_theme_constant_override("separation",10)
 menu.size=Vector2(368,0)
 menu.position.y=316 if mode=="profile" else 373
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
   _action("Sign out","back",_ask_signout)
  "profile","new":
   _caption(heading,"WELCOME, {name}",{"name":str(view.name).to_upper().left(24)})
   if mode=="profile":_action("Board ship","ship",_board.bind(false),true)
   _action("Create character" if mode=="new" else "Appearance","user",_send.bind("edit"),mode=="new")
   if mode=="profile":_action("Training","assigned",_board.bind(true))
   _action("Sign out","back",_ask_signout)
  "signout":
   _caption(heading,"SIGN OUT ON THIS PC?")
   _action("Stay signed in","user",_menu.bind(previous),true)
   _action("Sign out","back",_send.bind("logout"))
  "confirm":
   _action("Keep playing","ship",_menu.bind(previous),true)
   _action("Quit game","back",Transit.request_exit)
 if mode in SETTINGS_MODES:
  _action("Settings","tune",_settings)
  settings_button=menu.get_child(-1)
  if mode in ["new","profile"]:menu.move_child(settings_button,menu.get_child_count()-2)
 if mode not in ["confirm","signout","pair"]:_action("Quit game","back",Transit.request_exit)
 _update_offer()
 if mode!="loading" and not settings.visible:menu.get_child(1 if mode=="pair" else 0).grab_focus()

func _update_offer() -> void:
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
 b.add_theme_color_override("font_color",Deck.GOLD)
 if mode=="profile":menu.add_theme_constant_override("separation",5)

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
     next="new";_caption(detail,"Start in casual clothes or pick a look. Your spacesuit is in the lower deck airlock.")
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
  news.pad_hint()
  _footer_hint()
 if flight and flight.visible:
  var t:=Time.get_ticks_msec()*.001
  flight.sky_material.set_shader_parameter("field_time",t)
  flight.local_ship.position.y=sin(t*.7)*.23
  flight.local_ship.rotation.y=.55+sin(t*.24)*.42

func _footer_hint() -> void:
 if not Input.get_connected_joypads().is_empty():
  var ps:bool=get_node("/root/GameDisplay").pad_family()=="playstation"
  footer.text=L.t("LS / D-pad    Navigate       {select}    Select       {back}    Back","title").format({"select":"×" if ps else "A","back":"○" if ps else "B"})
 elif mode in SETTINGS_MODES:
  footer.text=L.t("↑ ↓    Navigate        Enter    Select        F1    Controls        F11    Fullscreen","title")
 else:
  footer.text=L.t("↑ ↓    Navigate        Enter    Select        F11    Fullscreen","title")

func _toggle_news() -> void:
 news.toggle()

func _input(event:InputEvent) -> void:
 if mode=="pair" and event is InputEventKey and event.pressed and not event.echo and (event.ctrl_pressed or event.meta_pressed) and (event.keycode==KEY_C or event.physical_keycode==KEY_C):
  _copy_code();get_viewport().set_input_as_handled();return
 if news.tile.is_visible_in_tree():
  var shortcut:bool=(event is InputEventKey and event.keycode==KEY_F2 and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y and event.pressed)
  if shortcut or (news.overlay.visible and event.is_action_pressed("ui_cancel")):
   _toggle_news();get_viewport().set_input_as_handled();return
  if news.overlay.visible:
   if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):get_viewport().set_input_as_handled()
   return
 if event is InputEventKey and event.keycode==KEY_F1 and event.pressed and not event.echo and not settings.visible and not editor.visible and mode in SETTINGS_MODES:
  _settings();settings.controls(false,false);get_viewport().set_input_as_handled();return
 if event.is_action_pressed("ui_cancel") and not editor.visible and not settings.visible:
  if mode=="pair":_stop_login()
  elif mode in ["opening","waiting"]:_send("cancel")
  elif mode in ["confirm","signout"]:_menu(previous)
  else:previous=mode;_menu("confirm")
  get_viewport().set_input_as_handled()

func _exit_tree() -> void:
 if not leaving:Transit.take_scene()
 if not nick.is_inside_tree() and not nick.get_parent():nick.free()
