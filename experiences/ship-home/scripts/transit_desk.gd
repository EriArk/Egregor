# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Line=preload("public_line.gd")
const S=preload("terminal_style.gd")
const JOBS=preload("transit_office.gd").JOBS
const NEEDS:={"gangway":["steel","fittings"],"trial":["outward","inward","gangway"]}
const Plans=preload("linden_plans/schedule.gd")
const CONFIRM:={"steel":"Give 1 Steel","fittings":"Give 1 Aluminium","galley":"Give fried rice","catch":"Submit catch report","gangway":"Sign inspection"}
var mode:=""
var count:=0
var closed:=false
var counters:Array=[]
var stops:Array=[]
var current:=0
const Traffic=preload("linden_plans/traffic.gd")
const SHORT:=Traffic.SHORT
var activity:Array=[]

# One strip for a single or through ticket, oriented in the direction of travel.
static func ticket(pc,stages:Array,step:int) -> void:
 var view:=new()
 view.custom_minimum_size=Vector2(598,92);view.mouse_filter=Control.MOUSE_FILTER_IGNORE
 view.stops=stages;view.current=step
 pc.previews.show();pc.previews.add_child(view)

func draw_ticket(face:Font) -> void:
 var spacing:=466./float(stops.size()-1)
 for i in stops.size():
  var at:=Vector2(60.+i*spacing,39.)
  if i<stops.size()-1:
   var line:=Line.route_at(stops,i)
   var ink:Color=S.GOLD if i==current else S.AQUA if i>current else S.LINE
   draw_line(at,at+Vector2.RIGHT*spacing,ink,3.,true)
   draw_string(face,at+Vector2(0,-16),Line.NAMES[line]+"  "+Line.PIERS[line],HORIZONTAL_ALIGNMENT_CENTER,spacing,16,ink)
  draw_circle(at,9,S.SURFACE)
  draw_arc(at,7,0,TAU,24,S.GOLD if i==current else S.AQUA,2.5,true)
  if i<=current:draw_circle(at,3,S.GOLD)
  draw_string(face,at+Vector2(-61,33),SHORT[stops[i]],HORIZONTAL_ALIGNMENT_CENTER,122,18,S.INK if i>=current else S.MUTED)


func _draw() -> void:
 var face:=get_theme_default_font()
 if not counters.is_empty():
  for i in counters.size():
   var x:=5.+i*202.
   var tone:Color=S.TONES[i]
   var item:Array=counters[i]
   draw_line(Vector2(x,10),Vector2(x+181.,10),S.LINE,1.5,true)
   S.Icons.draw(self,item[0],Vector2(x+15.,43),27,tone)
   draw_string(face,Vector2(x+38.,52),str(item[1]),0,138,26,tone)
   draw_string(face,Vector2(x+1.,84),item[2],0,190,16,S.MUTED)
  return
 if not stops.is_empty():draw_ticket(face);return
 if mode in Line.PLANS:
  var plan:Dictionary=Line.PLANS[mode]
  var values:=[str(plan.time)+" s",str(plan.seats)+" seats",str(plan.cargo)+" crates"]
  for i in 3:
   var x:=8.+i*196.
   draw_string(face,Vector2(x,19),["CROSSING","CABIN","HOLD"][i],0,180,14,S.MUTED)
   draw_string(face,Vector2(x,48),values[i],0,180,23,S.INK)
   var ratio:float=[float(plan.time)/200.,float(plan.seats)/4.,float(plan.cargo)/3.][i]
   draw_rect(Rect2(x,63,164,5),S.LINE)
   draw_rect(Rect2(x,63,164.*ratio,5),S.TONES[i])
  return
 for i in 8:
  draw_rect(Rect2(126+i*42,24,36,5),S.AQUA if closed or i<count else S.LINE)
 for x in [103.,476.]:
  draw_circle(Vector2(x,26),9,S.LINE)
  draw_circle(Vector2(x,26),4,S.GOLD)
 draw_string(face,Vector2(0,64),"Lantern Biostation",HORIZONTAL_ALIGNMENT_CENTER,209,18,S.INK)
 draw_string(face,Vector2(370,64),"Meridian Rift",HORIZONTAL_ALIGNMENT_CENTER,209,18,S.INK)
 draw_string(face,Vector2(183,64),"PIER 05" if closed else "%d / 8"%count,HORIZONTAL_ALIGNMENT_CENTER,212,17,S.AQUA)

static func row(pc,key:String,title:String,measure:String,body:String,icon:String,op:="",cta:="",enabled:=true,site:=-1) -> void:
 pc.add_entry(title,measure,body,"transit-"+key)
 pc.items.back().merge({"works":op,"item":key,"symbol":icon,"cta":cta,"available":enabled,"goal":site,"office":3})

static func offer(pc) -> void:
 if pc.ship.crew.bridge.guest:return
 var plan:String=pc.ship.flight.avionics.world.corridor
 var data:=Plans.current(pc.captain_freight,plan)
 var status:String={"open":"Pier 05 open","ballot":"Council vote","works":"Public works"}.get(data.get("phase",""),"")
 var body:="A connecting shuttle between the biostation and Meridian Rift brings Reed and Iris together. See the work crews, votes and timetable."
 if status=="":
  status=Plans.t("Saved aboard" if plan in Line.PLANS else "No council update")
  body=Plans.t("The timetable aboard still works. Council results are unavailable." if plan in Line.PLANS else "No timetable aboard. Connect for news of Pier 05.")
 var can_view:bool=plan in Line.PLANS or Plans.ready(pc.captain_freight)
 # A missing council feed is not a job. Keep the timetable in Transit.
 if pc.page==pc.BOARD and not can_view:return
 row(pc,"open",Plans.L.t("Linden interchange","ferries"),Plans.L.t(status,"ferries"),Plans.L.t(body,"ferries"),"course",
  "enter" if can_view else "",Plans.L.t("View interchange","ferries") if can_view else "")

static func caption(seconds:int) -> String:
 if seconds>=3600:return "%d h %02d min"%[seconds/3600,(seconds/60)%60]
 if seconds>=60:return "%d min %02d s"%[seconds/60,seconds%60]
 return "%d s"%seconds

# A refresh can occur between focus and confirm. Recheck the source even
# when the selected key also exists in the newly published timetable.
static func reading(pc,data:Dictionary)->Array:
 var feed=pc.captain_freight
 return [feed.account_id,feed.office.received,data.get("phase",""),pc.ship.flight.avionics.world.corridor,
  Plans.ready(feed),Plans.read_only(feed)]

static func update_reading(pc)->bool:
 var data:=Plans.current(pc.captain_freight,pc.ship.flight.avionics.world.corridor)
 if pc.items[0].reading==reading(pc,data):return false
 var focus:String=pc.items[pc.index].id
 pc.index=0
 pc.refresh()
 var idx:int=pc.items.find_custom(func(r):return r.id==focus)
 if idx>0:pc.select(idx)
 return true

static func populate(pc) -> void:
 var feed=pc.captain_freight
 var w=pc.ship.flight.avionics.world
 var service:String=w.corridor
 var data:=Plans.current(feed,service)
 var phase:String=data.get("phase","")
 var done:Dictionary=data.get("done",{})
 var refresh:=Plans.t("Refresh") if Plans.ready(feed) else ""
 pc.latest_label.text="Linden    /    Confederation"
 if phase=="works":
  var timing:=Plans.t("Local shifts start with the first reservation.")
  if data.left>0:timing=Plans.t("Next crew in %s")%Plans.clock_text(feed.office.remaining(int(data.left)))
  row(pc,"overview",Plans.t("The missing link"),Plans.t("%d / 8 complete")%done.size(),
   Plans.t("Reserve one job for two hours. Local crews take one job every six hours. Finish any job to vote.")+"\n"+timing,"course","read",refresh)
 elif phase=="ballot":
  row(pc,"overview",Plans.t("Council ballot"),Plans.t("Closes in %s")%Plans.clock_text(feed.office.remaining(int(data.left))),
   Plans.t("One vote per contributor. Change it until closing. The leading plan wins. Ties favour public, then research, then mail. Below two votes, the public shuttle runs."),"list","read",refresh)
 elif service in Line.PLANS:
  var reason:String={"council":"Below two votes. The council chose the public shuttle.",
   "tie":"Tie broken in order of priority · public, research, mail.","plurality":"Chosen by the most votes."}.get(data.get("reason",""),"")
  if phase=="":reason="The timetable aboard still works. Council results are unavailable."
  var title:=Plans.t("Saved timetable") if phase=="" else Plans.t("Linden · Pier 05")
  var trip:=Plans.t("Reed → Linden → Iris. Buy a return ticket at your home pier.")
  row(pc,"overview",title,Plans.t(Line.PLANS[service].title),trip if reason=="" else Plans.t(reason)+"\n"+trip,"course",
   "read" if phase=="" and refresh!="" else "",refresh if phase=="" else "")
 else:
  row(pc,"refresh",Plans.sign_text("Council dispatch"),Plans.t("No council update"),
   Plans.t("No timetable aboard. Connect for news of Pier 05."),"radio","read" if refresh!="" else "",refresh)
 pc.items[0].reading=reading(pc,data)
 pc.items[0].phase=phase
 if service in Line.PLANS:
  for site in [1,15,19,14,0]:
   var icon:="island" if site in w.districts else "station"
   row(pc,"port-"+str(site),w.R.CONTACTS[site].name,"","",icon)
   pc.items.back().traffic=site
 if phase=="works":
  var own:String=feed.office.mine()
  for key in JOBS:
   if not done.has(key):job(pc,key,data.active,done,own)
 for key in Line.PLANS:
  if phase=="" and key!=service:continue
  var vote:=not Plans.read_only(feed) and Plans.may_vote(data,key)
  var cta:=Plans.t("Change my vote" if data.get("choice","")!="" else "Vote for this service") if vote else ""
  row(pc,key,Plans.t(Line.PLANS[key].title),Plans.result(data,key),Plans.details(key,phase=="ballot"),"ship","vote" if vote else "",cta)
  pc.items.back().badge=Plans.badge(data,key)
  if phase=="ballot":
   if Plans.read_only(feed):pc.items.back().hint=Plans.t("Work and voting open once you have your ship.")
   elif "you" not in done.values():pc.items.back().hint=Plans.t("Only contributors can vote.")
 for key in JOBS:
  if not done.has(key):continue
  var who:String={"npc":"Local crew","crew":"Another captain","you":"Your crew"}[done[key]]
  row(pc,key,JOBS[key][0],"Completed · "+who,JOBS[key][4],JOBS[key][1])

static func job(pc,key:String,active:Dictionary,done:Dictionary,own:String) -> void:
 var feed=pc.captain_freight
 var task:Array=JOBS[key]
 var claimed:bool=key==own
 var site:int=task[3] if claimed else task[2]
 var place:String=pc.ship.flight.Regions.CONTACTS[site].name
 var title:String=task[0]
 var info:String=task[4]
 var blockers:=PackedStringArray()
 for need in NEEDS.get(key,[]):
  if not done.has(need):blockers.append(JOBS[need][0])
 if not blockers.is_empty():
  row(pc,key,title,"Waiting for parts or surveys",info+"\nRequires · "+", ".join(blockers),task[1]);return
 if active.has(key) and not claimed:
  row(pc,key,title,"Another crew is working",info,task[1]);return
 var at_port:bool=pc.freight_port()==site and not pc.visiting()
 var wait:int=feed.office.remaining(active[key].wait) if claimed else 0
 var label:String=CONFIRM.get(key,"File crossing") if claimed else "Reserve work"
 var op:="deliver" if claimed else "take"
 if own!="" and not claimed:label="";op=""
 elif not at_port:
  label="Track "+place if pc.freight_port()!=site and not pc.visiting() else "Dock your ship here"
  op="route"
 elif wait>0:label="Inspection · "+caption(wait)
 var measure:String=place+"   /   "+caption(feed.office.remaining(active[key].left)) if claimed else place
 if claimed:title+="   ·   Your crew"
 if Plans.read_only(feed) or (at_port and (feed.berth.get("departed")!=null or feed.berth.get("port")!=site)):
  row(pc,key,title,measure,info,task[1],"","",false,site);return
 row(pc,key,title,measure,info,task[1],op,label,wait==0 and (at_port or (pc.freight_port()!=site and not pc.visiting())),site)
 if claimed:row(pc,"cancel","Release reservation",title,"Another crew can take the job. Reserved work has no fee.","exit","withdraw","Release work")

static func select(pc,r:Dictionary) -> void:
 var feed=pc.captain_freight
 pc.action.visible=r.cta!=""
 pc.action.text=r.cta
 pc.action.disabled=not r.available or (r.works not in ["enter","route",""] and Plans.busy(feed))
 var data:=Plans.current(feed,pc.ship.flight.avionics.world.corridor)
 if data.is_empty() and not r.has("traffic") and r.item not in Line.PLANS:return
 var art:=new()
 art.mode=r.item
 art.custom_minimum_size=Vector2(598,82);art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 art.count=data.get("done",{}).size()
 art.closed=data.get("phase")=="open"
 pc.previews.show();pc.previews.add_child(art)
 if r.has("traffic"):live(pc,r.traffic)

static func activate(pc,r:Dictionary) -> void:
 if pc.ship.crew.bridge.guest:return
 var feed=pc.captain_freight
 if r.works=="enter":
  pc.works_back=pc.page;pc.memory[pc.page]=pc.index
  pc.open(pc.WORKS,0);feed.office.due=0;return
 if pc.page!=pc.WORKS:return
 if r.has("traffic"):
  var key:=str(int(r.traffic))
  var w=pc.ship.flight.avionics.world
  var order:Dictionary=w.jobs.get(key,{})
  if pc.action.visible and not order.is_empty() and can_help(pc,w,order) and w.Board.freight_id(order)==r.get("shipment",""):
   pc.open_deck_station("freight-"+key)
  else:live(pc,r.traffic)
  return
 if r.works=="" or not r.available or update_reading(pc):return
 if r.works=="route":
  var nav=pc.ship.flight.avionics
  pc.notice.text=nav.reply if nav.navigate_to(r.goal) else "Route unavailable"
  return
 if not Plans.ready(feed) or Plans.busy(feed):return
 if r.works!="read":
  if Plans.read_only(feed):return
  var data:=Plans.current(feed,pc.ship.flight.avionics.world.corridor)
  if r.works=="vote":
   if not Plans.may_vote(data,r.item):return
  elif data.get("phase")!="works":return
 var key:String=feed.office.mine() if r.works=="withdraw" else r.item
 feed.office.send(feed,r.works,key)

static func can_help(pc,w,order:Dictionary) -> bool:
 return not pc.visiting() and not pc.use_shared_freight() and pc.freight_port() in [order.source,order.dest] and order.phase=="open" and w.cargo_contract()==""

# Refresh only the selected panel. A disappearing order must leave
# neither an actionable price nor a stale shipment on the station row.
static func live(pc,site:int) -> void:
 var w=pc.ship.flight.avionics.world
 var widget=pc.previews.get_child(0)
 var view:=Traffic.read(w,site)
 var order:Dictionary=w.jobs.get(str(site),{})
 var row:Dictionary=pc.items[pc.index]
 row.erase("shipment")
 pc.action.visible=not order.is_empty() and can_help(pc,w,order)
 if pc.action.visible:
  row.shipment=w.Board.freight_id(order)
  pc.action.disabled=false
  pc.action.text=Traffic.t("View order · %d cr")%order.fee
 pc.figures.text=view.head
 pc.description.text=view.text
 widget.custom_minimum_size.y=97.
 widget.activity=view.groups
 widget.counters=view.counters
 widget.queue_redraw()
