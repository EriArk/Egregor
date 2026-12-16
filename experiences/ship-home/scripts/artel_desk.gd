# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The owner has the same desk in the ship and at the port information office.
const A=preload("artel.gd")
const S=preload("terminal_style.gd")
const Ships=preload("fleet_desk.gd")
const PORTRAITS={
 "Casual_Female":preload("res://assets/residents/Casual_Female.png"),
 "OldClassy_Male":preload("res://assets/residents/OldClassy_Male.png"),
 "Kimono_Female":preload("res://assets/residents/Kimono_Female.png")}
const TONES:=[Color("8ad6f4"),S.GOLD,S.AQUA]
const PHASES={"pickup":"Collecting","outbound":"Delivering","unload":"Returning goods","cancel":"Recalled","return":"Returning"}
var model:Dictionary

static func name_at(site:int) -> String:
 return A.R.CONTACTS[site].name

static func entry(pc) -> void:
 if pc.ship.crew.bridge.guest:return
 var b:Dictionary=pc.ship.flight.avionics.world.company.book
 pc.add_entry("My business","Port workrooms" if b.is_empty() else "%s   ·   %d cr"%[A.MARKS[b.mark],b.cash],
  "Ship food, components or samples to nearby ports. Work alone or hire a team. This business belongs to your local campaign.","company")
 pc.items.back().symbol="market"

static func row(pc,id:String,label:String,icon:String,info:String,body:String,cta:String,why:="",data:={})->void:
 pc.add_entry(label,info,body,id)
 pc.items.back().merge({"symbol":icon,"cta":cta,"why":why,"data":data})

static func route(pc,dest:int) -> void:
 if pc.local_port()==dest:return
 row(pc,"plot/"+str(dest),"Course to "+name_at(dest),"course","Navigation","Plot this stop on the ship’s flight plan.","Plot course","",{"dest":dest})

static func populate(pc) -> void:
 var w=pc.ship.flight.avionics.world
 var shop=w.company
 var b:Dictionary=shop.book
 var site:int=pc.local_port()
 pc.ticket_second=w.now
 if b.is_empty():
  pc.atlas_count.text="Local campaign"
  if not shop.office(w,site):
   row(pc,"info","Find a workroom","market","One island · one business","Find a workroom on an island wharf. The buyer covers materials. You can pack and fly your first order yourself.","")
   for port:int in w.districts:
    if shop.office(w,port) and A.R.CONTACTS[port].sector==pc.ship.flight.avionics.sector:route(pc,port)
   if pc.items.size()==1:route(pc,1)
   return
  for i in A.MARKS.size():
   row(pc,"open/"+str(i),A.MARKS[i],"market",w.districts[site].product+"   ·   "+name_at(site),
    "Choose your permanent name and home port. One lot at a time. No rent or standing wages.","Open here · free","",{"mark":i})
  return
 pc.nameplate.text=A.MARKS[b.mark]
 pc.latest_label.text=name_at(b.home)
 pc.atlas_count.text="Company   %d cr"%b.cash
 var home:bool=site==b.home
 var o:Dictionary=b.order
 var f:Dictionary=b.flight
 var item:String=shop.product(w)
 var depot:String=shop.storage(w)
 var deal:Dictionary=b.get("agreement",{})
 var at_ship:bool=site==pc.freight_port() and not pc.visiting()
 var reason:="Visit "+name_at(b.home)+" to hire." if not home else ""
 if not f.is_empty():
  var can:bool=f.phase in ["pickup","outbound"]
  var remaining:int=f.duration-f.offset-w.now+f.start
  row(pc,"flight",A.Fleet.MODELS[f.hull].title+"   ·   "+PHASES[f.phase],"ship",
   "%s → %s   ·   %ds"%[shop.person("pilot").name,name_at(f.target),remaining],
   "Recall stops repeat trips and returns goods to storage. Pilot and fuel costs are final." if can else "Your pilot will return the ship to "+name_at(f.yard)+".","Recall ship" if can else "")
 if not deal.is_empty():
  var active:="Next lot in up to 10s" if o.is_empty() else "Packed · Ready to depart"
  if not f.is_empty():active=PHASES[f.phase]
  elif o.get("stage")=="packing":active="Packing · %ds"%(o.due-w.now)
  else:
   var plan:Dictionary=shop.next_trip(w)
   if plan.reason!="":active=plan.reason
  row(pc,"stop","Supply   ·   "+name_at(deal.dest),"course",active,
   "Stop future trips. Your pilot will finish this flight and return to port." if not f.is_empty() else
   "Stop to release the ship. You can still deliver a paid order yourself.",
   "Stop repeat trips","",deal)
 elif f.is_empty() and o.is_empty():
  for dest:int in w.PORTS:
   var offer:Dictionary=shop.quote(w,dest)
   if offer.is_empty():continue
   var summary:="%s × %d    ·    %d cr on delivery"%[item,offer.units,offer.pay]
   var work:="The buyer pays %d cr for supplies. Pack at %s and deliver yourself or send a pilot."%[offer.raw,name_at(b.home)]
   row(pc,"self/"+str(dest),name_at(dest)+"   ·   "+str(offer.pay)+" cr","cargo",summary,work,"Pack it myself","Visit your workroom to pack." if not home else "",offer)
   if b.hand:
    var stop:="Raise the spending cap." if b.limit<A.SHIFT else "Deposit funds for this shift." if b.cash<A.SHIFT else ""
    row(pc,"staff/"+str(dest),"Assign "+shop.person("hand").name+"   ·   "+name_at(dest),"friends",summary,
     "One shift costs %d cr. After packing, choose who flies the goods."%A.SHIFT,"Order shift · %d cr"%A.SHIFT,stop,offer)
    var terms:Dictionary=shop.terms(w,pc.ship.store,dest)
    if not terms.is_empty():
     row(pc,"supply/"+str(dest),"Supply   ·   "+name_at(dest),"course",
      "%s × 2    ·    %d cr net per trip"%[item,terms.pay-terms.ceiling],
      "Reserve %s for %d trips. Pay up to %d cr each from company funds. Your crew waits for demand between trips."%[A.Fleet.MODELS[terms.hull].title,A.TRIPS,terms.ceiling],
      "Sign for %d trips"%A.TRIPS,terms.reason,terms)
  if pc.items.is_empty():
   var empty:bool=w.exportable(b.home,shop.good(w))<=2
   row(pc,"empty","Waiting for stock" if empty else "No open orders","cargo",item,
    "Supplies are reserved for residents and existing freight." if empty else "Nearby buyers have enough stock or no spare funds. Check again after their next shift.","Refresh orders")
  if not home:route(pc,b.home)
 elif f.is_empty():
  var label:="%s × %d    ·    %d cr due"%[item,o.units,o.pay]
  if o.stage=="packing":
   row(pc,"packing",shop.person("hand").name+"   ·   Packing","cargo",label,
    "%s ready in %d seconds. You can leave the port."%[depot,o.due-w.now],"")
  elif o.stage=="ready":
   row(pc,"carry","Load cold locker" if shop.good(w)==0 else "Load cargo locker","cargo",label,"Your personal ship will carry this order to "+name_at(o.dest)+".","Load my ship","Dock here with your ship." if not home or not at_ship else "")
   if not home:route(pc,b.home)
   var plan:Dictionary=shop.estimate(w,pc.ship.store)
   if not plan.is_empty():
    row(pc,"dispatch","Send "+A.Fleet.MODELS[plan.hull].title,"ship",
     "%d cr fuel   ·   %d cr pilot   ·   %d cr net"%[plan.cost-A.PILOT,A.PILOT,o.pay-o.spent-plan.cost],
     "One round trip via %s. Recall before delivery keeps the goods but costs the full fare."%name_at(o.dest),
     "Dispatch · %d cr"%plan.cost,plan.reason,plan)
   else:
    row(pc,"yard","Use a second ship","ship","Fleet registry","Park a spare ship at a shipyard in the home region, then hire a pilot.","")
  elif o.stage=="aboard":
   row(pc,"deliver","Deliver to "+name_at(o.dest),"market",label,"Unload the locker to settle this contract.","Deliver goods","Dock your ship at "+name_at(o.dest)+"." if not at_ship or site!=o.dest else "")
   route(pc,o.dest)
   if home and at_ship:row(pc,"carry","Return to "+depot,"cargo",label,"Keep the order and free up this ship.","Store goods")
 for job:String in A.ROLES:
  var person:Dictionary=shop.person(job)
  var role:="Pilot" if job=="pilot" else "Packer"
  row(pc,job,person.name+"   ·   "+role,"user","On call" if b[job] else "Local applicant",
   "Paid %d cr per flight. Hire both workers and park a spare ship in the region to repeat profitable two-unit orders."%A.PILOT if job=="pilot" else "Prepares orders while you travel. Paid %d cr per shift."%A.SHIFT,
   "" if b[job] else "Hire "+person.name,reason if not b[job] else "",person)
 var money:="Company   %d cr      ·      Personal   %d cr"%[b.cash,w.captain_credits]
 var move:="Move local campaign credits only. Online credits and the clan vault are separate."
 for value:int in [mini(20,w.captain_credits),-mini(20,b.cash)]:
  if value==0:continue
  var verb:="Deposit" if value>0 else "Withdraw"
  row(pc,verb,verb+"   ·   %d cr"%abs(value),"bag",money,move,verb+" %d cr"%abs(value),"",{"amount":value})
 row(pc,"cap","Spending cap   ·   %d cr"%b.limit,"tune",money,
  "Maximum wages and flight costs per order. Zero stops new paid work. Runs already under way finish safely.","Set cap · %d cr"%A.LIMITS[(A.LIMITS.find(b.limit)+1)%A.LIMITS.size()])
 row(pc,"history","Business log","list","%d units delivered"%b.sold,"","")

static func select(pc,r:Dictionary) -> void:
 pc.reference_slide.hide();pc.slide_caption.hide()
 pc.action.visible=r.cta!=""
 pc.action.text=r.cta
 pc.action.disabled=r.why!="" or pc.ship.crew.bridge.guest
 pc.notice.text=r.why
 var shop=pc.ship.flight.avionics.world.company
 var b:Dictionary=shop.book
 if b.is_empty() and not r.data.has("mark"):return
 var view:=new()
 view.model={"row":r,"b":b,"mark":r.data.get("mark",b.get("mark",0))}
 if not b.is_empty():
  view.model.home=name_at(b.home)
  view.model.dest=name_at(r.data.get("dest",b.order.get("dest",b.home)))
  view.model.product=shop.product(pc.ship.flight.avionics.world)
  view.model.depot=shop.storage(pc.ship.flight.avionics.world)
  view.model.hand=shop.person("hand")
  view.model.pilot=shop.person("pilot")
 view.custom_minimum_size=Vector2(620,231 if r.id=="history" else 157)
 view.mouse_filter=Control.MOUSE_FILTER_IGNORE
 pc.previews.show();pc.previews.add_child(view)

static func activate(pc,r:Dictionary) -> void:
 var h=pc.ship
 var nav=h.flight.avionics
 var w=nav.world
 var shop=w.company
 var site:int=pc.local_port()
 if h.crew.bridge.guest:return
 var key:String=r.id.get_slice("/",0)
 if key=="plot":
  pc.notice.text=nav.reply if nav.navigate_to(r.data.dest) else "Route unavailable"
  return
 if key=="empty":pc.refresh();return
 if not h.store.writable or pc.wallet.pending() or pc.captain_freight.writing:
  pc.notice.text="Waiting for a writable save and an idle account.";return
 var before:Dictionary=w.snapshot()
 var changed:=false
 match key:
  "open":changed=shop.register_at(w,site,r.data.mark)
  "hand","pilot":changed=shop.hire(w,site,key)
  "self","staff":changed=shop.book_shift(w,site,r.data,key=="staff")
  "Deposit","Withdraw":changed=shop.transfer(w,r.data.amount)
  "cap":shop.limit_next(w);changed=true
  "carry","deliver":
   if not pc.visiting() and site==pc.freight_port():
    changed=shop.carry(w,site) if key=="carry" else shop.deliver(w,site)
  "supply":changed=shop.sign(w,h.store,r.data)
  "stop":changed=shop.stop(w)
  "dispatch":changed=shop.dispatch(w,h.store,r.data)
  "flight":changed=shop.recall(w)
 if not changed:
  pc.refresh();pc.notice.text="Availability changed · Check the current offer.";return
 if not h.store.save(h.rows):
  w.restore(before);h.store.region_state=before;pc.refresh();pc.notice.text="Save failed · No changes made.";return
 pc.index=0;pc.refresh()
 if pc.notice.text=="":pc.notice.text=shop.book.journal[0]

func ink(x:float,y:float,width:float,value:String,tone:Color,font_size:=19,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
 draw_string(get_theme_default_font(),Vector2(x,y),value,align,width,font_size,tone)

func _draw() -> void:
 var r:Dictionary=model.row
 var b:Dictionary=model.b
 var tint:Color=TONES[model.mark]
 if r.id=="history":
  for i in b.journal.size():
   var y:float=22.+i*29.
   ink(0,y,90,b.journal[i].get_slice("  ",0),tint,17)
   ink(91,y,522,b.journal[i].get_slice("  ",1),S.INK,18)
  return
 draw_style_box(S.frame(S.BG,S.LINE,12,4,16,1),Rect2(0,4,614,148))
 if r.id in A.ROLES:
  draw_circle(Vector2(88,78),64,Color(tint,.12))
  draw_texture_rect(PORTRAITS[r.data.portrait],Rect2(25,13,129,129),false)
  ink(188,61,389,name_at(b.home),tint,23)
  ink(188,98,390,"%s completed    %d"%["Trips" if r.id=="pilot" else "Shifts",r.data.experience],S.INK)
 elif r.id=="stop" or r.id.begins_with("supply/"):
  var completed:int=A.TRIPS-r.data.get("left",A.TRIPS)
  draw_texture_rect(Ships.PLATES[r.data.hull],Rect2(-4,4,210,112),false)
  for i in 2:
   var center:=Vector2(64+73*i,105)
   draw_circle(center,35,S.BG)
   draw_circle(center,32,Color(tint,.17))
   draw_texture_rect(PORTRAITS[[model.hand,model.pilot][i].portrait],Rect2(center-Vector2(31,31),Vector2(62,62)),false)
  ink(221,40,380,model.home+"  →  "+model.dest,tint,18)
  for i in A.TRIPS:
   var at:=Vector2(245+145*i,81)
   var done:=i<completed
   if i>0:draw_dashed_line(at-Vector2.RIGHT*118,at-Vector2.RIGHT*27,S.LINE,2.,6.,true,true)
   var c:Color=S.AQUA if done else S.GOLD if i==completed else S.MUTED
   draw_circle(at,22,Color(c,.16))
   S.Icons.draw(self,"cargo" if done else "ship",at,26,c)
  ink(221,134,383,"%d of %d delivered   ·   %d cr max per trip"%[completed,A.TRIPS,r.data.ceiling],S.INK,18)
 elif r.id in ["flight","dispatch"]:
  var f:Dictionary=b.flight if r.id=="flight" else r.data
  draw_texture_rect(Ships.PLATES[f.hull],Rect2(0,2,266,145),false)
  draw_texture_rect(PORTRAITS[model.pilot.portrait],Rect2(242,20,108,108),false)
  ink(361,50,244,model.pilot.name+"  /  Pilot",tint,20)
  ink(361,84,244,A.Fleet.MODELS[f.hull].title,S.INK,21)
  ink(361,118,244,name_at(f.yard),S.MUTED,17)
 elif b.is_empty() or r.id in ["cap","Deposit","Withdraw","yard","empty"]:
  var center:=Vector2(79,78)
  for i in 3:
   var angle:=float(i)*PI/3.
   var path:=PackedVector2Array()
   for k in 65:
    var a:=TAU*k/64.
    path.append(center+Vector2(cos(a)*55,sin(a)*(15.+model.mark*4)).rotated(angle))
   draw_polyline(path,Color(tint,.7),2.,true)
  draw_circle(center,11,tint)
  ink(160,64,434,A.MARKS[model.mark],tint,26)
  ink(160,104,430,"Port charter   /   Island supply" if b.is_empty() else "%s   ·   %d units sold"%[model.product,b.sold],S.INK)
 else:
  var point:int=2 if r.id=="deliver" else 1 if r.id=="carry" else 0
  var titles:=[model.home,model.depot,model.dest]
  for i in 3:
   var center:=Vector2(104+i*203,58)
   var c:Color=S.GOLD if i==point else tint
   if i!=2:
    draw_line(center+Vector2.RIGHT*41,center+Vector2.RIGHT*154,S.LINE,2.,true)
    S.Icons.draw(self,"next",center+Vector2.RIGHT*102,20,tint)
   draw_circle(center,34,Color(c,.12))
   draw_arc(center,33,0,TAU,48,Color(c,.5),1.5,true)
   S.Icons.draw(self,["island","cargo","market"][i],center,34,c)
   ink(center.x-99,126,198,titles[i],c,18,HORIZONTAL_ALIGNMENT_CENTER)
