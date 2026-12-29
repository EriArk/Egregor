# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Local, spoiler-light field manual. Reading is independent of lesson progress.
const Index=preload("academy_index.gd")
const BOOK=Index.BOOK
const Paper=preload("res://scripts/world_paper.gd")
const Language=preload("game_language.gd")
const Book=preload("seeker_book.gd")
const INK=Paper.DARK
const TEAL=Paper.HEAD
const RULE=Paper.RULE
const PEN=Paper.MUTED
const PAGE:=7
const BASE:=Vector2(1080,594)
const CHAPTER_BAR:=Rect2(23,81,346,Paper.TAB_HEIGHT)
var menu
var chapter:=0
var reader:=""
var lesson_seen:=""
var chapter_marks:={}
var resume_library:=false
var cursor:=0
var topics:={}
var matches:=[]
var rows:Array[Button]=[]
var page_keys:Array[Button]=[]
var notes:Array[Label]=[]
var linked:Button
var start:Button
var back_button:Button
var nameplate:Label
var group:Label
var heading:Label
var tag:Label
var goal:Label
var total:Label
var legend:Label
var search:=LineEdit.new()
var keyboard:=preload("link_keys.gd").new()
var keyboard_tray:=Panel.new()
var history:=[]
var library=preload("seeker_library.gd").new()
var article_controls:Array[Control]=[]

func t(source:String)->String:
 return Language.t("Online & Bazaar" if source=="Field link & Bazaar" else source,"insets-paper")

func training_text(source:String)->String:
 var words:=Language.t(source,"voyage")
 if words==source:words=Language.t(source,"pointer-options")
 return t(source) if words==source else words

static func note(source:String)->String:
 # Keep the source text and lesson IDs shared with Training. Only directions
 # in the reader follow the new route through the Start command.
 if not source.contains("Field link"):return Language.t(source,"academy-notes")
 var words:=source.replace("Open Field link from Pause.","Open Start → Online.")
 words=words.replace("In Field link, open Audio.","Open Online → Audio.").replace("Open Invites in Field link.","Open Online → Invites.")
 words=words.replace("Pause → Field link","Start → Online").replace("Field link","Online")
 var line:=Language.t(words,"insets-paper")
 return Language.t(words,"academy-notes") if line==words else line

func label(x:float,y:float,width:float,height:float,px:int,tone:Color) -> Label:
 var node:=Label.new();node.position=Vector2(x,y);node.size=Vector2(width,height)
 node.mouse_filter=MOUSE_FILTER_IGNORE
 node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 node.add_theme_font_override("font",Paper.face(800))
 node.add_theme_font_size_override("font_size",px);node.add_theme_color_override("font_color",tone)
 add_child(node);return node

func button(x:float,y:float,width:float,height:float,title:String,icon:String,tone:Color,callback:Callable) -> Button:
 var b:=Button.new();b.position=Vector2(x,y);b.size=Vector2(width,height)
 b.text=title;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.focus_mode=Control.FOCUS_NONE
 b.add_theme_font_size_override("font_size",18);b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 Paper.button(b,icon,tone,10)
 paint(b,false)
 add_child(b);b.pressed.connect(callback)
 return b

func practice_focus():
 if not is_instance_valid(start):return
 var owns:bool=not search.has_focus() and not keyboard.visible and not library.visible
 if start.get_meta(&"practice_focus",-1)==int(owns):return
 start.set_meta(&"practice_focus",int(owns))
 for state in ["normal","pressed","hover","hover_pressed"]:
  var skin:=Paper.command_skin(true,owns,state=="hover",state in ["pressed","hover_pressed"])
  skin.content_margin_left=39;skin.content_margin_right=10;skin.set_corner_radius_all(18)
  start.add_theme_stylebox_override(state,skin)
 for k in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:start.add_theme_color_override(k,Paper.CREAM)
 Paper.mark(start,"play",Paper.CREAM,21,11)

func paint(b:Button,active:bool):
 # Selecting an article previews it. A/Enter starts its practice, so
 # only the actual action gets the focus outline.
 for state in ["normal","pressed","hover","hover_pressed"]:
  var hot:bool=state!="normal"
  var color:=Paper.SELECTED if active else Paper.FERN if hot else Paper.CREAM
  var box:=Paper.frame(color,Paper.SEA if active or hot else RULE,8,2,15,2 if active or hot else 1)
  box.content_margin_left=39
  b.add_theme_stylebox_override(state,box)
 for k in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:b.add_theme_color_override(k,INK)

func caption(b:Button,words:String,px:=18):
 b.text=words
 var font:=Paper.face()
 b.add_theme_font_override("font",font)
 var available:=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x-3.
 while px>14 and font.get_string_size(words,0,-1,px).x>available:px-=1
 b.add_theme_font_size_override("font_size",px)
 b.tooltip_text=words if font.get_string_size(words,0,-1,px).x>available else ""

func icon_tab(b:Button,icon:String,active:=false):
 Paper.tab_button(b,active)
 Paper.mark(b,icon,Paper.tab_ink(active),21,(Paper.TAB_HEIGHT-21.)*.5)
 b.size=Vector2.ONE*Paper.TAB_HEIGHT

func fit_line(node:Label,words:String,width:int,px:int):
 var font:=node.get_theme_font("font")
 while px>14 and font.get_string_size(words,0,-1,px).x>width:px-=1
 node.autowrap_mode=TextServer.AUTOWRAP_OFF
 node.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 node.add_theme_font_size_override("font_size",px)
 node.text=words

func _ready():
 size=BASE
 for section in BOOK:
  for row in BOOK[section]:topics[row[0]]=row
 nameplate=label(21,14,201,45,23,INK)
 var library_button:=button(224,13,155,Paper.TAB_HEIGHT,"Library","list",Book.RUST,illustrated)
 Paper.tab_button(library_button,false,"list",10)
 library_button.name="Library"
 search.position=Vector2(398,13);search.size=Vector2(442,Paper.TAB_HEIGHT)
 search.clear_button_enabled=true;search.max_length=88
 search.add_theme_font_size_override("font_size",18)
 search.add_theme_stylebox_override("normal",Paper.frame(Paper.CREAM,RULE))
 search.add_theme_stylebox_override("focus",Paper.frame(Color.TRANSPARENT,Paper.HONEY,12,4,14,3))
 for tone in ["font_color","caret_color","font_placeholder_color","font_selected_color","clear_button_color","clear_button_color_pressed"]:search.add_theme_color_override(tone,PEN if tone=="font_placeholder_color" else INK)
 search.add_theme_color_override("selection_color",Paper.SELECTED)
 add_child(search);search.text_changed.connect(filter);search.text_submitted.connect(func(_q):finish_search())
 var find_x:=search.position.x+search.size.x+Paper.TAB_GAP
 button(find_x,13,Paper.TAB_HEIGHT,Paper.TAB_HEIGHT,"","",TEAL,type_query).name="Search"
 back_button=button(902,13,154,Paper.TAB_HEIGHT,"Back","back",TEAL,back)
 for i in 2:
  var icon:="back" if i==0 else "next"
  var step:=i*2-1
  var x:=CHAPTER_BAR.position.x+i*(CHAPTER_BAR.size.x-Paper.TAB_HEIGHT)
  var nav:=button(x,CHAPTER_BAR.position.y,Paper.TAB_HEIGHT,Paper.TAB_HEIGHT,"","",TEAL,turn.bind(step))
  nav.name="Chapter"+str(i)
  icon_tab(nav,icon)
  page_keys.append(button(23+i*300,515,46,42,"",icon,TEAL,page_by.bind(step)))
 group=label(0,0,CHAPTER_BAR.size.x,Paper.TAB_HEIGHT,19,Paper.tab_ink(true))
 group.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 for i in PAGE:
  var b=button(23,135+i*54,346,48,"","list",TEAL,pick.bind(i))
  rows.append(b)
 total=label(73,515,246,42,17,PEN)
 total.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 tag=label(420,92,608,32,16,Book.RUST)
 heading=label(420,125,608,45,26,INK)
 for i in 3:
  var n=label(471,183+i*78,555,70,18,INK)
  notes.append(n)
 goal=label(420,421,610,52,17,TEAL)
 linked=button(418,486,616,44,"","next",Color("725282"),follow)
 start=button(418,536,616,42,"","play",Book.RUST,practice)
 legend=label(20,559,350,26,16,PEN);legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 keyboard.field=search;keyboard.position=Vector2(430,265)
 mount_keyboard(self,keyboard,keyboard_tray)
 keyboard.finished.connect(finish_search)
 add_child(library);library.setup(self)
 search.focus_entered.connect(practice_focus);search.focus_exited.connect(practice_focus)
 keyboard.visibility_changed.connect(practice_focus);library.visibility_changed.connect(practice_focus)
 visibility_changed.connect(func():
  if not visible:
   finish_search()
   if library.visible:close_library(true))
 menu.ship.prompts.device_changed.connect(device_changed)
 get_viewport().size_changed.connect(fit)

func mount_keyboard(parent:Control,keys:Control,tray:Panel):
 tray.add_theme_stylebox_override("panel",Paper.paper(Paper.CREAM,20))
 tray.hide();parent.add_child(tray);parent.add_child(keys)
 tray.position=keys.position-Vector2(12,10)
 tray.size=keys.size+Vector2(24,20)
 keys.visibility_changed.connect(func():tray.visible=keys.visible)

func outside_keys(e:InputEvent,tray:Panel,close:Callable)->bool:
 if e is InputEventMouseMotion:return false
 var at:Vector2=tray.get_global_transform_with_canvas().affine_inverse()*e.position
 if Rect2(Vector2.ZERO,tray.size).has_point(at):return false
 if not e is InputEventScreenDrag and e.pressed:close.call()
 return true

func device_changed():
 if not is_visible_in_tree():return
 if library.visible:library.update_hints()
 else:update_hints()

func update_hints():
 var keys=menu.ship.prompts
 var pad:bool=keys.gamepad
 var pair:String=keys.glyph("category_pair" if menu.wiki_from=="root" else "tab_pair")
 caption(get_node("Library"),(keys.button_name(JOY_BUTTON_Y) if pad else "L")+"  "+t("Library"))
 var find_key:String=keys.button_name(JOY_BUTTON_X) if pad else "Ctrl F"
 fit_line(legend,pair+"  "+t("Page" if search.text.strip_edges()!="" else "Chapter")+"    ·    "+find_key+"  "+t("Search"),350,16)
 if matches.is_empty():return
 var row:=current()
 var coach=menu.ship.training
 var id:String=row[3]
 var sim:bool=id in coach.DRILLS or id in coach.SCHOOL
 var action:=t("Simulator" if sim else "Live practice")
 var lesson:=training_text(coach.LESSONS[id][0])
 caption(linked,("→" if pad else "Tab")+"   "+t("Related")+"   ·   "+t(topics[row[4]][1]))
 # Keep the action name first. The same button launches the selected lesson.
 caption(start,action+"   /   "+lesson+("   ·   "+t("Done") if id in coach.done else "")+"     "+(keys.menu_key(true) if pad else "Enter"))

func _draw():
 draw_style_box(Paper.frame(Book.COVER,Color("93ac88"),0,0,22,2),Rect2(-12,-11,1104,623))
 var spine:=540 if library.visible and library.at_home() else 385
 for page in [Rect2(0,0,spine,594),Rect2(spine,0,1080-spine,594)]:
  for layer in [6,3,0]:
   draw_style_box(Paper.frame(Book.PAPER if not layer else RULE,Color("bfab84"),0,0,13,1),Rect2(page.position+Vector2(0,layer),page.size))
 if not library.visible:
  for y in range(180,416,26):draw_line(Vector2(422,y),Vector2(1037,y),Color("75562f16"),1)
 draw_line(Vector2(24,68),Vector2(1055,68),RULE,1.5)
 for j in 18:
  for signum in [-1,1]:
   draw_line(Vector2(spine+signum*j,8),Vector2(spine+signum*j,585),Color(.35,.2,.05,.14*(1-j/18.)),1)
 for y in range(101,572,64):
  for x in [spine-8,spine+8]:draw_circle(Vector2(x,y),5,Color("654931"))
  draw_line(Vector2(spine-9,y),Vector2(spine+9,y),Color("c69446"),6)
  draw_line(Vector2(spine-9,y-1),Vector2(spine+9,y-1),Color("ffe8a3"),2)
 if library.visible:return
 Paper.tab_pill(self,group.get_rect(),true)
 if matches.is_empty():return
 for i in 3:
  var pos:=Vector2(438,218+i*78)
  draw_circle(pos,16,Paper.SELECTED)
  draw_arc(pos,16,0,TAU,32,TEAL,1.2,true)
  Paper.print_at(self,pos+Vector2(-16,6),str(i+1),32,17,TEAL,HORIZONTAL_ALIGNMENT_CENTER)
  if i<2:draw_line(pos+Vector2(0,17),pos+Vector2(0,61),RULE,2)

func fit():
 var extent=get_viewport_rect().size
 var top:=minf(extent.x/1280.,extent.y/720.)*68 if menu.wiki_from=="root" else 0.
 var k:=minf((extent.x-40)/(BASE.x+24.),(extent.y-top-16)/(BASE.y+30.))
 scale=Vector2.ONE*k;position=(extent+Vector2(0,top)-BASE*k)*.5

func open():
 if reader!=menu.ship.profile or menu.ship.profile=="":
  reader=menu.ship.profile;history.clear();search.text="";chapter=0;cursor=0;lesson_seen=""
  chapter_marks.clear();resume_library=false;library.forget()
 show();fit();keyboard.hide()
 search.release_focus()
 Paper.heading(nameplate,"globe",TEAL,26)
 fit_line(nameplate,Book.words("Encyclopedia"),164,22)
 group.add_theme_font_override("font",Paper.face())
 for node in [tag,goal,total,legend,search]+notes:node.add_theme_font_override("font",Paper.face(800))
 search.placeholder_text=t("Search all topics")
 get_node("Search").accessibility_name=t("Search")
 filter(search.text,cursor)
 var fresh:bool=menu.ship.training.lesson!=lesson_seen
 lesson_seen=menu.ship.training.lesson
 if fresh and lesson_seen!="" and search.text=="":
  resume_library=false
  for id in topics:
   if topics[id][3]==menu.ship.training.lesson:jump(id);break
 if resume_library:illustrated(true)

func current() -> Array:return matches[cursor] if not matches.is_empty() else []

func jump(id:String):
 if not topics.has(id):return
 for i in BOOK.size():
  var at:int=BOOK.values()[i].find(topics[id])
  if at>=0:
   chapter=i;search.text="";filter("",at);return

static func note_size(body:String)->int:
 var font:=Paper.face(800)
 for px in range(18,14,-1):
  if font.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,555,px).y<=70:return px
 return 14

func filter(query:String,selection:=-1):
 matches=[]
 var words:=query.strip_edges().to_lower()
 if words=="":
  matches=BOOK.values()[chapter].duplicate()
  if selection<0:selection=chapter_marks.get(chapter,0)
 else:
  var body_hits:=[]
  for article in topics.values():
   if article[1].to_lower().contains(words) or t(article[1]).to_lower().contains(words) or Index.ALIASES.get(article[0],"").contains(words):matches.append(article)
   elif " ".join(article.slice(5)).to_lower().contains(words) or article.slice(5).any(func(line):return note(line).to_lower().contains(words)):body_hits.append(article)
  matches.append_array(body_hits)
 cursor=clampi(selection,0,maxi(0,matches.size()-1))
 refresh()

func turn(inc:int):
 if library.visible:library.section(inc);return
 finish_search()
 if search.text.strip_edges()=="":
  chapter=posmod(chapter+inc,BOOK.size());filter("")
 else:page_by(inc)

func page_by(step:int):
 if matches.size()<=PAGE:return
 finish_search()
 cursor=posmod(cursor/PAGE+step,ceili(matches.size()/float(PAGE)))*PAGE
 refresh()

func pick(i:int):
 var target:=cursor/PAGE*PAGE+i
 if i<0 or i>=PAGE or target>=matches.size():return
 finish_search();cursor=target;refresh()

func refresh():
 var offset:=cursor/PAGE*PAGE
 var valid:=not matches.is_empty()
 var searching:=search.text.strip_edges()!=""
 if valid and not searching:chapter_marks[chapter]=cursor
 icon_tab(get_node("Search"),"search",searching)
 var inset:=0. if searching else Paper.TAB_HEIGHT+Paper.TAB_GAP
 group.position=CHAPTER_BAR.position+Vector2(inset,0)
 group.size=CHAPTER_BAR.size-Vector2(2.*inset,0)
 fit_line(group,t("Search results" if searching else BOOK.keys()[chapter]),floori(group.size.x-2.*Paper.TAB_GAP),19)
 var count:=t("Chapter")+" %d / %d    ·    "%[chapter+1,BOOK.size()]+t("%d articles")%topics.size()
 if searching or matches.size()>PAGE:count="%d – %d  /  %d"%[offset+1,mini(offset+PAGE,matches.size()),matches.size()] if valid else t("No matches")
 fit_line(total,count,246,17)
 for i in 2:
  var nav:Button=get_node("Chapter"+str(i))
  nav.visible=not searching
  nav.accessibility_name=t("Next chapter" if i else "Previous chapter")
  page_keys[i].visible=matches.size()>PAGE
  page_keys[i].accessibility_name=t("Next page" if i else "Previous page")
 Paper.return_button(back_button,1056.,36.,t("Previous") if not history.is_empty() else Book.words("Back"))
 update_hints()
 for i in PAGE:
  var b:=rows[i]
  b.visible=offset+i<matches.size()
  if b.visible:
   var row:Array=matches[offset+i]
   caption(b,t(row[1]))
   Paper.mark(b,row[2],Book.RUST if offset+i==cursor else TEAL,21,11)
   paint(b,offset+i==cursor)
 for n in notes:n.visible=valid
 start.visible=valid;linked.visible=valid
 queue_redraw()
 if not valid:
  tag.text=t("Search");Paper.heading(heading,"search",TEAL,32)
  fit_line(heading,t("Try a shorter word"),564,26)
  goal.text=t("Clear the field to browse by chapter.");return
 var article:=current()
 var id:String=article[3]
 var coach=menu.ship.training
 var info:Array=coach.LESSONS[id]
 for section in BOOK:
  if article in BOOK[section]:
   tag.text=t("Library")+"     /     "+t(section);break
 Paper.heading(heading,article[2],TEAL,32)
 fit_line(heading,t(article[1]),564,26)
 for i in notes.size():
  var body:=note(article[5+i])
  notes[i].add_theme_font_size_override("font_size",note_size(body))
  notes[i].text=body
 goal.text=note(info[2]) if info[2].contains("Field link") else training_text(info[2])
 var size_px:=17
 while size_px>14 and Paper.face(800).get_multiline_string_size(goal.text,0,610,size_px).y>52:size_px-=1
 goal.add_theme_font_size_override("font_size",size_px)
 practice_focus()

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

func illustrated(restore:=false):
 if library.visible:return
 resume_library=false
 finish_search()
 # Keep the article, its filter and related-page history intact underneath.
 for node in get_children():
  if node is Control and node.visible:
   article_controls.append(node);node.hide()
 library.open(restore)

func close_library(resume:=false):
 resume_library=resume and reader!="" and reader==menu.ship.profile
 library.dismiss(resume_library)
 for node in article_controls:node.show()
 article_controls.clear()
 if not resume:update_hints()
 queue_redraw()

func editing(e:InputEvent)->bool:
 if library.visible:return library.keyboard.visible or (library.query.has_focus() and e is InputEventKey)
 return keyboard.visible or (search.has_focus() and e is InputEventKey)

func input_surface()->String:
 # A different layer cancels a held click. Moving within its list may repeat.
 if library.visible:
  return "library/%d/%d/%s/%s/%s"%[library.volume,library.chapter,library.query.text.strip_edges()!="",library.expanded,library.keyboard.visible]
 return "guide/%d/%s/%s"%[chapter,search.text.strip_edges()!="",keyboard.visible]

func practice():
 if matches.is_empty() or keyboard.visible or library.visible or reader!=menu.ship.profile:return
 var id:String=current()[3]
 finish_search();hide();menu.begin_lesson(id)

func handle(e:InputEvent) -> bool:
 if library.visible:return library.handle(e)
 var pointer:=e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag
 if keyboard.visible:
  if pointer:return outside_keys(e,keyboard_tray,finish_search)
  keyboard.handle(e)
  return true
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:back();return true
 if pointer and not (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]):return false
 if search.has_focus():
  # Space also belongs to ui_accept. Let LineEdit keep printable keys.
  if e is InputEventKey and e.unicode>=32:return false
  if e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_accept"):finish_search();return true
  if not e is InputEventJoypadButton:return false
  finish_search()
 if e is InputEventKey and e.pressed and e.ctrl_pressed and e.keycode==KEY_F:
  search.grab_focus();search.select_all()
 elif (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y) or (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_L):illustrated()
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X:type_query()
 elif e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back()
 elif e.is_action_pressed("next_item"):turn(1)
 elif e.is_action_pressed("previous_item"):turn(-1)
 elif e is InputEventKey and e.pressed and e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:page_by(1 if e.keycode==KEY_PAGEDOWN else -1)
 elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
  if e.is_action_pressed("ui_right") and e is InputEventJoypadButton:follow()
  elif e.is_action_pressed("ui_left") and not history.is_empty():back()
  else:turn(1 if e.is_action_pressed("ui_right") else -1)
 elif e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB:follow()
 elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true) or (e is InputEventMouseButton and e.pressed):
  if not matches.is_empty():
   var up:bool=e.is_action_pressed("ui_up",true) or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_WHEEL_UP)
   cursor=posmod(cursor+(-1 if up else 1),matches.size());refresh()
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):practice()
 else:return false
 return true
