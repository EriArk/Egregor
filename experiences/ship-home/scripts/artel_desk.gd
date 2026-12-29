# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The owner has the same desk in the ship and at the port information office.
const A=preload("artel.gd")
const Quay=preload("district_quay.gd")
const PHASES={"pickup":"Collecting","outbound":"Delivering","unload":"Returning goods","cancel":"Recalled","return":"Returning"}

# Match PortWorkroom.worker on the quay, including the livery before hire.
static func employee(w,job:String)->Dictionary:
 var port:int=w.company.book.home
 return {"id":"workroom/%d/%s"%[port,job],"model":w.company.person(job).portrait,
  "uniform":Color(w.districts[port].color) if job=="hand" else Color(Quay.INK),
  "role":"fitter" if job=="hand" else "attendant"}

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
  pc.atlas_count.text="%d cr"%w.captain_credits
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
 fleet_rows(pc,w,shop)
 for job:String in A.ROLES:
  var person:Dictionary=shop.person(job)
  var role:="Pilot" if job=="pilot" else "Packer"
  row(pc,job,person.name+"   ·   "+role,"user","On call" if b[job] else "Local applicant",
   "Paid %d cr per flight. Hire both workers and park a spare ship in the region to repeat profitable two-unit orders."%A.PILOT if job=="pilot" else "Prepares orders while you travel. Paid %d cr per shift."%A.SHIFT,
   "" if b[job] else "Hire "+person.name,reason if not b[job] else "",person)
 for verb in ["Deposit","Withdraw"]:
  var deposit:bool=verb=="Deposit"
  var amount:=mini(20,w.captain_credits if deposit else b.cash)
  var why:=""
  if not amount:why="No local credits in your wallet." if deposit else "No company funds to withdraw."
  var options:=[]
  for n in [1,5,10,20]:
   if n<amount:options.append(n)
  options.append(amount)
  row(pc,verb,verb,"bag","Personal → Company" if deposit else "Company → Personal",
   "Transfers use local credits only.",verb+" %d cr"%amount,why,{"choices":options,"amount":amount})
 row(pc,"cap","Spending cap","tune","%d cr per order"%b.limit if b.limit else "Paid work paused",
  "Covers packing, pilot and fuel. Zero pauses new paid work.","Set cap","",
  {"choices":A.LIMITS,"amount":A.LIMITS[(A.LIMITS.find(b.limit)+1)%A.LIMITS.size()]})
 row(pc,"history","Business log","list","%d units delivered"%b.sold,"","")

# Fleet cards point to the original dispatch or custody action. Previewing
# a ship must never switch the player's hull, reserve it or pay the pilot.
static func fleet_rows(pc,w,shop):
 var store=pc.ship.store
 var b:Dictionary=shop.book
 var spare:Dictionary=shop._spare(w,store)
 for id in A.Fleet.MODELS:
  var current:bool=store.model==id
  var owned:bool=A.Fleet.owned(store,id)
  var label:String=A.Fleet.MODELS[id].title
  var link:=""
  var status:=""
  var detail:=""
  if current:
   status="Your ship"
   detail="Fly the order yourself. Your pilot needs a second ship."
   if shop.aboard():link="deliver"
   elif b.order.get("stage")=="ready" and shop.reserved()=="":
    if w.get("trade_office") and w.trade_office.aboard():detail=w.trade_office.hint()
    else:link="carry"
  elif shop.reserved()==id:
   link="flight" if shop.assigned()==id else "stop"
   status=PHASES[b.flight.phase] if link=="flight" else "Reserved"
   detail="Assigned to "+shop.person("pilot").name
  elif not owned:
   status="Not owned"
   detail="Buy at a shipyard for %d cr. Park at a yard in your home region."%A.Fleet.MODELS[id].price
  elif spare.get("hull")==id:
   status="At "+name_at(spare.yard)
   if not b.pilot:link="pilot";detail="Hire a pilot to fly this ship."
   elif b.order.get("stage")=="ready":link="dispatch";detail="Ready to collect at "+name_at(b.home)+"."
   else:detail="Ready for dispatch once an order is packed."
  else:
   status="Parked"
   var berth:int=store.BERTH_KEYS.find(store.parked[id].berth)
   if berth>=0:status="At "+str(pc.ship.flight.NAMES[berth])
   detail="Park this ship at a shipyard in the same region as "+name_at(b.home)+"."
  var labels:={"flight":"View flight","stop":"View agreement","carry":"Review loading","deliver":"View delivery","dispatch":"Review dispatch","pilot":"View pilot"}
  row(pc,"hull/"+id,label,"ship",status,detail,labels.get(link,""),"",{"hull":id,"link":link})

static func select(pc,r:Dictionary) -> void:
 pc.action.visible=r.cta!=""
 pc.action.text=r.cta
 var why:String=r.why
 if pc.action.visible:
  for privilege:String in A.mandates(r.id.get_slice("/",0),r.data.get("hull","")):
   var reason:=A.Duty.why(pc.ship.flight.avionics.world,privilege)
   if reason!="":
    why=reason
    break
 pc.action.disabled=why!="" or pc.ship.crew.bridge.guest
 pc.notice.text=why
 if r.data.has("choices"):
  var n:int=r.data.amount
  if r.id=="cap":
   pc.action.text="Set cap · %d cr"%n if n else "Pause paid work"
   if n==pc.ship.flight.avionics.world.company.book.limit:
    pc.action.text="Current cap";pc.action.disabled=true
  else:pc.action.text=r.id+" %d cr"%n if n else "No funds"

static func activate(pc,r:Dictionary) -> void:
 var h=pc.ship
 var nav=h.flight.avionics
 var w=nav.world
 var shop=w.company
 var site:int=pc.local_port()
 if h.crew.bridge.guest:return
 var key:String=r.id.get_slice("/",0)
 if key=="hull":
  var target:int=pc.items.find_custom(func(item):return item.id==r.data.link)
  if target>=0:pc.business.review(r.id,target)
  return
 if key=="plot":
  pc.notice.text=nav.reply if nav.navigate_to(r.data.dest) else "Route unavailable"
  return
 if key=="empty":pc.refresh();return
 if not h.store.writable or pc.wallet.pending() or pc.captain_freight.writing:
  pc.notice.text="Waiting for a writable save and an idle account.";return
 var deed = preload("pilot_deeds/deeds.gd").watch(h,"company")
 var before:Dictionary=w.snapshot()
 var changed:=false
 match key:
  "open":changed=shop.register_at(w,site,r.data.mark)
  "hand","pilot":changed=shop.hire(w,site,key)
  "self","staff":changed=shop.book_shift(w,site,r.data,key=="staff")
  "Deposit","Withdraw":changed=shop.transfer(w,r.data.amount if key=="Deposit" else -r.data.amount)
  "cap":changed=shop.set_limit(w,r.data.amount)
  "carry","deliver":
   if not pc.visiting() and site==pc.freight_port():
    changed=shop.carry(w,site) if key=="carry" else shop.deliver(w,site)
  "supply":changed=shop.sign(w,h.store,r.data)
  "stop":changed=shop.stop(w)
  "dispatch":changed=shop.dispatch(w,h.store,r.data)
  "flight":changed=shop.recall(w)
 if not changed:
  pc.business.refresh_selection()
  if pc.notice.text=="":pc.notice.text="Availability changed · Check the current offer."
  return
 if not deed.save():
  w.restore(before);h.store.region_state=before;pc.business.refresh_selection();pc.notice.text="Save failed · No changes made.";return
 if key in ["hand","pilot","Deposit","Withdraw","cap"]:
  pc.business.refresh_selection()
 else:
  pc.business.return_hull=""
  pc.index=0;pc.refresh()
 if pc.notice.text=="":pc.notice.text=shop.book.journal[0]
