# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
var tile:=Button.new()
var overlay:=ColorRect.new()
var close:=Button.new()
var resume:Control
var hint:Label
var available:=false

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
 add_child(tile);add_child(overlay);overlay.add_child(close)
 if not FileAccess.file_exists("res://title/news.json"):return
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://title/news.json"))
 if not data is Dictionary or not data.get("lines") is Array:return
 var img:=Image.new()
 if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://title/news.jpg"))!=OK:return
 var art:=ImageTexture.create_from_image(img)
 var tag:="WHAT’S NEW    /    "+str(int(data.build))
 available=true
 tile.position=Vector2(748,532);tile.size=Vector2(466,112)
 tile.focus_mode=FOCUS_NONE;tile.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 for state in ["normal","hover","pressed"]:
  var trim:=Color("477074") if state=="normal" else Deck.AQUA
  tile.add_theme_stylebox_override(state,Deck.frame(Color("091926ed"),trim,0,0,10))
 picture(tile,art,Vector2(10,10),Vector2(164,92))
 label(tile,tag,Vector2(193,13),13,Deck.AQUA,255)
 var caption:=label(tile,str(data.title),Vector2(193,35),18,Deck.INK,255)
 caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 hint=label(tile,"",Vector2(193,81),13,Deck.GOLD,254)
 pad_hint()
 overlay.color=Color("040e1ac9");overlay.size=size
 var panel:=Panel.new()
 panel.position=Vector2(125,152);panel.size=Vector2(1030,416)
 panel.add_theme_stylebox_override("panel",Deck.frame(Color("0b1d2b"),Deck.LINE,0,0,14))
 overlay.add_child(panel)
 picture(panel,art,Vector2(24,64),Vector2(512,288))
 label(panel,tag,Vector2(568,37),15,Deck.AQUA,424)
 var header:=label(panel,str(data.title),Vector2(568,67),25,Deck.INK,430)
 header.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 var y:=143
 for line in data.lines:
  label(panel,"✦",Vector2(568,y),16,Deck.GOLD,28)
  var body:=label(panel,str(line),Vector2(595,y),16,Deck.INK,410)
  body.size.y=60;body.clip_text=true
  body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  y+=64
 overlay.move_child(close,-1)
 close.position=panel.position+Vector2(568,345);close.size=Vector2(180,44);close.text="Back"
 for tint in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:close.add_theme_color_override(tint,Deck.BG)
 for state in ["normal","hover","pressed","focus"]:
  close.add_theme_stylebox_override(state,Deck.frame(Color.TRANSPARENT if state=="focus" else Deck.AQUA,Deck.GOLD if state=="focus" else Deck.AQUA))
 close.pressed.connect(toggle);tile.pressed.connect(toggle)

func pad_hint() -> void:
 if available:hint.text="Y    Read update   ›" if not Input.get_connected_joypads().is_empty() else "F2    Read update   ›"

func toggle() -> void:
 if overlay.visible:
  overlay.hide()
  if is_instance_valid(resume) and resume.is_visible_in_tree():resume.grab_focus()
 elif tile.is_visible_in_tree():
  resume=get_viewport().gui_get_focus_owner()
  overlay.show();close.grab_focus()
