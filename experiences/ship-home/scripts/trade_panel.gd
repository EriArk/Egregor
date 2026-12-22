# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The directory only links to orders. The warehouse owns the handover,
## and yard bids are for loose salvage in the ship's hold alone.
const Parts=preload("yard_catalog.gd")
const MARKS:=["tea","modules","scan","fuel"]
const TINTS:=[P.SOFT,P.PEACH,P.LILAC,P.BLUE]
const INKS:=[P.HEAD,HONEY,PLUM,OCEAN]
const SECONDARY:=Rect2(780,474,401,49)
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

func setup(computer):
 super.setup(computer)
 for i in 3:links.append(hit(Rect2(780,195+96*i,401,86),"",locate.bind(i)))
 sales=hit(Rect2(532,22,198,48),"Sell cargo",open_sales)
 order=hit(SECONDARY,"View shipment",view_order)
 for i in capacity:
  var stamp:=Plate.new()
  add_child(stamp);miniatures.append(stamp)
 add_child(art);art.size=Vector2(115,115);art.position=Vector2(923,194)

func locate(i:int):
 if i<pinned.size() and pinned[i]>=0:pc.select(pinned[i])

func reset_aux():
 if not auxiliary:return
 var parts:bool=auxiliary==pc.parts_button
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
   b.accessibility_name=pc.items[j].name
   b.show()
 sales.visible=(pc.page==pc.WAREHOUSE or (pc.page==pc.SHARED_FREIGHT and not pc.manifest_only)) and Parts.eligible(pc)
 order_id=matching_order(row.peer) if row.has("peer") else ""
 order.visible=order_id!=""
 art.visible=row.has("bid") or row.id=="foundry"
 if art.visible:
  art.sku=row.id if row.has("bid") else "hull_scrap"
  art.queue_redraw()
 var b:Button=pc.parts_button if pc.parts_button.visible else pc.collection_button if pc.collection_button.visible else null
 if auxiliary!=b:
  reset_aux()
  if b:
   auxiliary=b
   pc.desk.style_button(b,SECONDARY,"work" if b==pc.parts_button else "cargo")
   b.get_theme_stylebox("normal").bg_color=P.PAPER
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
  var detail:="%s   × %d"%[t(f.cargo),f.units]
  var tag:String=row.measure if row.has("freight_preview") else ""
  if f.get("stage")==3:label=t("Delivery complete")
  tile(i,pc.ship.training.trip.payday.heading(label),detail,product_icon(k,f.cargo) if f.has("kind") else "cargo",TINTS[k],INKS[k],t(tag))
 elif row.id=="stock":tile(i,t("Warehouse stock"),pc.ship.training.trip.payday.stock_label(row.measure),"cargo",TINTS[0],INKS[0])
 elif row.has("production"):tile(i,row.name,row.measure,"work",P.SUN,HONEY)
 elif row.has("bid"):
  var price:int=row.bid.cr
  tile(i,row.name,row.measure,"",P.PAPER,OCEAN,"+%d cr"%price if price else "No demand")
 elif row.has("peer"):tile(i,row.name,row.measure,"course",P.BLUE,OCEAN)
 else:
  var symbol:String={"stock":"cargo","community":"friends","dispatch":"radio","fuel-supply":"fuel","local-credits":"bag","basket":"tea","warehouse":"cargo","district":"island","industry-board":"work","empty":"cargo"}.get(row.id,row.get("symbol","station"))
  var k:int={"community":0,"basket":0,"local-credits":1,"fuel-supply":3,"foundry":1,"company":2,"dispatch":3}.get(row.id,0)
  tile(i,row.name,row.measure.get_slice("\n",0),symbol,TINTS[k],INKS[k])

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var title:String={pc.LOCAL:"Trade directory",pc.WAREHOUSE:"Freight exchange",pc.SHARED_FREIGHT:"Carrier network",pc.YARD_SALES:"Sell cargo"}.get(pc.page,"Freight")
 paper(t(title),"market" if pc.page in [pc.LOCAL,pc.YARD_SALES] else "cargo",pc.latest_label.text)
 for i in buttons.size():
  if buttons[i].visible:product_card(i,pc.items[first+i])
 var keys=pc.ship.prompts
 var pad:bool=keys.gamepad
 var foot:=Vector2(524,P.FOOTER.get_center().y)
 if sales.visible:
  P.pill(self,sales.get_rect(),P.SUN,P.CREAM,2)
  S.Icons.draw(self,"bag",Vector2(565,46),24,HONEY)
  centered(647,53,t("Sell cargo"),142,21,HONEY)
  P.hint(self,Vector2(814,foot.y),keys.glyph("next_item") if pad else "]",t("Sell cargo"),pad)
 if order.visible:
  P.pill(self,SECONDARY,P.BLUE)
  centered(980,505,"View shipment",382,20,OCEAN)
 if order.visible or pc.collection_button.visible:
  P.hint(self,foot,keys.glyph("previous_item") if pad else "[","View shipment" if order.visible else "Call hauler",pad)
 elif pc.parts_button.visible:P.hint(self,foot,keys.glyph("quick_ship"),"Sell scrap",pad)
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
 heading("Stock on hand","cargo")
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
  P.print_at(self,r.position+Vector2(76,27),label,183,20,INK)
  P.print_at(self,r.position+Vector2(264,27),"%d / %d"%[stock,w.MAX_STOCK],92,19,INKS[i],2)
  meter(Rect2(r.position+Vector2(76,39),Vector2(280,8)),stock,w.MAX_STOCK,INKS[i])
  P.print_at(self,r.position+Vector2(76,70),"%d free   ·   %d reserved"%[stock-reserved,reserved],280,17,P.MUTED)
  if links[i].visible:S.Icons.draw(self,"next",r.position+Vector2(378,43),22,P.HEAD)
 note("Storage full. Ship goods out to resume production." if "paused" in row.body else "Choose a shipment to see the route and carrier fee." if pinned.max()>=0 else "No shipments here yet. Orders appear when buyers need supplies.")

func shipment(w,row:Dictionary):
 var f:Dictionary=row.get("shipment",lot)
 var kind:int=lot.get("kind",3)
 var stage:int=f.get("stage",-1)
 heading("%s   × %d"%[t(f.cargo),f.units],product_icon(kind,f.cargo) if not lot.is_empty() else "cargo",TINTS[kind],INKS[kind])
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
  heading_line(373,"Delivered by",f.carrier,P.SOFT,P.HEAD)
  note("Signed receipt");return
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
 if not mine:who="Carrier   ·   "+lot.carrier if row.has("carrier") else "You already have a freight order."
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
 centered(980,218,w.R.range_text(distance)+"   ·   "+w.R.cruise_time(distance)+" cruise",390,21,OCEAN)
 var y:=244
 for pair in [[site,peer],[peer,site]]:
  var source:int=pair[0];var dest:int=pair[1]
  var kind:int=w.PORTS[source][0]
  if not w.port_service(dest).get("inputs",{w.PORTS[dest][1]:1}).has(kind):continue
  var product:String=w.product_name(source,kind)
  box(Rect2(780,y,401,94),TINTS[kind],TINTS[kind],19)
  S.Icons.draw(self,product_icon(kind,product),Vector2(818,y+47),41,INKS[kind])
  P.print_at(self,Vector2(855,y+38),product,308,22,INK)
  P.print_at(self,Vector2(855,y+69),"Send from here" if source==site else "Bring back here",309,18,INKS[kind])
  y+=108
 if not order.visible:note("Visit with your own ship to take freight." if pc.visiting() else "No matching shipment listed.")

func production(row:Dictionary):
 heading("Production","work",P.SUN,HONEY)
 var inputs:Array=line.inputs
 var width:=425./maxi(1,inputs.size())-24.
 for i in inputs.size():
  var part:Dictionary=inputs[i]
  var k:int=pc.ship.flight.avionics.world.GOODS.find(part.good)
  var x:=780+i*(width+24.)
  var ok:bool=part.stock>=part.required
  box(Rect2(x,197,width,117),P.PAPER,P.RULE if ok else RUST,18)
  var mid:=x+width/2.
  S.Icons.draw(self,MARKS[k] if k>=0 else "cargo",Vector2(mid,224),35,INKS[k] if k>=0 else OCEAN)
  centered(mid,264,str(part.good).capitalize(),width-12,21,INK)
  centered(mid,294,"%d stock / %d needed"%[part.stock,part.required],width-12,17,P.HEAD if ok else RUST)
  if i:S.Icons.draw(self,"plus",Vector2(x-12,254),20,P.MUTED)
  draw_polyline(PackedVector2Array([Vector2(mid,315),Vector2(mid,342),Vector2(980,342)]),P.RULE,3.,true)
 draw_line(Vector2(980,342),Vector2(980,372),P.RULE,3.)
 P.pill(self,Rect2(908,324,144,36),P.BLUE)
 S.Icons.draw(self,"clock",Vector2(932,342),22,OCEAN)
 centered(993,348,"%d s / batch"%line.cycle,105,16,OCEAN)
 box(Rect2(780,371,401,91),P.SOFT,P.SOFT,18)
 S.Icons.draw(self,"cargo",Vector2(820,416),43,P.HEAD)
 P.print_at(self,Vector2(858,405),"+%d   %s"%[line.quantity,line.product],308,22,P.HEAD)
 P.print_at(self,Vector2(858,435),"%d / %d stored"%[line.stock,line.capacity],159,17,INK)
 meter(Rect2(1022,423,137,10),line.stock,line.capacity,P.SEA)
 var detail:String=line.get("note","")
 if detail!="":
  var parts:=detail.split("   ·   ")
  detail=parts[0]
  if parts.size()>3:detail+="\n"+parts[-1]
 note(detail)

func offer(row:Dictionary):
 var bid:Dictionary=row.bid
 var review:bool=pc.confirmation.get("bid")==bid
 heading("Confirm sale" if review else "Buyer’s offer","bag",P.SUN,HONEY)
 heading_line(321,"Selling","%d of %d"%[bid.units,row.aboard],P.PAPER,INK)
 heading_line(389,"You receive","+%d cr"%bid.cr,P.SOFT,P.HEAD)
 note("The yard has enough stock or lacks funds." if not bid.units else "%d left aboard after this sale."%(row.aboard-bid.units) if review else "This price covers the whole batch.")

func foundry():
 heading("Salvage foundry","work")
 if not pc.previews.get_child_count():note();return
 var view=pc.previews.get_child(0)
 heading_line(318,"Hull scrap","%d aboard"%view.count,P.PAPER,INK)
 if view.output!="":
  meter(Rect2(780,392,401,14),view.progress,1,P.SEA)
  centered(980,448,pc.figures.text.get_slice("    /    ",1),394,21,P.HEAD)
 else:
  P.lines(self,Rect2(780,390,401,78),pc.description.text,19,INK)
 if not pc.parts_button.visible:note()

func information(w,row:Dictionary):
 if row.id=="community":
  heading("Community","friends",P.SOFT,P.HEAD)
  var town=w.life.town(pc.local_port())
  heading_line(203,"Residents","%d%%"%town.comfort,P.SOFT,P.HEAD)
  heading_line(268,"Habitat","%d%%"%town.habitat,P.BLUE,OCEAN)
  var summary:=str(row.body).split("\n")
  if summary.size()>1:summary[1]=summary[1].get_slice("   ·   ",1)
  P.lines(self,Rect2(780,349,401,229),"\n".join(summary),20,INK)
  return
 if row.get("district_home",false):
  var p:Dictionary=w.districts[pc.local_port()]
  heading("Local trade","market")
  heading_line(201,"Needs",p.imports,P.PEACH,HONEY)
  heading_line(268,"Exports",p.product,P.SOFT,P.HEAD)
  var details:=str(row.body).split("\n")
  details.remove_at(2);details.remove_at(1)
  P.lines(self,Rect2(780,348,401,166),"\n".join(details),19,INK)
  return
 if row.has("station_pickup"):
  heading("Vessel pickup","ship",P.BLUE,OCEAN)
  heading_line(209,"Carrier fee","%d cr"%row.station_pickup.fee,P.SOFT,P.HEAD)
  P.lines(self,Rect2(780,288,401,160),row.body.get_slice("\n",0),21,INK)
 else:
  heading(row.name,row.get("symbol","station"),P.BLUE,OCEAN)
  P.lines(self,Rect2(780,208,401,246 if message!="" else 307),pc.description.text,21,INK)
 if message!=pc.description.text:note()
