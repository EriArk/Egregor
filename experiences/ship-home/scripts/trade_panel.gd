# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## The directory only links to orders. The warehouse owns the handover,
## and yard bids are for loose salvage in the ship's hold alone.
const BreadDesk=preload("residents/counter.gd")
const Parts=preload("yard_catalog.gd")
const Appraisal=preload("res://scripts/pilot_traits/appraisal.gd")
var price_notes:Dictionary={}
const Words=preload("game_language.gd")
const MARKS:=["tea","modules","scan","fuel"]
const TINTS:=[P.SOFT,P.PEACH,P.LILAC,P.BLUE]
const INKS:=[P.HEAD,HONEY,PLUM,OCEAN]
const SECONDARY:=Rect2(780,474,401,49)
const LOT_AREA:=Rect2(880,190,301,120)
var line:Dictionary={}
var lot:Dictionary={}
var links:Array[Button]=[]
var pinned:Array[int]=[]
var sales:Button
var order:Button
var sales_back:int
var order_id:=""
const Plate=preload("salvage_plate.gd")
var art:=Plate.new()
var miniatures:Array[Control]=[]
var link_second:=-1
var auxiliary:Button

static func caption(source:String)->String:
 return Words.t(source,"quilt-signs")

static func stock_caption(stock:int,reserved:int)->String:
 return caption("%d free   ·   %d reserved")%[stock-reserved,reserved]

static func cargo_label(product:String)->String:
 return Words.t(Words.t(product,"mission"),"dock")

func setup(computer):
 super.setup(computer)
 for i in 3:links.append(hit(Rect2(780,195+96*i,401,86),"",locate.bind(i)))
 sales=hit(Rect2(532,22,198,48),"Sell cargo",open_sales)
 order=hit(SECONDARY,"View shipment",view_order)
 for i in capacity:
  var stamp:=Plate.new()
  add_child(stamp);miniatures.append(stamp)
 add_child(art)

func locate(i:int):
 if i<pinned.size() and pinned[i]>=0:pc.select(pinned[i])

func reset_aux():
 if not auxiliary:return
 var parts:bool=auxiliary==pc.parts_button
 if not parts:auxiliary.text="Call a local hauler"
 auxiliary.remove_theme_font_override("font")
 auxiliary.add_theme_font_size_override("font_size",20 if parts else 22)
 auxiliary.clip_text=false
 auxiliary.position=Vector2(550,608);auxiliary.size=Vector2(310,49)
 S.button(auxiliary,"work" if parts else "cargo",S.GOLD)
 auxiliary=null

func t(source:String)->String:
 return pc.ship.training.trip.payday.t(source)

func present():
 var row:Dictionary=pc.items[pc.index]
 if pc.page in [pc.WAREHOUSE,pc.SHARED_FREIGHT]:pc.ship.training.trip.payday.action(row)
 if pc.action.visible and pc.action.text=="No demand":pc.action.text=caption("No demand")
 sales.accessibility_name=Services.t("Sell cargo")
 order.accessibility_name=Services.t("View shipment")
 line=row.get("production",{})
 lot=row.get("freight_preview",{})
 pinned.clear()
 for i in links.size():
  var b:=links[i]
  b.hide()
  if row.id!="stock":continue
  var j:int=pc.items.find_custom(func(r):
   var preview:Dictionary=r.get("freight_preview",{})
   return preview.get("kind")==i and preview.has("fee"))
  pinned.append(j)
  if j>=0:
   b.accessibility_name=pc.ship.training.trip.payday.heading(pc.items[j].name)
   b.show()
 sales.visible=(pc.page==pc.WAREHOUSE or (pc.page==pc.SHARED_FREIGHT and not pc.manifest_only)) and Parts.eligible(pc)
 order_id=matching_order(row.peer) if row.has("peer") else ""
 order.visible=order_id!=""
 art.visible=row.has("bid") or row.id=="foundry"
 if art.visible:
  art.sku=row.id if row.has("bid") else "hull_scrap"
  art.position=Vector2(780,207) if row.has("bid") else Vector2(923,194)
  art.size=Vector2(88,88) if row.has("bid") else Vector2(115,115)
  art.queue_redraw()
 var b:Button=pc.parts_button if pc.parts_button.visible else pc.collection_button if pc.collection_button.visible else null
 if auxiliary!=b:
  reset_aux()
  if b:
   auxiliary=b
   pc.desk.style_button(b,SECONDARY,"work" if b==pc.parts_button else "cargo")
   b.get_theme_stylebox("normal").bg_color=P.PAPER
 if b:pc.desk.fit_label(b,20)
 if pc.page==pc.LOCAL:
  pc.services_button.visible=pc.terminal<0 and pc.ship.outside and not pc.parts_button.visible
 arrange_counter()
 for i in miniatures.size():
  var stamp=miniatures[i]
  var r:=buttons[i].get_rect()
  stamp.visible=buttons[i].visible and pc.items[first+i].has("bid")
  if stamp.visible:
   stamp.sku=pc.items[first+i].id
   stamp.size=Vector2.ONE*minf(83,r.size.y*.7)
   stamp.position=Vector2(r.position.x+minf(61,r.size.y*.51),r.get_center().y)-stamp.size*.5
   stamp.queue_redraw()

# A network production report can only point at a real matching pallet
# in the same returned manifest, never an inferred local simulation job.
func supply_index(row:Dictionary)->int:
 var feed=pc.captain_freight
 if not feed.ready_manifest or feed.profile!=pc.ship.profile or feed.site!=pc.freight_port():return -1
 for part in row.production.inputs:
  for i in pc.items.size():
   var f:Dictionary=pc.items[i].get("shipment",{})
   if f.get("shared",false) and f.stage<3 and f.dest==feed.site and f.cargo==str(part.good).capitalize():return i
 return -1

func update_link(row:Dictionary):
 var now:int=pc.ship.flight.avionics.world.now
 if link_second==now:return
 link_second=now
 if pc.use_shared_freight():pc.captain_freight.poll(pc.ship.profile,pc.shared_dispatch.port,pc.freight_port())
 if matching_order(row.peer)!=order_id:present()

func matching_order(peer:int)->String:
 if pc.visiting():return ""
 var site:int=pc.local_port()
 var w=pc.ship.flight.avionics.world
 if pc.use_shared_freight():
  var feed=pc.captain_freight
  if not feed.ready_manifest or feed.site!=site or feed.profile!=pc.ship.profile or feed.service.get("status")=="active":return ""
  for item in (feed.offers if feed.active.is_empty() else [feed.active]):
   var f:Dictionary=pc.freight.network(item)
   if not f.is_empty() and site in [f.source,f.dest] and peer in [f.source,f.dest]:return f.id
 else:
  for job in w.jobs.values():
   if site in [job.source,job.dest] and peer in [job.source,job.dest]:return w.Board.freight_id(job)
 return ""

func view_order():
 if pc.page!=pc.LOCAL or not order.visible:return
 var id:=order_id
 if matching_order(pc.items[pc.index].peer)!=id:
  pc.draw_selection();pc.notice.text="Shipment changed. Check the directory again.";return
 pc.memory[pc.LOCAL]=pc.index;pc.return_page=pc.LOCAL
 pc.open_warehouse(false)
 var found:int=pc.items.find_custom(func(r):return r.get("lot")==id)
 if found>=0:pc.select(found)
 else:
  pc.leave_page();pc.notice.text="Shipment no longer listed."

func open_sales():
 if not sales.visible or not Parts.eligible(pc):return
 sales_back=pc.page
 pc.select_page(pc.YARD_SALES)

func populate_sales():
 pc.latest_label.text="Shipyard buyer"
 pc.atlas_count.text=pc.wallet.caption()
 if Parts.eligible(pc):
  pc.latest_label.text=pc.ship.flight.avionics.CATALOG[pc.freight_port()].name
  for sku in Parts.NAMES:
   var count:int=pc.ship.store.drift.stock.get(sku,0)
   if count<=0:continue
   var bid:=Parts.lot(pc,sku)
   pc.items.append({"id":sku,"name":Parts.NAMES[sku],"measure":"%d aboard"%count,"body":"","bid":bid,"aboard":count})
 if pc.items.is_empty():
  pc.add_entry("Nothing to sell","Ship’s hold","Recover ore from asteroids or salvage from wrecks. Take hull scrap to the foundry.","empty")

func quote(row:Dictionary):
 if not row.has("bid"):return
 var bid:Dictionary=row.bid
 var book:=Traits.current(pc.ship)
 if book and book.has("trade","price_memory") and Parts.eligible(pc) and bid==Parts.lot(pc,row.id):
  price_notes=Appraisal.observe(book,price_notes,pc.ship.store.pilot.get_instance_id(),bid,pc.ship.flight.avionics.world.now,int(Time.get_unix_time_from_system()))
 elif not book or not book.has("trade","price_memory"):price_notes={}
 pc.action.show()
 pc.action.disabled=bid.units==0 or pc.wallet.pending()
 pc.action.text="No demand" if bid.units==0 else ("Confirm sale" if pc.confirmation.get("bid")==bid else "Sell × %d"%bid.units)
 if pc.wallet.pending():pc.notice.text=pc.wallet.PENDING

func sell(row:Dictionary):
 var bid:Dictionary=row.bid
 if bid!=Parts.lot(pc,row.id):
  pc.confirmation.clear();pc.refresh();pc.notice.text="Offer changed. Review the new price.";return
 if pc.confirmation.get("bid")!=bid:
  pc.confirmation={"bid":bid.duplicate()};pc.draw_selection();return
 pc.confirmation.clear()
 var result:=Parts.sell(pc,row.id,bid.site,bid.cr,bid.units)
 pc.refresh();pc.notice.text=result

func product_icon(kind:int,product:String)->String:
 return "fish" if product=="Chilled catch" else MARKS[kind]

func product_card(i:int,row:Dictionary):
 var f:Dictionary=row.get("freight_preview",row.get("shipment",{}))
 if not f.is_empty():
  var k:int=f.get("kind",3)
  var label:String=row.name if row.has("freight_preview") else row.measure
  var detail:="%s   × %d"%[cargo_label(t(f.cargo)),f.units]
  var tag:String=row.measure if row.has("freight_preview") else ""
  if f.get("stage")==3:label=t("Delivery complete")
  tile(i,pc.ship.training.trip.payday.heading(label),detail,product_icon(k,f.cargo) if f.has("kind") else "cargo",TINTS[k],INKS[k],t(tag))
 elif row.id=="stock":tile(i,t("Warehouse stock"),pc.ship.training.trip.payday.stock_label(row.measure),"cargo",TINTS[0],INKS[0])
 elif row.has("production"):tile(i,Words.t(row.name,"dock"),Words.t(row.measure,"station"),"work",P.SUN,HONEY)
 elif row.has("bid"):
  var price:int=row.bid.cr
  tile(i,Words.t(row.name,"goods"),caption("%d aboard")%row.aboard,"",P.PAPER,OCEAN,"+"+Services.t("%d cr")%price if price else caption("No demand"))
 elif row.has("peer"):tile(i,row.name,row.measure,"course",P.BLUE,OCEAN)
 else:
  var symbol:String={"stock":"cargo","community":"friends","dispatch":"radio","fuel-supply":"fuel","local-credits":"bag","basket":"tea","warehouse":"cargo","district":"island","industry-board":"work","empty":"cargo"}.get(row.id,row.get("symbol","station"))
  var k:int={"community":0,"basket":0,"local-credits":1,"fuel-supply":3,"foundry":1,"company":2,"dispatch":3}.get(row.id,0)
  var name_tag:=caption(row.name)
  if row.id=="foundry":name_tag=Words.t(row.name,"station")
  elif row.id=="industry-board" or row.get("district_home",false):name_tag=Words.t(row.name,"dock")
  var measure:=Words.t(row.measure,"goods") if row.id=="foundry" else caption(row.measure.get_slice("\n",0))
  tile(i,name_tag,measure,symbol,TINTS[k],INKS[k])

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var title:String={pc.LOCAL:"Trade directory",pc.WAREHOUSE:"Freight exchange",pc.SHARED_FREIGHT:"Carrier network",pc.YARD_SALES:"Sell cargo"}.get(pc.page,"Freight")
 var hints:Array=[]
 if order.visible or pc.collection_button.visible:hints.append(["previous_item","View shipment" if order.visible else "Call hauler"])
 elif pc.parts_button.visible:hints.append(["quick_ship","Sell scrap"])
 if sales.visible:hints.append(["next_item","Sell cargo"])
 paper(t(title),"market" if pc.page in [pc.LOCAL,pc.YARD_SALES] else "cargo",caption(pc.latest_label.text),hints)
 for i in buttons.size():
  if buttons[i].visible:product_card(i,pc.items[first+i])
 if sales.visible:
  P.pill(self,sales.get_rect(),P.SUN,P.CREAM,2)
  S.Icons.draw(self,"bag",Vector2(565,46),24,HONEY)
  centered(647,53,Services.t("Sell cargo"),142,21,HONEY)
 if order.visible:
  P.pill(self,SECONDARY,P.BLUE)
  centered(980,505,Services.t("View shipment"),382,20,OCEAN)
 if row.has("production"):production(row);return
 if row.id=="stock":stockroom(w,row);return
 if not lot.is_empty() or row.has("shipment"):shipment(w,row);return
 if row.has("peer"):partner(w,row);return
 if row.has("bid"):offer(row);return
 if row.id=="foundry":foundry();return
 information(w,row)

func meter(r:Rect2,value:float,limit:float,ink:Color):
 P.pill(self,r,P.RULE)
 var width:=r.size.x*clampf(value/maxf(1,limit),0.,1.)
 if width>0:P.pill(self,Rect2(r.position,Vector2(maxf(width,6),r.size.y)),ink)

func stockroom(w,row:Dictionary):
 heading(caption("Stock on hand"),"cargo")
 var site:int=pc.local_port()
 var port:Dictionary=w.ports[str(site)]
 for i in 3:
  var r:=links[i].get_rect()
  var stock:int=port.stock[i]
  var reserved:int=w.reserved_exports(site,i)
  var label:String=w.product_name(site,i)
  box(r,P.PAPER,P.RULE,18)
  var c:=r.position+Vector2(37,43)
  draw_circle(c,26,TINTS[i],true,-1,true)
  S.Icons.draw(self,product_icon(i,label),c,32,INKS[i])
  P.print_at(self,r.position+Vector2(76,27),cargo_label(label),183,20,INK)
  P.print_at(self,r.position+Vector2(264,27),"%d / %d"%[stock,w.MAX_STOCK],92,19,INKS[i],2)
  meter(Rect2(r.position+Vector2(76,39),Vector2(280,8)),stock,w.MAX_STOCK,INKS[i])
  P.print_at(self,r.position+Vector2(76,70),stock_caption(stock,reserved),280,17,P.MUTED)
  if links[i].visible:S.Icons.draw(self,"next",r.position+Vector2(378,43),22,P.HEAD)
 note(caption("Storage full. Ship goods out to resume production." if "paused" in row.body else "Choose a shipment to see the route and carrier fee." if pinned.max()>=0 else "No shipments here yet. Orders appear when buyers need supplies."))

func shipment(w,row:Dictionary):
 var f:Dictionary=row.get("shipment",lot)
 var kind:int=lot.get("kind",3)
 var stage:int=f.get("stage",-1)
 heading("%s   × %d"%[cargo_label(t(f.cargo)),f.units],product_icon(kind,f.cargo) if not lot.is_empty() else "cargo",TINTS[kind],INKS[kind])
 draw_dashed_line(Vector2(805,224),Vector2(805,306),P.SEA,3.,6.)
 for i in 2:
  var y:=224+i*82
  var here:bool=(f.source if i==0 else f.dest)==pc.freight_port()
  draw_circle(Vector2(805,y),20,P.SOFT if i==0 else P.BLUE,true,-1,true)
  S.Icons.draw(self,"cargo" if i==0 else "pin",Vector2(805,y),25,P.HEAD if i==0 else OCEAN)
  var complete:bool=stage==3 or not f.has("fee")
  var step:String=("Origin" if i==0 else "Received") if complete else ("Loaded" if stage==2 else "Pick up") if i==0 else "Deliver"
  P.print_at(self,Vector2(843,y-7),t(step)+("   ·   "+t("Here") if here else ""),323,17,P.MUTED)
  P.print_at(self,Vector2(843,y+21),w.R.CONTACTS[f.source if i==0 else f.dest].name,338,24,INK)
 divider(352)
 if not f.has("fee"):
  heading_line(373,caption("Delivered by"),f.carrier,P.SOFT,P.HEAD)
  note(caption("Signed receipt"));return
 var mine:=stage>=0
 heading_line(368,t("Paid" if stage==3 else "Your pay on delivery" if mine else "Carrier fee"),("+" if mine else "")+t("%d cr")%f.fee,P.SOFT,P.HEAD)
 var chapter=pc.ship.training.trip.payday
 if chapter.first_order(f) and stage==3 and chapter.shipment_here(f.dest) and chapter.name_for(f.dest)!="":
  centered(980,451,t("%s signed for your shipment.")%chapter.name_for(f.dest),398,18,P.MUTED)
  P.lines(self,Rect2(780,474,401,54),chapter.received_note(f.dest),18,P.HEAD)
  return
 var who:=""
 if stage==0:who="Freight   ·   "+("Loads on acceptance" if not f.shared and pc.freight_port()==f.source else "Reserve for pickup")
 elif stage==1:who="Reserved   ·   Awaiting pickup"
 elif stage==2:who="Cargo secured"
 if not mine:who=caption("Carrier   ·   %s")%lot.carrier if row.has("carrier") else caption("You already have a freight order.")
 if message!="" and pc.collection_button.visible:who=message
 centered(980,451,t(who),398,18,P.MUTED)
 if pc.collection_button.visible or (stage==3 and message.ends_with(pc.atlas_count.text)):return
 var tip:=""
 if stage==1 and pc.freight_port()==f.source:tip="Load before departure."
 elif stage==2 and pc.freight_port()==f.dest:tip="Unload to collect payment."
 note(t(tip))

func heading_line(y:float,label:String,value:String,tone:Color,ink:Color):
 box(Rect2(780,y,401,54),tone,tone,17)
 P.print_at(self,Vector2(795,y+35),label,211,19,ink)
 P.print_at(self,Vector2(1007,y+35),value,159,22,ink,2)

func partner(w,row:Dictionary):
 var site:int=pc.local_port()
 var peer:int=row.peer
 heading(row.name,"course",P.BLUE,OCEAN)
 var distance:float=w.distance_between(site,peer)
 centered(980,218,w.R.range_text(distance)+"   ·   "+caption("%s cruise")%w.R.cruise_time(distance),390,21,OCEAN)
 var y:=244
 for pair in [[site,peer],[peer,site]]:
  var source:int=pair[0];var dest:int=pair[1]
  var kind:int=w.PORTS[source][0]
  if not w.port_service(dest).get("inputs",{w.PORTS[dest][1]:1}).has(kind):continue
  var product:String=w.product_name(source,kind)
  box(Rect2(780,y,401,94),TINTS[kind],TINTS[kind],19)
  S.Icons.draw(self,product_icon(kind,product),Vector2(818,y+47),41,INKS[kind])
  P.print_at(self,Vector2(855,y+38),cargo_label(product),308,22,INK)
  P.print_at(self,Vector2(855,y+69),caption("Send from here" if source==site else "Bring back here"),309,18,INKS[kind])
  y+=108
 if not order.visible:note(caption("Visit with your own ship to take freight." if pc.visiting() else "No matching shipment listed."))
 elif message!="":P.print_at(self,Vector2(780,462),message,401,17,P.HEAD)

func production(row:Dictionary):
 heading(Words.t("Production","station"),"work",P.SUN,HONEY)
 var inputs:Array=line.inputs
 var width:=425./maxi(1,inputs.size())-24.
 for i in inputs.size():
  var part:Dictionary=inputs[i]
  var k:int=pc.ship.flight.avionics.world.GOODS.find(part.good)
  var x:=780+i*(width+24.)
  var ok:bool=part.stock>=part.required
  var low:=Traits.stock_warning(Traits.current(pc.ship),part.stock,part.required)
  box(Rect2(x,197,width,117),P.SUN if low else P.PAPER,P.RULE if ok else RUST,18)
  var mid:=x+width/2.
  S.Icons.draw(self,MARKS[k] if k>=0 else "cargo",Vector2(mid,224),35,INKS[k] if k>=0 else OCEAN)
  centered(mid,264,cargo_label(str(part.good).capitalize()),width-12,21,INK)
  centered(mid,294,caption("%d stock / %d needed")%[part.stock,part.required],width-12,17,P.HEAD if ok else RUST)
  if i:S.Icons.draw(self,"plus",Vector2(x-12,254),20,P.MUTED)
  draw_polyline(PackedVector2Array([Vector2(mid,315),Vector2(mid,342),Vector2(980,342)]),P.RULE,3.,true)
 draw_line(Vector2(980,342),Vector2(980,372),P.RULE,3.)
 P.pill(self,Rect2(908,324,144,36),P.BLUE)
 S.Icons.draw(self,"clock",Vector2(932,342),22,OCEAN)
 centered(993,348,caption("%d s / batch")%line.cycle,105,16,OCEAN)
 box(Rect2(780,371,401,91),P.SOFT,P.SOFT,18)
 S.Icons.draw(self,"cargo",Vector2(820,416),43,P.HEAD)
 P.print_at(self,Vector2(858,405),"+%d   %s"%[line.quantity,caption(line.product)],308,22,P.HEAD)
 P.print_at(self,Vector2(858,435),caption("%d / %d stored")%[line.stock,line.capacity],159,17,INK)
 meter(Rect2(1022,423,137,10),line.stock,line.capacity,P.SEA)
 var detail:String=line.get("note","")
 if detail!="":
  var parts:=detail.split("   ·   ")
  detail=parts[0]
  if parts.size()>3:detail+="\n"+parts[-1]
 note(detail)

static func lot_text(source:String)->String:
 return Words.t(source,"lot-assessment")

static func percent_range(bounds:Vector2i)->String:
 return ("%d"%bounds.x if bounds.x==bounds.y else "%d–%d"%[bounds.x,bounds.y])+"%"

static func assessment_lines(reading:Dictionary)->Array:
 if reading.is_empty():return []
 var rows:=[]
 if reading.has("average"):
  var price:String="%.2f"%reading.average
  if Words.current() in ["ru","es","pt_BR"]:price=price.replace(".",",")
  rows.append([lot_text("Average per unit"),lot_text("≈ %s cr")%price,OCEAN])
 if reading.has("premium"):
  rows.append([lot_text("Premium share"),percent_range(reading.premium),OCEAN])
 if reading.has("taper"):
  rows.append([lot_text("First to last"),lot_text("%d → %d cr")%[reading.taper.x,reading.taper.y],RUST])
 var label:String=lot_text("Lot fill (≤%d)")%reading.capacity
 if reading.loads>1:label=lot_text("Last of %d lots (≤%d)")%[reading.loads,reading.capacity]
 rows.append([label,percent_range(reading.fill),OCEAN])
 return rows

static func assessment_columns(value:String)->Vector2:
 var width:=minf(128.,ceilf(P.face().get_string_size(value,0,-1,18).x)+3.)
 return Vector2(LOT_AREA.size.x-8.-width,width)

# Keep the 88 px plate left of the readings. Four baselines at most,
# between the existing heading and the two exact settlement rows.
func draw_assessment(reading:Dictionary):
 var rows:=assessment_lines(reading)
 var y:=LOT_AREA.get_center().y+6-15*(rows.size()-1)
 for entry:Array in rows:
  var widths:=assessment_columns(entry[1])
  P.print_at(self,Vector2(LOT_AREA.position.x,y),entry[0],widths.x,18,INK)
  P.print_at(self,Vector2(LOT_AREA.end.x-widths.y,y),entry[1],widths.y,18,entry[2],2)
  y+=30

func quoted_lot(row:Dictionary)->bool:
 return row.has("bid") and Parts.eligible(pc) and row.bid==Parts.lot(pc,row.id) and not pc.wallet.pending() and row.aboard==pc.ship.store.drift.stock.get(row.id,0)

func appraisal(row:Dictionary)->Dictionary:
 var detail:={"measurements":{},"previous":{}}
 var book:=Traits.current(pc.ship) if Parts.eligible(pc) else null
 var store=pc.ship.store
 if book:
  detail.measurements=Appraisal.at_yard(book,pc,row)
  var a=pc.ship.flight.avionics
  var old:=Appraisal.previous(book,price_notes,store.pilot.get_instance_id(),row.bid,a.world.now,a.world.Orders.SHIFT)
  if not old.is_empty():
   var stamp_text:=Time.get_datetime_string_from_unix_time(old.utc,true).left(16)
   var site_name:String=a.CATALOG[old.site].name
   detail.previous={"at":stamp_text+"Z","port":site_name,
    "amount":Services.t("%d cr")%old.cr+" / "+Services.t("%d units")%old.units}
 return detail

func offer(row:Dictionary):
 var bid:Dictionary=row.bid
 var review:bool=pc.confirmation.get("bid")==bid
 heading(Services.t("Confirm sale") if review else caption("Buyer’s offer"),"bag",P.SUN,HONEY)
 var detail:=appraisal(row)
 draw_assessment(detail.measurements)
 if not detail.previous.is_empty():
  centered(980,461,"%s  ·  %s  ·  %s"%[detail.previous.at,detail.previous.port,detail.previous.amount],397,16,P.MUTED)
 heading_line(321,caption("Selling"),caption("%d of %d")%[bid.units,row.aboard],P.PAPER,INK)
 heading_line(389,caption("You receive"),"+"+Services.t("%d cr")%bid.cr,P.SOFT,P.HEAD)
 note(caption("The yard has enough stock or lacks funds.") if not bid.units else caption("%d left aboard after this sale.")%(row.aboard-bid.units) if review else caption("This price covers the whole batch."))

func foundry():
 heading(Words.t("Salvage foundry","station"),"work")
 if not pc.previews.get_child_count():note();return
 var view=pc.previews.get_child(0)
 heading_line(318,Words.t("Hull scrap","goods"),caption("%d aboard")%view.count,P.PAPER,INK)
 if view.output!="":
  meter(Rect2(780,392,401,14),view.progress,1,P.SEA)
  centered(980,448,pc.figures.text.get_slice("    /    ",1),394,21,P.HEAD)
 else:
  P.lines(self,Rect2(780,390,401,78),pc.description.text,19,INK)
 if not pc.parts_button.visible:note()

func information(w,row:Dictionary):
 if row.id==BreadDesk.ID:
  heading(row.name,"bag")
  draw_texture_rect(preload("bakehouse/bread_art.gd").plate(),Rect2(775,184,205,128),false)
  centered(1086,238,row.measure,190,22,HONEY)
  P.lines(self,Rect2(994,254,187,70),row.body,18,INK)
  heading_line(329,BreadDesk.t("Local credits"),Services.t("%d cr")%w.captain_credits,P.SOFT,P.HEAD)
  heading_line(394,BreadDesk.t("In your bag"),"%d / %d"%[w.life.meals.get("bread",0),w.life.CAP],P.BLUE,OCEAN)
  note(BreadDesk.t("One loaf restores %d energy.")%w.life.LOAF[3].energy)
  return
 if row.id=="community":
  heading(caption("Community"),"friends",P.SOFT,P.HEAD)
  var town=w.life.town(pc.local_port())
  heading_line(203,caption("Residents"),"%d%%"%town.comfort,P.SOFT,P.HEAD)
  heading_line(268,caption("Habitat"),"%d%%"%town.habitat,P.BLUE,OCEAN)
  var summary:=str(row.body).split("\n")
  if summary.size()>1:summary[1]=summary[1].get_slice("   ·   ",1)
  P.lines(self,Rect2(780,349,401,229),"\n".join(summary),20,INK)
  return
 if row.get("district_home",false):
  var p:Dictionary=w.districts[pc.local_port()]
  heading(caption("Local trade"),"market")
  heading_line(201,caption("Needs"),Words.t(p.imports,"station"),P.PEACH,HONEY)
  heading_line(268,caption("Exports"),cargo_label(p.product),P.SOFT,P.HEAD)
  var details:=str(row.body).split("\n")
  details.remove_at(2);details.remove_at(1)
  P.lines(self,Rect2(780,348,401,166),"\n".join(details),19,INK)
  return
 if row.has("station_pickup"):
  heading(caption("Vessel pickup"),"ship",P.BLUE,OCEAN)
  heading_line(209,Words.t("Carrier fee","payday"),Services.t("%d cr")%row.station_pickup.fee,P.SOFT,P.HEAD)
  P.lines(self,Rect2(780,288,401,160),row.body.get_slice("\n",0),21,INK)
 else:
  heading(Words.t(row.name,"dock") if row.id=="industry-board" else caption(row.name),row.get("symbol","station"),P.BLUE,OCEAN)
  P.lines(self,Rect2(780,208,401,246 if message!="" else 307),caption(pc.description.text),21,INK)
 if message!=pc.description.text:note()
