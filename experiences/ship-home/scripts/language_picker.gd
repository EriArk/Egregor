# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const L=preload("res://scripts/game_language.gd")
signal changed
var head:=Label.new()
var error:=Label.new()
var launch:=Button.new()
var panel:=Panel.new()
var entries: Array[Button]=[]
var marks: Array[Label]=[]
var chosen:=0
var last:Control
var screen
var on_title:=false

func build(host,title:bool) -> void:
 on_title=title
 name="LanguagePicker"
 screen=host
 mouse_filter=MOUSE_FILTER_IGNORE
 size=Vector2(1280,720)
 auto_translate_mode=AUTO_TRANSLATE_MODE_DISABLED
 z_index=30
 launch.auto_translate_mode=AUTO_TRANSLATE_MODE_DISABLED
 launch.position=Vector2(1050,47);launch.size=Vector2(164,46)
 launch.add_theme_font_size_override("font_size",18)
 launch.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 launch.alignment=HORIZONTAL_ALIGNMENT_LEFT
 launch.pressed.connect(toggle)
 launch.draw.connect(globe)
 add_child(launch)
 panel.position=Vector2(944,102);panel.size=Vector2(270,352)
 panel.add_theme_stylebox_override("panel",Deck.frame(Color("081c29fa"),Color("41757d"),0,0,16,2))
 add_child(panel)
 panel.add_child(error)
 error.position=Vector2(21,345);error.add_theme_color_override("font_color",Deck.GOLD)
 head.position=Vector2(21,13)
 head.add_theme_font_size_override("font_size",17);head.add_theme_color_override("font_color",Deck.AQUA)
 panel.add_child(head)
 var rule=ColorRect.new();rule.position=Vector2(20,44);rule.color=Color("31505b");rule.size=Vector2(230,1);panel.add_child(rule)
 for i in L.LANGS.size():
  var b:=Button.new()
  b.auto_translate_mode=AUTO_TRANSLATE_MODE_DISABLED
  b.language=L.LANGS[i]
  b.add_theme_font_override("font",L.font_for(L.LANGS[i]))
  b.text=L.NAMES[i]
  b.alignment=HORIZONTAL_ALIGNMENT_LEFT
  b.position=Vector2(12,54+i*48)
  b.size=Vector2(246,43)
  b.add_theme_font_size_override("font_size",19)
  b.pressed.connect(_select.bind(i))
  b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
  entries.append(b);panel.add_child(b)
  var mark:=Label.new()
  mark.text="✓";mark.add_theme_color_override("font_color",Deck.AQUA)
  mark.add_theme_font_size_override("font_size",22)
  mark.position=Vector2(209,5)
  mark.mouse_filter=MOUSE_FILTER_IGNORE
  b.add_child(mark);marks.append(mark)
 for i in entries.size():
  var b=entries[i]
  b.focus_neighbor_top=b.get_path_to(entries[posmod(i-1,entries.size())])
  b.focus_neighbor_bottom=b.get_path_to(entries[(i+1)%entries.size()])
  b.focus_next=b.focus_neighbor_bottom;b.focus_previous=b.focus_neighbor_top
  b.focus_neighbor_left=".";b.focus_neighbor_right="."
 panel.hide()
 refresh()
 visibility_changed.connect(_visibility)
 if on_title:
  screen.canvas.visibility_changed.connect(_visibility)
  screen.news.overlay.visibility_changed.connect(_visibility)
  _visibility()

func _visibility() -> void:
 if on_title:visible=screen.canvas.visible and not screen.news.overlay.visible
 if not is_visible_in_tree():
  panel.hide()
  last=null
  launch.queue_redraw()

func globe() -> void:
 var c:=Vector2(25,23);var tone:=Deck.AQUA
 launch.draw_arc(c,10.,0,TAU,48,tone,1.6,true)
 launch.draw_line(c+Vector2(-10,0),c+Vector2(10,0),tone,1.45,true)
 launch.draw_set_transform(c,0,Vector2(.44,1.0))
 launch.draw_arc(Vector2.ZERO,10.,0,TAU,48,tone,2.2,true)
 launch.draw_set_transform(Vector2.ZERO)
 var x:=launch.size.x-22.
 var dir:float=-1. if panel.visible else 1.
 launch.draw_polyline(PackedVector2Array([Vector2(x-5,23-2*dir),Vector2(x,23+3*dir),Vector2(x+5,23-2*dir)]),tone,1.8,true)

func refresh() -> void:
 var i:=L.LANGS.find(L.current())
 chosen=i
 head.text=L.t("Language","settings")
 launch.tooltip_text=head.text
 launch.add_theme_font_override("font",L.font_for(L.current()))
 launch.language=L.LANGS[i];launch.text=L.NAMES[i]
 var width:=launch.get_theme_font("font").get_string_size(launch.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
 for state in ["normal","focus","hover","pressed"]:
  var fill:=Color("0b2132f5") if state=="normal" else Color("183948")
  var box=Deck.frame(Color.TRANSPARENT if state=="focus" else fill,Deck.GOLD if state=="focus" else Color("50818b"),12,0,12,2 if state=="focus" else 1)
  box.content_margin_left=46;box.content_margin_right=39
  launch.add_theme_stylebox_override(state,box)
  launch.add_theme_color_override("font_"+state+"_color",Deck.INK)
 launch.size.x=maxf(155.,ceilf(width)+90.);launch.position.x=1214.-launch.size.x
 for k in entries.size():
  marks[k].visible=k==i
  for state in ["normal","hover","focus","pressed"]:
   var fill=Color("163942") if k==i else Color.TRANSPARENT
   if state=="hover" or state=="pressed":fill=Color("1e4852")
   if state=="focus":fill=Color.TRANSPARENT
   entries[k].add_theme_stylebox_override(state,Deck.frame(fill,Deck.GOLD if state=="focus" else Color.TRANSPARENT,13,0,9,2))
   entries[k].add_theme_color_override("font_"+state+"_color",Deck.AQUA if k==i else Deck.INK)
 launch.queue_redraw()

func _select(i:int) -> void:
 if not L.choose(i):
  panel.size.y=390
  error.text=L.t("Could not save language","settings")
  return
 changed.emit()
 toggle()

func toggle() -> void:
 if panel.visible:
  panel.hide()
  if is_instance_valid(last) and last.is_visible_in_tree():last.grab_focus()
  else:launch.grab_focus()
 else:
  var focus:=get_viewport().gui_get_focus_owner()
  if focus!=launch:last=focus
  error.text="";panel.size.y=352
  panel.show()
  entries[chosen].grab_focus()
 launch.queue_redraw()

func _input(e:InputEvent) -> void:
 if not is_visible_in_tree() or not e.is_pressed() or e.is_echo():return
 var focus:=get_viewport().gui_get_focus_owner()
 if panel.visible:
  if e is InputEventMouseButton:
   var point:Vector2=make_input_local(e).position
   if panel.get_rect().has_point(point) or launch.get_rect().has_point(point):return
   toggle()
  elif e.is_action_pressed("ui_cancel"):
   toggle()
  elif e.is_action_pressed("ui_down") or e.is_action_pressed("ui_up") or e.is_action_pressed("ui_focus_next") or e.is_action_pressed("ui_focus_prev"):
   var step:=1 if e.is_action_pressed("ui_down") or e.is_action_pressed("ui_focus_next") else -1
   entries[posmod(entries.find(focus)+step,entries.size())].grab_focus()
  elif e.is_action_pressed("ui_accept") and entries.has(focus):
   _select(entries.find(focus))
  get_viewport().set_input_as_handled()
 elif focus==launch:
  if e.is_action_pressed("ui_accept"):toggle()
  elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_cancel"):
   if is_instance_valid(last) and last.is_visible_in_tree():last.grab_focus()
   elif not on_title:screen.lines[screen.selection].grab_focus()
   elif screen.menu.get_child_count():screen.menu.get_child(0).grab_focus()
  else:return
  get_viewport().set_input_as_handled()
 elif (on_title and focus is Button and focus.get_parent()==screen.menu and e.is_action_pressed("ui_right")) or (not on_title and focus==screen.lines[0] and e.is_action_pressed("ui_up")):
  last=focus
  launch.grab_focus()
  get_viewport().set_input_as_handled()
