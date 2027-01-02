# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The owner has the same desk in the ship and at the port information office.
const A=preload("artel.gd")
const Outside=preload("workrooms/desk.gd")
const Quay=preload("district_quay.gd")
const L=preload("game_language.gd")
const PHASES={"pickup":"Collecting","outbound":"Delivering","unload":"Returning goods","cancel":"Recalled","return":"Returning"}

# Match PortWorkroom.worker on the quay, including the livery before hire.
static func employee(w,job:String)->Dictionary:
 var port:int=w.company.book.home
 return {"id":"workroom/%d/%s"%[port,job],"model":w.company.person(job).portrait,
  "uniform":Color(w.districts[port].color) if job=="hand" else Color(Quay.INK),
  "role":"fitter" if job=="hand" else "attendant"}

static func t(line:String) -> String:
 return L.t(line,"workrooms")

static func name_at(site:int) -> String:
 return Outside.port(site)

static func goods(product:String) -> String:
 return Outside.Ports.product(product)

# Match the chart's port labels without changing names in saved receipts.
static func port_text(source:String) -> String:
 return L.t(Outside.Ports.name_of(source),"insets-paper")

# Estimates are compared with a fresh quote at dispatch. Translate only the copy on paper.
static func plan_reason(why:String) -> String:
 if why.begins_with("Raise the spending cap to cover "):
  return t("Raise the cap to at least %d cr.")%why.trim_prefix("Raise the spending cap to cover ").get_slice(" ",0).to_int()
 if why.begins_with("Deposit "):
  return t("The till is %d cr short.")%why.get_slice(" ",1).to_int()
 if why.begins_with("Wait for fuel at "):
  return t("Waiting for fuel · %s")%port_text(why.trim_prefix("Wait for fuel at "))
 match why:
  "fund":return t("This order is on hold.")
  "Waiting for the agreed fuel rate.":return t("Fuel costs more than the contract allows.")
  "Waiting for the buyer to need a full lot.":return t("The buyer doesn’t need a full lot yet.")
  _:return t(why)

# The save holds eight timestamped English events. Render them in the reader's
# language on both pages without translating the stored book or its keys.
static func log_line(line:String) -> String:
 match line:
  "Loaded into your ship":return t("Crates aboard your ship")
  "Supply stopped · existing order retained":return t("Repeat trips stopped. Orders in progress stay on the books.")
  "Recalled · no refund on pilot or fuel":return t("Ship recalled. No refund for pilot or fuel.")
  "Spending cap 0 cr":return t("Cap set to zero · New paid work paused")
 if line.begins_with("Opened at "):return t("Workshop opened · %s")%port_text(line.trim_prefix("Opened at "))
 if line.begins_with("Returned to "):return t("Back in storage · %s")%t(line.trim_prefix("Returned to "))
 if line.ends_with(" back in port"):return t("%s is back at the yard.")%line.trim_suffix(" back in port")
 if line.ends_with(" cr"):
  if line.begins_with("Deposit +"):return t("Into the till · +%d cr")%line.get_slice(" ",1).to_int()
  if line.begins_with("Withdrawal "):return t("Out of the till · %d cr")%line.get_slice(" ",1).to_int()
  if line.begins_with("Spending cap "):return t("New cap · %d cr per order")%line.get_slice(" ",2).to_int()
 var parts:=line.split(" · ",true,1)
 if parts.size()!=2:return line
 var who:=parts[0]
 var what:=parts[1]
 if who.ends_with(" joined"):
  var worker:=t(who.trim_suffix(" joined"))
  if what=="pilot":return t("%s takes the helm.")%worker
  if what=="packing":return t("%s takes over at the packing bench.")%worker
 if who=="Supply contract complete":return t("Supply agreement complete · %d deliveries")%what.get_slice(" ",0).to_int()
 if who.begins_with("Supply × "):return t("Supply agreement signed · %d trips to %s")%[who.trim_prefix("Supply × ").to_int(),port_text(what)]
 if who.begins_with("Packed × "):return t("You packed %d for %s")%[who.trim_prefix("Packed × ").to_int(),port_text(what)]
 if who.ends_with(" ready") and what.contains(" × "):
  return t("%s · Ready for pickup · %s × %d")%[t(who.trim_suffix(" ready")),goods(what.get_slice(" × ",0)),what.get_slice(" × ",1).to_int()]
 if what.begins_with("packing −"):return t("%s started packing · −%d cr")%[t(who),what.trim_prefix("packing −").to_int()]
 if what.begins_with("pilot & fuel −"):return t("%s launched · Pilot and fuel −%d cr")%[who,what.trim_prefix("pilot & fuel −").to_int()]
 if what.ends_with(" cr") and what.contains(" +"):
  var dest:=port_text(what.get_slice(" +",0))
  var pay:=what.get_slice(" +",1).to_int()
  if who=="You":return t("You delivered to %s · +%d cr")%[dest,pay]
  if who in A.NAMES:return t("%s delivered to %s · +%d cr")%[t(who),dest,pay]
 return line

static func duty_label(b:Dictionary,job:String) -> String:
 if not b[job]:return t("Local applicant")
 if job=="pilot" and not b.flight.is_empty():return t("In flight")
 if job=="hand" and b.order.get("stage")=="packing":return t("At the bench")
 return t("On call")

static func duty_note(b:Dictionary,job:String,worker:String) -> String:
 if not b[job]:return t("Hiring is free. You pay when the work starts.")
 if job=="hand" and b.order.get("stage")=="packing":
  return t("%s is packing for %s.")%[worker,name_at(b.order.dest)]
 if job=="pilot" and not b.flight.is_empty():
  var port:=name_at(b.flight.target)
  match b.flight.phase:
   "pickup":return t("%s is flying empty to collect the crates at %s.")%[worker,port]
   "outbound":return t("%s has the crates aboard for %s.")%[worker,port]
   "unload":return t("%s is taking the crates back to %s.")%[worker,port]
   "cancel","return":return t("%s is heading back to the yard at %s.")%[worker,port]
 return t("On call")

static func entry(pc) -> void:
 if pc.ship.crew.bridge.guest:return
 var b:Dictionary=pc.ship.flight.avionics.world.company.book
 var status:=t("Port workrooms") if b.is_empty() else "%s   ·   %s"%[A.MARKS[b.mark],L.t("%d cr","services-paper")%b.cash]
 pc.add_entry(L.t("My business","services-paper"),status,
  t("Run a workshop on the wharf. Pack food, parts or samples and fly them out, or hire a packer and a pilot. The workshop and its books stay in this campaign."),"company")
 pc.items.back().symbol="market"

static func row(pc,id:String,label:String,icon:String,info:String,body:String,cta:String,why:="",data:={})->void:
 pc.add_entry(label,info,body,id)
 pc.items.back().merge({"symbol":icon,"cta":cta,"why":why,"data":data})

static func route(pc,dest:int) -> void:
 if pc.local_port()==dest:return
 row(pc,"plot/"+str(dest),Outside.port(dest),"course",t("Set destination"),t("Plot a course to this port on your ship’s chart."),t("Plot a course"),"",{"dest":dest})

# Use the same amount on the selected tab, the shelf and the confirmation.
static func reward(row:Dictionary) -> int:
 var d:Dictionary=row.data
 match row.id.get_slice("/",0):
  "self":return A.Income.owner(d)
  "staff":return A.Income.owner(d)-d.income.pack
  "supply","dispatch":return d.reward
 return d.get("reward",0)

static func reading(row:Dictionary) -> bool:
 return row.id.get_slice("/",0) in ["self","staff","supply",Outside.Shop.CARRY,Outside.Shop.CREW] and row.why.is_empty()

static func populate(pc) -> void:
 var w=pc.ship.flight.avionics.world
 var shop=w.company
 var b:Dictionary=shop.book
 var site:int=pc.local_port()
 pc.ticket_second=w.now
 Outside.populate(pc)
 if b.is_empty():
  pc.atlas_count.text=Outside.price(w.captain_credits)
  if not shop.office(w,site):
   var before:int=pc.items.size()
   row(pc,"info",t("Find a workroom"),"market",t("Wharf workshop"),t("Look for the packing bench at an island wharf. The owner pays for each order you pack. You can fly it yourself or send it with the local pilot."),"")
   for port:int in w.districts:
    if shop.office(w,port) and A.R.CONTACTS[port].sector==pc.ship.flight.avionics.sector:route(pc,port)
   if pc.items.size()==before+1:route(pc,1)
   Outside.comparison(pc)
   return
  var bench:bool=not pc.items.is_empty()
  if bench:Outside.comparison(pc)
  for i in A.MARKS.size():
   row(pc,"open/"+str(i),A.MARKS[i],"market",goods(w.districts[site].product)+"   ·   "+Outside.port(site),
    t("This name and home port are yours for good. Take one order at a time. No rent, and you pay the crew only when they work."),t("Open here for free"),"",{"mark":i})
  if not bench:Outside.comparison(pc)
  return
 pc.nameplate.text=A.MARKS[b.mark]
 pc.latest_label.text=name_at(b.home)
 pc.atlas_count.text=t("Till · %d cr")%b.cash
 var home:bool=site==b.home
 var o:Dictionary=b.order
 var f:Dictionary=b.flight
 var item:String=goods(shop.product(w))
 var depot:String=t(shop.storage(w))
 var deal:Dictionary=b.get("agreement",{})
 var at_ship:bool=site==pc.freight_port() and not pc.visiting()
 var reason:=t("Hire at your home port · %s")%name_at(b.home) if not home else ""
 if not f.is_empty():
  var can:bool=f.phase in ["pickup","outbound"]
  var remaining:int=f.duration-f.offset-w.now+f.start
  row(pc,"flight",A.Fleet.MODELS[f.hull].title+"   ·   "+t(PHASES[f.phase]),"ship",
   t("%s → %s · %d s")%[t(shop.person("pilot").name),name_at(f.target),remaining],
   t("Recall ends the series. You keep the cargo. No refund for pilot or fuel.") if can else t("Your pilot will bring the ship back to %s.")%name_at(f.yard),"Recall ship" if can else "")
 if not deal.is_empty():
  var active:=t("Preparing the next shipment") if o.is_empty() else t("Packed · Ready to fly")
  if not f.is_empty():active=t(PHASES[f.phase])
  elif o.get("stage")=="packing":active=t("Packing · %d s")%(o.due-w.now)
  else:
   var plan:Dictionary=shop.next_trip(w)
   if plan.reason!="":active=plan_reason(plan.reason)
  row(pc,"stop",t("Supply route · %s")%name_at(deal.dest),"course",active,
   t("Stop future trips. The pilot will finish this one and bring the ship back.") if not f.is_empty() else
   t("Stop the series to free the ship. You can still deliver an order in progress."),
   "Stop repeat trips","",deal)
 elif f.is_empty() and o.is_empty():
  var before_offers:int=pc.items.size()
  for dest:int in w.PORTS:
   var offer:Dictionary=shop.quote(w,dest)
   if offer.is_empty():continue
   var reward:int=shop.owner_return(offer)
   var summary:=t("%s × %d · %d cr on delivery")%[item,offer.units,reward]
   var work:=t("Pack the crates here and deliver them to %s.")%name_at(dest)
   var blocked:=t("Come back to your workshop to pack this order.") if not home else ""
   if not w.authority.covers(A.Income.reserve(offer.income,true)):blocked=plan_reason("fund")
   row(pc,"self/"+str(dest),name_at(dest)+"   ·   "+Outside.price(reward),"cargo",summary,work,t("Pack it myself"),blocked,offer)
   if b.hand:
    var stop:=t("Raise the cap to pay for a shift.") if b.limit<A.SHIFT else t("Put enough in the till for one shift.") if b.cash<A.SHIFT else ""
    if not w.authority.covers(A.Income.reserve(offer.income,false)):stop=plan_reason("fund")
    reward-=offer.income.pack
    summary=t("%s × %d · %d cr on delivery")%[item,offer.units,reward]
    row(pc,"staff/"+str(dest),t("Packing · %s")%t(shop.person("hand").name)+"   ·   "+name_at(dest),"friends",summary,
     t("%s will pack the crates for %d cr. You make the delivery.")%[t(shop.person("hand").name),A.SHIFT],"Order shift · %d cr"%A.SHIFT,stop,offer)
    var terms:Dictionary=shop.terms(w,pc.ship.store,dest)
    if not terms.is_empty():
     row(pc,"supply/"+str(dest),t("Supply route · %s")%name_at(dest),"course",
      t("%s × %d · %d cr on delivery")%[item,terms.get("units",2),terms.reward],
      t("%s will make %d trips. The workshop pays up to %d cr per trip.")%[A.Fleet.MODELS[terms.hull].title,A.TRIPS,terms.ceiling],
      "Sign for %d trips"%A.TRIPS,plan_reason(terms.reason),terms)
  if pc.items.size()==before_offers:
   var empty:bool=w.exportable(b.home,shop.good(w))<=2
   row(pc,"empty",t("Waiting for stock") if empty else t("No open orders"),"cargo",item,
    t("What’s left is set aside for the locals and for freight already promised.") if empty else t("Nearby buyers may be well stocked or short of cash. Try again after the next shift."),t("Refresh orders"))
  if not home:route(pc,b.home)
 elif f.is_empty():
  var label:=t("%s × %d · %d cr due")%[item,o.units,shop.owner_return(o)]
  if o.stage=="packing":
   row(pc,"packing",t("Packing · %s")%t(shop.person("hand").name),"cargo",label,
    t("%s · Ready in %d s. No need to wait on the quay.")%[depot,o.due-w.now],"")
  elif o.stage=="ready":
   row(pc,"carry",t("Load cold locker") if shop.good(w)==0 else t("Load cargo locker"),"cargo",label,t("Load up for %s. You’ll be flying this order yourself.")%name_at(o.dest),t("Load my ship"),t("Dock your ship at the home port to load up.") if not home or not at_ship else shop.loading_block(w))
   if not home:route(pc,b.home)
   var plan:Dictionary=shop.estimate(w,pc.ship.store)
   if not plan.is_empty():
    row(pc,"dispatch",t("Send ship · %s")%A.Fleet.MODELS[plan.hull].title,"ship",
     t("%s × %d · %d cr on delivery")%[item,o.units,plan.reward],
     t("Send %s with the cargo. The workshop pays %d cr.")%[t(shop.person("pilot").name),plan.cost],
     "Dispatch · %d cr"%plan.cost,plan_reason(plan.reason),plan)
   else:
    row(pc,"yard",t("A ship for the pilot"),"ship",t("Fleet registry"),t("Your pilot needs a second ship. Park one at a yard in your workshop’s region and hire at the home port."),"")
  elif o.stage=="aboard":
   row(pc,"deliver",t("Deliver to %s")%name_at(o.dest),"market",label,t("Hand over the crates and the fee goes straight into the workshop till."),t("Deliver goods"),t("Dock your own ship at %s to deliver.")%name_at(o.dest) if not at_ship or site!=o.dest else "")
   route(pc,o.dest)
   if home and at_ship:row(pc,"carry",t("Back to storage · %s")%depot,"cargo",label,t("Leave the crates here to free up your ship. The order stays yours."),t("Store goods"))
 fleet_rows(pc,w,shop)
 Outside.comparison(pc,true)
 for job:String in A.ROLES:
  var person:Dictionary=shop.person(job)
  var role:=t("Pilot") if job=="pilot" else L.t("Packer","services-paper")
  row(pc,job,t(person.name)+"   ·   "+role,"user",duty_label(b,job),
   t("%d cr per flight. For repeat orders you need a pilot, a packer and a spare ship at a yard in this region.")%A.PILOT if job=="pilot" else t("%d cr per shift. Your packer can get a whole order ready while you’re away.")%A.SHIFT,
   "" if b[job] else L.t("Hire %s","services-paper")%t(person.name),reason if not b[job] else "",person)
 for verb in ["Deposit","Withdraw"]:
  var deposit:bool=verb=="Deposit"
  var available:int=mini(A.LIMITS.back(),w.captain_credits) if deposit else shop.withdrawable()
  var amount:=mini(20,available) if deposit else available
  var why:=""
  if not amount:why=t("Your wallet has no local credits.") if deposit else t("The till is empty.")
  if not deposit and not amount and b.cash:why=A.Income.t("Crew pay is set aside for this trip.")
  var options:=[]
  for n in [1,5,10,20]:
   if n<available:options.append(n)
  options.append(available)
  row(pc,verb,L.t(verb,"services-paper"),"bag",t("Wallet → Till") if deposit else t("Till → Wallet"),
   L.t("Transfers use local credits only.","services-paper"),verb+" %d cr"%amount,why,{"choices":options,"amount":amount})
 row(pc,"cap",t("Spending cap"),"tune",t("%d cr per order")%b.limit if b.limit else t("Paid work paused"),
  t("One cap for packing, pilot and fuel. Zero pauses new paid work."),"Set cap","",
  {"choices":A.LIMITS,"amount":A.LIMITS[(A.LIMITS.find(b.limit)+1)%A.LIMITS.size()]})
 row(pc,"history",t("Business log"),"list",t("Units sold · %d")%b.sold,"","")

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
   status=t("Your ship")
   detail=t("Take this order yourself. Your pilot needs a ship of their own.")
   if shop.aboard():link="deliver"
   elif b.order.get("stage")=="ready" and shop.reserved()=="":
    var blocked:String=t("Dock your ship at the home port to load up.") if pc.local_port()!=b.home or pc.freight_port()!=b.home or pc.visiting() else shop.loading_block(w)
    if blocked!="":detail=blocked
    else:link="carry"
  elif shop.reserved()==id:
   link="flight" if shop.assigned()==id else "stop"
   status=t(PHASES[b.flight.phase]) if link=="flight" else t("Reserved")
   detail=t("Assigned pilot · %s")%t(shop.person("pilot").name)
  elif not owned:
   status=t("Not owned")
   detail=t("Buy for %d cr and leave it at a yard in your workshop’s region.")%A.Fleet.MODELS[id].price
  elif spare.get("hull")==id:
   status=t("Docked · %s")%name_at(spare.yard)
   if not b.pilot:link="pilot";detail=t("Hire a pilot to take this ship out.")
   elif b.order.get("stage")=="ready":link="dispatch";detail=t("Crates ready for pickup · %s")%name_at(b.home)
   else:detail=t("Once the crates are packed, you can send this ship.")
  else:
   status=t("Parked")
   var berth:int=store.BERTH_KEYS.find(store.parked[id].berth)
   if berth>=0:status=t("Docked · %s")%port_text(str(pc.ship.flight.NAMES[berth]))
   detail=t("Leave the ship at a yard in the same region as %s.")%name_at(b.home)
  var labels:={"flight":"View flight","stop":"View agreement","carry":"Review loading","deliver":"View delivery","dispatch":"Review dispatch","pilot":"View pilot"}
  row(pc,"hull/"+id,label,"ship",status,detail,t(labels.get(link,"")),"",{"hull":id,"link":link})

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
    pc.action.text=t("Current cap");pc.action.disabled=true
  else:pc.action.text=r.id+" %d cr"%n if n else t("No funds")

static func activate(pc,r:Dictionary) -> void:
 var h=pc.ship
 var nav=h.flight.avionics
 var w=nav.world
 var shop=w.company
 var site:int=pc.local_port()
 if h.crew.bridge.guest:return
 if r.has("outside_work"):
  if r.id==Outside.NAV:pc.notice.text=nav.reply if nav.navigate_to(r.data.dest) else t("No route from here")
  elif r.data.has("op") and not pc.action.disabled:pc.papers.begin()
  return
 var key:String=r.id.get_slice("/",0)
 if key=="hull":
  var target:int=pc.items.find_custom(func(item):return item.id==r.data.link)
  if target>=0:pc.business.review(r.id,target)
  return
 if key=="plot":
  pc.notice.text=nav.reply if nav.navigate_to(r.data.dest) else t("No route from here")
  return
 if key=="empty":pc.refresh();return
 if not h.store.writable or pc.wallet.pending() or pc.captain_freight.writing:
  pc.notice.text=t("Wait until you can save and the account is free.");return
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
  if pc.notice.text=="":pc.notice.text=t("The offer has changed. Check the new terms.")
  return
 if not deed.save():
  w.restore(before);h.store.region_state=before;pc.business.refresh_selection();pc.notice.text=t("Couldn’t save. Everything is as it was.");return
 if key in ["hand","pilot","Deposit","Withdraw","cap"]:
  pc.business.refresh_selection()
 else:
  pc.business.return_hull=""
  pc.index=0;pc.refresh()
 if pc.notice.text=="":
  var entry_text:String=shop.book.journal[0]
  pc.notice.text=entry_text.get_slice("  ",0)+"  "+log_line(entry_text.get_slice("  ",1))
