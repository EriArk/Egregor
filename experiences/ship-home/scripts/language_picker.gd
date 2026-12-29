# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Paper=preload("res://scripts/world_paper.gd")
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
 launch.position.y=47;launch.size=Vector2(164,46)
 launch.add_theme_font_size_override("font_size",18)
 launch.alignment=HORIZONTAL_ALIGNMENT_LEFT
 launch.pressed.connect(toggle)
 launch.draw.connect(globe)
 add_child(launch)
 panel.position=Vector2(_right()-312,102);panel.size=Vector2(312,404)
 panel.add_theme_stylebox_override("panel",Paper.paper(Paper.CREAM,23))
 add_child(panel)
 error.position=Vector2(16,402);error.size=Vector2(280,38)
 error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 error.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 error.add_theme_font_size_override("font_size",16)
 error.add_theme_color_override("font_color",Paper.ROSE);panel.add_child(error)
 head.position=Vector2(20,11);head.size=Vector2(272,38)
 head.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 head.add_theme_font_size_override("font_size",22)
 head.add_theme_color_override("font_color",Paper.HEAD);panel.add_child(head)
 for i in L.LANGS.size():
  var b:=Button.new()
  b.auto_translate_mode=AUTO_TRANSLATE_MODE_DISABLED
  b.language=L.LANGS[i]
  b.text=L.NAMES[i]
  b.alignment=HORIZONTAL_ALIGNMENT_LEFT
  b.position=Vector2(14,57+i*56)
  b.size=Vector2(284,50)
  b.add_theme_font_size_override("font_size",20)
  b.pressed.connect(_select.bind(i))
  entries.append(b);panel.add_child(b)
  var mark:=Label.new()
  mark.position=Vector2(245,12);mark.size=Vector2(26,26)
  mark.mouse_filter=MOUSE_FILTER_IGNORE
  mark.draw.connect(_check.bind(mark))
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

func _right() -> float:
 return 1214. if on_title else screen.LEFT+screen.WIDE

func _check(mark:Label) -> void:
 mark.draw_circle(Vector2(13,13),13,Paper.HEAD,true,-1,true)
 mark.draw_polyline(PackedVector2Array([Vector2(6,13),Vector2(11,18),Vector2(20,8)]),Paper.CREAM,3.,true)

func globe() -> void:
 var c:=Vector2(25,23);var tone:=Paper.HEAD
 launch.draw_arc(c,10.,0,TAU,48,tone,1.6,true)
 launch.draw_line(c+Vector2(-10,0),c+Vector2(10,0),tone,1.45,true)
 launch.draw_set_transform(c,0,Vector2(.44,1.0))
 launch.draw_arc(Vector2.ZERO,10.,0,TAU,48,tone,2.2,true)
 launch.draw_set_transform(Vector2.ZERO)
 var x:=launch.size.x-22.
 var dir:float=-1. if panel.visible else 1.
 launch.draw_polyline(PackedVector2Array([Vector2(x-5,23-2*dir),Vector2(x,23+3*dir),Vector2(x+5,23-2*dir)]),tone,1.8,true)

func refresh() -> void:
 Paper.stationery(self,18)
 chosen=L.LANGS.find(L.current())
 head.text=L.t("Language","settings")
 launch.tooltip_text=head.text
 launch.language=L.LANGS[chosen];launch.text=L.NAMES[chosen]
 launch.accessibility_name=head.text+"   "+launch.text
 Paper.button(launch)
 for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
  var box:=launch.get_theme_stylebox(state) as StyleBoxFlat
  box.content_margin_left=46;box.content_margin_right=39
 var width:=Paper.face().get_string_size(launch.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
 launch.size.x=maxf(160.,ceilf(width)+90.);launch.position.x=_right()-launch.size.x
 for k in entries.size():
  marks[k].visible=k==chosen
  var entry:=entries[k]
  Paper.button(entry,"",Paper.HEAD,17)
  # Both CJK names must be legible even before choosing a CJK locale.
  if L.LANGS[k] in ["zh_Hans","ja"]:entry.add_theme_font_override("font",L.font_for(L.LANGS[k]))
  Paper.selection(entry,k==chosen)
 launch.queue_redraw()

func _select(i:int) -> void:
 if not L.choose(i):
  panel.size.y=450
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
  error.text="";panel.size.y=404
  panel.show()
  entries[chosen].grab_focus()
 launch.queue_redraw()

func _input(e:InputEvent) -> void:
 if not is_visible_in_tree() or not e.is_pressed():return
 if e.is_echo():
  if panel.visible:get_viewport().set_input_as_handled()
  return
 var focus:=get_viewport().gui_get_focus_owner()
 if not panel.visible and (e is InputEventMouseButton or e is InputEventScreenTouch):
  if focus!=launch and launch.get_rect().has_point(make_input_local(e).position):last=focus
  return
 if panel.visible:
  if e is InputEventMouseButton or e is InputEventScreenTouch:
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
