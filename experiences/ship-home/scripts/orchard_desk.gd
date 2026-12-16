# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Uses the ship terminal's existing selection, actions, controller and back stack.
const S=preload("terminal_style.gd")
const T=preload("orchard_passage.gd")
const Book=preload("captain_record.gd")
var landed:=false
var booked:=false
var relay:=false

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
 var face:=get_theme_default_font()
 draw_string(face,Vector2(16,71),"Echo Orchard",0,-1,20,S.INK)
 draw_string(face,Vector2(298,71),"Glass Atoll",0,-1,20,S.INK)
 draw_string(face,Vector2(453,38),"ARRIVED" if landed else ("COURIER" if relay else "ABOARD") if booked else "ENQUIRY",HORIZONTAL_ALIGNMENT_CENTER,132,17,ink)
 draw_string(face,Vector2(453,68),"1 passenger",HORIZONTAL_ALIGNMENT_CENTER,132,16,S.MUTED)

static func row(pc,op:String,title:String,subtitle:String,body:String,icon:String,action:="",allowed:=true,target:=-1) -> void:
 pc.add_entry(title,subtitle,body,"orchard-"+op)
 pc.items.back().merge({"orchard":op,"symbol":icon,"cta":action,"available":allowed,"goal":target})

static func summary(w) -> String:
 var m:Dictionary=w.record.memories
 if m.has("arrived"):return "Nila received the saplings"
 if m.has("boarded"):return "Sella aboard  ·  Glass Atoll"
 if m.has("arranged"):
  var left:=maxi(0,T.due(m.arranged)-w.now)
  return "Courier  ·  %d:%02d to arrival"%[left/60,left%60]
 if m.has("met"):return "Sella  ·  Echo Orchard"
 return "Pier 03  ·  Echo Orchard"

static func offer(pc,w) -> void:
 var m:Dictionary=w.record.memories
 var text:="A gardener is trying to reach her daughter on Glass Atoll. The two ferry networks have no common stop."
 if w.corridor!="":text="The crossing is open. Reed, Linden and Iris now share a return ticket. Sella still has two trees to carry."
 if m.has("arrived"):text=T.AT_HOME
 elif m.has("boarded"):text="One seat occupied. Land your ship at Glass Atoll in Prism Shoal to let Sella ashore."
 elif m.has("arranged"):text="A private courier is taking Sella to Glass Atoll. No seat or fare is required from you."
 elif m.has("met"):text=request(w)
 row(pc,"open","A through ticket",summary(w),text,"chat","View story")
 pc.items.back().office=3

static func logbook(pc,w) -> void:
 if not w.record.memories.is_empty():offer(pc,w)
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
 return T.REQUEST if w.corridor=="" else "“The new shuttle reaches my daughter’s town. Could you help me take these two apple trees to Nila?”"

static func story(pc,w) -> void:
 var h=pc.ship
 var m:Dictionary=w.record.memories
 var site:int=h.passage_site() if h.outside else -1
 pc.latest_label.text="Orchard passage   /   Personal log"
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
  first.name="Sella  ·  Gardener" if m.has("met") else "A box of saplings"
  first.cta=("Track Echo Orchard" if waiting else "Track Glass Atoll") if track else ""
  if m.has("met") and waiting:first.measure="Echo Orchard   /   Pier 03"
  if m.has("met") and waiting:first.body=request(w)
  if m.has("thanks"):first.body=T.NOTE
  if m.has("boarded") and not m.has("arrived") and h.passage_site()==T.ATOLL and ship_here(h):
   first.orchard="finish";first.cta="Let Sella ashore"
 if local and m.has("met") and waiting:
  var free:bool=w.passengers()<w.seat_limit
  var here:=ship_here(h)
  var reason:="She needs one seat. Land at Glass Atoll in Prism Shoal. No deadline or fee."
  if not here:reason="Return with your ship or call it to Echo Orchard. Complete your ferry trip before boarding."
  elif not free:reason="All seats are taken. You can come back later or arrange a lift."
  row(pc,"boarded","Take Sella aboard","One seat  ·  Personal favour",reason,"ship","Welcome aboard",free and here)
  var seconds:int=T.due(w.now)-w.now
  row(pc,"arranged","Find a lift","Private courier  ·  %d:%02d"%[seconds/60,seconds%60],
   "A passing courier has room for Sella and both saplings. She’ll write on arrival. This is a personal introduction, with no fee.","user","Arrange a lift")
 if local and m.has("met") and not m.has("asked"):
  row(pc,"asked","Why no direct service?","Reed  /  Iris","Ask about the cancelled trial. You can leave without taking a passenger.","chat","Ask Sella")
 elif m.has("asked"):
  row(pc,"reason","The cancelled trial","Reed  /  Iris",T.REASON,"chat")
 pc.TransitDesk.offer(pc)
 for key in T.CLUES:
  var clue:Array=T.CLUES[key]
  if m.has(key):row(pc,key,clue[0],clue[1],clue[2],"scan")
  elif not m.is_empty():
   var goal:int=T.STOPS[key]
   var go:bool=goal!=h.passage_site() and not h.crew.bridge.guest and (not h.outside or ship_here(h))
   row(pc,"hint-"+key,clue[0],clue[1],{"archive":"Look for the timetable reader beside the archives counter.","mechanic":"The mechanic from the trial run still works beside the Iris stop.","recorder":"An orange recorder washed up at the shore end of the fishing pier."}[key],"pin","Track "+w.R.CONTACTS[goal].name if go else "",true,goal)

static func select(pc,r:Dictionary,w) -> void:
 pc.reference_slide.hide();pc.slide_caption.hide()
 pc.action.visible=r.cta!="";pc.action.disabled=not r.available;pc.action.text=r.cta
 if r.orchard not in ["route","met","open","boarded","arranged"]:return
 var art:=new()
 art.custom_minimum_size=Vector2(598,95);art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 art.landed=w.record.memories.has("arrived")
 art.relay=w.record.memories.has("arranged")
 art.booked=art.relay or w.record.memories.has("boarded")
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
 if r.orchard=="finish":
  if h.passage_site()!=T.ATOLL or not ship_here(h):return
  var result:String=h.receive_arrivals()
  pc.refresh();pc.notice.text=result;return
 if r.goal>=0:
  var nav=h.flight.avionics
  pc.notice.text=nav.reply if nav.navigate_to(r.goal) else "Route unavailable"
  return
 if not h.outside or h.passage_site()!=T.ORCHARD:return
 var message:=submit(h,r.orchard)
 pc.index=0;pc.refresh()
 if r.orchard=="asked":focus(pc,"reason")
 pc.notice.text=message

static func submit(h,op:String) -> String:
 var w=h.flight.avionics.world
 var before:Dictionary=w.snapshot()
 if not h.outside or h.crew.bridge.guest or not T.choose(w,op,h.passage_site(),ship_here(h)):return "No change · Check the current passage."
 if not h.store.save(h.rows):
  w.restore(before);return "Could not save · No changes made"
 return {"met":"Sella is waiting at Pier 03. You can come back later.","boarded":"Sella is aboard. Track Glass Atoll when ready.",
  "arranged":"Sella is travelling with the courier.","asked":"Sella remembers the trial run.","thanks":"Nila remembers your help."}.get(op,"Filed in your personal log")
