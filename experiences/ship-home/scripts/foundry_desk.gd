# SPDX-License-Identifier: GPL-3.0-or-later
extends "salvage_plate.gd"
## The station bench, dock service and cargo entry all open this card.
const F=preload("foundry.gd")
var count:int
var output:String
var progress:float
var amount:int
var price:int

static func cargo(pc) -> void:
 pc.action.show()
 pc.action.disabled=pc.ship.crew.bridge.guest or pc.visiting() or pc.ship.flight.remote_helm
 pc.action.text="Open foundry" if F.available(pc) else "Find shipyard"
 pc.notice.text="Hull scrap stays aboard this ship."

static func locate(pc) -> void:
 if F.available(pc):
  pc.memory[pc.page]=pc.index;pc.return_page=pc.page
  pc.open_deck_station("foundry")
  return
 var a=pc.ship.flight.avionics
 var destination:=-1
 for site:int in a.world.PORTS:
  if not a.world.is_yard(site):continue
  if destination<0 or a.CATALOG[site].sector==a.sector:destination=site
  if a.CATALOG[site].sector==a.sector:break
 pc.notice.text=a.reply if destination>=0 and a.navigate_to(destination) else "Route unavailable."

static func display(pc) -> void:
 pc.reference_slide.hide();pc.slide_caption.hide()
 if not F.available(pc):
  pc.confirmation.clear();pc.notice.text="Dock your ship here to recycle.";return
 var w=pc.ship.flight.avionics.world
 var site:int=pc.freight_port()
 var port:Dictionary=w.ports[str(site)]
 pc.service_second=w.now
 var view:=new()
 view.custom_minimum_size=Vector2(604,164)
 pc.previews.show();pc.previews.add_child(view)
 view.count=pc.ship.store.drift.stock.get(F.Hold.SCRAP,0)
 view.amount=F.Yard.PLATES
 var m:Dictionary=port.get("melt",{})
 view.output=m.get("kind","")
 var sell:=F.offer(pc,"parts")
 view.price=sell.get("cr",0)
 pc.figures.text="%s    /    %s"%[w.R.CONTACTS[site].name,F.status(port,w.now)]
 pc.description.text="Sell two plates to supply the yard or cast a spare for the Kite. Melting takes %d s."%F.Yard.MELT_TIME
 pc.action.disabled=true
 if not m.is_empty():
  view.progress=clampf(1.-float(m.due-w.now)/F.Yard.MELT_TIME,0.,1.)
  pc.confirmation.clear()
  if m.kind=="spare":
   pc.description.text="Your drive spares stay here until collection. You can leave and return in any of your ships."
   if m.due<=w.now:
    var pickup:=F.offer(pc,"collect")
    pc.action.show();pc.action.text="Collect drive spares";pc.action.disabled=pickup.has("reason")
    pc.notice.text=pickup.get("reason","Collect into the current ship’s hold.")
  else:
   pc.description.text="The yard has paid for the scrap and set aside two provisions. Four components will enter local freight stock."
   pc.notice.text="No pickup needed. The yard completes the order while you travel."
  return
 var own:=F.offer(pc,"spare")
 pc.action.show();pc.action.disabled=own.has("reason")
 pc.action.text="Cast spare · 2 scrap"
 pc.notice.text=own.get("reason",sell.get("reason","Local campaign   ·   One mould at a time"))
 if not sell.has("reason"):pc.offer_parts(sell,"Sell 2 scrap · +%d cr"%view.price)
 if pc.confirmation.has("yard"):
  if pc.confirmation.yard!=sell:
   pc.confirmation.clear();pc.notice.text="Order changed · Check price again."
  else:
   pc.parts_button.hide();pc.notice.size.x=800
   pc.notice.text="Sell two plates for component production? You keep the credits."
   pc.action.text="Confirm sale · +%d cr"%view.price
 elif pc.confirmation.has("cast"):
  if pc.confirmation.cast!=own:pc.confirmation.clear()
  else:
   pc.parts_button.hide();pc.notice.size.x=800
   pc.notice.text="Use two plates and collect the spare here after %d s?"%F.Yard.MELT_TIME
   pc.action.text="Confirm casting"

static func activate(pc) -> void:
 if not F.available(pc):return
 var port:Dictionary=pc.ship.flight.avionics.world.ports[str(pc.freight_port())]
 var quote:Dictionary=pc.confirmation.get("yard",pc.confirmation.get("cast",{}))
 if quote.is_empty():
  if port.has("melt"):quote=F.offer(pc,"collect")
  else:
   pc.confirmation={"cast":F.offer(pc,"spare")}
   pc.draw_selection();return
 var result:=F.commit(pc,quote)
 pc.confirmation.clear()
 pc.draw_selection();pc.notice.text=result

func caption(x:int,y:int,label:String,tint:Color) -> void:
 draw_string(get_theme_default_font(),Vector2(x-99,y),label,HORIZONTAL_ALIGNMENT_CENTER,198,19,tint)

func _draw() -> void:
 var pending:=output!=""
 var left:=Color("f4be84")
 var right:=Deck.AQUA
 var a:=right if output in ["","spare"] else Deck.MUTED
 var b:=left if output!="spare" else Deck.MUTED
 var width:=size.x
 for i in 3:
  var x:=width*(i+.5)/3.
  var c:Color=[b,Deck.INK,a][i]
  draw_rect(Rect2(x-92,2,184,145),Color(c,.055))
  draw_line(Vector2(x-92,2),Vector2(x+92,2),Color(c,.54),2)
 icon("spares",Vector2(5.*width/6.,47),36)
 icon("hull_scrap",Vector2(width*.5,47),38)
 Deck.Icons.draw(self,"modules",Vector2(width/6.,47),49,b)
 caption(5.*width/6.,101,"Drive spares ×1",a)
 caption(5.*width/6.,129,"Your ship",a)
 caption(width*.5,101,"Hull scrap ×%d"%amount,Deck.INK)
 caption(width*.5,129,"%d aboard"%count,Deck.AQUA if count>=amount else Deck.GOLD)
 caption(width/6.,101,"Components ×4",b)
 caption(width/6.,129,"Yard stock" if not price else "+%d local cr"%price,b)
 if pending:
  draw_rect(Rect2(0,155,width,4),Color(left,.18))
  draw_rect(Rect2(0,155,width*progress,4),left)
