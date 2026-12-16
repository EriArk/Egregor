# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Line=preload("public_line.gd")
const S=preload("terminal_style.gd")
const JOBS=preload("transit_office.gd").JOBS
const NEEDS:={"gangway":["steel","fittings"],"trial":["outward","inward","gangway"]}
const USAGE:={"local":"Most seats. Frequent arrivals at both piers.","research":"A longer arc avoids nesting grounds. Samples have priority.","mail":"Fewer seats. The fastest run gives components priority."}
const CONFIRM:={"steel":"Give 1 Steel","fittings":"Give 1 Aluminium","galley":"Give fried rice","catch":"Submit catch report","gangway":"Sign inspection"}
var mode:=""
var count:=0
var closed:=false
var counters:Array=[]
var stops:Array=[]
var current:=0
const SHORT:={0:"Lantern",1:"Orchard",15:"Biostation",19:"Meridian",14:"Atoll"}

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
 var feed=pc.captain_freight
 var plan:String=pc.ship.flight.avionics.world.corridor
 if pc.ship.crew.bridge.guest or (not feed.office.enabled and plan==""):return
 var state:Dictionary=feed.office.state
 var status:String="Pier 05 open" if plan!="" else "Council vote" if state.get("phase")=="ballot" else "Public works"
 row(pc,"open","Linden interchange",status,"A connecting shuttle between the biostation and Meridian Rift brings Reed and Iris together. See the work crews, votes and timetable.","course","enter","View interchange")

static func caption(seconds:int) -> String:
 if seconds>=3600:return "%d h %02d min"%[seconds/3600,(seconds/60)%60]
 if seconds>=60:return "%d min %02d s"%[seconds/60,seconds%60]
 return "%d s"%seconds

static func populate(pc) -> void:
 var feed=pc.captain_freight
 var office=feed.office
 var data:Dictionary=office.state
 var w=pc.ship.flight.avionics.world
 var opened:String=w.corridor
 var phase:String=data.get("phase","open" if opened!="" else "works")
 var done:Dictionary=data.get("done",{})
 var active:Dictionary=data.get("active",{})
 var own:String=office.mine()
 var progress:="%d / 8 complete"%done.size()
 pc.latest_label.text="Linden    /    Confederation"
 pc.atlas_count.text="Pier 05 open" if opened!="" else progress
 if data.is_empty() and opened=="":
  row(pc,"refresh","Council dispatch","Checking availability","The council keeps one shared record of work across all crews.","radio","read","Refresh")
  return
 var stamp:=caption(office.remaining(int(data.get("left",0))))
 if phase=="works":
  var timing:String="Next local crew in "+stamp if data.left>0 else "Local shifts begin with the first reservation."
  row(pc,"overview","The missing link",progress,"Each crew can reserve one job for two hours. Local crews finish one available job every six hours.\n"+timing+"\nComplete any job to vote on the service.","course","read","Refresh")
 if phase=="ballot":
  row(pc,"overview","Council ballot","Closes in "+stamp,"One vote per contributing captain. Change it until closing. Most votes wins. Ties favour public, then research. Below two votes the council runs the public shuttle.","list","read","Refresh")
 if opened!="":
  var why:String={"council":"Below two votes. The council chose the public shuttle.","tie":"Tie resolved by priority · public, research, mail.","plurality":"Chosen by the most votes."}.get(data.get("reason",""),"Timetable saved aboard.")
  row(pc,"overview","Linden · Pier 05",Line.PLANS[opened].title,why+"\nTake Reed to the biostation, Linden to Meridian Rift and Iris to Glass Atoll. Buy one return ticket at your home pier.","course")
  for site in [1,15,19,14,0]:
   var icon:="island" if site in w.districts else "station"
   row(pc,"port-"+str(site),w.R.CONTACTS[site].name,"","",icon)
   pc.items.back().traffic=site
 if phase=="works":
  for key in JOBS:
   if not done.has(key):job(pc,key,active,done,own)
 for key in Line.PLANS:
  var variant:Dictionary=Line.PLANS[key]
  var mine:bool=data.get("choice","")==key
  var result:String="In service" if key==opened else "Your vote" if mine else "Proposed" if phase=="works" else "Votes"
  if phase!="works" and not data.is_empty():result+="   ·   %d"%int(data.options[key])
  var can_vote:bool=phase=="ballot" and "you" in done.values() and not mine
  var interval:int=2*Line.period(Line.LINK,key)
  var title:String=variant.title
  if opened==key:title+="   ·   In service"
  elif mine:title+="   ·   Your vote"
  row(pc,key,title,result,USAGE[key]+"\nDeparts every %d min %02d s from each pier. One seat is reserved for you."%[interval/60,interval%60],"ship","vote" if can_vote else "","Vote for this service" if can_vote else "")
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
 row(pc,key,title,measure,info,task[1],op,label,wait==0 and (at_port or (pc.freight_port()!=site and not pc.visiting())),site)
 if claimed:row(pc,"cancel","Release reservation",title,"Another crew can take the job. Reserved work has no fee.","exit","withdraw","Release work")

static func select(pc,r:Dictionary) -> void:
 pc.reference_slide.hide();pc.slide_caption.hide()
 var office=pc.captain_freight.office
 pc.action.visible=r.cta!=""
 pc.action.text=r.cta
 pc.action.disabled=not r.available or (r.works!="enter" and office.action!="")
 var art:=new()
 art.mode=r.item
 art.custom_minimum_size=Vector2(598,82);art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 art.count=office.state.get("done",{}).size()
 art.closed=pc.ship.flight.avionics.world.corridor!=""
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
 if r.works=="":return
 if r.works=="route":
  var nav=pc.ship.flight.avionics
  pc.notice.text=nav.reply if nav.navigate_to(r.goal) else "Route unavailable"
  return
 var key:String=feed.office.mine() if r.works=="withdraw" else r.item
 feed.office.send(feed,r.works,key)

static func can_help(pc,w,order:Dictionary) -> bool:
 return not pc.visiting() and not pc.use_shared_freight() and pc.freight_port() in [order.source,order.dest] and order.phase=="open" and w.cargo_contract()==""

const SUPPLIES:=["Food","Parts","Samples","Fuel"]
static func location(w,r:Dictionary) -> String:
 var route:int=w.transit.next_line(r,w.corridor)
 if r.leg==-1:return "Transfer at "+SHORT[r.site]+" · "+Line.NAMES[route]
 var run:=Line.service(w.now,route,w.corridor)
 return Line.NAMES[route]+" to "+SHORT[run.dest]+" · "+caption(run.arrive-w.now)

# Refresh only the selected panel. Keep the player's focus and scroll position.
static func live(pc,site:int) -> void:
 var w=pc.ship.flight.avionics.world
 var t=w.transit
 var widget=pc.previews.get_child(0)
 var count:Dictionary=t.totals.get(str(site),{})
 var row:Dictionary=t.assigned(site)
 var body:=PackedStringArray()
 if row.is_empty():
  body.append("Local staff   ·   No commuter booked")
 else:
  var who:String=t.role(w,site)+" from "+SHORT[row.home]
  if row.until>0:
   body.append(who+"   ·   "+caption(row.until-w.now)+" on duty")
  else:
   body.append(who+("   ·   Going home" if row.until<0 else "   ·   Inbound"))
   body.append(location(w,row))
 var shipments:=0
 for lot:Dictionary in t.loads:
  if lot.dest!=site:continue
  shipments+=lot.units
  body.append("%s × %d   ·   %s"%[SUPPLIES[lot.good],lot.units,location(w,lot)])
 if shipments==0:body.append("No incoming ferry cargo")
 var third:Array
 if w.districts.has(site):
  var d:Dictionary=w.districts[site]
  var available:int=w.ports[str(site)].stock[d.need]-w.reserved_exports(site,d.need)
  var status:Dictionary=w.life.town(site)
  var stock:String="%d free"%available if available>=w.League.shift_cost(d) else "Low stock" if available>0 else "Out of stock"
  body.append("%s   ·   %s   ·   Habitat %d%%"%[d.imports,stock,status.habitat])
  third=["friends",str(status.comfort)+"%","Wellbeing"]
 else:
  var port:Dictionary=w.ports[str(site)]
  body.append("%d batches complete   ·   %d accelerated"%[port.batches,count.get("batches",0)])
  third=["work",port.batches,"Batches made"]
 var order:Dictionary=w.jobs.get(str(site),{})
 pc.action.hide()
 if not order.is_empty():
  var status:String={"open":"Order open","claimed":"Pickup booked","aboard":"In transit"}[order.phase]
  body.append("%s   ·   %s × %d from %s"%[status,SUPPLIES[order.good],order.units,w.R.CONTACTS[order.source].name])
  if can_help(pc,w,order):
   pc.items[pc.index].shipment=w.Board.freight_id(order)
   pc.action.show();pc.action.disabled=false;pc.action.text="View order   ·   %d cr"%order.fee
 pc.figures.text=t.job(w,site)+"   /   Local service"
 pc.description.text="\n".join(body)
 widget.custom_minimum_size.y=97.
 widget.counters=[["user",count.get("shifts",0),"Paid shifts"],["cargo",count.get("crates",0),"Crates received"],third]
 widget.queue_redraw()
