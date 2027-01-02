# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One reading of the real pallet for the mission desk, training and landing.
## Never reserves stock, advances a stage or awards credits.
const S=preload("terminal_style.gd")
const Estimate=preload("haul/estimate.gd")
const Sheet=preload("haul/sheet.gd")
const Quay=preload("quay_jobs/availability.gd")
signal delivered(pilot:String,shipment:Dictionary)
var pc
var paid:Dictionary={}
var result_page:=-1

func setup(computer) -> void:
 pc=computer
 pc.captain_freight.confirmed.connect(confirmed)

func estimate(lot:Dictionary) -> Dictionary:
 var at:int=pc.freight_port()
 var q:=Estimate.quote(pc.ship.flight,lot,at)
 if not q.is_empty() and lot.get("shared",false) and lot.get("stage",0)==0 and distant(lot) \
  and pc.captain_freight.account_enabled() and not gate_quoted(lot,at):
  q.funded=false
 if not q.is_empty() and q.funded and not lot.get("shared",false) and lot.get("stage",0)==0:
  var book=pc.ship.flight.avionics.world.get("finance")
  if book!=null and book.remaining()>0:q.repayment=book.forecast_payment(q.net)
 return q

func local(job:Dictionary) -> Dictionary:
 var w=pc.ship.flight.avionics.world
 var service:Dictionary=w.port_service(job.dest)
 var requester:String=service.title if not service.is_empty() and service.inputs.has(job.good) else ""
 var amount:int=w.captain_quote(job,pc.freight_port()).fee if job.phase=="open" else w.captain_fee(job)
 return {"requester":requester,"id":w.Board.freight_id(job),"source":job.source,"dest":job.dest,"units":job.units,
  "fee":amount,"goods":job.goods_value,"cargo":w.product_name(job.source,job.good),"shared":false,
  "stage":{"open":0,"claimed":1,"aboard":2}[job.phase]}

func network(lot:Dictionary) -> Dictionary:
 for field in ["source","dest","good","id"]:
  if not lot.get(field) is String or lot[field].is_empty():return {}
 if not Quay.Money.whole(lot.get("units"),1) or not Quay.Money.whole(lot.get("fee")) \
  or not Quay.Money.whole(lot.get("attempt",0)) or not Quay.Money.whole(lot.get("stage",0),0,2):return {}
 var src:int=pc.shared_dispatch.site_for(lot.source)
 var dst:int=pc.shared_dispatch.site_for(lot.dest)
 if src<0 or dst<0 or src==dst:return {}
 var shipment:Dictionary={"id":lot.id,"attempt":int(lot.get("attempt",0)),"source":src,"dest":dst,"units":int(lot.units),"fee":int(lot.fee),
  "cargo":str(lot.good).capitalize(),"shared":true,"stage":int(lot.get("stage",0))}
 # Keep new terms out of signed legacy cargo. The supplier can still
 # load directly. A local collection must be priced from the buyer.
 if shipment.stage==0 and lot.has("rate"):
  var terms:=_route_terms(lot)
  if not terms.is_empty():
   if distant(shipment):shipment.gate=terms
   elif terms.origin==dst:shipment.collection=terms
 return shipment

static func distant(lot:Dictionary)->bool:
 var cat=Estimate.R.CONTACTS
 return cat[lot.source].sector!=cat[lot.dest].sector

func _route_terms(lot:Dictionary)->Dictionary:
 var rate:Variant=lot.get("rate")
 if not rate is Dictionary or rate.get("currency")!="cr" or rate.get("unit")!="crate" \
  or not Quay.Money.whole(rate.get("v"),1,1):return {}
 for field in ["base","support","fee","duration","costs","equipment","risk"]:
  if not Quay.Money.whole(rate.get(field)):return {}
 if rate.fee!=lot.fee or rate.support+rate.base!=lot.fee or rate.duration<=0 \
  or rate.costs<=0 or rate.costs>=lot.fee or rate.get("origin") not in [lot.source,lot.dest]:return {}
 if not rate.get("payer") is String or rate.payer.is_empty() or not rate.get("region") is String or rate.region.is_empty():return {}
 if not rate.get("pump") is String or not Estimate.R.services_hulls(pc.shared_dispatch.site_for(rate.pump)):return {}
 # Preserve the exact visible terms for a later manifest comparison. These
 # fields are never trusted for actual burn or sent with a reservation.
 return {"origin":pc.shared_dispatch.site_for(rate.origin),"duration":int(rate.duration),
  "costs":int(rate.costs),"support":int(rate.support),"pump":rate.pump,"payer":rate.payer,"region":rate.region}

func gate_quoted(lot:Dictionary,at:int)->bool:
 return lot.shared and lot.get("gate",{}).get("origin",-1)==at and at in [lot.source,lot.dest]

func can_collect(lot:Dictionary)->bool:
 # Buying at the destination also requires a trip to collect the goods.
 # Recompute against current reserves when the order actually goes out.
 if not distant(lot):
  if not Quay.collection(lot,pc.freight_port()):return true
  return not recommend([lot]).is_empty()
 if not gate_quoted(lot,pc.freight_port()):return false
 var a=pc.ship.flight.avionics
 if not a.enabled[0] or not a.enabled[4] or a.deployed or a.airlock_busy or a.charge>0 or a.transit>0 \
  or a.world.devices.launch_blocker()!="":return false
 var q:=estimate(lot)
 return not q.is_empty() and q.funded and q.net>0 and not q.dry and not q.beyond \
  and q.need<=a.fuel and (q.upfront==0 or q.upfront<=pc.wallet.total())

func suggestion(lot:Dictionary)->String:
 return "Short haul" if lot.get("shared",false) and not distant(lot) else "First job"

func route_label(lot:Dictionary)->String:
 if distant(lot):
  var cat=Estimate.R.CONTACTS
  var hops:=Estimate.R.passage(cat[lot.source].sector,cat[lot.dest].sector).size()
  return Quay.Lang.t("Jumps · %d","contact-signs")%hops
 return pc.desk.t("%.1f km")%(pc.ship.flight.avionics.world.distance_between(lot.source,lot.dest)/1000.)

func manifest() -> Dictionary:
 var w=pc.ship.flight.avionics.world
 var key:String=w.cargo_contract()
 if key!="":return local(w.jobs[key])
 var feed=pc.captain_freight
 if pc.use_shared_freight() and feed.profile==pc.ship.profile and not feed.active.is_empty():
  return network(feed.active)
 return {}

func destination(lot:Dictionary) -> int:
 if lot.is_empty():return -1
 return lot.dest if lot.stage==2 else lot.source

func at_desk() -> Dictionary:
 if pc.visiting() or pc.ship.crew.bridge.guest or pc.ship.flight.remote_helm:return {}
 var lot:=manifest()
 if lot.is_empty() or lot.stage not in [1,2]:return {}
 var site:int=pc.freight_port()
 if site!=destination(lot):return {}
 if lot.shared and Quay.waiting(pc):return {}
 return lot

func starting() -> bool:
 var w=pc.ship.flight.avionics.world
 if pc.visiting() or pc.ship.crew.bridge.guest or not manifest().is_empty():return false
 if not w.record.totals.is_empty() or not w.deliveries.is_empty() or not w.orbital.receipts.is_empty():return false
 return w.orbital.job.is_empty() and w.survey.active<0 and w.passengers()==0 and w.expedition.is_empty()

func cost_to(dest:int) -> int:
 var f=pc.ship.flight
 var ap=f.autopilot
 return ap.fuel_needed(f,f.avionics.CATALOG[dest].sector,ap.contact_goal(f,dest))

# Keep the departure reserve to the next working pump. The autopilot
# knows only its immediate destination. Do not reuse a quote mid-route.
func departure_fuel(direct:int,plan:Dictionary)->int:
 if plan.is_empty() or plan.origin!=pc.freight_port():return direct
 return maxi(direct,plan.need)

# Prefer cargo on this quay, then a paid collection and finally a priced
# gate crossing. Distances in two different sector frames cannot be
# compared. Select between regional jobs using the whole working time.
func recommend(lots:Array,preview:=false) -> Dictionary:
 var a=pc.ship.flight.avionics
 var site:int=pc.freight_port()
 if site<0 or not a.enabled[0] or not a.enabled[4]:return {}
 # The journal can quote a job while the captain's own matrix is in
 # the bag. Promotion, booking and loading keep their normal interlocks.
 var slots=a.world.devices
 if not slots.online() and (not preview or slots.blocked(pc.ship)!=""):return {}
 var best:Dictionary={}
 var shortest:=INF
 var regional:Dictionary={}
 var collection:Dictionary={}
 var pickup_time:=INF
 var fastest:=INF
 var first:Variant=null
 if pc.use_shared_freight():
  var feed=pc.captain_freight
  if Quay.waiting(pc) or not feed.active.is_empty() or Quay._hold_busy(a.world,feed):return {}
  if a.deployed or a.airlock_busy or a.charge>0 or a.transit>0 or slots.launch_blocker()!="":return {}
  var note:Variant=feed.get("freight_outbound")
  if feed.account_enabled() and note is Dictionary and note.get("site")==site and note.get("code")=="ready" and is_same(note.get("priority"),true):
   first=note.get("lot")
 for lot:Dictionary in lots:
  if lot.is_empty() or lot.stage!=0:continue
  var collect:=Quay.collection(lot,site)
  if collect and not Quay.Forwarding.remote(a.world):continue
  if not collect and (lot.source!=site or lot.dest==site):continue
  if lot.fee<=0 or a.CATALOG[site].sector!=a.sector:continue
  var crossing:=distant(lot)
  if crossing and (not best.is_empty() or not gate_quoted(lot,site)):continue
  var distance:float=0. if crossing else a.world.distance_between(lot.source,lot.dest)
  if not lot.shared:
   var w=a.world
   var job:Dictionary=w.jobs.get(str(lot.dest),{})
   if job.is_empty() or job.owner!=-1 or w.ports[str(lot.dest)].credits<w.purchase_total(job):continue
   if job.source!=lot.source or not w.ports.has(str(lot.source)) or not Quay.stock_ready(w,job):continue
  var priority:bool=lot.shared and first is String and lot.id==first
  if distance>=shortest and not priority:continue
  var q:=estimate(lot)
  if q.is_empty() or q.get("fee")!=lot.fee or not q.funded or q.net<=0 or q.beyond or q.dry or q.need>a.fuel:continue
  if collect:
   if q.get("pickup",false) and q.upfront==0 and q.duration<pickup_time:
    collection=lot;pickup_time=q.duration
   continue
  if crossing:
   if q.duration<fastest:
    fastest=q.duration;regional=lot
   continue
  if priority:return lot
  shortest=distance;best=lot
 if not best.is_empty():return best
 return regional if collection.is_empty() else collection

func shared_offer(preview:=false) -> Dictionary:
 if not pc.use_shared_freight():return {}
 var state:=Quay._read(pc,pc.freight_port())
 return state.get("lot",{}) if state.code=="ready" or (preview and state.code=="module") else {}

func promote(rows:Array) -> void:
 if pc.visiting() or pc.ship.crew.bridge.guest:return
 var held:=manifest()
 var chosen:Dictionary={}
 if held.is_empty():
  if not starting():return
  var lots:Array=[]
  for row:Dictionary in rows:
   if row.has("shipment"):lots.append(row.shipment)
  chosen=recommend(lots)
 else:chosen=held
 var pos:=-1
 if not chosen.is_empty():
  pos=rows.find_custom(func(row):return row.get("shipment",{}).get("id")==chosen.id)
 elif pc.desk.selected==0 and pc.ship.flight.avionics.fuel>=1.:
  # One objective and no passengers when the station has no short haul.
  pos=rows.find_custom(func(row):return row.get("plan",{}).get("family")=="recorder" and row.get("blocked","")=="" and cost_to(row.plan.target)<=pc.ship.flight.avionics.fuel)
 if pos<0:return
 var first:Dictionary=rows.pop_at(pos)
 if held.is_empty():
  first.suggested=true
  if chosen.is_empty():first.measure="First job   ·   "+first.measure
 rows.push_front(first)

# The dock already showed a specific pallet and price. Invoke the same
# action as the board only for that exact offer, even after a manifest update.
func handover(shown:Dictionary) -> void:
 if shown.is_empty() or shown!=at_desk():return
 if shown.shared:pc.open_shared_freight(false,false,true)
 else:pc.open_service("jobs")
 var op:="deliver" if shown.stage==2 else "load"
 var i:int=pc.items.find_custom(func(row):return row.get("shipment",{})==shown and row.get("freight_op",row.get("operation",""))==op)
 if i<0:return
 pc.select(i)
 pc.activate()

func ready_to_fly(lot:Dictionary) -> bool:
 var a=pc.ship.flight.avionics
 var id:=destination(lot)
 if lot.stage not in [1,2] or not pc.ship.return_to_dock or not pc.ship.walker.seated:return false
 if pc.freight_port()<0 or id==pc.freight_port() or pc.ship.flight.autopilot.mark_sector>=0:return false
 return (a.arrival_target if a.route>=0 else a.target)==id and lot==manifest()

func clear_result() -> void:
 paid={};result_page=-1

func complete(lot:Dictionary) -> void:
 delivered.emit(pc.ship.profile,lot)
 if not pc.visible or pc.page not in [pc.DECK,pc.BOARD,pc.SHARED_FREIGHT,pc.LOGBOOK,pc.WAREHOUSE]:return
 paid=lot.duplicate();paid.stage=3;result_page=pc.page
 pc.index=0;pc.scroll.scroll_vertical=0

func show_result() -> void:
 if paid.is_empty() or pc.page!=result_page:return
 pc.items.push_front({"name":pc.desk.t("Delivery complete"),"measure":"","body":"","id":"freight-result",
  "symbol":"cargo","shipment":paid,"office":3})

# Network acknowledgements are matched by the feed to the submitted lot and
# stage. Read the previous manifest before the next server refresh replaces it.
func confirmed(pilot:String,id:String,stage:int) -> void:
 var feed=pc.captain_freight
 if pilot!=pc.ship.profile or feed.profile!=pilot or feed.submitted_lot!=id or not pc.use_shared_freight():return
 var lot:=network(feed.active)
 if lot.is_empty() or lot.id!=id or stage!=lot.stage+1:return
 if stage==3:
  var reading:Dictionary=feed.logbook.handover(feed,lot)
  if not reading.is_empty():lot.reading=reading
  complete(lot)

func journal_action(row:Dictionary)->bool:
 if not row.has("shipment"):return false
 var lot:Dictionary=row.shipment
 if lot.stage not in [1,2] or pc.freight_port()==destination(lot):return false
 return pc.page==pc.BOARD or row.get("freight_op")=="track" or row.get("operation") in ["pickup-route","delivery-route"]

func open_journal(shown:Dictionary):
 var current:=manifest()
 if current!=shown or current.get("stage",0) not in [1,2]:
  pc.refresh();return
 var entry:=preload("journal_entries.gd").freight(pc.ship,current)
 pc.ship.menu.desk_journal(entry.key)

func next_step(lot:Dictionary) -> String:
 var at:int=pc.freight_port()
 var source:=Quay.place(pc,lot.source)
 var dest:=Quay.place(pc,lot.dest)
 if lot.stage==3:return pc.desk.t("%d × %s delivered to %s. You can look for another job here.")%[lot.units,pc.desk.t(lot.cargo),dest]
 if lot.stage==2:
  if at==lot.dest:return pc.desk.t("Unload here to receive payment.")
  return pc.desk.t("Fly to %s. The port pays when you unload.")%dest
 if Quay.collection(lot,at) and lot.shared:return Quay.Forwarding.t("The buyer holds the lot for you. Collect at %s and return here.")%source
 if at!=lot.source:return pc.desk.t("Pick up the cargo at %s and deliver it to %s.")%[source,dest]
 if lot.shared and lot.stage==0:return pc.desk.t("Reserve the shipment, then load it here. Unload at %s to get paid.")%dest
 return pc.desk.t("Load %d %s here. Fly to %s and unload for your pay.")%[lot.units,pc.desk.t("unit" if lot.units==1 else "units"),dest]

# Rate components describe the selected contract. Don't add presentation
# fields to the manifest, the reservation packet or the ship's fuel quote.
func rate_note(lot:Dictionary) -> Dictionary:
 if lot.shared:
  for raw in pc.captain_freight.offers:
   if raw is Dictionary and raw.get("id")==lot.id and network(raw)==lot and not _route_terms(raw).is_empty():
    return {"risk":int(raw.rate.risk),"support":int(raw.rate.support)}
 else:
  var w=pc.ship.flight.avionics.world
  var job:Dictionary=w.jobs.get(str(lot.dest),{})
  if not job.is_empty() and job.phase=="open" and w.Board.freight_id(job)==lot.id:
   var rate:Dictionary=w.captain_quote(job,pc.freight_port())
   if rate.fee==lot.fee:return {"risk":rate.risk,"support":rate.support}
 return {}

# Display only. The signed fee is still used for matching and settlement.
func captain_cash(lot:Dictionary,invoice:Dictionary={}) -> String:
 return preload("res://scripts/haul/proceeds.gd").cash(pc,lot,invoice)

func route_risk(lot:Dictionary) -> String:
 if lot.stage==3 or (lot.stage==2 and pc.freight_port()==lot.dest):return ""
 var danger:=false
 if lot.stage==0:
  danger=rate_note(lot).get("risk",0)>0
 elif lot.shared:
  var active:Dictionary=pc.captain_freight.active
  danger=not active.is_empty() and network(active)==lot and not _route_terms(active).is_empty() and active.rate.risk>0
 else:
  danger=Estimate.T.danger(Estimate.R.CONTACTS[lot.source].sector)>0
 return Sheet.label("Pirate risk") if danger else ""

func departure_notice(cost:int,fuel:float) -> String:
 if cost<=fuel:return ""
 if cost>pc.ship.flight.avionics.TANK:return Sheet.label("Check the route with dispatch.")
 return pc.ship.training.trip.payday.freight_text("Refuel first")

func present(row:Dictionary) -> void:
 var lot:Dictionary=row.shipment
 var a=pc.ship.flight.avionics
 var at:int=pc.freight_port()
 var paid_out:bool=lot.stage==3
 if paid_out:row.haul_statement=Sheet.saved(a.world,lot)
 else:row.haul_estimate=estimate(lot)
 if lot.stage==0:row.haul_rate=rate_note(lot)
 var target:int=lot.dest if lot.stage>=2 or at==lot.source else lot.source
 var stage:String=["Available","Reserved","Aboard","Paid"][lot.stage]
 if row.get("suggested",false):stage=suggestion(lot)
 pc.title.text=("%s   × %d"%[pc.desk.t(lot.cargo),lot.units]) if not paid_out else pc.desk.t("Delivery complete")
 if lot.stage==0:
  pc.figures.text=pc.brief.payment(row)
  pc.description.text=pc.brief.task(row)
 else:
  if paid_out:
   pc.figures.text=Sheet.deposit(lot.fee,row.haul_statement)
  else:
   pc.figures.text="%s    ·    %s"%[pc.desk.t("Cargo secured" if lot.stage==2 else stage),captain_cash(lot,row.haul_estimate)]
  pc.description.text=next_step(lot)
  pc.previews.show()
  var strip:=Control.new()
  strip.custom_minimum_size=Vector2(616,157);strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var line:=route_risk(lot)
  strip.draw.connect(draw.bind(strip,lot,line))
  pc.previews.add_child(strip)
 if paid_out:
  pc.action.visible=at>=0 and not pc.visiting()
  pc.action.disabled=false;pc.action.text="Browse local jobs"
  # This result follows a successful save or a matched acknowledgement.
  # A current balance or a savings goal isn't part of that deposit.
  pc.notice.text=""
 elif lot.stage in [1,2] and at!=target and pc.notice.text=="":
  var cost:=departure_fuel(cost_to(target),row.haul_estimate)
  pc.notice.text=departure_notice(cost,a.fuel)
 if journal_action(row):
  pc.action.text="Open journal";return
 if lot.stage==0 and row.has("operation"):pc.action.text="Accept"
 if row.id=="native-freight":
  if pc.page==pc.BOARD:
   var feed=pc.captain_freight
   pc.action.text=["Accept","Load freight","Unload freight"][lot.stage]
   pc.action.disabled=Quay.waiting(pc) or pc.ship.instruments.radio.pending!=""
   if feed.status!="":pc.notice.text=feed.status
  return
 if ready_to_fly(lot):pc.action.text="Back to cockpit"
 if lot.stage==2 and at==lot.dest:pc.action.text="Unload freight"

func draw(c:Control,lot:Dictionary,line:String) -> void:
 var cat=pc.ship.flight.avionics.CATALOG
 var font:=c.get_theme_default_font()
 c.draw_style_box(S.frame(S.BG,S.LINE,0,0,12),Rect2(0,0,616,157))
 var at:int=pc.freight_port()
 var there:bool=lot.stage>=2 and at==lot.dest
 var progress:int=3 if lot.stage==3 else (2 if there else (1 if lot.stage==2 else 0))
 if not line.is_empty():
  c.draw_string(font,Vector2(8,28),line,HORIZONTAL_ALIGNMENT_CENTER,600,19,S.MUTED)
 for i in 23:
  var x:=184+i*11.
  var colour:=S.AQUA if progress>=2 or (progress==1 and x<295) else S.LINE
  if absf(x-308)>28:c.draw_line(Vector2(x,62),Vector2(x+6,62),colour,2.,true)
 S.Icons.draw(c,"ship",Vector2(308,62),32,S.GOLD if progress==1 else S.AQUA)
 for i in 2:
  var info:Dictionary=cat[lot.source if i==0 else lot.dest]
  var centre:=Vector2(145+326*i,62)
  var tone:=S.GOLD if (i==0 and progress==0) or (i==1 and progress==2) else (S.AQUA if (progress>0 and i==0) or progress==3 else S.MUTED)
  c.draw_circle(centre,27,Color(tone,.09))
  c.draw_arc(centre,27,0,TAU,48,tone,1.6,true)
  S.Icons.draw(c,"station" if info.kind=="station" else "island",centre,34,tone)
  var text:=Quay.place(pc,lot.source if i==0 else lot.dest)
  var px:=20 if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x<269 else 16
  c.draw_string(font,Vector2(9+326*i,117),text,HORIZONTAL_ALIGNMENT_CENTER,272,px,S.INK)
  var caption:=("LOADED" if progress>0 else "PICKUP") if i==0 else ("DELIVERED" if progress==3 else "DROP-OFF")
  c.draw_string(font,Vector2(9+326*i,141),pc.desk.t(caption),HORIZONTAL_ALIGNMENT_CENTER,272,15,tone)
