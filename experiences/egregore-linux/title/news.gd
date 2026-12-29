# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const L=preload("res://scripts/game_language.gd")
const Paper=preload("res://scripts/world_paper.gd")
var _daily:=""
var _original:=""
var _build:=0
var _tags:Array[Label]=[]
var _captions:Dictionary={}
var tile:=Button.new()
var overlay:=ColorRect.new()
var close:Button
var resume:Control
var hint:Label
var available:=false
var scroll:ScrollContainer
var arrows:Array[Button]=[]
var guide:Label
var shortcut:="F2"
var back:="Esc"

func label(host:Control,content:String,at:Vector2,px:int,color:Color,span:int) -> Label:
 var l:=Label.new()
 l.text=content;l.position=at;l.size.x=span
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",color)
 l.mouse_filter=MOUSE_FILTER_IGNORE
 host.add_child(l)
 return l

func picture(host:Control,art:Texture2D,at:Vector2,extent:Vector2) -> void:
 var photo:=TextureRect.new()
 photo.position=at;photo.size=extent;photo.texture=art
 photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 photo.mouse_filter=MOUSE_FILTER_IGNORE;host.add_child(photo)

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_IGNORE
 size=Vector2(1280,720)
 tile.hide();overlay.hide()
 add_child(tile);add_child(overlay)
 if not FileAccess.file_exists("res://title/news.json"):return
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://title/news.json"))
 if not data is Dictionary or not data.get("lines") is Array:return
 var img:=Image.new()
 if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://title/news.jpg"))!=OK:return
 var art:=ImageTexture.create_from_image(img)
 _build=int(data.build)
 # Translations are editorial copies for this exact card. Future or revised
 # release notes must display their own text, even if one sentence matches.
 _original=str(data.title)
 _daily=L.daily_catalog(_build,_original,data.lines)
 available=true
 tile.position=Vector2(705,505);tile.size=Vector2(509,139)
 Paper.button(tile)
 var tile_box:=Paper.paper(Paper.CREAM,22)
 tile.add_theme_stylebox_override("normal",tile_box)
 picture(tile,art,Vector2(16,16),Vector2(190,107))
 _tags.append(label(tile,"",Vector2(225,11),16,Paper.HEAD,265))
 var caption:=label(tile,_original,Vector2(225,38),20,Paper.DARK,265)
 caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 caption.max_lines_visible=2
 caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 caption.add_theme_constant_override("line_spacing",-2)
 caption.clip_text=true;caption.size=Vector2(265,56)
 hint=label(tile,"",Vector2(225,100),16,Paper.HEAD,265)
 hint.add_theme_stylebox_override("normal",Paper.frame(Paper.SOFT,Paper.SOFT,10,2,14))
 overlay.color=Color(Paper.DARK,.59);overlay.size=size
 overlay.mouse_filter=MOUSE_FILTER_STOP
 var panel:=Panel.new()
 panel.position=Vector2(70,82);panel.size=Vector2(1140,556)
 Paper.panel(panel);overlay.add_child(panel)
 var tag:=label(panel,"",Vector2(30,32),22,Paper.HEAD,480)
 tag.add_theme_stylebox_override("normal",Paper.frame(Paper.SOFT,Paper.SOFT,15,8,22))
 tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 _tags.append(tag)
 picture(panel,art,Vector2(30,108),Vector2(480,270))
 # Only the article scrolls. The installed build and Back remain visible,
 # regardless of line count or language, with no guessed paragraph height.
 scroll=ScrollContainer.new()
 scroll.position=Vector2(544,32);scroll.size=Vector2(562,428)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.scroll_deadzone=8
 panel.add_child(scroll)
 var copy:=VBoxContainer.new()
 copy.size_flags_horizontal=SIZE_EXPAND_FILL
 copy.add_theme_constant_override("separation",21)
 scroll.add_child(copy)
 var header:=label(copy,_original,Vector2.ZERO,31,Paper.HEAD,0)
 header.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 if _daily!="":
  _captions[caption]=_original
  _captions[header]=_original
 for line in data.lines:
  var row:=HBoxContainer.new()
  row.add_theme_constant_override("separation",12)
  copy.add_child(row)
  var bullet:=label(row,"",Vector2.ZERO,19,Paper.HEAD,0)
  bullet.custom_minimum_size=Vector2(22,26)
  Paper.mark(bullet,"assigned",Paper.SEA,21,0)
  bullet.size_flags_vertical=SIZE_SHRINK_BEGIN
  var body:=label(row,str(line),Vector2.ZERO,20,Paper.DARK,0)
  body.size_flags_horizontal=SIZE_EXPAND_FILL
  body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  if _daily!="":_captions[body]=str(line)
 close=Button.new();panel.add_child(close)
 close.position=Vector2(30,464);close.size=Vector2(480,58)
 close.add_theme_font_size_override("font_size",21)
 Paper.button(close,"back",Paper.HEAD,18);Paper.selection(close,true)
 close.pressed.connect(toggle);tile.pressed.connect(toggle)
 guide=label(panel,"",Vector2(544,480),18,Paper.HEAD,350)
 for i in 2:
  var button:=Button.new()
  button.position=Vector2(916+i*100,472);button.size=Vector2(90,50)
  button.text="↑" if i==0 else "↓"
  button.add_theme_font_size_override("font_size",25)
  button.focus_mode=FOCUS_NONE
  Paper.button(button)
  button.pressed.connect(_move.bind(-1 if i==0 else 1))
  panel.add_child(button);arrows.append(button)
 var bar:=scroll.get_v_scroll_bar()
 bar.focus_mode=FOCUS_NONE
 bar.changed.connect(_range_changed)
 bar.value_changed.connect(_range_changed)
 refresh_language()
 _range_changed()

func _range_changed(_value:=0.) -> void:
 var bar:=scroll.get_v_scroll_bar()
 guide.visible=bar.max_value>bar.page
 for b in arrows:b.visible=guide.visible
 arrows[0].disabled=bar.value<=0.
 arrows[1].disabled=bar.value+bar.page>=bar.max_value-1.

func _move(direction:int,page:=false) -> void:
 scroll.scroll_vertical+=direction*(int(scroll.size.y)-48 if page else 66)

func navigate(event:InputEvent) -> bool:
 if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  if event.pressed:_move(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  return true
 if event.is_action_pressed("ui_up",true):_move(-1)
 elif event.is_action_pressed("ui_down",true):_move(1)
 elif event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_page_up",true):_move(-1,true)
 elif event.is_action_pressed("ui_right",true) or event.is_action_pressed("ui_page_down",true):_move(1,true)
 elif event.is_action_pressed("ui_focus_next",true) or event.is_action_pressed("ui_focus_prev",true):close.grab_focus()
 elif event.is_action_pressed("ui_accept") and not close.has_focus():toggle()
 else:return false
 return true

func update_title(build:int,title:String) -> String:
 return L.t(title,_daily) if _daily!="" and build==_build and title==_original else title

func refresh_language() -> void:
 if not available:return
 Paper.stationery(self,19)
 var tag:=L.t("WHAT’S NEW    /    {build}","title").format({"build":_build})
 for heading in _tags:heading.text=tag
 for caption in _captions:caption.text=L.t(_captions[caption],_daily)
 tile.accessibility_name=tag+"   "+update_title(_build,_original)
 guide.text="↑ ↓    "+L.t("Scroll","notebook")
 for b in arrows:b.accessibility_name=b.text+" "+L.t("Scroll","notebook")
 for button in arrows+[close]:button.add_theme_font_override("font",Paper.face())
 pad_hint(shortcut,back)

func pad_hint(key:="F2",cancel:="Esc") -> void:
 if not available:return
 shortcut=key;back=cancel
 hint.text=L.t("{key}    Read update   ›","title").format({"key":shortcut}).strip_edges()
 close.text=back+"    "+L.t("Back","title")

func toggle() -> void:
 if overlay.visible:
  overlay.hide()
  if is_instance_valid(resume) and resume.is_visible_in_tree():resume.grab_focus()
  elif tile.is_visible_in_tree():tile.grab_focus()
 elif tile.is_visible_in_tree():
  resume=get_viewport().gui_get_focus_owner()
  overlay.show();close.grab_focus()
  _range_changed()
