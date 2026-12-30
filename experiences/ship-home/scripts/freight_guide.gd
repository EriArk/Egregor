# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One reading of the real pallet for the mission desk, training and landing.
## Never reserves stock, advances a stage or awards credits.
const S=preload("terminal_style.gd")
signal delivered(pilot:String,shipment:Dictionary)
var pc
var paid:Dictionary={}
var result_page:=-1

func setup(computer) -> void:
 pc=computer
 pc.captain_freight.confirmed.connect(confirmed)

func local(job:Dictionary) -> Dictionary:
 var w=pc.ship.flight.avionics.world
 var service:Dictionary=w.port_service(job.dest)
 var requester:String=service.title if not service.is_empty() and service.inputs.has(job.good) else ""
 return {"requester":requester,"id":w.Board.freight_id(job),"source":job.source,"dest":job.dest,"units":job.units,
  "fee":job.fee,"goods":job.goods_value,"cargo":w.product_name(job.source,job.good),"shared":false,
  "stage":{"open":0,"claimed":1,"aboard":2}[job.phase]}

func network(lot:Dictionary) -> Dictionary:
 if not lot.has_all(["source","dest","good","units","fee","id"]):return {}
 var src:int=pc.shared_dispatch.site_for(lot.source)
 var dst:int=pc.shared_dispatch.site_for(lot.dest)
 if src<0 or dst<0:return {}
 return {"id":lot.id,"attempt":int(lot.get("attempt",0)),"source":src,"dest":dst,"units":int(lot.units),"fee":int(lot.fee),
  "cargo":str(lot.good).capitalize(),"shared":true,"stage":int(lot.get("stage",0))}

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
 var feed=pc.captain_freight
 if lot.shared and (not feed.ready_manifest or feed.writing or feed.site!=site):return {}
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

# Only a funded shipment available here, in this region, with enough fuel.
# Prefer the shortest accessible flight. Never invent a starter consignment.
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
 for lot:Dictionary in lots:
  if lot.is_empty() or lot.source!=site or lot.dest==site or lot.stage!=0:continue
  if a.CATALOG[lot.dest].sector!=a.sector or lot.fee<=0:continue
  var distance:float=a.world.distance_between(site,lot.dest)
  if not lot.shared:
   var w=a.world
   var job:Dictionary=w.jobs.get(str(lot.dest),{})
   if job.is_empty() or job.owner!=-1 or w.ports[str(lot.dest)].credits<w.purchase_total(job):continue
   if w.Board.quantity(w.ports[str(site)],job.good)<job.units:continue
  if distance>=shortest or cost_to(lot.dest)>a.fuel:continue
  shortest=distance;best=lot
 return best

func shared_offer(preview:=false) -> Dictionary:
 var feed=pc.captain_freight
 if not feed.ready_manifest or feed.profile!=pc.ship.profile or feed.site!=pc.freight_port() or feed.service.get("status")=="active":return {}
 return recommend(feed.offers.map(network),preview)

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
 pc.items.push_front({"name":"Delivery complete","measure":"","body":"","id":"freight-result",
  "symbol":"cargo","shipment":paid,"office":3})

# Network acknowledgements are matched by the feed to the submitted lot and
# stage. Read the previous manifest before the next server refresh replaces it.
func confirmed(pilot:String,id:String,stage:int) -> void:
 var feed=pc.captain_freight
 if pilot!=pc.ship.profile or feed.profile!=pilot or feed.submitted_lot!=id or not pc.use_shared_freight():return
 var lot:=network(feed.active)
 if lot.is_empty() or lot.id!=id or stage!=lot.stage+1:return
 if stage==3:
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
 var a=pc.ship.flight.avionics
 var source:String=a.CATALOG[lot.source].name
 var dest:String=a.CATALOG[lot.dest].name
 if lot.stage==3:return pc.desk.t("%d × %s delivered to %s. You can look for another job here.")%[lot.units,pc.desk.t(lot.cargo),dest]
 if lot.stage==2:
  if at==lot.dest:return pc.desk.t("Unload here to receive payment.")
  return pc.desk.t("Fly to %s. The port pays when you unload.")%dest
 if at!=lot.source:return pc.desk.t("Pick up the cargo at %s and deliver it to %s.")%[source,dest]
 if lot.shared and lot.stage==0:return pc.desk.t("Reserve the shipment, then load it here. Unload at %s to get paid.")%dest
 return pc.desk.t("Load %d %s here. Fly to %s and unload for your pay.")%[lot.units,pc.desk.t("unit" if lot.units==1 else "units"),dest]

func present(row:Dictionary) -> void:
 var lot:Dictionary=row.shipment
 var a=pc.ship.flight.avionics
 var at:int=pc.freight_port()
 var paid_out:bool=lot.stage==3
 var target:int=lot.dest if lot.stage>=2 or at==lot.source else lot.source
 var stage:String=["Available","Reserved","Aboard","Paid"][lot.stage]
 if row.get("suggested",false):stage="Short haul" if lot.shared else "First job"
 pc.title.text=("%s   × %d"%[pc.ship.training.trip.payday.t(lot.cargo),lot.units]) if not paid_out else pc.ship.training.trip.payday.t("Delivery complete")
 pc.figures.text="%s    ·    %s%d credits"%[stage,"+" if paid_out else "",lot.fee]
 pc.description.text=next_step(lot)
 if lot.stage==0 and not lot.shared:
  pc.figures.text=stage+"    ·    "+("Local delivery" if a.CATALOG[lot.source].sector==a.CATALOG[lot.dest].sector else "Regional delivery")
  if lot.get("requester","")!="":pc.description.text+="\n"+pc.desk.t("Requested by %s")%pc.desk.t(lot.requester)
  pc.description.text+="\nYour pay: %d credits    ·    Compressed cargo"%lot.fee
 pc.previews.show()
 var strip:=Control.new()
 strip.custom_minimum_size=Vector2(616,157);strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
 strip.draw.connect(draw.bind(strip,lot))
 pc.previews.add_child(strip)
 if paid_out:
  pc.action.visible=at>=0 and not pc.visiting()
  pc.action.disabled=false;pc.action.text="Browse local jobs"
  var pay=pc.ship.training.trip.payday
  if (lot.shared and not pc.captain_freight.ready_manifest) or pc.wallet.pending():
   pc.notice.text=pay.t("Updating balance…")
  elif lot.shared and not pc.captain_freight.account_enabled():
   pc.notice.text=pay.t("Carrier balance · %d cr")%pc.captain_freight.balance
  else:pc.notice.text=pay.t("Balance · %d cr")%pc.wallet.total()
 elif at!=target and pc.notice.text=="":
  var cost:=cost_to(target)
  var heading:bool=(a.arrival_target if a.route>=0 else a.target)==target and pc.ship.flight.autopilot.mark_sector<0
  var nav:="Refuel first" if cost>a.fuel else ("Course set" if heading and lot.stage>0 else "Autopilot")
  var duty=pc.ship.training.trip.payday
  pc.notice.text=duty.t("%s   ·   %d fuel needed   /   %d in tank")%[duty.t(nav),cost,floori(a.fuel)]
 if journal_action(row):
  pc.action.text="Open journal";return
 if lot.stage==0 and row.has("operation"):pc.action.text="Accept"
 if row.id=="native-freight":
  if pc.page==pc.BOARD:
   var feed=pc.captain_freight
   pc.action.text=["Accept","Load freight","Unload freight"][lot.stage]
   pc.action.disabled=feed.writing or not feed.ready_manifest or pc.ship.instruments.radio.pending!=""
   if feed.status!="":pc.notice.text=feed.status
  return
 if ready_to_fly(lot):pc.action.text="Back to cockpit"
 if lot.stage==2 and at==lot.dest:pc.action.text="Unload freight   ·   +%d cr"%lot.fee

func draw(c:Control,lot:Dictionary) -> void:
 var cat=pc.ship.flight.avionics.CATALOG
 var font:=c.get_theme_default_font()
 c.draw_style_box(S.frame(S.BG,S.LINE,0,0,12),Rect2(0,0,616,157))
 var at:int=pc.freight_port()
 var there:bool=lot.stage>=2 and at==lot.dest
 var progress:int=3 if lot.stage==3 else (2 if there else (1 if lot.stage==2 else 0))
 var distance:float=pc.ship.flight.avionics.world.distance_between(lot.source,lot.dest)
 c.draw_string(font,Vector2(212,33),pc.ship.training.trip.payday.t("%.1f km")%(distance/1000.),HORIZONTAL_ALIGNMENT_CENTER,192,17,S.MUTED)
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
  var text:String=info.name
  var px:=20 if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x<269 else 16
  c.draw_string(font,Vector2(9+326*i,117),text,HORIZONTAL_ALIGNMENT_CENTER,272,px,S.INK)
  var caption:=("LOADED" if progress>0 else "PICKUP") if i==0 else ("DELIVERED" if progress==3 else "DROP-OFF")
  c.draw_string(font,Vector2(9+326*i,141),pc.ship.training.trip.payday.t(caption),HORIZONTAL_ALIGNMENT_CENTER,272,15,tone)
