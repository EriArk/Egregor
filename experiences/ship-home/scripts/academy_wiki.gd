# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Local, spoiler-light field manual. Reading is independent of lesson progress.
const Index=preload("academy_index.gd")
const BOOK=Index.BOOK
const Deck=preload("res://addons/avatar/deck_ui.gd")
const PAGE:=7
const BASE:=Vector2(1080,594)
var menu
var chapter:=0
var cursor:=0
var topics:={}
var matches:=[]
var rows:Array[Button]=[]
var notes:Array[Label]=[]
var linked:Button
var start:Button
var back_button:Button
var group:Label
var heading:Label
var tag:Label
var goal:Label
var total:Label
var legend:Label
var search:=LineEdit.new()
var keyboard:=preload("link_keys.gd").new()
var history:=[]

func label(x:float,y:float,width:float,height:float,px:int,tone:Color) -> Label:
 var node:=Label.new();node.position=Vector2(x,y);node.size=Vector2(width,height)
 node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 node.add_theme_font_size_override("font_size",px);node.add_theme_color_override("font_color",tone)
 add_child(node);return node

func button(x:float,y:float,width:float,height:float,title:String,icon:String,tone:Color,callback:Callable) -> Button:
 var b:=Button.new();b.position=Vector2(x,y);b.size=Vector2(width,height)
 b.text=title;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.focus_mode=Control.FOCUS_NONE
 b.add_theme_font_size_override("font_size",18);b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 Deck.button(b,icon,tone);add_child(b);b.pressed.connect(callback)
 return b

func _ready():
 size=BASE
 for section in BOOK:
  for row in BOOK[section]:topics[row[0]]=row
 var nameplate=label(26,16,218,40,23,Deck.INK)
 nameplate.text="Encyclopedia";Deck.heading(nameplate,"globe")
 var library_button=button(248,16,142,42,"Library","search",Deck.GOLD,illustrated)
 library_button.name="Library"
 search.position=Vector2(398,16);search.size=Vector2(473,42)
 search.placeholder_text="Search all topics";search.clear_button_enabled=true;search.max_length=88
 search.add_theme_font_size_override("font_size",18)
 search.add_theme_stylebox_override("normal",Deck.frame(Deck.SURFACE,Deck.LINE))
 search.add_theme_stylebox_override("focus",Deck.frame(Color.TRANSPARENT,Deck.GOLD))
 add_child(search);search.text_changed.connect(filter);search.text_submitted.connect(func(_q):finish_search())
 button(877,16,45,42,"","search",Deck.AQUA,type_query)
 back_button=button(930,16,124,42,"Back","back",Deck.AQUA,back)
 button(25,82,44,43,"","back",Deck.AQUA,turn.bind(-1))
 button(327,82,44,43,"","next",Deck.AQUA,turn.bind(1))
 group=label(73,82,250,43,18,Deck.AQUA);group.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 for i in PAGE:
  var b=button(25,138+i*54,346,48,"","list",Deck.AQUA,pick.bind(i))
  rows.append(b)
 total=label(25,517,346,42,16,Deck.MUTED)
 total.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 tag=label(420,92,608,32,16,Deck.GOLD)
 heading=label(420,125,608,45,26,Deck.INK)
 for i in 3:
  var n=label(471,183+i*78,555,70,18,Deck.INK)
  notes.append(n)
 goal=label(420,421,610,52,17,Deck.AQUA)
 linked=button(418,486,616,44,"","next",Deck.LILAC,follow)
 start=button(418,536,616,42,"","play",Deck.GOLD,practice)
 legend=label(26,555,345,24,15,Deck.MUTED);legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 keyboard.field=search;add_child(keyboard);keyboard.position=Vector2(430,265)
 keyboard.finished.connect(finish_search)
 get_viewport().size_changed.connect(fit)

func _draw():
 draw_style_box(Deck.frame(Color("091b27fd"),Deck.LINE,0,0,18,2),Rect2(Vector2.ZERO,BASE))
 draw_line(Vector2(24,68),Vector2(1055,68),Deck.LINE,1.5)
 draw_style_box(Deck.frame(Deck.SURFACE,Deck.LINE,0,0,13),Rect2(394,81,664,340))
 if matches.is_empty():return
 for i in 3:
  var pos:=Vector2(438,218+i*78)
  draw_circle(pos,16,Deck.SELECTED)
  draw_arc(pos,16,0,TAU,32,Deck.AQUA,1.2,true)
  draw_string(ThemeDB.fallback_font,pos+Vector2(-16,6),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,32,17,Deck.AQUA)
  if i<2:draw_line(pos+Vector2(0,17),pos+Vector2(0,61),Deck.LINE,2)

func fit():
 var extent=get_viewport_rect().size
 var k:=minf((extent.x-40)/BASE.x,(extent.y-32)/BASE.y)
 scale=Vector2.ONE*k;position=(extent-BASE*k)*.5

func open():
 show();fit();history.clear();keyboard.hide()
 search.release_focus()
 filter(search.text,cursor)
 if menu.ship.training.lesson!="" and search.text=="":
  for id in topics:
   if topics[id][3]==menu.ship.training.lesson:jump(id);break

func current() -> Array:return matches[cursor] if not matches.is_empty() else []

func jump(id:String):
 for i in BOOK.size():
  var at:int=BOOK.values()[i].find(topics[id])
  if at>=0:
   chapter=i;search.text="";filter("",at);return

func filter(query:String,selection:=0):
 matches=[]
 var words:=query.strip_edges().to_lower()
 if words=="":matches=BOOK.values()[chapter].duplicate()
 else:
  var body_hits:=[]
  for article in topics.values():
   if article[1].to_lower().contains(words) or Index.ALIASES.get(article[0],"").contains(words):matches.append(article)
   elif " ".join(article.slice(5)).to_lower().contains(words):body_hits.append(article)
  matches.append_array(body_hits)
 cursor=clampi(selection,0,maxi(0,matches.size()-1))
 refresh()

func turn(inc:int):
 finish_search()
 if search.text.strip_edges()=="":
  chapter=posmod(chapter+inc,BOOK.size());filter("")
 elif not matches.is_empty():
  cursor=posmod(cursor/PAGE+inc,ceili(matches.size()/float(PAGE)))*PAGE
  refresh()

func pick(i:int):
 finish_search();cursor=cursor/PAGE*PAGE+i;refresh()

func refresh():
 var offset:=cursor/PAGE*PAGE
 var valid:=not matches.is_empty()
 var searching:=search.text.strip_edges()!=""
 group.text="Search results" if searching else BOOK.keys()[chapter]
 total.text="%d – %d  /  %d   ·   Matches"%[offset+1,mini(offset+PAGE,matches.size()),matches.size()] if valid and searching else ("Chapter %d / %d     ·     %d articles"%[chapter+1,BOOK.size(),topics.size()] if valid else "No matches")
 get_node("Library").text=("L" if not menu.ship.prompts.gamepad else menu.ship.prompts.button_name(JOY_BUTTON_Y))+"   Library"
 legend.text=("Shoulders   Chapter    ·    "+menu.ship.prompts.button_name(JOY_BUTTON_X)+"   Search" if menu.ship.prompts.gamepad else "← →   Browse      ·      Ctrl F   Search")
 for i in PAGE:
  var b:=rows[i]
  b.visible=offset+i<matches.size()
  if b.visible:
   var row:Array=matches[offset+i];b.text=row[1]
   Deck.mark(b,row[2],Deck.GOLD if offset+i==cursor else Deck.AQUA,21,11)
   Deck.selection(b,offset+i==cursor)
 for n in notes:n.visible=valid
 start.visible=valid;linked.visible=valid
 queue_redraw()
 if not valid:
  tag.text="SEARCH";heading.text="Try a shorter word"
  goal.text="Clear the field to browse by chapter.";return
 var article:=current()
 var id:String=article[3]
 var coach=menu.ship.training
 var info:Array=coach.LESSONS[id]
 var sim:bool=id in coach.DRILLS or id in coach.SCHOOL
 for section in BOOK:
  if article in BOOK[section]:
   tag.text="FIELD LIBRARY     /     "+section.to_upper();break
 heading.text=article[1];Deck.heading(heading,article[2],Deck.AQUA,32)
 for i in notes.size():
  var body:String=article[5+i]
  var px:=18
  while px>15 and ThemeDB.fallback_font.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,555,px).y>74:px-=1
  notes[i].add_theme_font_size_override("font_size",px)
  notes[i].text=body
 goal.text=info[2]
 linked.text="Related     ·     "+topics[article[4]][1]
 start.text=("Simulator" if sim else "Live practice")+"    /    "+info[0]+("    ·    Done" if id in coach.done else "")
 Deck.selection(start,true)
 back_button.text="Previous" if not history.is_empty() else "Back"

func follow():
 if matches.is_empty():return
 if history.size()>=24:history.pop_front()
 history.append([chapter,cursor,search.text]);jump(current()[4])

func back():
 if keyboard.visible or search.has_focus():finish_search()
 elif not history.is_empty():
  var prior:Array=history.pop_back();chapter=prior[0];search.text=prior[2];filter(search.text,prior[1])
 elif search.text!="":search.text="";filter("")
 else:menu.close_wiki()

func type_query():
 if menu.ship.prompts.gamepad:keyboard.show_keys()
 else:search.grab_focus();search.select_all()

func finish_search():
 keyboard.hide();search.release_focus()

func illustrated():
 finish_search()
 var desk=menu.ship.comms
 desk.open(true)
 if not desk.visible:return
 desk.library.open()
 if not matches.is_empty():desk.library.article(current()[0])

func practice():
 if matches.is_empty() or keyboard.visible:return
 var id:String=current()[3]
 finish_search();hide();menu.begin_lesson(id)

func handle(e:InputEvent) -> bool:
 if keyboard.visible:
  if e is InputEventMouse or e is InputEventScreenTouch:return false
  if e is InputEventJoypadButton and e.button_index==JOY_BUTTON_B and e.pressed:keyboard.press(keyboard.cursor)
  else:keyboard.handle(e)
  return true
 if search.has_focus():
  # Space also belongs to ui_accept. Let LineEdit keep printable keys.
  if e is InputEventKey and e.unicode>=32:return false
  if e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_accept"):finish_search();return true
  if not e is InputEventJoypadButton:return false
  finish_search()
 if e is InputEventKey and e.pressed and e.ctrl_pressed and e.keycode==KEY_F:
  search.grab_focus();search.select_all()
 elif (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y) or (e is InputEventKey and e.pressed and e.keycode==KEY_L):illustrated()
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X:type_query()
 elif e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back()
 elif e.is_action_pressed("next_item"):turn(1)
 elif e.is_action_pressed("previous_item"):turn(-1)
 elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
  if e.is_action_pressed("ui_right") and e is InputEventJoypadButton:follow()
  elif e.is_action_pressed("ui_left") and not history.is_empty():back()
  else:turn(1 if e.is_action_pressed("ui_right") else -1)
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):practice()
 elif e is InputEventKey and e.pressed and e.keycode==KEY_TAB:follow()
 elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true) or (e is InputEventMouseButton and e.pressed and e.button_index in [4,5]):
  if not matches.is_empty():
   var up:bool=e.is_action_pressed("ui_up",true) or (e is InputEventMouseButton and e.button_index==4)
   cursor=posmod(cursor+(-1 if up else 1),matches.size());refresh()
 else:return false
 return true
