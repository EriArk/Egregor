# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
## The notebook holds one spread open. Preview and confirmation replace only
## the right page, preserving the chosen assignment and its entry point.
const Notes=preload("captain_notes/words.gd")
const Entries=preload("journal_entries.gd")
const ChartPay=Entries.SurveyDesk.Terms
const Voyage=preload("voyage_journal.gd")
const Grass=Voyage.Grass
const Dinner=Entries.Dinner
const Cutter=Entries.Cutter
const Wharf=Entries.Wharf
const MarketLead=Entries.MarketLead

# All the captain's paper leads share one page, route and focus contract.
# Keep the handler off the saved row. Evidence and checks belong to the chapter.
static func _lead(row: Dictionary) -> Variant:
 if row.has("bazaar_stamp"):return MarketLead
 if row.has("siskin"):return Cutter
 if row.has("workshop"):return Wharf
 return null
const Academy=preload("journal_academy.gd")
const Album=preload("frontier_album.gd")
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
var offsets:=[0,0,0]
var reader:=""
var _selected_actions:=["","",""]
var mode:=""
var grass_from_receipt:=false
var message:=""
var selected:=0
var actions:Array[Button]=[]
var action_keys:Array=[]
var live:Button
var later:Button
var past:Button
var back:Button
var prev:Button
var next:Button
const POSTCARDS={
 "threshold": "res://assets/academy/plates/threshold.jpg",
 "orchard": "res://assets/academy/plates/orchard.jpg",
 "cabin": "res://assets/academy/plates/cabin.jpg",
 "docking": "res://assets/academy/plates/docking.jpg",
 "scanner": "res://assets/academy/plates/scanner.jpg",
 "materials": "res://assets/academy/plates/materials.jpg",
 "yard": "res://assets/academy/plates/yard.jpg",
 "rod": "res://assets/academy/plates/rod.jpg"}
var photo:Texture2D
var academy:=Academy.new()
var recording:=preload("return_flight_page.gd").new()
var take:=Album.Player.new()
var letter=preload("journal_letter.gd").new()
var ship:
 get:return menu.ship

func _ready():
 live=section_button(ACTIVE)
 later=section_button(LATER)
 past=section_button(HISTORY)
 back=control("Back",Rect2(),menu.back)
 Paper.return_button(back,1156.,57.,words("Back"))
 prev=control("‹",Rect2(148,118,53,52),turn.bind(-1))
 next=control("›",Rect2(542,118,53,52),turn.bind(1))
 for b in [prev,next]:
  tint(b,POOL,INK)
  b.add_theme_font_size_override("font_size",34)
 for i in 3:actions.append(control("",Rect2(),trigger.bind(i)))
 recording.book=self;add_child(recording);recording.hide()
 add_child(take)
 letter.journal=self;add_child(letter);letter.hide()
 ship.prompts.device_changed.connect(letter.queue_redraw)

func section_button(which:int)->Button:
 var area:=Paper.tab_area(Vector2(115,34),544.,3,which)
 var b:=control("",area,section.bind(which))
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 return b

func refresh_tabs():
 var font:=Paper.face()
 for i in 3:
  var b:Button=[live,later,past][i]
  Paper.tab_button(b,i==tab)
  b.add_theme_font_override("font",font)
  var label:=t(["Active","For later","History"][i])
  if i==tab:label+="  ·  %d"%pages.size()
  var room:=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x
  var px:=19
  while px>14 and font.get_string_size(label,0,-1,px).x>room:px-=1
  b.add_theme_font_size_override("font_size",px)
  b.text=label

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
  var edge:=HONEY if chosen else TEAL if state!="normal" else fill.darkened(.13)
  var form:=Deck.frame(fill.lightened(.06) if state=="hover" else fill,edge,6,2,13,3 if chosen else 1)
  b.add_theme_stylebox_override(state,form)
 for name in ["font_color","font_hover_color","font_pressed_color"]:b.add_theme_color_override(name,ink)

func t(label:String)->String:
 return preload("frontier_log.gd").t(ship.training.trip.text(label))

func open():
 recording.stop();letter.hide()
 heavy.base_font=ship.training.trip.font()
 Paper.return_button(back,1156.,57.,words("Back"))
 if reader!=ship.profile or ship.profile=="":
  reader=ship.profile;tab=ACTIVE
  offsets=[0,0,0];_selected_actions=["","",""]
  bookmarks=[ship.store.tracked_job,"",""]
  if bookmarks[ACTIVE]=="":
   bookmarks[ACTIVE]=Voyage.KEY if Voyage.section(self)==ACTIVE else Voyage.PAYDAY
 mode="";show();section(tab,false)

func bookmark_actions()->Array:
 # The voyage and recording supply their own untranslated command IDs.
 # Never carry a confirmation or a playback control into a new visit.
 if mode!="":return []
 var row:Dictionary=pages[index]
 if row.has("recording"):return recording.keys if recording.view=="summary" else []
 if row.has("voyage"):return row.voyage
 return action_keys

func remember():
 if reader=="" or reader!=ship.profile or index<0 or index>=pages.size():return
 bookmarks[tab]=pages[index].key
 offsets[tab]=index
 _selected_actions[tab]=""
 var keys:=bookmark_actions()
 if selected<keys.size() and keys[selected]!="Abandon":_selected_actions[tab]=keys[selected]

func close():
 if not visible:return
 remember()
 recording.stop();take.stop();letter.hide()
 grass_from_receipt=false
 mode="";message="";hide();pages.clear();action_keys=[]

func select_job(key:String):
 for i in pages.size():
  if pages[i].key==key:index=i;present();return

func cycle(step:int):
 section(posmod(tab+step,3))

func section(which:int,save_place:=true):
 if save_place:remember()
 grass_from_receipt=false
 mode="";tab=which;index=0;message=""
 match tab:
  ACTIVE:pages=Entries.active(ship,true,true)
  LATER:pages=Entries.later(ship)
  HISTORY:pages=Entries.history(ship,true)
 var story=ship.training.trip.story
 if story.tab()==tab:pages.append({"key":story.KEY,"recording":true,"art":"receiver"})
 Voyage.append_pages(self)
 academy.append_pages(self)
 if ship.get(&"study"):ship.study.append_pages(self)
 var found:=pages.find_custom(func(row):return row.key==bookmarks[tab])
 if found<0 and tab==ACTIVE and bookmarks[tab]=="":
  found=pages.find_custom(func(row):return row.key==ship.store.tracked_job)
 index=found if found>=0 else clampi(offsets[tab],0,maxi(0,pages.size()-1))
 present()
 if not pages.is_empty() and pages[index].key==bookmarks[tab] and _selected_actions[tab]!="":
  var slot:=bookmark_actions().find(_selected_actions[tab])
  if slot>0:highlight(slot)

func turn(delta:int):
 if mode!="" or pages.size()<2:return
 index=posmod(index+delta,pages.size());message="";present()

func action_widths(labels:Array,font:Font)->Array[float]:
 # Allow longer translated labels to borrow room from short actions.
 var widths:Array[float]=[]
 var total:=0.
 for label in labels:
  var needed:=font.get_string_size(label,0,-1,20).x+29.
  widths.append(needed);total+=needed
 for i in widths.size():
  if total>450.:widths[i]=29.+(widths[i]-29.)*(450.-29.*widths.size())/(total-29.*widths.size())
  else:widths[i]+=(450.-total)/widths.size()
 return widths

func present(focus:=0):
 # Only the page on screen needs its translated steps and action labels.
 # A changed profile or a job completed while paused may retire a card.
 while not pages.is_empty() and pages[index].has("field_card"):
  var card:Dictionary=ship.store.frontier.lookup(ship,pages[index].key,archive)
  if not card.is_empty():
   pages[index]=card
   break
  pages.remove_at(index)
  index=maxi(0,mini(index,pages.size()-1))
 refresh_tabs()
 for b in actions:b.hide()
 prev.visible=pages.size()>1 and mode=="";next.visible=prev.visible
 var labels:=[]
 var echo:bool=not pages.is_empty() and pages[index].has("recording")
 var starter:bool=not pages.is_empty() and pages[index].has("voyage")
 var grass:bool=not pages.is_empty() and pages[index].has("grass")
 var dinner:bool=not pages.is_empty() and pages[index].has("dinner")
 var lead:Variant=null if pages.is_empty() else _lead(pages[index])
 if not grass:grass_from_receipt=false
 var course:bool=not pages.is_empty() and pages[index].has("academy")
 var souvenir:bool=archive and not pages.is_empty() and pages[index].has("album")
 if take.biome!="" and (not souvenir or pages[index].album!=take.biome):take.stop()
 if not echo and recording.visible:recording.stop()
 photo=null
 if pages.is_empty():
  if tab==ACTIVE and Voyage.section(self)==LATER:labels=[t("First voyage")]
 else:
  var row:Dictionary=pages[index]
  if dinner:
   if not Dinner.current(ship,row):section(tab,false);return
   Dinner.present(self,row)
  if lead:
   if not lead.current(ship,row):section(tab,false);return
   row.pin=ship.store.tracked_job;row.guide=ship.training.voyage
  if (starter or row.art in ["orchard","cabin","rod"]) and not row.has("plan") and POSTCARDS.has(row.art):photo=load(POSTCARDS[row.art])
  if course and (row.serial.is_empty() or row.story.act not in ["flight","handover","issued"]):
   photo=load(POSTCARDS.threshold)
  if echo:labels=recording.present()
  elif starter:labels=Voyage.labels(self,row)
  elif course:labels=academy.actions(self,row)
  elif souvenir:labels=["Listen" if take.biome=="" else "Stop","Mark in atlas"]
  elif mode=="replay":labels=["Back","Start replay"]
  elif mode=="leave":labels=["Keep job","Abandon"]
  elif mode=="route":
   labels=["Back"] if Entries.route_problem(ship,row)!="" else ["Plot course","Back"]
  elif grass:labels=Grass.actions(self,row)
  elif tab==LATER:
   labels=["Resume" if row.has("resume") else "Accept"]
   if row.get("drop")=="survey_release" and Entries.SurveyDesk.owner(ship) and not ship.eva.active and not ship.fighter.active:
    labels.append("Abandon")
   if message=="" and row.has("plan"):message=Board.signal_blocked(ship,row.plan)
  elif row.has("waybill"):
   if not archive:
    labels.append("Untrack" if ship.store.tracked_job==row.key else "Track")
    labels.append("Mark in atlas")
  elif row.has("frontier"):
   var book=ship.store.frontier
   if not archive:labels.append("Untrack" if ship.store.tracked_job==row.key else "Track")
   if row.has("project") or row.has("aquifer") or row.has("passenger") or row.has("mooring") or row.has("water") or row.has("tidal") or row.has("supper") or row.has("shift") or row.has("skyport") or row.has("terminal"):
    labels.append("Mark in atlas")
   elif book.order==row.frontier:
    if not book.towing and book.port(ship):labels.append("Collect the launch")
    elif book.towing:labels.append("Mark in atlas")
    elif ship.flight.expedition.away():labels.append("Return to network")
    elif message=="":message=book.t("Dock at a station first")
    if not book.towing or book.port(ship):labels.append("Release launch")
   else:
    labels.append("Mark in atlas")
    if book.prospect==row.frontier:labels.append("Decline survey")
  elif archive and row.get("repeatable",false):
   if row.has("letter"):labels.append("Read letters")
   labels.append("Open replay" if row.replaying else "Replay")
  elif not archive:
   labels.append("Untrack" if ship.store.tracked_job==row.key else "Track")
   if row.has("letter") and ship.passage_site()==row.goal:labels.append("Open letter")
   elif row.goal>=0:labels.append("Route")
   if row.drop!="" and not (ship.crew.bridge.guest or ship.flight.remote_helm or ship.eva.active or ship.fighter.active):labels.append("Abandon")
 # Keep semantic actions independent of the current language.
 action_keys=[] if echo or starter or pages.is_empty() else labels.duplicate()
 if course:labels=action_keys.map(func(key):return academy.label(key,pages[index]))
 elif grass or dinner or lead:labels=action_keys.map(Grass.label)
 elif not action_keys.is_empty():
  labels=action_keys.map(func(key):return Notes.leave_label(pages[index],key,t(key)) if mode=="leave" or pages[index].get("drop","")!="cargo" else t(key))
 if souvenir:labels[0]=Album.t(action_keys[0])
 if action_keys.has("Abandon") and pages[index].get("drop")=="survey_release":
  labels[action_keys.find("Abandon")]=ChartPay.t("Decline job")
 var fitted:bool=echo or starter or grass or lead!=null or labels!=action_keys
 var font:Font=recording.bold if echo else heavy
 # Give the main action a row of its own. Keep the same controller order.
 var two_rows:=starter and labels.size()==3
 var widths:Array=action_widths(labels.slice(1) if two_rows else labels,font) if fitted else []
 if two_rows:widths.push_front(450.)
 var x:=688.
 for i in labels.size():
  var b:=actions[i]
  var width:float=widths[i] if fitted else 450./labels.size()
  b.add_theme_font_override("font",font)
  var px:=mini(20,floori(20.*(width-28.)/font.get_string_size(labels[i],0,-1,20).x)) if fitted else 20
  b.add_theme_font_size_override("font_size",px)
  var first:=two_rows and i==0
  b.text=labels[i];b.position=Vector2(x,475 if first else 540);b.size=Vector2(width-9,57)
  if not first:x+=width
  # A second click on the original Abandon/Route button must never confirm.
  if mode!="":b.position.y-=76
  b.show()
 highlight(focus)

func highlight(slot:int):
 var count:=actions.filter(func(b):return b.visible).size()
 selected=posmod(slot,count) if count>0 else 0
 for i in count:
  var b:=actions[i]
  var danger:bool=i<action_keys.size() and action_keys[i]=="Abandon"
  var primary:bool=i==0 if mode=="" else i<action_keys.size() and action_keys[i] not in ["Back","Keep job"]
  Paper.command_button(b,primary,selected==i,danger)
 queue_redraw()

func trigger(slot:int):
 if slot<0 or slot>=actions.size() or not actions[slot].visible:return
 if pages.is_empty():
  section(LATER);select_job(Voyage.KEY);return
 var row:Dictionary=pages[index]
 var key:String=row.key
 message=""
 if row.has("recording"):recording.act(slot);return
 if row.has("voyage"):Voyage.act(self,row,slot);return
 if row.has("grass") and Grass.act(self,row,slot):return
 if row.has("dinner") and Dinner.act(self,row,slot):return
 var chapter:Variant=_lead(row)
 if chapter and chapter.act(self,row,slot):return
 if row.has("academy"):academy.act(self,row,slot);return
 if row.has("album"):
  if not is_visible_in_tree() or not archive:return
  if not ship.store.frontier.album.owns_page(ship,row):
   take.stop();section(HISTORY,false);return
  if slot==0:
   if take.biome!="":take.stop()
   elif not take.listen(ship,row.album):message=Album.t("No sound. Check Game volume and Effects.")
   present(slot);return
  if not ship.store.frontier.available(ship):
   message=t("Solo flight required");present(slot);return
 match action_keys[slot]:
  "Mark in atlas","Return to network":
   var book=ship.store.frontier
   if action_keys[slot]=="Mark in atlas":
    var marked:bool
    if row.has("skyport"):marked=book.berths.mark(ship,row.skyport)
    elif row.has("terminal"):marked=book.berths.terminal.mark(ship,row.terminal)
    elif row.has("water"):marked=book.water.mark(ship,row.water)
    elif row.has("project"):marked=book.yards.mark(ship,row.project)
    elif row.has("mooring"):marked=book.moorings.records.has(row.mooring) and book.passengers.mark(ship,row.mooring)
    elif row.has("passenger"):marked=book.passengers.mark(ship,row.passenger)
    elif row.has("waybill"):marked=book.freight.mark(ship)
    else:marked=book.mark(ship,row.frontier)
    if not marked:
     message=book.t("Save failed. Nothing changed.")
     present(slot);return
   else:book.focus=-2
   if row.has("skyport"):message=book.Berths.t("Signal gallery")+"   ·   "+book.address(row.skyport)
   elif row.has("water"):message=book.water.direction(ship,row.water)
   elif row.has("mooring"):message=book.moorings.direction(ship,row.mooring)
   elif row.has("passenger"):message=book.passengers.direction(ship,row.passenger)
   elif row.has("project"):message=book.yards.direction(ship,row.project)
   else:message=book.t("Open the atlas at the helm")
   present(slot)
  "Decline survey":
   var book=ship.store.frontier
   if book.mark(ship,row.frontier,false,true):section(ACTIVE)
   else:message=book.t("Save failed. Nothing changed.")
   present()
  "Collect the launch","Release launch":
   var book=ship.store.frontier
   var load_now:bool=action_keys[slot]=="Collect the launch"
   message=book.change(ship,row.frontier,"load" if load_now else "cancel",row.get("launch",{}))
   if message=="":
    section(ACTIVE);select_job(key)
    message=book.t("Launch attached") if load_now else book.t("Launch released")
    if load_now and book.launches:message=book.LaunchDesk.load_note(book)
   present()
  "Accept","Resume":
   message=Entries.resume(ship,key) if row.has("resume") else Board.take_signal(ship,row.plan)
   if message=="":
    if ship.computer.visible and ship.computer.page==ship.computer.SIGNALS:ship.computer.refresh()
    section(ACTIVE);select_job(key)
    message=ship.beacons.text("Next step pinned") if ship.store.tracked_job==key else t("Accepted  ·  Choose Track to pin a step")
   queue_redraw()
  "Track","Untrack":
   var track:bool=ship.store.tracked_job!=key
   message=Entries.pin(ship,key if track else "")
   if message=="":message=t("Next step pinned" if track else "Tracker hidden")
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
   if message=="":message=t("Course set")+"  ·  "+Entries.place(row.goal);mode=""
   elif row.has("grass") or row.has("dinner") or _lead(row)!=null:message=Grass.route_note(message)
   present()
  "Keep job","Back":dismiss()
  "Abandon":
   if mode!="leave":mode="leave";present();return
   var error:=Entries.release(ship,key,row.drop)
   mode=""
   if error=="" and row.drop=="survey_release":
    section(LATER);select_job(key)
    message=ChartPay.t("Job declined. Map kept.");present();return
   if error=="":
    section(ACTIVE)
    message="Saved for later" if row.drop in ["lark","cat","letter","biology","survey"] or (row.drop=="orbital" and row.plan.slot<0) else "Assignment released"
    if message=="Saved for later":bookmarks[LATER]=key
    message=Notes.leave_label(row,message,t(message))
   else:message=error;present()
   queue_redraw()

func dismiss()->bool:
 if recording.visible and recording.back():return true
 if letter.visible:letter.hide();return true
 if academy.dismiss(self):return true
 if mode=="" and grass_from_receipt:
  section(ACTIVE,false)
  return true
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
 var font:=heavy.base_font
 while px>14 and font.get_multiline_string_size(caption,0,width,px).y>height:px-=1
 draw_multiline_string(font,at+Vector2(0,font.get_ascent(px)),caption,0,width,px,-1,ink)

func _draw():
 if not visible or not menu or menu.page!="journal":return
 draw_binding()
 var label:=t("Journal")
 if pages.size()>1:label+="    %d / %d"%[index+1,pages.size()]
 if tab!=ACTIVE or mode!="" or not preload("yard_finance/goal.gd").journal(self,label):
  text(Vector2(207,155),label,25,PLUM,329,HORIZONTAL_ALIGNMENT_CENTER)
 if pages.is_empty():
  empty_spread()
 elif not pages[index].has("recording"):
  var row:Dictionary=pages[index]
  if row.has("dinner") and not Dinner.current(ship,row):return
  var chapter:Variant=_lead(row)
  if chapter and not chapter.current(ship,row):return
  left_page(row)
  match mode:
   "replay":replay_page(row)
   "route":route_page(row)
   "leave":leave_page(row)
   _:checklist(row)
 var keys=ship.prompts
 var pad:bool=keys.gamepad
 if mode!="" and selected<action_keys.size():
  var positive:bool=action_keys[selected] not in ["Back","Keep job"]
  Paper.legend(self,Paper.decision_hints(keys,positive,"horizontal",preload("menu_pointer.gd").steering()))
  return
 var hints:=[]
 if actions[0].visible:
  hints.append([keys.menu_key(true) if pad else "Enter",t("Choose"),pad])
  if actions[1].visible:hints.append(["↑ ↓",t("Actions"),false])
 if mode=="":
  hints.append([keys.glyph("category_pair"),t("Sections"),false])
  if pages.size()>1:hints.append(["← →",t("Jobs"),false])
 hints.append([keys.menu_key(false) if pad else "Esc",t("Back"),pad])
 Paper.legend(self,hints)

func empty_spread():
 Icons.draw(self,"assigned",Vector2(369,314),111,PLUM)
 text(Vector2(144,429),t("Nothing saved yet" if tab==LATER else "No records yet" if archive else "No active jobs"),30,INK,450,HORIZONTAL_ALIGNMENT_CENTER)
 text(Vector2(697,168),t("For later" if tab==LATER else "Delivery records") if tab==LATER or archive else Notes.t("Looking for a job?"),30,INK,423)
 var tips:=["Dock at a port with a mission board.","Open Services → Mission board.","See who needs a hand.","Jobs you take will show up here."]
 if tab==LATER:
  tips=["Stories you pause wait here.","Decoded calls stay here too.","Come back when you’re ready."]
 elif archive:
  tips=["Your first delivery will leave a receipt.","Passenger runs show who arrived on time.","Filed charts tell you what you found."]
 for i in tips.size():
  draw_circle(Vector2(712,233+i*71),18,TEAL)
  text(Vector2(697,240+i*71),str(i+1),18,PAPER,30,HORIZONTAL_ALIGNMENT_CENTER)
  text(Vector2(746,241+i*71),Notes.t(t(tips[i])),20,INK,385)
 if message!="":text(Vector2(696,552),Notes.feedback(message),20,TEAL,437)

func left_page(row:Dictionary):
 text(Vector2(148,219),preload("signal_tales/words.gd").title(row.title) if row.get("plan",{}).has("message") else row.title,31,INK,449)
 var memory:bool=archive and row.has("dinner")
 var height:=248 if memory else 226
 draw_set_transform(Vector2(151,242 if memory else 252),-.035)
 box(Rect2(0,5,441,height),Color("cdb999"),5)
 box(Rect2(0,0,441,height),LIGHT,5)
 if memory:Dinner.postcard(self)
 elif row.has("siskin"):preload("siskin/postcard.gd").draw(self,row)
 elif row.has("workshop"):preload("workrooms/postcard.gd").draw(self,row)
 elif row.has("bazaar_stamp"):preload("bazaar_stamp/postcard.gd").render(self,row)
 elif photo:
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
 elif row.has("academy"):Academy.postcard(self,row)
 elif row.has("album"):Album.postcard(self,row.album)
 elif row.has("letter"):postcard(row)
 elif row.has("plan"):schematic(row)
 elif row.key.begins_with("chart/"):survey_map(int(row.key.trim_prefix("chart/")))
 else:route_ticket(row)
 draw_set_transform(Vector2(308,226 if memory else 236),.035)
 draw_rect(Rect2(0,0,120,14 if memory else 27),Color("d4bb7ebd"))
 draw_set_transform(Vector2.ZERO)
 var tracked:bool=not archive and row.key==ship.store.tracked_job
 var badge:="FOR LATER" if row.has("resume") else "SAVED CALL" if tab==LATER else "TRACKING" if tracked else "LOGGED" if archive else "NEXT STEP"
 if row.has("grass"):badge=Grass.badge(row,tracked)
 elif row.has("dinner"):badge=Dinner.badge(row,tracked)
 elif row.has("voyage"):badge=row.get("badge",t("Completed" if archive else "Next step"))
 elif row.has("academy"):badge=Academy.landmark(row)
 elif row.has("album"):badge=Album.t("Private recording")
 else:badge=t(badge)
 if row.get("replay",false):badge=t("REPLAY")+"  ·  "+badge
 Icons.draw(self,"pin" if not archive else "assigned",Vector2(163,508),26,PLUM)
 text(Vector2(187,515),badge,17,PLUM,405)
 if row.has("academy") or row.has("grass") or row.has("leads") or row.has("dinner") or _lead(row)!=null:Paper.lines(self,Rect2(152,531,440,72),row.tip,21,INK)
 else:paragraph(Vector2(152,531),row.tip,440,72,21)

func survey_map(id:int):
 var flight=ship.flight
 var survey=flight.avionics.world.survey
 var mask:int=survey.progress(id)
 box(Rect2(10,10,421,206),Color("143b40"),4)
 survey.draw_grid(self,Rect2(230,23,180,180),id,flight.location,-flight.attitude.z)
 text(Vector2(33,63),Entries.place(id),19,PAPER,183)
 text(Vector2(33,100),Notes.t("SCAN COVERAGE"),15,Color("94e6da"),181)
 text(Vector2(33,151),"%d / %d"%[survey.surveyed(mask),survey.SIDE*survey.SIDE],36,PAPER,181)

func postcard(row:Dictionary):
 # A stamped card uses the real sender and only the current leg.
 box(Rect2(10,10,421,206),Color("fff0cc"),4)
 letter.postmark(self,Rect2(10,10,421,206),Vector2(371,69),row.sender)
 text(Vector2(36,61),Notes.t("PORT STORIES"),18,RUST,280)
 text(Vector2(36,97),row.sender,28,INK,280)
 draw_dashed_line(Vector2(34,119),Vector2(404,119),Color("cab695"),1.8,5.)
 for i in 2:
  var x:=34.+i*196
  text(Vector2(x,149),Notes.t("FROM" if i==0 else "TO"),15,PEN,175)
  text(Vector2(x,180),row.origin if i==0 else row.endpoint,19,INK,174)
 Icons.draw(self,"next",Vector2(208,163),21,TEAL)

func route_ticket(row:Dictionary):
 # Do not substitute a stock photo of another port or a made-up shipping lane.
 var palette:=Color("143b40")
 box(Rect2(10,10,421,206),palette,4)
 var origin:String=row.get("origin","")
 var endpoint:String=row.get("endpoint",Entries.place(row.goal))
 var glyph:String={"boarding":"user","yard":"cargo","receiver":"radio","galley":"user"}.get(row.art,"ship")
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
 if job.family in ["assay","mining"]:
  var candidates:=Board.veins(job)
  for rock in layout.rocks:
   var p:=Vector2(219,132)+Vector2(rock.at.x,rock.at.z)*Vector2(1.85,.76)
   if job.family=="mining":
    var vein:=candidates.has(rock.key)
    draw_circle(p,9 if vein else 5,Color("ffcf63") if vein else Color("47767a"))
    continue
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
 if row.has("leads"):Grass.leads(self,row);return
 if row.has("grass"):Grass.notes(self,row);return
 if row.has("dinner"):Dinner.notes(self,row);return
 if _lead(row)!=null:Cutter.notes(self,row);return
 if row.has("academy"):academy.checklist(self,row);return
 if row.has("album"):ship.store.frontier.album.notes(self,row);return
 text(Vector2(693,166),t("Record" if archive else "Objectives"),30,INK,263)
 if row.pay>0:
  box(Rect2(958,126,169,52),Color("ffe1a1"),23)
  Icons.draw(self,"cup",Vector2(983,152),26,Color("9a5a1e"))
  var reward:=t("%d cr")%row.pay
  text(Vector2(1003,160),("+" if archive else "≈" if row.get("approximate",false) else "")+reward,22,Color("744019"),111,HORIZONTAL_ALIGNMENT_CENTER)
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
 if row.has("waybill_terms") and not row.waybill_terms.is_empty():
  # A route and rate are contract terms, never three completed tasks.
  draw_line(Vector2(695,343),Vector2(1118,343),Color("bdc2a1"),1.5)
  for k in row.waybill_terms.size():
   text(Vector2(695,375+31*k),row.waybill_terms[k],19,TEAL if k==0 else PEN,421)
 if message!="":paragraph(Vector2(694,466),Notes.feedback(message),425,64,19,PLUM)
 elif row.locked!="":paragraph(Vector2(694,466),row.locked,425,64,18,PEN)
 elif archive and row.pay>0:text(Vector2(695,548),t("Payment received"),23,TEAL,407)

func replay_page(row:Dictionary):
 var w=ship.flight.avionics.world
 var intro:String
 match row.key:
  Entries.Replay.LARK:intro=preload("signal_tales/words.gd").t(w.Rescue.JOURNAL.answered)
  Entries.Replay.CAT:intro=preload("signal_tales/words.gd").t("Scan the sealed freight case within 50 m")
  Entries.Through.CASE:intro=Notes.t("Meet Sella again at Pier 03 on Echo Orchard. Help her and the saplings get to Glass Atoll.")
  _:intro=Entries.Post.reading(w.record.post,row.letter)[3]
 letter.draw_replay(intro,Entries.Replay.fee(row.key,w),Entries.Replay.Flight.LEGACY if row.key==Entries.Through.CASE else 0)

func leave_page(row:Dictionary):
 var prompt:String=Notes.leave_label(row,"Abandon job?",t("Abandon job?"))
 if row.drop=="survey_release":prompt=ChartPay.t("Decline job?")
 text(Vector2(695,171),prompt,32,RUST,430)
 var warning:String={"lark":"Keep the capsule coordinates in For later. You can return for the crew.",
  "cat":"Keep the case coordinates in For later. You can return to rescue the cat.",
  "orbital":Notes.t("The station gets the money back. You won’t be paid for this job."),
  "replay":Notes.t("This ends the replay without payment. Your original ending stays in History."),
  "letter":Notes.t("The letter goes to For later. Pick up where you left off, with any reply and postcard you already have."),
  "biology":Notes.t("You keep your catch, scans and observations. Resume in For later or ask Dr. Neri at Lantern Biostation."),
  "survey":ChartPay.t("Your chart and reward stay in For later."),
  "survey_release":ChartPay.t("Keep your map. Payment depends on a new offer."),
  "cargo":Notes.t("The pallet is still at the port. Dispatch can offer it to another captain.")}[row.drop]
 if row.drop=="orbital" and row.plan.slot<0:warning="The decoded call returns to For later. The station gets its payment back."
 paragraph(Vector2(696,238),preload("signal_tales/words.gd").t(t(warning)),412,190,24)
 if ship.store.tracked_job==row.key:text(Vector2(695,575),t("This also removes the tracker."),19,PEN,425)

func route_page(row:Dictionary):
 var a=ship.flight.avionics
 var end:int=R.CONTACTS[row.goal].sector
 text(Vector2(691,166),t("Route preview"),30,INK,426)
 var legs:Array=R.passage(a.sector,end) if end!=a.sector else []
 var line:=t("%.1f km  ·  Same region")%(a.range_to(row.goal)/1000.) if end==a.sector else t("%d jumps  ·  %s")%[legs.size(),Entries.region_name(end)]
 draw_dashed_line(Vector2(715,235),Vector2(715,361),TEAL,3.,7.)
 for i in 2:
  var y:=235+126*i
  draw_circle(Vector2(715,y),19,TEAL)
  Icons.draw(self,"ship" if i==0 else "pin",Vector2(715,y),24,PAPER)
  text(Vector2(750,y+7),Entries.region_name(a.sector) if i==0 else Entries.place(row.goal),23,INK,369)
 text(Vector2(750,301),line,18,PLUM,370)
 if row.goal in R.BERTH_CONTACT or a.eva_stop(row.goal):
  var cost:=preload("passage_pilot.gd").cost_line(ship.flight,row.goal)
  var lang=preload("game_language.gd")
  draw_string(lang.font_for(lang.current()),Vector2(750,406),cost,HORIZONTAL_ALIGNMENT_LEFT,370,18,PLUM)
 var issue:=Entries.route_problem(ship,row)
 if (row.has("grass") or row.has("dinner") or _lead(row)!=null) and issue!="":issue=Grass.route_note(issue)
 var note:=t("Plotting replaces the current course. Use the helm to engage the autopilot.")
 paragraph(Vector2(695,542),Notes.feedback(message) if message!="" else Notes.feedback(t(issue)) if issue!="" else note,425,66,18,PEN)
