# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
## The notebook holds one spread open. Preview and confirmation replace only
## the right page, preserving the chosen assignment and its entry point.
const Entries=preload("journal_entries.gd")
const R=Entries.R
const TEAL=Color("187766")
const PLUM=Color("725282")
const LIGHT=Color("fffaf0")
const POOL=Color("dcebdd")
const PEN=Color("537068")
var pages:Array=[]
var index:=0
const Board=preload("drift_board.gd")
enum {ACTIVE,LATER,HISTORY}
var tab:=ACTIVE
var archive:bool:
 get:return tab==HISTORY
var bookmarks:=["","",""]
var mode:=""
var message:=""
var selected:=0
var actions:Array[Button]=[]
var live:Button
var later:Button
var past:Button
var prev:Button
var next:Button
const POSTCARDS={
 "orchard": "res://assets/academy/plates/orchard.jpg",
 "cabin": "res://assets/academy/plates/cabin.jpg",
 "rod": "res://assets/academy/plates/rod.jpg"}
var photo:Texture2D
var recording:=preload("return_flight_page.gd").new()
var letter=preload("journal_letter.gd").new()
var ship:
 get:return menu.ship

func _ready():
 live=control("",Rect2(115,33,178,57),section.bind(ACTIVE))
 later=control("",Rect2(298,33,178,57),section.bind(LATER))
 past=control("",Rect2(481,33,178,57),section.bind(HISTORY))
 var back:=control("‹   Back",Rect2(1008,32,148,51),menu.back)
 tint(back,COVER,LIGHT)
 prev=control("‹",Rect2(148,118,53,52),turn.bind(-1))
 next=control("›",Rect2(542,118,53,52),turn.bind(1))
 for b in [prev,next]:
  tint(b,POOL,INK)
  b.add_theme_font_size_override("font_size",34)
 for i in 3:actions.append(control("",Rect2(),trigger.bind(i)))
 recording.book=self;add_child(recording);recording.hide()
 letter.journal=self;add_child(letter);letter.hide()
 ship.prompts.device_changed.connect(letter.queue_redraw)

func control(label:String,rect:Rect2,handler:Callable)->Button:
 var b:=Button.new()
 add_child(b)
 b.position=rect.position;b.size=rect.size;b.text=label
 b.focus_mode=FOCUS_NONE;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.add_theme_font_override("font",heavy);b.add_theme_font_size_override("font_size",20)
 b.pressed.connect(handler)
 return b

func tint(b:Button,fill:Color,ink:Color,chosen:=false):
 for state in ["normal","hover","pressed"]:
  var edge:=HONEY if chosen or state!="normal" else fill.darkened(.13)
  var form:=Deck.frame(fill.lightened(.06) if state=="hover" else fill,edge,6,2,13,3 if chosen else 1)
  if b in [live,later,past]:form.corner_radius_bottom_left=2;form.corner_radius_bottom_right=2
  b.add_theme_stylebox_override(state,form)
 for name in ["font_color","font_hover_color","font_pressed_color"]:b.add_theme_color_override(name,ink)

func open():
 recording.stop();letter.hide()
 bookmarks=[ship.store.tracked_job,"",""]
 mode="";show();section(ACTIVE,false)

func select_job(key:String):
 for i in pages.size():
  if pages[i].key==key:index=i;present();return

func cycle(step:int):
 section(posmod(tab+step,3))

func section(which:int,remember:=true):
 if remember and not pages.is_empty():bookmarks[tab]=pages[index].key
 mode="";tab=which;index=0;message=""
 match tab:
  ACTIVE:pages=Entries.active(ship)
  LATER:pages=Entries.later(ship)
  HISTORY:pages=Entries.history(ship)
 var story=ship.training.trip.story
 if story.tab()==tab:pages.append({"key":story.KEY,"recording":true,"art":"receiver"})
 var found:=pages.find_custom(func(row):return row.key==bookmarks[tab])
 if found<0 and tab==ACTIVE:found=pages.find_custom(func(row):return row.key==ship.store.tracked_job)
 index=maxi(0,found)
 for i in 3:
  var b:Button=[live,later,past][i]
  b.text=["Active","For later","History"][i]
  if i==tab:b.text+="   ·   %d"%pages.size()
  tint(b,PLUM if i==tab else Color("39544f"),PAPER)
 present()

func turn(delta:int):
 if mode!="" or pages.size()<2:return
 index=posmod(index+delta,pages.size());message="";present()

func present(focus:=0):
 for b in actions:b.hide()
 prev.visible=pages.size()>1 and mode=="";next.visible=prev.visible
 var labels:=[]
 var echo:bool=not pages.is_empty() and pages[index].has("recording")
 if not echo and recording.visible:recording.stop()
 photo=null
 if not pages.is_empty():
  var row:Dictionary=pages[index]
  if not row.has("plan") and POSTCARDS.has(row.art):photo=load(POSTCARDS[row.art])
  if echo:labels=recording.present()
  elif mode=="replay":labels=["Back","Start replay"]
  elif mode=="leave":labels=["Keep job","Abandon"]
  elif mode=="route":
   labels=["Back"] if Entries.route_problem(ship,row)!="" else ["Plot course","Back"]
  elif tab==LATER:
   labels=["Resume" if row.has("resume") else "Accept"]
   if message=="" and row.has("plan"):message=Board.signal_blocked(ship,row.plan)
  elif archive and row.get("repeatable",false):
   if row.has("letter"):labels.append("Read letters")
   labels.append("Open replay" if row.replaying else "Replay")
  elif not archive:
   labels.append("Untrack" if ship.store.tracked_job==row.key else "Track")
   if row.has("letter") and ship.passage_site()==row.goal:labels.append("Open letter")
   elif row.goal>=0:labels.append("Route")
   if row.drop!="" and not (ship.crew.bridge.guest or ship.flight.remote_helm or ship.eva.active or ship.fighter.active):labels.append("Abandon")
 var widths:Array=recording.action_widths(labels) if echo else []
 var x:=688.
 for i in labels.size():
  var b:=actions[i]
  var width:float=widths[i] if echo else 450./labels.size()
  var font:Font=recording.bold if echo else heavy
  b.add_theme_font_override("font",font)
  var px:=mini(20,floori(20.*(width-28.)/font.get_string_size(labels[i],0,-1,20).x)) if echo else 20
  b.add_theme_font_size_override("font_size",px)
  b.text=labels[i];b.position=Vector2(x,540);b.size=Vector2(width-9,57)
  x+=width
  # A second click on the original Abandon/Route button must never confirm.
  if mode!="":b.position.y-=76
  b.show()
 highlight(focus)

func highlight(slot:int):
 var count:=actions.filter(func(b):return b.visible).size()
 selected=posmod(slot,count) if count>0 else 0
 for i in count:
  var b:=actions[i]
  var danger:=b.text=="Abandon"
  if selected==i:tint(b,RUST if danger else TEAL,LIGHT,true)
  else:tint(b,Color("f5dec9") if danger else POOL,RUST if danger else INK)
 queue_redraw()

func trigger(slot:int):
 if slot>=actions.size() or not actions[slot].visible or pages.is_empty():return
 var row:Dictionary=pages[index]
 var key:String=row.key
 message=""
 if row.has("recording"):recording.act(slot);return
 match actions[slot].text:
  "Accept","Resume":
   message=Entries.resume(ship,key) if row.has("resume") else Board.take_signal(ship,row.plan)
   if message=="":
    if ship.computer.visible and ship.computer.page==ship.computer.SIGNALS:ship.computer.refresh()
    section(ACTIVE);select_job(key)
    message=ship.beacons.text("Next step pinned") if ship.store.tracked_job==key else "Accepted  ·  Choose Track to pin a step"
   queue_redraw()
  "Track","Untrack":
   var track:bool=ship.store.tracked_job!=key
   message=Entries.pin(ship,key if track else "")
   if message=="":message="Next step pinned" if track else "Tracker hidden"
   present()
  "Read letters":
   highlight(slot);message=letter.read_history(row);queue_redraw()
  "Replay":mode="replay";present()
  "Open replay":section(ACTIVE);select_job(key)
  "Start replay":
   message=Entries.replay(ship,key)
   if message=="":section(ACTIVE);select_job(key)
   else:mode="";present()
  "Open letter":
   highlight(slot)
   message=letter.open_letter(row)
   queue_redraw()
  "Route":mode="route";present()
  "Plot course":
   message=Entries.plot(ship,row)
   if message=="":message="Course set  ·  "+Entries.place(row.goal);mode=""
   present()
  "Keep job","Back":dismiss()
  "Abandon":
   if mode!="leave":mode="leave";present();return
   var error:=Entries.release(ship,key,row.drop)
   mode=""
   if error=="":
    section(ACTIVE)
    message="Saved for later" if row.drop in ["lark","cat","letter","biology","survey"] or (row.drop=="orbital" and row.plan.slot<0) else "Assignment released"
   else:message=error;present()
   queue_redraw()

func dismiss()->bool:
 if recording.visible and recording.back():return true
 if letter.visible:letter.hide();return true
 if mode=="":return false
 var focus:=selected if mode=="replay" else 1 if mode=="route" else 2
 mode="";message="";present(focus)
 return true

func handle(e:InputEvent)->bool:
 if e is InputEventMouseButton:
  if not e.pressed or e.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return false
  turn(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):trigger(selected)
 elif e.is_action_pressed("ui_left",true) or e.is_action_pressed("ui_right",true):
  var step:=-1 if e.is_action_pressed("ui_left",true) else 1
  if mode!="":highlight(selected+step)
  else:turn(step)
 elif e.is_action_pressed("ui_down",true) or e.is_action_pressed("ui_up",true):
  highlight(selected+(-1 if e.is_action_pressed("ui_up",true) else 1))
 else:return false
 return true

func paragraph(at:Vector2,caption:String,width:float,height:float,px:=20,ink:=INK):
 var font:=ThemeDB.fallback_font
 while px>14 and font.get_multiline_string_size(caption,0,width,px).y>height:px-=1
 draw_multiline_string(font,at+Vector2(0,font.get_ascent(px)),caption,0,width,px,-1,ink)

func _draw():
 if not visible or not menu or menu.page!="journal":return
 draw_binding()
 var label:="Journal"
 if pages.size()>1:label+="    %d / %d"%[index+1,pages.size()]
 text(Vector2(207,155),label,25,PLUM,329,HORIZONTAL_ALIGNMENT_CENTER)
 if pages.is_empty():
  empty_spread()
 elif not pages[index].has("recording"):
  var row:Dictionary=pages[index]
  left_page(row)
  match mode:
   "replay":replay_page(row)
   "route":route_page(row)
   "leave":leave_page(row)
   _:checklist(row)
 var keys=ship.prompts
 var pad:bool=keys.gamepad
 var x:=keycap(self,Vector2(106,683),keys.menu_key(false) if pad else "Esc","Back",pad)
 if mode=="":
  x=keycap(self,Vector2(x,683),keys.glyph("category_pair"),"Sections",false)
  if pages.size()>1:x=keycap(self,Vector2(x,683),"← →","Jobs",false)
 if actions[0].visible:
  if actions[1].visible:x=keycap(self,Vector2(x,683),"↑ ↓","Actions",false)
  keycap(self,Vector2(x,683),keys.menu_key(true) if pad else "Enter","Choose",pad)

func empty_spread():
 Icons.draw(self,"assigned",Vector2(369,314),111,PLUM)
 text(Vector2(144,429),"Nothing saved yet" if tab==LATER else "No records yet" if archive else "No active jobs",30,INK,450,HORIZONTAL_ALIGNMENT_CENTER)
 text(Vector2(697,168),"For later" if tab==LATER else "Delivery records" if archive else "Finding work",30,INK,423)
 var tips:=["Dock at an inhabited port.","Open Services → Mission board.","Choose an offer and accept it.","Come back here to track it."]
 if tab==LATER:
  tips=["Resume a story you put aside.","Decoded calls also wait here.","Select one when you are ready."]
 elif archive:
  tips=["Finish a job and hand it over.","The port pays you on delivery.","Saved receipts will appear here."]
 for i in tips.size():
  draw_circle(Vector2(712,233+i*71),18,TEAL)
  text(Vector2(697,240+i*71),str(i+1),18,PAPER,30,HORIZONTAL_ALIGNMENT_CENTER)
  text(Vector2(746,241+i*71),tips[i],20,INK,385)
 if message!="":text(Vector2(696,552),message,20,TEAL,437)

func left_page(row:Dictionary):
 text(Vector2(148,219),row.title,31,INK,449)
 draw_set_transform(Vector2(151,252),-.035)
 box(Rect2(0,5,441,226),Color("cdb999"),5)
 box(Rect2(0,0,441,226),LIGHT,5)
 if photo:
  var src:=photo.get_size()
  var ht:=minf(src.y*.74,src.x*206./421.)
  var clip:=Vector2(ht*421./206.,ht)
  draw_texture_rect_region(photo,Rect2(10,10,421,206),Rect2((src-clip)/2,clip))
 elif row.art in ["orchard_fish","reedhare"]:
  var sketch:=preload("training_art.gd").new()
  sketch.board=self
  if row.art=="orchard_fish":
   sketch.fade(Rect2(10,10,421,206),Color("d6efe5"),Color("a6d4e2"))
   sketch.sample("glassfin",Vector2(125,99),196)
   sketch.sample("loach",Vector2(310,123),178)
  else:
   sketch.fade(Rect2(10,10,421,206),Color("e8ebcb"),Color("c4dfca"))
   var portraits=preload("res://assets/fabricator/field_wildlife.res")
   draw_texture_rect_region(portraits,Rect2(118,11,204,204),portraits.get_meta("plates")["reedhare"])
 elif row.has("letter"):postcard(row)
 elif row.has("plan"):schematic(row)
 elif row.key.begins_with("chart/"):survey_map(int(row.key.trim_prefix("chart/")))
 else:route_ticket(row)
 draw_set_transform(Vector2(308,236),.035)
 draw_rect(Rect2(0,0,120,27),Color("d4bb7ebd"))
 draw_set_transform(Vector2.ZERO)
 var tracked:bool=not archive and row.key==ship.store.tracked_job
 var badge:="FOR LATER" if row.has("resume") else "SAVED CALL" if tab==LATER else "TRACKING" if tracked else "LOGGED" if archive else "NEXT STEP"
 if row.get("replay",false):badge="REPLAY  ·  "+badge
 Icons.draw(self,"pin" if not archive else "assigned",Vector2(163,508),26,PLUM)
 text(Vector2(187,515),badge,17,PLUM,330)
 paragraph(Vector2(152,531),row.tip,440,72,21)

func survey_map(id:int):
 var flight=ship.flight
 var survey=flight.avionics.world.survey
 var mask:int=survey.mask if survey.active==id else survey.reports.get(str(id),survey.deferred.get(str(id),0))
 box(Rect2(10,10,421,206),Color("143b40"),4)
 survey.draw_grid(self,Rect2(230,23,180,180),id,flight.location,-flight.attitude.z)
 text(Vector2(33,63),Entries.place(id),19,PAPER,183)
 text(Vector2(33,100),"SCAN COVERAGE",15,Color("94e6da"),181)
 text(Vector2(33,151),"%d / %d"%[survey.surveyed(mask),survey.REQUIRED],36,PAPER,181)

func postcard(row:Dictionary):
 # A stamped card uses the real sender and only the current leg.
 box(Rect2(10,10,421,206),Color("fff0cc"),4)
 letter.postmark(self,Rect2(10,10,421,206),Vector2(371,69),row.sender)
 text(Vector2(36,61),"PORT STORIES",18,RUST,280)
 text(Vector2(36,97),row.sender,28,INK,280)
 draw_dashed_line(Vector2(34,119),Vector2(404,119),Color("cab695"),1.8,5.)
 for i in 2:
  var x:=34.+i*196
  text(Vector2(x,149),"FROM" if i==0 else "TO",15,PEN,175)
  text(Vector2(x,180),row.origin if i==0 else row.endpoint,19,INK,174)
 Icons.draw(self,"next",Vector2(208,163),21,TEAL)

func route_ticket(row:Dictionary):
 # Do not substitute a stock photo of another port or a made-up shipping lane.
 var palette:=Color("143b40")
 box(Rect2(10,10,421,206),palette,4)
 var origin:String=row.get("origin","")
 var endpoint:String=row.get("endpoint",Entries.place(row.goal))
 var glyph:String={"boarding":"user","yard":"cargo","receiver":"radio"}.get(row.art,"ship")
 if origin!="" and endpoint!="":
  draw_dashed_line(Vector2(99,95),Vector2(342,95),Color("94e6da"),2.5,7.)
  for i in 2:
   var x:=107+226*i
   draw_circle(Vector2(x,95),33,Color("a8dfce"))
   Icons.draw(self,"station" if i==0 else "pin",Vector2(x,95),36,palette)
   text(Vector2(x-90,167),origin if i==0 else endpoint,18,PAPER,180,HORIZONTAL_ALIGNMENT_CENTER)
  draw_circle(Vector2(220,95),24,Color("ffcf63"))
  Icons.draw(self,glyph,Vector2(220,95),30,palette)
 else:
  Icons.draw(self,glyph,Vector2(219,88),83,Color("94e6da"))
  text(Vector2(25,175),endpoint if endpoint!="" else row.steps[-1][0],22,PAPER,390,HORIZONTAL_ALIGNMENT_CENTER)

func schematic(row:Dictionary):
 # A diagram of the generated job, using real room cells and ore positions.
 var job:Dictionary=row.plan
 var layout:Dictionary=R.CONTACTS[job.target].plan
 box(Rect2(10,10,421,206),Color("143b40"),3)
 for x in range(18,431,20):draw_line(Vector2(x,10),Vector2(x,216),Color("9aded116"))
 for y in range(17,216,20):draw_line(Vector2(10,y),Vector2(431,y),Color("9aded116"))
 text(Vector2(29,47),Entries.place(job.target),19,Color("94e6da"),377)
 if job.family=="assay":
  for rock in layout.rocks:
   var p:=Vector2(219,132)+Vector2(rock.at.x,rock.at.z)*Vector2(1.85,.76)
   var i:int=job.steps.find_custom(func(item):return item.rock==rock.key)
   draw_circle(p,5 if i<0 else 9,mark_color(row,i))
 else:
  var span:float=398./layout.decks
  for cell:Vector3i in layout.rooms:
   var p:=Vector2(21+(cell.y+.5)*span+cell.z*17,118+cell.x*18)
   var i:int=job.steps.find_custom(func(item):return item.cell==cell)
   box(Rect2(p-Vector2(8,8),Vector2(16,16)),mark_color(row,i),3)
  for i in layout.decks:
   text(Vector2(21+span*i,198),"D%02d"%(i+1),15,Color("9ad6c9"),span,HORIZONTAL_ALIGNMENT_CENTER)

func mark_color(row:Dictionary,i:int)->Color:
 if i<0:return Color("47767a")
 return Color("7ae2b3") if archive or row.steps[i+1][1] else Color("ffcf63")

func checklist(row:Dictionary):
 text(Vector2(693,166),"Record" if archive else "Objectives",30,INK,263)
 if row.pay>0:
  box(Rect2(958,126,169,52),Color("ffe1a1"),23)
  Icons.draw(self,"cup",Vector2(983,152),26,Color("9a5a1e"))
  text(Vector2(1003,160),("+" if archive else "")+str(row.pay)+" cr",22,Color("744019"),111,HORIZONTAL_ALIGNMENT_CENTER)
 var count:int=row.steps.size()
 var dy:=minf(74,255./count)
 var upcoming:=true
 for i in count:
  var at:=Vector2(713,229+dy*i)
  var step:Array=row.steps[i]
  var current:bool=upcoming and not step[1] and not archive
  if current:upcoming=false
  if i+1<count:draw_dashed_line(at,at+Vector2(0,dy),Color("a4b499"),2.,5.)
  draw_circle(at,17,TEAL if step[1] else HONEY if current else Color("dbd4be"))
  if step[1]:draw_polyline(PackedVector2Array([at+Vector2(-8,0),at+Vector2(-2,6),at+Vector2(8,-6)]),PAPER,3.,true)
  else:text(at+Vector2(-15,7),str(i+1),18,INK,30,HORIZONTAL_ALIGNMENT_CENTER)
  text(at+Vector2(32,7),step[0],20 if current else 19,INK if current else PEN,390)
 if message!="":paragraph(Vector2(694,466),message,425,64,19,PLUM)
 elif row.locked!="":paragraph(Vector2(694,466),row.locked,425,64,18,PEN)
 elif archive and row.pay>0:text(Vector2(695,548),"Payment received",23,TEAL,407)

func replay_page(row:Dictionary):
 var w=ship.flight.avionics.world
 text(Vector2(695,163),"Replay story?",30,INK,425)
 var intro:String
 match row.key:
  Entries.Replay.LARK:intro=w.Rescue.JOURNAL.answered
  Entries.Replay.CAT:intro="Inspect the sealed freight case. Approach within 50 m and match its speed to check for life signs."
  Entries.Through.CASE:intro="Meet Sella again at Pier 03 on Echo Orchard. Help her and the saplings get to Glass Atoll."
  _:intro=Entries.Post.story(w.record.post,row.letter)[3]
 paragraph(Vector2(695,193),intro,425,143,21)
 text(Vector2(696,375),"+%d credits on success"%Entries.Replay.fee(row.key),23,TEAL,425)
 paragraph(Vector2(696,399),"Your original ending stays in History.",425,53,19,PEN)

func leave_page(row:Dictionary):
 text(Vector2(695,171),"Abandon job?",32,RUST,430)
 var warning:String={"lark":"Keep the capsule coordinates in For later. You can return for the crew.",
  "cat":"Keep the case coordinates in For later. You can return to rescue the cat.",
  "orbital":"The station gets its reserved payment back. You receive no credits.",
  "replay":"Only this replay will end. Your first ending stays in History. No credits will be paid.",
  "letter":"Your choice and postcard stay with the letter. Resume from this step in For later.",
  "biology":"You keep your catch, scans and recorded observations. You can take this request again at Lantern Biostation.",
  "survey":"Your readings stay with the chart. Resume in For later or at the survey desk.",
  "cargo":"Dispatch can offer the pallet to another captain. No cargo has been loaded."}[row.drop]
 if row.drop=="orbital" and row.plan.slot<0:warning="The decoded call returns to For later. The station gets its payment back."
 paragraph(Vector2(696,238),warning,412,190,24)
 if ship.store.tracked_job==row.key:text(Vector2(695,575),"This also removes the tracker.",19,PEN,425)

func route_page(row:Dictionary):
 var a=ship.flight.avionics
 var end:int=R.CONTACTS[row.goal].sector
 text(Vector2(691,166),"Route preview",30,INK,426)
 var legs:Array=R.passage(a.sector,end) if end!=a.sector else []
 var line:="%.1f km  ·  Same region"%(a.range_to(row.goal)/1000.) if end==a.sector else "%d jumps  ·  %s"%[legs.size(),R.NAMES[end]]
 draw_dashed_line(Vector2(715,235),Vector2(715,361),TEAL,3.,7.)
 for i in 2:
  var y:=235+126*i
  draw_circle(Vector2(715,y),19,TEAL)
  Icons.draw(self,"ship" if i==0 else "pin",Vector2(715,y),24,PAPER)
  text(Vector2(750,y+7),R.NAMES[a.sector] if i==0 else Entries.place(row.goal),23,INK,369)
 text(Vector2(750,301),line,18,PLUM,370)
 if row.goal in R.BERTH_CONTACT:
  var cost:=preload("passage_pilot.gd").cost_line(ship.flight,row.goal)
  var lang=preload("game_language.gd")
  draw_string(lang.font_for(lang.current()),Vector2(750,406),cost,HORIZONTAL_ALIGNMENT_LEFT,370,18,PLUM)
 var issue:=Entries.route_problem(ship,row)
 var note:="Plotting replaces the current course. Use the helm to engage the autopilot."
 paragraph(Vector2(695,542),message if message!="" else issue if issue!="" else note,425,66,18,PEN)
