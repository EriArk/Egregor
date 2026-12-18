# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## A local face of Field link. Entries are rebuilt from this pilot's log on
## each open, including when there is no messaging session.
const Index=preload("seeker_index.gd")
const Plates=preload("field_collection.gd")
const Exhibit=preload("seeker_exhibit.gd")
const SCENES=["cabin","atoll","rings","offer","scanner","cut","materials","distribution","market","cover","dash","fen","canal"]
const PHOTOS={
 "flight": "rings",
 "auto": "chart",
 "sim_route": "chart",
 "sim_power": "power",
 "sim_duel": "drone",
 "sim_exam": "drone",
 "sim_rescue": "drone",
 "sim_dock": "docking",
 "region": "chart",
 "places": "atoll",
 "waypoint": "chart",
 "print": "materials",
 "yard": "yard",
 "power": "power",
 "jobs": "offer",
 "rift": "fen",
 "wild": "tracks",
 "business": "market",
 "clan": "clan-island",
 "crewpost": "boarding",
 "crew": "cover",
 "party": "cover",
 "fuel": "distribution",
 "upgrades": "yard",
 "refine": "materials",
 "journal": "scanner",
 "scanner": "scanner",
 "kit": "wheel",
 "input": "controls",
 "stations": "lantern",
 "repair": "welding",
 "signals": "receiver",
 "guests": "boarding",
 "fish": "rod",
 "aquarium": "aquarium",
 "garden": "orchard",
 "tracks": "tracks",
 "magic": "wand",
 "hunt": "pulse",
 "link": "cover",
 "voice": "cover",
 "systems": "distribution",
 "mine": "materials",
 "landing": "docking",
 "bazaar": "market",
 "dye": "materials"
}
const COVERS=["orchard","orchard","materials","tracks","atoll","canal","distribution","cabin"]
const PANE=Rect2(56,104,865,260)
var desk
var book=Index.new()
var entry:=Button.new()
var query:=LineEdit.new()
var keyboard=preload("link_keys.gd").new()
var magnifier:Button
var buttons:Array[Button]=[]
var practice:Button
var arrows:Array[Button]=[]
var stage:=Exhibit.new()
var cover:=0
var volume:=-1
var chapter:=0
var cursor:=0
var rows:Array=[]
var art:Texture2D
var paper:Label
var photos:Dictionary={}
var previous
var enlarge:Button
var chapters:Array[Button]=[]
var expanded:=false
var backdrop:=ColorRect.new()

func setup(host):
 desk=host
 size=Vector2(982,556);mouse_filter=MOUSE_FILTER_STOP
 desk._button(entry,desk.face,104,46,131,"Library","manual",open)
 desk.title.hide()
 entry.move_to_front()
 hide()
 desk._pos(query,self,461,46,288,41)
 query.placeholder_text="Search your library";query.clear_button_enabled=true;query.max_length=72
 query.add_theme_font_size_override("font_size",17)
 query.add_theme_stylebox_override("normal",S.frame(WELL,S.LINE,9,4,10,1))
 query.add_theme_stylebox_override("focus",S.frame(WELL,S.GOLD,9,4,10,2))
 query.text_changed.connect(search);query.text_submitted.connect(func(_q):end_search())
 magnifier=control(755,45,"","search",start_search)
 control(807,113,"Back","back",back)
 for i in 2:chapters.append(hit(Rect2(56+i*352,44,42,44),"Change section",section.bind(2*i-1)))
 enlarge=hit(Rect2(),"View illustration",expand_photo)
 for i in 8:
  var b:=hit(Rect2(),"",pick.bind(i))
  b.gui_input.connect(wheel)
  buttons.append(b)
 for step in [-1,1]:
  var b:=hit(Rect2(56 if step<0 else 881,381,40,78),"Previous" if step<0 else "Next",change.bind(step))
  arrows.append(b)
 paper=Label.new();desk._label(paper,self,397,181,498,165,18,S.INK)
 paper.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;paper.vertical_alignment=VERTICAL_ALIGNMENT_TOP
 paper.mouse_filter=MOUSE_FILTER_IGNORE;paper.add_theme_constant_override("line_spacing",2)
 add_child(stage);stage.position=Vector2(63,107);stage.size=Vector2(315,235);stage.clear()
 stage.mouse_default_cursor_shape=CURSOR_DRAG
 practice=Button.new();desk._button(practice,self,666,479,251,"Practice","play",train)
 practice.focus_mode=FOCUS_NONE;practice.add_theme_font_size_override("font_size",16)
 gui_input.connect(wheel)
 backdrop.color=Color("071925");desk._pos(backdrop,self,196,253,590,206)
 keyboard.field=query;add_child(keyboard);keyboard.position=Vector2(207,264)
 keyboard.finished.connect(end_search)
 backdrop.hide()

func control(x:int,width:int,caption:String,icon:String,callback:Callable)->Button:
 var b:=Button.new()
 desk._button(b,self,x,46,width,caption,icon,callback)
 b.focus_mode=FOCUS_NONE;return b

func open():
 if visible or not desk.visible:return
 previous=get_viewport().gui_get_focus_owner()
 get_viewport().gui_release_focus()
 book.compile(desk.ship)
 cover=7 if desk.ship.store.field_scans.is_empty() else 0
 chapter=0;cursor=0;volume=-1;query.text="";expanded=false
 move_to_front();show();refresh()

func article(slug:String):
 if not book.articles.has(slug):return
 var row:Dictionary=book.articles[slug]
 volume=7;cover=7;chapter=book.chapters.keys().find(row.source)
 cursor=book.chapters[row.source].find(row)
 refresh()

func dismiss():
 stage.clear();end_search();hide();photos.clear();art=null
 book=Index.new();rows=[];query.text="";paper.text="";expanded=false

func back():
 if keyboard.visible or query.has_focus():end_search();return
 if expanded:expanded=false;refresh();return
 if query.text!="":query.text="";search("");return
 if volume>=0:
  volume=-1;cursor=0;refresh();return
 dismiss();desk._update()
 if is_instance_valid(previous) and previous.is_visible_in_tree():previous.grab_focus()
 else:entry.grab_focus()

func start_search():
 if desk.ship.prompts.gamepad:
  backdrop.show();keyboard.show_keys()
 else:query.grab_focus();query.select_all()

func end_search():
 keyboard.hide();backdrop.hide();query.release_focus()

func search(_value:String):
 cursor=0;expanded=false;refresh()

func at_home()->bool:return volume<0 and query.text.strip_edges()==""

func plate(name_key:String)->Texture2D:
 if not photos.has(name_key):
  var file:="res://assets/academy/plates/"+name_key+(".png" if name_key in ["rings","chart","drone","power"] else ".jpg")
  var picture:=Image.new()
  var data:=FileAccess.get_file_as_bytes(file)
  if file.ends_with(".png"):picture.load_png_from_buffer(data)
  else:picture.load_jpg_from_buffer(data)
  if picture==null or picture.is_empty():return null
  picture.resize(640,360,Image.INTERPOLATE_BILINEAR)
  if photos.size()>=10:photos.erase(photos.keys()[0])
  photos[name_key]=ImageTexture.create_from_image(picture)
 return photos[name_key]

func photo_for(row:Dictionary)->String:
 if row.has("tool"):return ["","scanner","rod","pulse","prism","wand"][int(row.tool)]
 if row.volume==7:return PHOTOS.get(row.id.substr(6),SCENES[Index.Academy.BOOK.keys().find(row.source)])
 if row.id.begins_with("relay/"):return "receiver"
 if row.has("site"):return "atoll"
 if row.volume==5:return "cover" if row.id.begins_with("letter/") else "canal"
 return COVERS[row.volume]

func change(step:int):
 if at_home():cover=posmod(cover+step,8);queue_redraw();return
 if rows.is_empty():return
 cursor=posmod(cursor+step,rows.size());expanded=false;refresh()

func section(step:int):
 if query.text.strip_edges()!="":change(step*4);return
 if volume==7:chapter=posmod(chapter+step,book.chapters.size())
 elif at_home():change(step);return
 else:
  volume=posmod(volume+step,8);cover=volume
 cursor=0;expanded=false;refresh()

func pick(i:int):
 if at_home():
  cover=i;volume=i;cursor=0;refresh()
 else:
  var target:=cursor/4*4+i
  if target<rows.size():cursor=target;expanded=false;refresh()

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  change(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  get_viewport().set_input_as_handled()

func train():
 if rows.is_empty() or rows[cursor].lesson=="":return
 var lesson:String=rows[cursor].lesson
 var menu=desk.ship.menu
 desk.in_menu=true;desk.close()
 if menu.page=="wiki":menu.wiki.hide()
 menu.begin_lesson(lesson)

func expand_photo():
 expanded=not expanded;refresh()

func read_volume(i:int):
 if i==7:return book.chapters.values()[chapter]
 return book.shelves[i]

func refresh():
 var home:=at_home()
 for b in chapters:b.visible=not home
 rows=[] if home else (book.find_entries(query.text) if query.text.strip_edges()!="" else read_volume(volume))
 cursor=clampi(cursor,0,maxi(0,rows.size()-1))
 stage.clear();art=null;paper.hide();practice.hide()
 for j in 2:arrows[j].visible=not home and rows.size()>1 and not expanded
 for i in 8:
  var b:=buttons[i]
  b.visible=home or (not expanded and i<4 and cursor/4*4+i<rows.size())
  if not b.visible:continue
  b.position=Vector2(57+i%4*218,104+i/4*184) if home else Vector2(103+i*194,379)
  b.size=Vector2(208,174) if home else Vector2(188,82)
  b.accessibility_name=Index.VOLUMES[i] if home else rows[cursor/4*4+i].title
 if not rows.is_empty():
  var row:Dictionary=rows[cursor]
  if not stage.display(row,desk.ship):art=plate(photo_for(row))
  paper.text=row.text
  var px:=19
  while px>13 and ThemeDB.fallback_font.get_multiline_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,490,px).y>148:px-=1
  paper.add_theme_font_size_override("font_size",px)
  paper.visible=not expanded
  if row.lesson!="" and not expanded:
   practice.text="Practice   /   "+str(desk.ship.training.LESSONS[row.lesson][0])
   practice.show()
 enlarge.visible=art!=null
 enlarge.position=Vector2(170,98) if expanded else Vector2(63,110)
 enlarge.size=Vector2(640,360) if expanded else Vector2(315,246)
 queue_redraw()

func handle(e:InputEvent)->bool:
 if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return false
 if e is InputEventKey and e.keycode==KEY_F11:return false
 if keyboard.visible:
  if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_B:keyboard.press(keyboard.cursor)
  else:keyboard.handle(e)
  return true
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):back()
 elif e is InputEventKey and e.pressed and e.keycode==KEY_F4 and not e.alt_pressed:desk.close()
 elif e is InputEventKey and e.pressed and e.keycode==KEY_F and e.ctrl_pressed:start_search()
 elif query.has_focus() and e is InputEventKey:return false
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X:start_search()
 elif e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_X:stage.spin=e.axis_value if absf(e.axis_value)>.16 else 0.
 elif e.is_action_pressed("previous_item"):section(-1)
 elif e.is_action_pressed("next_item"):section(1)
 elif e.is_action_pressed("ui_left",true):change(-1)
 elif e.is_action_pressed("ui_right",true):change(1)
 elif e.is_action_pressed("ui_up",true):change(-4) if at_home() else section(-1)
 elif e.is_action_pressed("ui_down",true):change(4) if at_home() else section(1)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_B and e.pressed):
  if at_home():pick(cover)
  elif practice.visible:train()
  elif art:expanded=not expanded;refresh()
 elif art and ((e is InputEventKey and e.pressed and e.keycode==KEY_SPACE and not e.echo) or (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y)):expand_photo()
 return true

func image_in(tex:Texture2D,r:Rect2,opacity:=1.):
 if not tex:return
 var dims:=tex.get_size()
 var crop:=r.size/minf(999.,maxf(r.size.x/dims.x,r.size.y/dims.y))
 draw_texture_rect_region(tex,r,Rect2((dims-crop)*.5,crop),Color(1,1,1,opacity))

func tabs(x:int,value:String,c:Color):
 text(Vector2(x,73),value,333,23,c)

func book_mark(at:Vector2,k:float,c:Color):
 for d in [-1,1]:
  var side:=Vector2(d*k,0)
  var v:=Vector2(0,k)
  draw_polyline(PackedVector2Array([at-v*11,at+side*10-v*16,at+side*21-v*16,at+side*21+v*11,at+side*10+v*11,at+v*16,at-v*11]),c,2.4,true)
  for i in 3:draw_line(at+side*6+v*(i*6-7),at+side*16+v*(i*6-9),c,1.8,true)

func draw_cover(i:int):
 var r:=buttons[i].get_rect()
 var colour:=Color(Index.COLOURS[i])
 var origin:=r.position
 var count:int=book.shelves[i].size()
 box(r,FACE.lerp(colour,.1 if cover==i else .01),S.GOLD if cover==i else S.LINE,13,2 if cover==i else 1)
 var plate_rect:=Rect2(origin+Vector2(9,9),Vector2(190,94))
 image_in(plate(COVERS[i]),plate_rect,.42)
 draw_rect(plate_rect,Color("0715236a"))
 var pos:=origin+Vector2(104,56)
 draw_arc(pos,40,-PI*.89,PI*.75,55,Color(colour,.68),1.6,true)
 draw_circle(pos,34,Color("08202cde"))
 if i==0 and count>0 and book.shelves[0][0].id in Plates.PORTRAITS.get_meta("plates"):
  draw_texture_rect_region(Plates.PORTRAITS,Rect2(pos-Vector2(34,34),Vector2(68,68)),Plates.PORTRAITS.get_meta("plates")[book.shelves[0][0].id])
 elif i==7:book_mark(pos,1.,colour)
 else:S.Icons.draw(self,Index.ICONS[i],pos,40,colour)
 box(Rect2(origin+Vector2(15,17),Vector2(32,21)),WELL,Color(colour,.44),5)
 text(origin+Vector2(21,33),"%02d"%(i+1),25,14,colour)
 text(origin+Vector2(16,132),Index.VOLUMES[i],181,21,S.INK)
 text(origin+Vector2(16,157),("%d articles"%count if i==7 else ("%d recorded"%count if count else "How to discover")),175,16,colour)
 box(Rect2(origin+Vector2(15,103),Vector2(46,3)),colour,colour,1,0)

func _draw():
 if not visible:return
 box(Rect2(46,35,891,489),Color("0a1b26"),S.LINE,16)
 draw_line(Vector2(60,94),Vector2(921,94),S.LINE)
 draw_line(Vector2(60,471),Vector2(921,471),S.LINE)
 var pad:bool=desk.ship.prompts.gamepad
 var search_key:String=desk.ship.prompts.button_name(JOY_BUTTON_X) if pad else "Ctrl F"
 if at_home():
  book_mark(Vector2(83,65),.66,S.GOLD)
  tabs(109,"Seeker’s library",S.INK)
  for i in 8:draw_cover(i)
  text(Vector2(64,503),Index.HINTS[cover],642,17,Color(Index.COLOURS[cover]))
  text(Vector2(698,503),search_key+"   Search",215,17,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
  return
 var searching:=query.text.strip_edges()!=""
 var section_name:String="Search" if searching else (book.chapters.keys()[chapter] if volume==7 else Index.VOLUMES[volume])
 var tone:=Color(Index.COLOURS[rows[cursor].volume if not rows.is_empty() else volume])
 text(Vector2(104,73),section_name,242,22,tone)
 text(Vector2(341,72),str(cursor+1 if rows else 0)+" / "+str(rows.size()),65,16,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 for i in 2:S.Icons.draw(self,"back" if i==0 else "next",Vector2(77+i*352,66),22,tone)
 if rows.is_empty():
  S.Icons.draw(self,"search" if searching else Index.ICONS[volume],Vector2(491,218),76,tone)
  center(Vector2(491,309),"No matches" if searching else "Your first entry",788,25,S.INK)
  center(Vector2(491,348),"Try a shorter word or clear the search." if searching else Index.HINTS[volume],824,19,S.MUTED)
  return
 var item:Dictionary=rows[cursor]
 if expanded:
  image_in(art,Rect2(170,98,640,360))
  center(Vector2(491,503),item.title+"    /    Back to article",785,17,S.INK)
  return
 box(PANE,WELL,S.LINE,15)
 var mat:=Rect2(63,110,315,246)
 box(mat,Color("133743"),Color(tone,.38),12)
 if stage.visible:
  dots(mat.grow(-8),tone,19)
  for rad in [85,102]:
   draw_arc(mat.get_center()-Vector2(0,7),rad,-2.67,2.65,90,Color(tone,.28),1.2,true)
  center(Vector2(220,345),"RS   Rotate" if pad else "Drag to rotate",264,15,tone)
 elif art:
  image_in(art,Rect2(69,116,303,171))
  center(Vector2(220,316),item.source,289,17,tone)
  center(Vector2(220,340),(desk.ship.prompts.button_name(JOY_BUTTON_Y) if pad else "Space")+"   View image",247,15,S.MUTED)
 text(Vector2(397,138),item.title,490,25,S.INK)
 text(Vector2(397,166),item.source if item.volume!=7 else "ACADEMY     /     "+str(item.source).to_upper(),494,16,tone)
 for i in 4:
  if not buttons[i].visible:continue
  var idx:=cursor/4*4+i
  var b:Dictionary=rows[idx]
  var r:=buttons[i].get_rect()
  var ink:=Color(Index.COLOURS[b.volume])
  box(r,FACE.lerp(ink,.13 if idx==cursor else .015),ink if idx==cursor else S.LINE,10)
  S.Icons.draw(self,b.icon,r.position+Vector2(25,24),22,ink)
  text(r.position+Vector2(45,29),str(idx+1).pad_zeros(2),117,16,ink)
  text(r.position+Vector2(12,63),b.title,165,18,S.INK)
  if idx==cursor:box(Rect2(r.get_center().x-32,r.end.y-5,64,4),ink,ink,2)
 for i in 2:
  if arrows[i].visible:
   var r:=arrows[i].get_rect()
   box(r,FACE,S.LINE,9);S.Icons.draw(self,"back" if i==0 else "next",r.get_center(),22,tone)
 var step:String="Results" if searching else ("Chapter" if volume==7 else "Volume")
 text(Vector2(65,504),("← →   Entry      ↑ ↓   " if not pad else "D-pad   Entry      "+desk.ship.prompts.glyph("tab_pair")+"   ")+step+"      "+search_key+"   Search",580,16,S.MUTED)
