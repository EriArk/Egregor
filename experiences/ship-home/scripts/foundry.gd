# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One crucible per port, shared between the two recipes in the local campaign.
## Keep work in progress at the yard even when the active hull changes.
const Hold=preload("drift_hold.gd")
const Yard=preload("yard_production.gd")
const Parts=preload("yard_catalog.gd")

static func available(pc) -> bool:
 return Parts.eligible(pc) and pc.local_port()==pc.freight_port()

static func offer(pc,kind:String) -> Dictionary:
 if not available(pc):return {"reason":"Dock your own ship at a shipyard."}
 var w=pc.ship.flight.avionics.world
 if not w.devices.online():return {"reason":w.devices.HINT}
 var site:int=pc.freight_port()
 var port:Dictionary=w.ports[str(site)]
 var stock:Dictionary=pc.ship.store.drift.stock
 if not pc.ship.store.writable:return {"reason":"Save unavailable."}
 if pc.wallet.pending() or pc.captain_freight.writing or pc.workshop.busy:return {"reason":"Wait for the current transfer."}
 if kind=="collect":
  if port.get("melt",{}).get("kind")!="spare" or w.now<port.melt.due:return {"reason":"No spares ready."}
  if stock.get("spares",0)>=2147483647:return {"reason":"Hold full."}
  return {"kind":kind,"site":site,"due":port.melt.due}
 if port.has("melt"):return {"reason":"Foundry in use."}
 if stock.get(Hold.SCRAP,0)<Yard.PLATES:return {"reason":"Recover hull plates from two derelict caches."}
 if kind=="spare":return {"kind":kind,"site":site}
 if kind!="parts":return {"reason":"Unknown mould."}
 # Same reservation rules as normal yard production. The reclaimed
 # alloy replaces the samples, the yard still has to feed its shift.
 if Yard.output_slots(port,w.MAX_STOCK,Yard.SHIPYARD)<1:return {"reason":"Yard full · waiting for collection."}
 if port.stock[0]-w.reserved_exports(site,0)<Yard.INPUTS[0]:return {"reason":"Yard needs provisions."}
 var amount:int=Yard.PLATES*w.goods_unit_price(Yard.COMPONENTS,port.stock[Yard.COMPONENTS])
 var order:Dictionary=w.jobs.get(str(site),{})
 if port.credits-(0 if order.is_empty() else w.purchase_total(order))<amount:return {"reason":"Yard funds reserved for freight."}
 return {"kind":kind,"site":site,"cr":amount}

static func commit(pc,quote:Dictionary) -> String:
 var kind:String=quote.get("kind","")
 if kind=="" or offer(pc,kind)!=quote:return "Order changed · Check the foundry again."
 var h=pc.ship
 var w=h.flight.avionics.world
 var port:Dictionary=w.ports[str(quote.site)]
 var stock:Dictionary=h.store.drift.stock
 var message:=""
 if kind=="collect":
  var deed = preload("pilot_deeds/deeds.gd").watch(h,"foundry")
  var previous:Dictionary=port.melt
  var spares:int=stock.get("spares",0)
  port.erase("melt");stock.spares=spares+1
  if not deed.save():
   port.melt=previous
   if spares>0:stock.spares=spares
   else:stock.erase("spares")
   return "Save failed · Spares held at the foundry."
  return "Drive spares +1 · Cargo"
 var prior_lots:Dictionary={}
 if kind=="parts":
  if w.pay_local(quote.site,quote.cr)!=quote.cr:return "Yard funds reserved."
  prior_lots=w.supply.lots.duplicate(true)
  port.stock[0]-=Yard.INPUTS[0]
  w.supply.draw(quote.site,0,Yard.INPUTS[0])
  message="Sold hull scrap · +%d local cr"%quote.cr
 else:message="Casting · Collect here in %d s"%Yard.MELT_TIME
 stock[Hold.SCRAP]-=Yard.PLATES
 port.melt={"kind":kind,"due":w.now+Yard.MELT_TIME}
 if not h.store.save(h.rows):
  port.erase("melt");stock[Hold.SCRAP]+=Yard.PLATES
  if kind=="parts":
   w.supply.lots=prior_lots
   port.stock[0]+=Yard.INPUTS[0];w.undo_local_payment(quote.site,quote.cr)
  return "Save failed · Materials returned."
 return message

static func status(port:Dictionary,now:int) -> String:
 if not port.has("melt"):return "Ready"
 var m:Dictionary=port.melt
 if m.kind=="assembling":return "Assembly   ·   %d s"%(port.batch_due-now)
 if m.due>now:return "Melting   ·   %d s"%(m.due-now)
 return "Ready to collect" if m.kind=="spare" else "Alloy ready   ·   Next assembly shift"
