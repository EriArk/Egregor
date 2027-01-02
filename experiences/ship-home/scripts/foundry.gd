# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One crucible per port, shared between the two recipes in the local campaign.
## Keep work in progress at the yard even when the active hull changes.
const Hold=preload("drift_hold.gd")
const Yard=preload("yard_production.gd")
const Parts=preload("yard_catalog.gd")
const Bid=preload("shore_income/foundry_bid.gd")
const Lang=preload("game_language.gd")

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
 if kind=="spare":
  if stock.get("spares",0)>=2147483647:return {"reason":"Hold full."}
  return {"kind":kind,"site":site}
 if kind!="parts":return {"reason":"Unknown mould."}
 return Bid.parts(w,site)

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
  message=Lang.t("Sold hull scrap · +%d local cr","foundry")%quote.cr
 else:message=Lang.t("Casting · Collect here in %d s","foundry")%Yard.MELT_TIME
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
 if not port.has("melt"):return Lang.t("Ready","foundry")
 var m:Dictionary=port.melt
 if m.kind=="assembling":return Lang.t("Assembly   ·   %d s","foundry")%(port.batch_due-now)
 if m.due>now:return Lang.t("Melting   ·   %d s","foundry")%(m.due-now)
 return Lang.t("Ready to collect","foundry") if m.kind=="spare" else Lang.t("Alloy ready   ·   Next assembly shift","foundry")
