# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Uses the ship terminal's existing selection, actions, controller and back stack.
const S=preload("terminal_style.gd")
const T=preload("orchard_passage.gd")
const Book=preload("captain_record.gd")
var landed:=false
var booked:=false
var relay:=false
var shuttle:=false
var host

func _draw() -> void:
 var top:=Vector2(21,33)
 var end:=Vector2(410,33)
 var ink:Color=S.AQUA if landed else S.GOLD
 draw_style_box(S.frame(S.SURFACE,S.LINE,0,0,12),Rect2(0,0,598,95))
 for i in 9:draw_line(Vector2(439,4+10*i),Vector2(439,10+10*i),S.LINE,2.)
 for i in 2:draw_circle(Vector2(439,95*i),8.,S.BG)
 var points:=PackedVector2Array()
 for i in 65:
  var t:=i/64.
  points.append(top.lerp(end,t)-Vector2.UP*0.+Vector2.UP*16.*sin(PI*t))
 for i in 64:
  if booked or i%3!=0:draw_line(points[i],points[i+1],ink,2.,true)
 for pos in [top,end]:
  draw_circle(pos,7.,S.SURFACE)
  draw_arc(pos,7.,0.,TAU,28,ink,2.,true)
  if landed or pos==top:draw_circle(pos,3.,ink)
 var face:Font=host.training.trip.font() if host else get_theme_default_font()
 draw_string(face,Vector2(16,71),"Echo Orchard",0,-1,20,S.INK)
 draw_string(face,Vector2(298,71),"Glass Atoll",0,-1,20,S.INK)
 draw_string(face,Vector2(453,38),T.t(host,"ARRIVED" if landed else ("FERRY" if shuttle else "COURIER" if relay else "ABOARD") if booked else "ENQUIRY"),HORIZONTAL_ALIGNMENT_CENTER,132,17,ink)
 draw_string(face,Vector2(453,68),T.t(host,"1 passenger"),HORIZONTAL_ALIGNMENT_CENTER,132,16,S.MUTED)

static func row(pc,op:String,title:String,subtitle:String,body:String,icon:String,action:="",allowed:=true,target:=-1) -> void:
 if op not in ["history"] and not op.begins_with("stats-") and not op.begins_with("proof-"):
  title=T.t(pc.ship,title);subtitle=T.t(pc.ship,subtitle);body=T.t(pc.ship,body);action=T.t(pc.ship,action)
 pc.add_entry(title,subtitle,body,"orchard-"+op)
 pc.items.back().merge({"orchard":op,"symbol":icon,"cta":action,"available":allowed,"goal":target})

static func summary(w,h=null) -> String:
 var m:=T.journey(w)
 if m.has("arrived"):return "Nila received the saplings"
 if m.has("boarded"):return "Sella aboard  ·  Glass Atoll"
 if m.has("arranged"):
  return T.progress(h,w,m)
 if m.has("met"):return "Sella  ·  Echo Orchard"
 return "Pier 03  ·  Echo Orchard"

static func offer(pc,w) -> void:
 var m:=T.journey(w)
 var text:="A gardener wants to see her daughter on Glass Atoll. I’ve traced both ferry lines. They don’t share a single stop."
 if w.corridor!="":text="One return ticket now covers Reed, Linden and Iris. That gets Sella across. How will she manage with two apple trees?"
 if m.has("arrived"):text=T.AT_HOME
 elif m.has("boarded"):text="Sella’s in one of my passenger seats. I’ll set down on Glass Atoll in Prism Shoal so she can go ashore."
 elif T.route(m)!="":text="Sella’s taking Reed, then Linden, then Iris. Nila will be waiting for her mother by the canal on Glass Atoll."
 elif m.has("arranged"):text="A private courier is giving Sella a lift to Glass Atoll. I won’t have to free up a seat or pay her fare."
 elif m.has("met"):text=request(w)
 row(pc,"open","A through ticket",summary(w,pc.ship),text,"chat","View story")
 pc.items.back().office=3

static func logbook(pc,w) -> void:
 if T.journey(w).has("arrived"):offer(pc,w)
 if w.record.totals.is_empty():return
 var n:=0
 for track in w.record.totals:n+=w.record.count(track)
 row(pc,"history","Service record","%d completed  ·  %d fields"%[n,w.record.totals.size()],
  "Your work in this campaign, across all your ships. Totals stay here when older receipts leave the delivery log.","list","View record")

static func history(pc,w) -> void:
 var book=w.record
 pc.latest_label.text="Local campaign   /   All ships"
 for track in Book.TRACKS:
  if not book.totals.has(track):continue
  var info:Array=Book.TRACKS[track]
  var t:Dictionary=book.totals[track]
  var text:="%s   ·   %d\nCredits earned   ·   %d"%[str(info[2]).capitalize(),t.units,t.paid]
  for i in range(book.recent.size()-1,-1,-1):
   var e:Dictionary=book.recent[i]
   if e.track!=track:continue
   text+="\n\nLatest   ·   "+str(e.outcome)+"\n"+str(w.R.CONTACTS[e.origin].name)+"  →  "+str(w.R.CONTACTS[e.site].name)
   break
  row(pc,"stats-"+track,info[0],"%d completed"%t.count,text,info[1])
 for i in range(book.recent.size()-1,-1,-1):
  var e:Dictionary=book.recent[i]
  var stamp:="From an older log" if e.at<0 else "Flight clock   %02d:%02d:%02d"%[e.at/3600,e.at/60%60,e.at%60]
  row(pc,"proof-"+str(i),str(e.outcome)+"   ·   "+w.R.CONTACTS[e.site].name,
   str(e.role).capitalize()+"   /   "+stamp,"%s  →  %s\n%s   ·   %d\nCredits earned   ·   %d\n\n%s"%[
    w.R.CONTACTS[e.origin].name,w.R.CONTACTS[e.site].name,str(Book.TRACKS[e.track][2]).capitalize(),e.units,e.paid,e.case],Book.TRACKS[e.track][1])

static func ship_here(h) -> bool:
 return h.visit_berth()==h.flight.berth and h.store.recall.is_empty() and h.flight.avionics.world.passage.is_empty()

static func request(w) -> String:
 return T.REQUEST if w.corridor=="" else "“I can get to my daughter Nila now. Two changes of ferry, though. You try that with an apple tree under each arm! Will you help me get them to her?”"

static func story(pc,w) -> void:
 var h=pc.ship
 var m:=T.journey(w)
 var site:int=h.passage_site() if h.outside else -1
 pc.latest_label.text=T.t(h,"Orchard passage   /   Personal log")
 pc.ticket_second=w.now
 var local:bool=site==T.ORCHARD and not h.crew.bridge.guest
 var waiting:bool=not m.has("arranged") and not m.has("boarded")
 var destination:=T.ORCHARD if waiting else T.ATOLL
 var track:bool=not h.crew.bridge.guest and h.store.recall.is_empty() and (not h.outside or ship_here(h)) and destination!=h.passage_site()
 if local and not m.has("met"):
  row(pc,"met","A box of saplings",summary(w),request(w),"chat","Talk to Sella")
 else:
  offer(pc,w)
  var first:Dictionary=pc.items.back()
  first.orchard="route";first.id="orchard-route";first.goal=destination
  first.name=T.t(h,"Sella  ·  Gardener" if m.has("met") else "A box of saplings")
  first.cta=T.t(h,"Track Echo Orchard" if waiting else "Track Glass Atoll") if track else ""
  if m.has("met") and waiting:first.measure=T.t(h,"Echo Orchard   /   Pier 03")
  if m.has("met") and waiting:
   first.body=T.t(h,"“Oh, you’re back! See? Both little trees are doing fine. Any luck finding us a way across?”" if m.has("later") else request(w))
  if m.has("thanks"):
   var beside:bool=site==T.ATOLL and h.orchard.nearby(h)=="orchard/thanks"
   first.body=T.t(h,"“A little piece of our orchard, just as I promised Nila. Thank you for getting us here.”" if beside else T.NOTE)
   if m.has("invited"):
    first.body=T.t(h,"Nila · Here, bite into a red one while it’s still cool. I’ve promised the golden ones to the bakery." if beside else "Nila · The red apples are ready! Come give us a hand picking them. East canal, just south of the bakery.")
  if m.has("boarded") and not m.has("arrived") and h.passage_site()==T.ATOLL and ship_here(h):
   first.orchard="finish";first.cta=T.t(h,"Let Sella ashore")
 if local and m.has("met") and waiting:
  var free:bool=w.passengers()<w.seat_limit
  var here:=ship_here(h)
  var replay:bool=w.replays.has(T.CASE)
  var own:="One seat  ·  Personal favour"
  var reason:="One seat to Glass Atoll in Prism Shoal. Land there whenever you like. No fee."
  if replay:
   own=T.t(h,"Fly her there · +%d cr")%w.Replay.fee(T.CASE,w)
   reason="Sella needs a seat to Glass Atoll. Can you make room for two saplings as well?"
  if not here:reason="Return with your ship or call it to Echo Orchard. Complete your ferry trip before boarding."
  elif not free:reason="Every seat’s taken. Come back later or introduce Sella to the courier."
  row(pc,"boarded","Take Sella aboard",own,reason,"ship","Welcome aboard",free and here)
  var seconds:int=T.due(w.now)-w.now
  var lift:=T.t(h,"Private courier · %s")%T.Journey.clock(seconds)
  var note:="A courier I know is going that way. There’s room for Sella and both trees. I’ll introduce them, free of charge. She’ll write when she gets there."
  if replay:
   lift=T.t(h,"Find her a lift · +%d cr")%w.Replay.Flight.LEGACY
   note="A courier I know is headed that way. There’s room for Sella and both trees. She’ll write when she gets there."
  row(pc,"arranged","Find a lift",lift,note,"user","Arrange a lift")
  if not replay:
   if w.corridor in T.Line.PLANS:
    row(pc,"shuttle","Take the ferry","Reed → Linden → Iris","","ticket","Confirm crossing")
    update_offer(pc,pc.items.back(),w)
   if not m.has("later"):
    row(pc,"later","Come back later","Reed 03","“No hurry. There’s water here, I can give them a drink. Come back when you’ve found us a ride.”","clock","Save for later")
 if local and m.has("met") and waiting and not m.has("asked"):
  row(pc,"asked","Why the transfer?" if w.corridor!="" else "Why no direct service?","Reed  /  Iris","Ask Sella why the trial was called off. You can hear her out and still leave on your own.","chat","Ask Sella")
 elif m.has("asked"):
  row(pc,"reason","The cancelled trial","Reed  /  Iris",T.REASON if w.corridor=="" else "“That trial came to nothing. Now we can change at Linden. But look in the old records and there it is, a stop with no name.”","chat")
 pc.TransitDesk.offer(pc)
 if h.desktop_input and pc.items.back().get("works")=="enter":
  var link:Dictionary=pc.items.back()
  for key in ["name","measure","body","cta"]:link[key]=T.L.t(link[key],"ferries")
 if w.replays.has(T.CASE):return
 for key in T.CLUES:
  var clue:Array=T.CLUES[key]
  if m.has(key):
   var clue_text:String=clue[2]
   if key=="archive":clue_text=T.t(h,clue_text)+" "+T.t(h,"Click, click. That’s a ticket punch. Then a voice, “…now boarding…”")
   row(pc,key,clue[0],clue[1],clue_text,"scan","Play archive" if key=="archive" else "")
  elif not m.is_empty():
   var goal:int=T.STOPS[key]
   var go:bool=goal!=h.passage_site() and not h.crew.bridge.guest and (not h.outside or ship_here(h))
   row(pc,"hint-"+key,clue[0],clue[1],{"archive":"Look for the timetable reader beside the archives counter.","mechanic":"The mechanic from the trial run still works beside the Iris stop.","recorder":"The sea washed up an orange flight recorder right where the fishing pier meets the shore."}[key],"pin",T.t(h,"Track %s")%w.R.CONTACTS[goal].name if go else "",true,goal)

static func update_offer(pc,r:Dictionary,w):
 var ticket:=T.quote(w)
 r.available=not ticket.is_empty()
 r.departure=ticket.legs[0].run if r.available else -1
 if not r.available:
  r.body=T.t(pc.ship,"No ordinary seats left on this one. The courier can take me, or we can wait for the next ferry.")
  return
 r.body=T.t(pc.ship,"Reed 03 → Linden 05 → Iris 04. I’ve got the fare. Will you check I’ve got the changes right? Departure in %s, arrival in %s.")%[
  T.Journey.clock(ticket.legs[0].leave-w.now),T.Journey.clock(ticket.arrival-w.now)]

# Update a countdown in place, never recreate the row under the player's cursor.
static func live(pc,w)->void:
 var m:=T.journey(w)
 if m.has("arrived"):return
 if m.has("arranged"):
  pc.items[0].measure=summary(w,pc.ship);pc.passage_story.queue_redraw()
  return
 for r:Dictionary in pc.items:
  if r.get("orchard")!="shuttle":continue
  update_offer(pc,r,w)
  if pc.items[pc.index].get("orchard")=="shuttle":pc.action.disabled=not r.available
  pc.passage_story.queue_redraw()
  break

static func select(pc,r:Dictionary,w) -> void:
 pc.action.visible=r.cta!="";pc.action.disabled=not r.available;pc.action.text=r.cta
 if pc.page==pc.THROUGH or r.orchard not in ["route","met","open","boarded","arranged"]:return
 var art:=new()
 art.host=pc.ship;art.shuttle=T.route(T.journey(w))!=""
 art.custom_minimum_size=Vector2(598,95);art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 art.landed=T.journey(w).has("arrived")
 art.relay=T.journey(w).has("arranged")
 art.booked=art.relay or T.journey(w).has("boarded")
 pc.previews.show();pc.previews.add_child(art)

static func focus(pc,op:String) -> void:
 var idx:int=pc.items.find_custom(func(r):return r.get("orchard")==op)
 if idx>=0:pc.select(idx)

static func activate(pc,r:Dictionary) -> void:
 var h=pc.ship
 if r.orchard in ["history","open"]:
  pc.return_page=pc.page;pc.memory[pc.page]=pc.index
  pc.open(pc.RECORD if r.orchard=="history" else pc.THROUGH,0)
  return
 if h.crew.bridge.guest or pc.page!=pc.THROUGH:return
 if r.orchard=="archive":
  if h.flight.avionics.world.record.memories.has("archive"):pc.passage_story.play_archive()
  return
 if r.orchard=="finish":
  if h.passage_site()!=T.ATOLL or not ship_here(h):return
  var result:String=h.receive_arrivals()
  pc.refresh();pc.notice.text=result;return
 if r.goal>=0:
  var nav=h.flight.avionics
  pc.notice.text=nav.reply if nav.navigate_to(r.goal) else T.t(h,"Route unavailable")
  return
 if not h.outside or h.passage_site()!=T.ORCHARD:return
 if r.orchard=="shuttle":
  var quoted:int=r.get("departure",-1)
  update_offer(pc,r,h.flight.avionics.world)
  if not r.available or quoted!=r.departure:
   pc.action.disabled=not r.available;pc.passage_story.queue_redraw()
   pc.notice.text=T.t(h,"Departure changed. Check the new time.");return
 var message:=submit(h,r.orchard)
 pc.index=0;pc.refresh()
 if r.orchard=="asked":focus(pc,"reason")
 pc.notice.text=message

static func submit(h,op:String) -> String:
 var w=h.flight.avionics.world
 var before:Dictionary=w.snapshot()
 if not h.outside or h.crew.bridge.guest or not T.choose(w,op,h.passage_site(),ship_here(h)):return T.t(h,"No change · Check the current passage.")
 var old_pin:String=h.store.tracked_job
 if op=="later" and old_pin==T.CASE:h.store.tracked_job=""
 if not h.store.save(h.rows):
  w.restore(before);h.store.region_state=before;h.store.tracked_job=old_pin
  return T.t(h,"Could not save · No changes made")
 return T.t(h,{"shuttle":"Sella has her ticket. Meet her by the canal on Glass Atoll.","later":"Filed under Journal → For later.","met":"Sella is waiting at Pier 03. You can come back later.","boarded":"Sella is aboard. Track Glass Atoll when ready.",
  "arranged":"Sella is travelling with the courier.","asked":"Sella remembers the trial run.","thanks":"Nila remembers your help."}.get(op,"Filed in your personal log"))
