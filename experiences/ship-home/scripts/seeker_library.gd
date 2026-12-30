# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## The illustrated spread of the encyclopedia. No connection or account is
## required. Only already discovered facts are compiled for this pilot.
const Book=preload("seeker_book.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Pointer=preload("menu_pointer.gd")
const TEAL=Paper.HEAD
const PEN=Paper.MUTED
const RULE=Paper.RULE
const PAGE:=4
const GUIDES:=7
const LABELS=["9e541d","236c50","356388","974553","704882","28756c","425c91","965021"]
const Routes=preload("journal_entries.gd")
const FieldNotes=preload("search_party/journal.gd")
const MapWords=preload("school_map/words.gd")
const RelicWords=preload("relic_words.gd")
const Index=preload("seeker_index.gd")
const Language=preload("game_language.gd")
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
var back_button:Button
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
var backdrop:=Panel.new()
var marks:={}
var bookmark:={}
var guide_source:=""
var displayed:=""
var results_for:=""
var was_steering:=false

func t(source:String)->String:
 return wiki.t(source)

func title(row:Dictionary)->String:
 if row.volume==GUIDES:return t(row.title)
 if row.has("tool"):return Language.t(row.title,"field-tools")
 if row.has("specimen"):
  if row.specimen=="meridian-records":return Language.t(row.title,"dock")
  return ship.kit.scan_name(row.title)
 if row.has("subject"):return Index.Post.display_writer(row.title)
 if row.id.begins_with("relay/"):return Language.t(row.title,"atlas-paper")
 if row.id.begins_with("port/"):
  if row.get("kind","")=="relic":return RelicWords.site_name(row.title)
  if row.title=="Bazaar Island":return Language.t(row.title,"insets-paper")
  return MapWords.name_of(row.title)
 if row.has("subject"):return Index.Post.display_writer(row.title)
 if row.id=="people/lumi":return Language.t(row.title,"lumi-talk")
 return row.title

func source_label(row:Dictionary)->String:
 if row.has("region") and row.id.begins_with("port/"):return FieldNotes.t("%s · Visited")%MapWords.name_of(row.region)
 if row.has("tool"):return Language.t(row.source,"library-tools")
 if row.has("subject"):return row.source.trim_suffix(row.subject)+Index.Post.display_title(row.subject)
 if row.id=="people/lumi":return title(row)+" · "+Language.t(row.source.get_slice(" · ",1),"lumi-talk")
 return t(row.source)

func port_description(row:Dictionary)->String:
 if row.has("district"):
  var d:Dictionary=row.district
  var pattern:="%s · %s · %d residents\nProduces · %s\nNeeds · %s"
  var local:=Language.t(pattern,"port-visit")
  if local==pattern:return row.text
  return local%[Language.t(d.tier,"station"),Language.t(d.title,"dock"),d.people,
   Language.t(d.product,"dock"),Language.t(d.imports,"station")]
 var kind:String=row.get("kind","")
 var label:=Language.t(kind.capitalize(),"atlas")
 if row.has("exchange"):
  var trade:=FieldNotes.t("Supplies %s · Needs %s")%[Language.t(row.exchange[0],"mission"),Language.t(row.exchange[1],"mission")]
  return label+"\n"+trade if label!="" else trade
 if row.text=="Landing site" and label!="":
  return label+" · "+Language.t(row.text,"port-visit")
 return row.text

func description(row:Dictionary)->String:
 # Technology also contains scanned devices. Only kit pages borrow guide notes.
 if row.volume==GUIDES or row.has("tool"):
  var lines:PackedStringArray=row.text.split("\n")
  for i in lines.size():
   var line:String=wiki.note(lines[i])
   if row.has("tool") and line==lines[i]:line=Language.t(line,"library-tools")
   lines[i]=line
  return "\n".join(lines)
 if row.id.begins_with("relay/"):
  return "\n".join(Array(row.text.split("\n")).map(func(line):return Language.t(line,"atlas-paper")))
 if row.id.begins_with("port/"):
  var detail:=port_description(row)
  if row.get("site",-1)==FieldNotes.Case.SITE:
   var signs:=FieldNotes.atlas(ship)
   if not signs.is_empty():detail+="\n\n"+signs
  return detail
 if row.get("specimen","") in Index.Field.Survey.NOTES:return Language.t(row.text,"mission")
 return row.text

func matches_details(row:Dictionary,words:String)->bool:
 return t(Index.VOLUMES[row.volume]).to_lower().contains(words) or source_label(row).to_lower().contains(words) or description(row).to_lower().contains(words)

func search_entries(value:String)->Array:
 # Rank local titles with the originals, ahead of notes on the same shelves.
 return book.find_entries(value,title,matches_details)

func setup(host):
 wiki=host;ship=wiki.menu.ship
 size=wiki.BASE;mouse_filter=MOUSE_FILTER_STOP
 hide()
 set_process(false)
 add_child(query);query.position=Vector2(558,13);query.size=Vector2(282,46)
 for key in ["normal","focus"]:query.add_theme_stylebox_override(key,wiki.search.get_theme_stylebox(key))
 for key in ["font_color","caret_color","font_placeholder_color","font_selected_color","clear_button_color","clear_button_color_pressed","selection_color"]:
  query.add_theme_color_override(key,wiki.search.get_theme_color(key))
 query.clear_button_enabled=true;query.max_length=72
 query.add_theme_font_size_override("font_size",18)
 query.text_changed.connect(search);query.text_submitted.connect(func(_q):end_search())
 magnifier=control(847,13,47,"","search",start_search)
 back_button=control(902,13,154,"Back","back",back)
 for i in 2:
  chapters.append(control(23+i*300,13,46,"","back" if i==0 else "next",section.bind(2*i-1)))
 enlarge=illustration_hit(expand_photo)
 for i in 8:
  var b:=illustration_hit(pick.bind(i))
  buttons.append(b)
 for i in 2:
  arrows.append(control(27+i*286,471,46,"","back" if i==0 else "next",change.bind(2*i-1)))
 paper=wiki.label(420,180,618,220,20,Book.INK)
 paper.reparent(self,false);paper.vertical_alignment=VERTICAL_ALIGNMENT_TOP
 paper.mouse_filter=MOUSE_FILTER_IGNORE;paper.add_theme_constant_override("line_spacing",1)
 add_child(stage);stage.position=PHOTO.position;stage.size=PHOTO.size
 stage.clear();stage.mouse_default_cursor_shape=CURSOR_DRAG
 practice=control(420,522,617,"","play",train)
 wiki.paint(practice,true)
 keyboard.field=query;keyboard.position=Vector2(434,241)
 wiki.mount_keyboard(self,keyboard,backdrop)
 keyboard.finished.connect(end_search)

func illustration_hit(callback:Callable)->Button:
 var b:=hit(Rect2(),"",callback)
 for state in ["hover","hover_pressed","pressed"]:
  b.add_theme_stylebox_override(state,Paper.frame(Color(Paper.SUN,.1),Paper.HONEY,0,0,17,3))
 return b

func control(x:int,y:int,width:int,caption:String,icon:String,callback:Callable)->Button:
 var b:Button=wiki.button(x,y,width,46,caption,icon,TEAL,callback)
 b.reparent(self,false)
 return b

func forget():
 marks.clear();bookmark.clear();guide_source=""
 cover=-1;chapter=0

func open(restore:=false):
 book.compile(ship)
 if cover<0:cover=GUIDES if ship.store.field_scans.is_empty() else 0
 cursor=0;volume=-1;query.text="";expanded=false
 if restore and not bookmark.is_empty():
  volume=bookmark.volume;query.text=bookmark.query;expanded=bookmark.expanded
 else:marks.erase(-1)
 query.placeholder_text=t("Search your library")
 query.add_theme_font_override("font",Paper.face(800))
 paper.add_theme_font_override("font",Paper.face(800))
 magnifier.accessibility_name=t("Search")
 wiki.caption(back_button,Book.words("Back"))
 move_to_front();show();refresh(true)
 if stage.visible and displayed==bookmark.get("model",""):stage.turntable.rotation.y=bookmark.angle
 bookmark.clear()

func article(slug:String):
 if not book.articles.has(slug):return
 var row:Dictionary=book.articles[slug]
 volume=GUIDES;cover=GUIDES;chapter=book.chapters.keys().find(row.source)
 query.text="";expanded=false;guide_source=slug
 cursor=book.chapters[row.source].find(row)
 refresh()

func dismiss(resume:=false):
 # Never keep live rows, pictures or models behind the journal. Only stable
 # IDs and positions can be carried into a newly compiled pilot catalogue.
 bookmark.clear()
 if resume:
  bookmark={"volume":volume,"query":query.text,"expanded":expanded}
  if stage.visible:
   bookmark.model=displayed;bookmark.angle=stage.turntable.rotation.y
 else:marks.erase(-1)
 stage.clear();end_search();hide();photos.clear();art=null
 book=Index.new();rows=[];query.text="";paper.text="";expanded=false;displayed=""
 results_for="";was_steering=false
 practice.text="";practice.tooltip_text="";practice.hide();set_process(false)
 for b in buttons:b.accessibility_name=""

func back():
 if keyboard.visible or query.has_focus():end_search();return
 if expanded:expanded=false;refresh();return
 if query.text!="":query.text="";search("");return
 if volume>=0:
  volume=-1;cursor=0;refresh();return
 wiki.close_library()

func start_search():
 if expanded:return
 stage.spin=0.;stage.held=false
 if ship.prompts.gamepad:
  keyboard.show_keys()
 else:query.grab_focus();query.select_all()

func end_search():
 keyboard.hide();backdrop.hide();query.release_focus()

func search(_value:String):
 if not visible:return
 marks.erase(-1)
 cursor=0;expanded=false;refresh(query.text.strip_edges()=="")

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
 end_search()
 if at_home():cover=posmod(cover+step,Index.VOLUMES.size());queue_redraw();return
 if rows.is_empty():return
 cursor=posmod(cursor+step,rows.size());expanded=false;refresh()

func section(step:int):
 end_search()
 if expanded:expand_photo();return
 if query.text.strip_edges()!="":
  if rows.size()>PAGE:
   cursor=posmod(cursor/PAGE+step,ceili(rows.size()/float(PAGE)))*PAGE
   refresh()
  return
 if volume==GUIDES:chapter=posmod(chapter+step,book.chapters.size())
 elif at_home():change(step);return
 else:
  volume=posmod(volume+step,Index.VOLUMES.size());cover=volume
 cursor=0;expanded=false;refresh(true)

func pick(i:int):
 if expanded or i<0 or i>=buttons.size():return
 end_search()
 if at_home():
  if i==GUIDES and not wiki.current().is_empty() and wiki.current()[0]!=guide_source:
   article(wiki.current()[0]);return
  cover=i;volume=i;cursor=0;refresh(true)
 else:
  var target:=cursor/PAGE*PAGE+i
  if target<rows.size():cursor=target;expanded=false;refresh()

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
 if issue!="":wiki.caption(practice,t(issue));return
 if ship.flight.avionics.navigate_to(site):
  wiki.caption(practice,t("Course set")+"   ·   "+str(Index.R.CONTACTS[site].name))
 else:wiki.caption(practice,t("Course unavailable"))

func train():
 if rows.is_empty() or not practice.is_visible_in_tree() or wiki.reader!=ship.profile or keyboard.visible:return
 if rows[cursor].lesson=="":
  if practice.visible:follow(rows[cursor])
  return
 var lesson:String=rows[cursor].lesson
 wiki.close_library();wiki.hide()
 ship.menu.begin_lesson(lesson)

func expand_photo():
 if not art or rows.is_empty():return
 end_search()
 expanded=not expanded;refresh()

func read_volume(i:int):
 if i==7:return book.chapters.values()[chapter]
 return book.shelves[i]

func update_hints():
 var keys=ship.prompts
 var pad:bool=keys.gamepad
 var confirm:String=keys.menu_key(true) if pad else "Enter"
 if practice.visible:
  # Reserve a key cap at the right without changing the semantic button label.
  var cap:Label=practice.get_node_or_null("Key")
  if not cap:
   cap=Label.new();cap.name="Key";practice.add_child(cap)
   cap.position=Vector2(527,3);cap.size=Vector2(79,40)
   cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;cap.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
   cap.mouse_filter=MOUSE_FILTER_IGNORE
   cap.add_theme_color_override("font_color",Paper.HEAD)
   cap.add_theme_font_size_override("font_size",16)
   for state in ["normal","hover","pressed","hover_pressed"]:
    practice.get_theme_stylebox(state).content_margin_right=96
  cap.add_theme_font_override("font",Paper.face());cap.text=confirm
 queue_redraw()

func refresh(restore:=false):
 var home:=at_home()
 var words:=query.text.strip_edges()
 var searching:=words!=""
 var scope:=-1 if searching else volume+chapter if volume==GUIDES else volume
 wiki.queue_redraw()
 # The projection is immutable during a visit. Scrolling a search should not
 # rescan the entire library or rebuild a model for an unchanged result.
 if not searching:rows=[] if home else read_volume(volume)
 elif words!=results_for:rows=search_entries(words)
 results_for=words
 if restore and marks.has(scope):
  var mark:Dictionary=marks[scope]
  var found:=rows.find_custom(func(entry):return entry.id==mark.id)
  cursor=found if found>=0 else mark.index
  if found<0:expanded=false
 cursor=clampi(cursor,0,maxi(0,rows.size()-1))
 var offset:=cursor/PAGE*PAGE
 var item:Dictionary={} if rows.is_empty() else rows[cursor]
 if item.is_empty():
  if not home:marks.erase(scope)
  expanded=false
 else:marks[scope]={"id":item.id,"index":cursor}
 var id:String=item.get("id","")
 if displayed!=id:
  displayed=id;art=null
  if item.is_empty():stage.clear()
  elif not stage.display(item,ship):art=plate(photo_for(item))
  set_process(stage.visible)
 if not art:expanded=false
 query.visible=not expanded;magnifier.visible=not expanded
 for j in 2:
  var key:="page" if searching else "chapter" if volume==GUIDES else "volume"
  chapters[j].visible=not home and not expanded and (not searching or rows.size()>PAGE)
  chapters[j].accessibility_name=t(("Previous " if j==0 else "Next ")+key)
  arrows[j].visible=rows.size()>1 and not expanded
  arrows[j].accessibility_name=t("Previous entry" if j==0 else "Next entry")
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=home or (not expanded and rows.size()>1 and i<PAGE and offset+i<rows.size())
  if not b.visible:continue
  b.position=Vector2(24+i%2*251+i%4/2*540,87+i/4*216) if home else Vector2(417+i*158,412)
  b.size=Vector2(238,201) if home else Vector2(149,88)
  b.accessibility_name=t(Index.VOLUMES[i]) if home else title(rows[offset+i])
 paper.visible=not item.is_empty() and not expanded
 practice.hide()
 if paper.visible:
  paper.text=description(item)
  var px:=20
  while px>14 and Paper.face(800).get_multiline_string_size(paper.text,0,618,px).y>208:px-=1
  paper.add_theme_font_size_override("font_size",px)
  if item.lesson!="":
   var coach=ship.training
   var label:="Simulator" if item.lesson in coach.SCHOOL or item.lesson in coach.DRILLS else "Live practice"
   wiki.caption(practice,t(label)+"    /    "+wiki.training_text(coach.LESSONS[item.lesson][0]))
   Paper.mark(practice,"play",TEAL,21,11)
   practice.show()
  else:
   var site:=Index.destination(ship,item)
   practice.set_meta("destination",site)
   if local_guide(item):
    wiki.caption(practice,t("Show on scanner"))
    Paper.mark(practice,"scan",TEAL,21,11)
    practice.show()
   elif site>=0 and Routes.route_issue(ship,site)=="":
    wiki.caption(practice,t("Track %s")%Index.R.CONTACTS[site].name)
    Paper.mark(practice,"pin",TEAL,21,11)
    practice.show()
 enlarge.visible=art!=null
 enlarge.accessibility_name=t("Back to article" if expanded else "View image")
 enlarge.position=LARGE.position if expanded else PHOTO.position
 enlarge.size=LARGE.size if expanded else PHOTO.size
 update_hints()

func _process(_delta:float):
 # MenuPad consumes the axis release when R3 hands the stick to its cursor.
 var steering:=Pointer.steering()
 if steering or ship.suspended_for_focus or keyboard.visible:stage.spin=0.
 if ship.suspended_for_focus or (was_steering and not steering):stage.held=false
 was_steering=steering

func handle(e:InputEvent)->bool:
 if e is InputEventKey and e.keycode==KEY_F11:return false
 var pointer:=e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag
 if keyboard.visible:
  if pointer:return wiki.outside_keys(e,backdrop,end_search)
  keyboard.handle(e)
  return true
 if e is InputEventMouseButton and e.pressed:
  if e.button_index==MOUSE_BUTTON_RIGHT:back();return true
  if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   if not expanded:change(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
   return true
 if pointer:return false
 if query.has_focus() and e is InputEventKey:
  # Keep printable bindings (including pause, Space and brackets) in the field.
  if e.unicode>=32:return false
  if e.is_action_pressed("ui_down") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept"):
   end_search();return true
  return false
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):back()
 elif query.has_focus() and e.is_action_pressed("ui_accept"):end_search()
 elif art and ((e is InputEventKey and e.pressed and e.keycode==KEY_SPACE and not e.echo) or (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y)):expand_photo()
 elif expanded:
  if e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):expand_photo()
 elif e is InputEventKey and e.pressed and e.keycode==KEY_F and e.ctrl_pressed:start_search()
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X:start_search()
 elif e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_X:
  if stage.visible:stage.spin=e.axis_value if absf(e.axis_value)>.16 and not Pointer.steering() else 0.
 elif e.is_action_pressed("previous_item"):section(-1)
 elif e.is_action_pressed("next_item"):section(1)
 elif e.is_action_pressed("ui_left",true):change(-1)
 elif e.is_action_pressed("ui_right",true):change(1)
 elif e.is_action_pressed("ui_up",true):change(-4) if at_home() else section(-1)
 elif e.is_action_pressed("ui_down",true):change(4) if at_home() else section(1)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):
  if at_home():pick(cover)
  elif practice.visible:train()
  elif art:expand_photo()
 return true

func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 Paper.print_at(self,at,value,width,px,tint,align)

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
 Paper.Icons.draw(self,Index.ICONS[i],pos,56,colour)

func draw_cover(i:int):
 var r:=buttons[i].get_rect()
 var colour:=Color(LABELS[i])
 var origin:=r.position
 var count:int=book.shelves[i].size()
 var selected:=cover==i
 Paper.card(self,r,Paper.CREAM,19)
 Paper.row(self,r,selected,false,false,19)
 var frame:=Rect2(origin+Vector2(9,9),Vector2(220,112))
 cover_picture(i,frame,colour)
 var pos:=origin+Vector2(43,116)
 draw_circle(pos,32,Book.PAPER)
 draw_circle(pos,28,colour)
 if i==7:book_mark(pos,.84,Book.PAPER)
 else:Paper.Icons.draw(self,Index.ICONS[i],pos,34,Paper.CREAM)
 Paper.pill(self,Rect2(origin+Vector2(172,14),Vector2(50,28)),colour,Paper.CREAM,1)
 center(origin+Vector2(197,34),"%02d"%(i+1),43,16,Paper.CREAM)
 text(origin+Vector2(83,149),t(Index.VOLUMES[i]),144,21,Paper.DARK)
 var count_text:=t("%d articles")%count if i==GUIDES else (t("%d recorded")%count if count else t("How to discover"))
 text(origin+Vector2(18,181),count_text,181,17,colour)
 if selected:Paper.Icons.draw(self,"next",origin+Vector2(210,175),22,Paper.HEAD)

func _draw():
 if not visible:return
 var prompts=ship.prompts
 var pad:bool=prompts.gamepad
 var search_key:String=prompts.button_name(JOY_BUTTON_X) if pad else "Ctrl F"
 var pointer_key:=""
 if pad and ship.preferences.values.get("Menu pointer","Auto")!="Focus":
  pointer_key=prompts.button_name(JOY_BUTTON_RIGHT_STICK)+"  "+Book.words("Pointer")
 var find_hint:=search_key+"  "+t("Search")
 if at_home():
  book_mark(Vector2(49,36),.85,Book.RUST)
  text(Vector2(87,45),t("Seeker’s library"),422,26,Paper.DARK)
  for i in buttons.size():draw_cover(i)
  Paper.lines(self,Rect2(24,524,492,57),t(Index.HINTS[cover]),18,Color(LABELS[cover]))
  var open_key:String=prompts.menu_key(true) if pad else "Enter"
  var hint:=open_key+"  "+Book.words("Choose")+"     "+find_hint
  if pointer_key!="":hint+="     "+pointer_key
  text(Vector2(564,558),hint,490,18,PEN,HORIZONTAL_ALIGNMENT_RIGHT)
  return
 var searching:=query.text.strip_edges()!=""
 var section_name:=t("Search results" if searching else book.chapters.keys()[chapter] if volume==GUIDES else Index.VOLUMES[volume])
 var tone:=Color(LABELS[rows[cursor].volume if not rows.is_empty() else cover])
 center(Vector2(195,45),section_name,244,21,tone)
 book_mark(Vector2(423,36),.64,Book.RUST)
 text(Vector2(446,44),t("Library"),106,19,Paper.DARK)
 if expanded:
  Paper.card(self,LARGE.grow(7),Paper.CREAM,14)
  image_in(art,LARGE)
  var back_key:String=prompts.menu_key(false) if pad else "Esc"
  text(Vector2(564,44),back_key+"  "+t("Back to article"),318,19,Paper.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
  center(Vector2(540,582),title(rows[cursor]),801,19,Paper.DARK)
  return
 var step:=t("Page" if searching else "Chapter" if volume==GUIDES else "Volume")
 var switch:String="↑ ↓" if not pad else prompts.glyph("category_pair" if wiki.menu.wiki_from=="root" else "tab_pair")
 var hints:=find_hint if searching and rows.size()<=PAGE else switch+"  "+step+"     "+find_hint
 center(Vector2(192,555),hints,336,17,PEN)
 if pointer_key!="":center(Vector2(192,577),pointer_key,336,15,PEN)
 if rows.is_empty():
  Paper.card(self,Rect2(90,165,207,207),Paper.LIGHTS[cover%4],103,false)
  Paper.Icons.draw(self,"search" if searching else Index.ICONS[volume],Vector2(193,268),106,tone)
  text(Vector2(420,239),t("No matches" if searching else "Your first entry"),615,28,Paper.DARK)
  Paper.lines(self,Rect2(420,265,600,130),t("Try a shorter word or clear the search." if searching else Index.HINTS[volume]),21,PEN)
  return
 var item:Dictionary=rows[cursor]
 Paper.card(self,Rect2(24,91,337,352),Paper.CREAM,22)
 var stamp:=t(Index.VOLUMES[item.volume] if searching else "3D view" if stage.visible else "Illustration")
 text(Vector2(41,119),stamp,284,17,tone)
 if stage.visible:
  Paper.card(self,PHOTO,Paper.FERN.lerp(tone,.06),17,false)
  dots(PHOTO.grow(-8),tone,19)
  for radius in [85,102]:
   draw_arc(PHOTO.get_center(),radius,-2.67,2.65,90,Color(tone,.24),1.2,true)
 elif art:
  image_in(art,Rect2(34,160,317,178))
 var inspect:String=prompts.glyph("turn")+"  "+t("Rotate") if pad else t("Drag to rotate")
 if art:inspect=(prompts.button_name(JOY_BUTTON_Y) if pad else "Space")+"  "+t("View image")
 if stage.visible or art:
  Paper.pill(self,Rect2(45,381,295,38),Paper.FERN)
  center(Vector2(192,406),inspect,277,17,TEAL)
 if rows.size()>1:center(Vector2(192,501),t("Entry %d / %d")%[cursor+1,rows.size()],206,18,PEN)
 var source:=source_label(item) if item.volume!=GUIDES or searching else t("Flight academy" if item.lesson in ship.training.SCHOOL else "Pilot guide")
 text(Vector2(420,111),source,617,17,tone)
 text(Vector2(420,153),title(item),617,27,Paper.DARK)
 draw_line(Vector2(420,166),Vector2(1038,166),RULE,1.5)
 for i in PAGE:
  if not buttons[i].visible:continue
  var idx:=cursor/PAGE*PAGE+i
  var b:Dictionary=rows[idx]
  var r:=buttons[i].get_rect()
  var ink:=Color(LABELS[b.volume])
  Paper.row(self,r,idx==cursor)
  Paper.Icons.draw(self,b.icon,r.position+Vector2(22,23),23,ink)
  text(r.position+Vector2(43,29),str(idx+1).pad_zeros(2),90,16,ink)
  Paper.lines(self,Rect2(r.position+Vector2(10,38),Vector2(130,44)),title(b),16,Paper.DARK,900)
