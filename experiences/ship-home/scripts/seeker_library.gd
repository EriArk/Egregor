# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## The illustrated spread of the encyclopedia. No connection or account is
## required. Only already discovered facts are compiled for this pilot.
const Book=preload("seeker_book.gd")
const TEAL=Color("1c705f")
const PEN=Color("50695c")
const RULE=Color("dfcfad")
const LABELS=["9e541d","236c50","356388","974553","704882","28756c","425c91","965021"]
const Routes=preload("journal_entries.gd")
const Index=preload("seeker_index.gd")
const Plates=preload("field_collection.gd")
const Art=preload("training_art.gd")
const Scanner=preload("res://assets/field-kit/plates/field_scanner.png")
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
const PHOTO=Rect2(34,131,317,236)
const LARGE=Rect2(124,83,832,468)
var wiki
var ship
var book=Index.new()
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
var enlarge:Button
var chapters:Array[Button]=[]
var expanded:=false
var backdrop:=ColorRect.new()

func setup(host):
 wiki=host;ship=wiki.menu.ship
 size=wiki.BASE;mouse_filter=MOUSE_FILTER_STOP
 hide()
 add_child(query);query.position=Vector2(565,16);query.size=Vector2(305,42)
 for key in ["normal","focus"]:query.add_theme_stylebox_override(key,wiki.search.get_theme_stylebox(key))
 for key in ["font_color","caret_color","font_placeholder_color","font_selected_color","clear_button_color","clear_button_color_pressed","selection_color"]:
  query.add_theme_color_override(key,wiki.search.get_theme_color(key))
 query.placeholder_text="Search your library";query.clear_button_enabled=true;query.max_length=72
 query.add_theme_font_size_override("font_size",18)
 query.text_changed.connect(search);query.text_submitted.connect(func(_q):end_search())
 magnifier=control(877,16,45,"","search",start_search)
 control(930,16,124,"Back","back",back)
 for i in 2:
  chapters.append(control(25+i*296,16,44,"","back" if i==0 else "next",section.bind(2*i-1)))
 enlarge=hit(Rect2(),"View illustration",expand_photo)
 for i in 8:
  var b:=hit(Rect2(),"",pick.bind(i))
  b.gui_input.connect(wheel)
  buttons.append(b)
 for i in 2:
  arrows.append(control(27+i*286,476,46,"","back" if i==0 else "next",change.bind(2*i-1)))
 paper=wiki.label(420,180,618,220,20,Book.INK)
 paper.reparent(self,false);paper.vertical_alignment=VERTICAL_ALIGNMENT_TOP
 paper.mouse_filter=MOUSE_FILTER_IGNORE;paper.add_theme_constant_override("line_spacing",4)
 add_child(stage);stage.position=PHOTO.position;stage.size=PHOTO.size
 stage.clear();stage.mouse_default_cursor_shape=CURSOR_DRAG
 practice=control(420,522,617,"Practice","play",train)
 wiki.paint(practice,true)
 gui_input.connect(wheel)
 backdrop.color=Color("263e39");add_child(backdrop)
 backdrop.position=Vector2(407,269);backdrop.size=Vector2(590,206)
 keyboard.field=query;add_child(keyboard);keyboard.position=Vector2(418,280)
 keyboard.finished.connect(end_search)
 backdrop.hide()

func control(x:int,y:int,width:int,caption:String,icon:String,callback:Callable)->Button:
 var b:Button=wiki.button(x,y,width,42,caption,icon,TEAL,callback)
 b.reparent(self,false)
 return b

func open():
 book.compile(ship)
 cover=7 if ship.store.field_scans.is_empty() else 0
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
 wiki.close_library()

func start_search():
 if ship.prompts.gamepad:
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
  if i==7 and not wiki.current().is_empty():
   article(wiki.current()[0]);return
  cover=i;volume=i;cursor=0;refresh()
 else:
  var target:=cursor/4*4+i
  if target<rows.size():cursor=target;expanded=false;refresh()

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  change(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  get_viewport().set_input_as_handled()

func local_guide(row:Dictionary)->bool:
 if not row.has("specimen") or not ship.kit.available(true):return false
 return ship.kit.local_sample(row.specimen)!=null and not ship.kit.exhausted(row.specimen)

func follow(row:Dictionary):
 if local_guide(row):
  var sample:String=row.specimen
  wiki.close_library();ship._pause(false)
  ship.kit.guide_to(sample)
  return
 var site:=Index.destination(ship,row)
 if site<0 or site!=practice.get_meta("destination",-1):
  refresh();return
 var issue:=Routes.route_issue(ship,site)
 if issue!="":practice.text=issue;return
 if ship.flight.avionics.navigate_to(site):
  practice.text="Course set   ·   "+str(Index.R.CONTACTS[site].name)
 else:practice.text="Course unavailable"

func train():
 if rows.is_empty():return
 if rows[cursor].lesson=="":
  if practice.visible:follow(rows[cursor])
  return
 var lesson:String=rows[cursor].lesson
 wiki.close_library();wiki.hide()
 ship.menu.begin_lesson(lesson)

func expand_photo():
 expanded=not expanded;refresh()

func read_volume(i:int):
 if i==7:return book.chapters.values()[chapter]
 return book.shelves[i]

func refresh():
 var home:=at_home()
 wiki.queue_redraw()
 for b in chapters:b.visible=not home
 rows=[] if home else (book.find_entries(query.text) if query.text.strip_edges()!="" else read_volume(volume))
 cursor=clampi(cursor,0,maxi(0,rows.size()-1))
 stage.clear();art=null;paper.hide();practice.hide()
 for j in 2:arrows[j].visible=not home and rows.size()>1 and not expanded
 for i in 8:
  var b:=buttons[i]
  b.visible=home or (not expanded and rows.size()>1 and i<4 and cursor/4*4+i<rows.size())
  if not b.visible:continue
  b.position=Vector2(24+i%2*251+i%4/2*540,87+i/4*216) if home else Vector2(417+i*158,412)
  b.size=Vector2(238,201) if home else Vector2(149,88)
  b.accessibility_name=Index.VOLUMES[i] if home else rows[cursor/4*4+i].title
 if not rows.is_empty():
  var row:Dictionary=rows[cursor]
  if not stage.display(row,ship):art=plate(photo_for(row))
  paper.text=row.text
  var px:=20
  while px>13 and ThemeDB.fallback_font.get_multiline_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,618,px).y>196:px-=1
  paper.add_theme_font_size_override("font_size",px)
  paper.visible=not expanded
  if row.lesson!="" and not expanded:
   var coach=ship.training
   var label:="Simulator" if row.lesson in coach.SCHOOL or row.lesson in coach.DRILLS else "Live practice"
   practice.text=label+"    /    "+str(coach.LESSONS[row.lesson][0])
   wiki.Deck.mark(practice,"play",TEAL,21,11)
   practice.show()
  elif not expanded:
   var site:=Index.destination(ship,row)
   practice.set_meta("destination",site)
   if local_guide(row):
    practice.text="Show on scanner"
    wiki.Deck.mark(practice,"scan",TEAL,21,11)
    practice.show()
   elif site>=0 and Routes.route_issue(ship,site)=="":
    practice.text="Track "+str(Index.R.CONTACTS[site].name)
    wiki.Deck.mark(practice,"pin",TEAL,21,11)
    practice.show()
 enlarge.visible=art!=null
 enlarge.position=LARGE.position if expanded else PHOTO.position
 enlarge.size=LARGE.size if expanded else PHOTO.size
 queue_redraw()

func handle(e:InputEvent)->bool:
 if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return false
 if e is InputEventKey and e.keycode==KEY_F11:return false
 if keyboard.visible:
  if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_B:keyboard.press(keyboard.cursor)
  else:keyboard.handle(e)
  return true
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):back()
 elif e is InputEventKey and e.pressed and e.keycode==KEY_F and e.ctrl_pressed:start_search()
 elif query.has_focus() and e is InputEventKey:
  if e.is_action_pressed("ui_down"):end_search();return true
  return false
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X:start_search()
 elif e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_X:stage.spin=e.axis_value if absf(e.axis_value)>.16 else 0.
 elif e.is_action_pressed("previous_item"):section(-1)
 elif e.is_action_pressed("next_item"):section(1)
 elif e.is_action_pressed("ui_left",true):change(-1)
 elif e.is_action_pressed("ui_right",true):change(1)
 elif e.is_action_pressed("ui_up",true):change(-4) if at_home() else section(-1)
 elif e.is_action_pressed("ui_down",true):change(4) if at_home() else section(1)
 elif art and ((e is InputEventKey and e.pressed and e.keycode==KEY_SPACE and not e.echo) or (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y)):expand_photo()
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_B and e.pressed):
  if at_home():pick(cover)
  elif practice.visible:train()
  elif art:expanded=not expanded;refresh()
 return true

func image_in(tex:Texture2D,r:Rect2,opacity:=1.):
 if not tex:return
 var dims:=tex.get_size()
 var crop:=r.size/minf(999.,maxf(r.size.x/dims.x,r.size.y/dims.y))
 draw_texture_rect_region(tex,r,Rect2((dims-crop)*.5,crop),Color(1,1,1,opacity))

func book_mark(at:Vector2,k:float,c:Color):
 for d in [-1,1]:
  var side:=Vector2(d*k,0)
  var v:=Vector2(0,k)
  draw_polyline(PackedVector2Array([at-v*11,at+side*10-v*16,at+side*21-v*16,at+side*21+v*11,at+side*10+v*11,at+v*16,at-v*11]),c,2.4,true)
  for i in 3:draw_line(at+side*6+v*(i*6-7),at+side*16+v*(i*6-9),c,1.8,true)

func cover_picture(i:int,frame:Rect2,colour:Color):
 if i in [4,5,7]:
  image_in(plate(COVERS[i]),frame)
  return
 # Use only a specimen actually recorded by this pilot. A blank shelf
 # gets its category symbol, never a preview of a hidden species.
 var pos:=frame.get_center()
 var artboard:=Art.new()
 artboard.board=self
 artboard.fade(frame,Book.PAPER.lerp(colour,.12),Book.PAPER.lerp(colour,.32))
 dots(frame.grow(-7),colour,15)
 draw_circle(pos,51,Color(Book.PAPER,.63))
 draw_arc(pos,47,-2.92,2.65,54,Color(colour,.36),1.4,true)
 var region:=Rect2(pos-Vector2(49,49),Vector2(98,98))
 if i==6:
  draw_texture_rect(Scanner,region,false);return
 var portraits:Dictionary=Plates.PORTRAITS.get_meta("plates")
 for record in book.shelves[i]:
  if record.id in portraits:
   draw_texture_rect_region(Plates.PORTRAITS,region,portraits[record.id]);return
  if record.id in Art.Plate.SAMPLE_KEYS:
   artboard.sample(record.id,pos,96);return
 S.Icons.draw(self,Index.ICONS[i],pos,56,colour)

func draw_cover(i:int):
 var r:=buttons[i].get_rect()
 var colour:=Color(LABELS[i])
 var origin:=r.position
 var count:int=book.shelves[i].size()
 var selected:=cover==i
 box(r,Color("ffdf92") if selected else Color("fffbee"),Book.HONEY if selected else RULE,12,3 if selected else 1)
 var frame:=Rect2(origin+Vector2(9,9),Vector2(220,112))
 cover_picture(i,frame,colour)
 var pos:=origin+Vector2(43,116)
 draw_circle(pos,32,Book.PAPER)
 draw_circle(pos,28,colour)
 if i==7:book_mark(pos,.84,Book.PAPER)
 else:S.Icons.draw(self,Index.ICONS[i],pos,34,Book.PAPER)
 box(Rect2(origin+Vector2(174,9),Vector2(46,27)),colour,colour,5,0)
 center(origin+Vector2(197,28),"%02d"%(i+1),43,15,Book.PAPER)
 text(origin+Vector2(83,149),Index.VOLUMES[i],144,21,Book.INK)
 text(origin+Vector2(21,181),("%d articles"%count if i==7 else ("%d recorded"%count if count else "How to discover")),192,17,colour)
 if selected:S.Icons.draw(self,"next",origin+Vector2(210,175),22,Book.INK)

func _draw():
 if not visible:return
 var pad:bool=ship.prompts.gamepad
 var search_key:String=ship.prompts.button_name(JOY_BUTTON_X) if pad else "Ctrl F"
 if at_home():
  book_mark(Vector2(49,36),.85,Book.RUST)
  text(Vector2(87,45),"Seeker’s library",400,26,Book.INK)
  for i in 8:draw_cover(i)
  text(Vector2(25,556),Index.HINTS[cover],490,18,Color(LABELS[cover]))
  text(Vector2(565,556),search_key+"   Search",484,18,PEN,HORIZONTAL_ALIGNMENT_RIGHT)
  return
 var searching:=query.text.strip_edges()!=""
 var section_name:String="Search results" if searching else (book.chapters.keys()[chapter] if volume==7 else Index.VOLUMES[volume])
 var tone:=Color(LABELS[rows[cursor].volume if not rows.is_empty() else volume])
 center(Vector2(195,45),section_name,237,21,tone)
 book_mark(Vector2(428,36),.64,Book.RUST)
 text(Vector2(455,44),"Library",98,19,Book.INK)
 if rows.is_empty():
  S.Icons.draw(self,"search" if searching else Index.ICONS[volume],Vector2(193,305),106,tone)
  text(Vector2(420,239),"No matches" if searching else "Your first entry",615,28,Book.INK)
  text(Vector2(420,288),"Try a shorter word or clear the search." if searching else Index.HINTS[volume],615,20,PEN)
  return
 var item:Dictionary=rows[cursor]
 if expanded:
  box(LARGE.grow(7),Color("fffbee"),RULE,8)
  image_in(art,LARGE)
  center(Vector2(540,581),item.title+"    /    Back to article",785,17,Book.INK)
  return
 box(Rect2(24,91,337,352),Color("fffbee"),RULE,12)
 var stamp:String=Index.VOLUMES[item.volume].to_upper() if searching else ("3D VIEW" if stage.visible else "ILLUSTRATION")
 text(Vector2(41,119),stamp,284,15,tone)
 if stage.visible:
  box(PHOTO,Color("e2eddf").lerp(tone,.07),RULE,9)
  dots(PHOTO.grow(-8),tone,19)
  for radius in [85,102]:
   draw_arc(PHOTO.get_center(),radius,-2.67,2.65,90,Color(tone,.24),1.2,true)
 elif art:
  image_in(art,Rect2(34,160,317,178))
 center(Vector2(192,406),("RS   Rotate" if pad else "Drag to rotate") if stage.visible else ((ship.prompts.button_name(JOY_BUTTON_Y) if pad else "Space")+"   View image"),293,17,tone)
 if rows.size()>1:center(Vector2(192,504),"Entry %d / %d"%[cursor+1,rows.size()],213,18,PEN)
 text(Vector2(420,111),item.source if item.volume!=7 or searching else "FLIGHT ACADEMY" if item.lesson in ship.training.SCHOOL else "PILOT GUIDE",617,16,tone)
 text(Vector2(420,153),item.title,617,27,Book.INK)
 draw_line(Vector2(420,166),Vector2(1038,166),RULE,1.5)
 for i in 4:
  if not buttons[i].visible:continue
  var idx:=cursor/4*4+i
  var b:Dictionary=rows[idx]
  var r:=buttons[i].get_rect()
  var ink:=Color(LABELS[b.volume])
  box(r,Color("ffdf92") if idx==cursor else Color("fffbee"),Book.HONEY if idx==cursor else RULE,10,2 if idx==cursor else 1)
  S.Icons.draw(self,b.icon,r.position+Vector2(22,23),23,ink)
  text(r.position+Vector2(43,29),str(idx+1).pad_zeros(2),90,16,ink)
  draw_multiline_string(ThemeDB.fallback_font,r.position+Vector2(10,58),b.title,HORIZONTAL_ALIGNMENT_LEFT,130,15,2,Book.INK)
 var step:String="Results" if searching else ("Chapter" if volume==7 else "Volume")
 var switch:String="↑ ↓" if not pad else ship.prompts.glyph("category_pair" if wiki.menu.wiki_from=="root" else "tab_pair")
 center(Vector2(192,562),switch+"   "+step+"      ·      "+search_key+"   Search",336,16,PEN)
