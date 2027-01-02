# SPDX-License-Identifier: GPL-3.0-or-later
extends "outfit_diagram.gd"
## Compare both vessels at pad scale, using stills of the in-game hulls.
## Opening the comparison never needs another 3D world or a network request.
const Fleet=preload("fleet.gd")
const Pricing=preload("yard_pricing/labels.gd")
const Words=preload("yard_finance/words.gd")
const PLATES={"saucer":preload("res://assets/ship/saucer.webp"),"bison":preload("res://assets/ship/bison.webp")}
var current:String
var selectors:Array[Button]=[]
var module_buttons:Array[Button]=[]
var module_rows:Array[Dictionary]=[]
var focus_slot:=-1

func setup(computer):
 super.setup(computer)
 for b in get_children():module_buttons.append(b)
 for i in Fleet.MODELS.size():
  var w:=1204./Fleet.MODELS.size()
  selectors.append(hit(Rect2(42+i*w,87,w-10,71),Fleet.MODELS.values()[i].title,pc.select.bind(i)))

func choose_slot(i:int):
 if pc.page!=pc.FLEET or not pc.visible or pc.ship.store.model!=selected or pc.items[pc.index].id!=selected:return
 focus_slot=i
 pc.memory[pc.FLEET]=pc.index;pc.return_page=pc.FLEET
 pc.open(2,i)

func select_module(dir:Vector2i)->bool:
 if current!=selected:return false
 if focus_slot<0:
  if dir.y<=0:return false
  focus_slot=0
 elif dir.y<0 and focus_slot%3==0:focus_slot=-1
 elif dir.x:focus_slot=focus_slot%3+(3 if dir.x>0 else 0)
 else:focus_slot=clampi(focus_slot+dir.y,0 if focus_slot<3 else 3,2 if focus_slot<3 else 5)
 pc.draw_selection()
 return true


static func list(pc) -> void:
 var s=pc.ship.store
 for key in Fleet.MODELS:
  var model:Dictionary=Fleet.MODELS[key]
  var state:String="On contract" if pc.ship.flight.avionics.world.company.reserved()==key else "Current ship" if s.model==key else "Parked" if s.parked.has(key) else Pricing.money(model.price)
  if state=="Current ship":state=Words.t(state)
  elif state in ["On contract","Parked"]:state=Pricing.L.t(state,"workrooms")
  pc.add_entry(model.title+"   ·   "+state,Pricing.L.t(model.role,"workrooms"),"",key)
  pc.items.back().status=state
  pc.items.back().yard_port=pc.latest_label.text
  pc.items.back().symbol="cargo" if key==Fleet.INDUSTRIAL else "ship"

# Boarding is always free. A purchase review binds the exact unit, site,
# configuration and split of spendable funds. A balance change cancels it.
static func quote(pc,id:String) -> Dictionary:
 var store=pc.ship.store
 var order:={"vessel":id,"from":store.model,"at":pc.freight_port(),"price":0}
 if Fleet.owned(store,id):return order
 if id not in Fleet.SELLABLE:return {}
 var q:=Fleet.Rates.quote(id)
 var cash:int=pc.ship.flight.avionics.world.captain_credits
 var funds:=Fleet.Rates.compare(q.price,cash,pc.wallet.total())
 if funds.is_empty():return {}
 order.merge({"price":q.price,"yard_quote":q,"funds":funds,"profile":pc.ship.profile,
  "account":pc.captain_freight.account_id if funds.account_due>0 else ""},true)
 return order

static func access_block(pc,id:String) -> String:
 if pc.wallet.pending():return Pricing.t(pc.wallet.PENDING)
 if Fleet.owned(pc.ship.store,id):return Fleet.boarding_block(pc,id,true)
 return Pricing.t(Fleet.purchase_block(pc,id))

static func blocked(pc,id:String,order:Dictionary={}) -> String:
 var reason:=access_block(pc,id)
 if reason!="" or Fleet.owned(pc.ship.store,id):return reason
 if order.is_empty():order=quote(pc,id)
 if order.is_empty():return Pricing.L.t("Review the new quote.","ship-receipts")
 var missing:int=order.funds.missing
 return Pricing.t("Need %s more.")%Pricing.money(missing) if missing>0 else ""

func show_balance():
 # The adjacent wallet badge already handles account status and pending payments.
 var cash:int=pc.ship.flight.avionics.world.captain_credits
 var port:String=pc.items[pc.index].yard_port
 if finance_desk(pc):port=pc.TradePanel.address(port)
 pc.latest_label.text=port+" · "+Pricing.t("Cash %s")%Pricing.money(cash)

static func finance_desk(pc) -> bool:
 var panel=pc.get("instrument")
 return panel is Object and panel.has_method("finance_action")

func present():
 var id:String=pc.items[pc.index].id
 if selected!=id:focus_slot=-1
 for b in module_buttons:b.visible=id==pc.ship.store.model
 var s=pc.ship.store
 current=s.model;selected=id
 var owned:=Fleet.owned(s,id)
 var next:Dictionary=Fleet.MODELS[id]
 var order:=quote(pc,id)
 var reason:=access_block(pc,id)
 var unavailable:bool=reason!="" or order.is_empty() or (not owned and not order.funds.can_pay)
 if not (pc.confirmation.has("finance") and finance_desk(pc)):
  if pc.confirmation!=order or unavailable:pc.confirmation.clear()
 var review:bool=not pc.confirmation.is_empty()
 pc.figures.hide();pc.description.hide()
 pc.title.text=next.title+"   ·   "+Pricing.L.t(next.role,"workrooms")
 pc.action.visible=id!=current;pc.action.disabled=unavailable
 if owned:pc.action.text=(Words.t("Confirm change") if review else Words.t("Board %s")%next.title)
 else:pc.action.text=Pricing.t("Confirm purchase · %s" if review else "Buy and park · %s")%Pricing.money(next.price)
 pc.notice.text=reason
 if id==current:
  module_rows.clear()
  for key in Parts.KITS:
   var item:Dictionary=pc.module_row(key)
   item.name=Pricing.L.t(Parts.FITTINGS[key].name,"devices")
   item.body=Pricing.L.t(Parts.FITTINGS[key].effect,"devices")
   module_rows.append(item)
  pc.action.show();pc.action.disabled=false;pc.action.text=Words.t("Open outfitting")
  pc.notice.text=Words.t("Choose a module to see what it does.")
 elif owned:
  if reason=="":pc.notice.text=Words.t("Cargo and furniture stay on each ship.")
 elif reason=="" and order.has("yard_quote"):
  pc.notice.text=Words.benefit(next) if order.funds.can_pay else Pricing.t("Need %s more.")%Pricing.money(order.funds.missing)
 show_balance()
 queue_redraw()

static func activate(pc,id:String) -> void:
 if finance_desk(pc) and pc.instrument.finance_action(id):return
 if id==pc.ship.store.model:
  pc.yard.choose_slot(maxi(pc.yard.focus_slot,0));return
 var order:=quote(pc,id)
 var why:=blocked(pc,id,order)
 if why!="":pc.refresh();pc.notice.text=why;return
 # Step out through the ordinary chair animation before showing a fresh
 # boarding review. No purchase, refit or loan needs the captain to stand.
 if order.price==0 and pc.ship is Node3D and pc.ship.walker.seated:
  pc.ship.hull_fit.step_off(pc,order)
  return
 if pc.confirmation!=order:pc.confirmation=order;pc.draw_selection();return
 pc.confirmation.clear()
 var result:String=Fleet.change(pc,id) if order.price==0 else pc.wallet.pay(id,order.at)
 pc.refresh();pc.notice.text=result

func _draw():
 if not visible or pc.page!=pc.FLEET:return
 text(Vector2(470,42),pc.latest_label.text,606,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 text(Vector2(470,68),pc.atlas_count.text,606,17,S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in selectors.size():
  var row:Dictionary=pc.items[i]
  var r:=selectors[i].get_rect()
  var active:bool=i==pc.index
  var tint:=S.AQUA if row.id==current else S.GOLD
  box(r,S.BG.lerp(tint,.18 if active else .04),tint if active else S.LINE,15,2 if active else 1)
  draw_circle(r.position+Vector2(39,35),24,tint)
  S.Icons.draw(self,row.symbol,r.position+Vector2(39,35),29,WELL)
  text(r.position+Vector2(80,32),Fleet.MODELS[row.id].title,r.size.x-252,24,S.INK)
  text(r.position+Vector2(80,56),row.measure,r.size.x-252,17,S.MUTED)
  text(r.position+Vector2(r.size.x-195,42),row.status,173,19,tint,HORIZONTAL_ALIGNMENT_RIGHT)
 if selected==current:
  draw_layout(module_rows,focus_slot,PLATES[current])
  box(Rect2(42,464,1194,122),WELL,S.LINE,17)
  var k:String=module_rows[focus_slot].id if focus_slot>=0 else ""
  S.Icons.draw(self,Parts.FITTINGS[k].icon if k!="" else "modules",Vector2(109,524),64,S.AQUA)
  text(Vector2(174,515),module_rows[focus_slot].name if k!="" else Words.t("Open outfitting"),1000,26,S.INK)
  text(Vector2(174,553),module_rows[focus_slot].body if k!="" else Words.t("Choose a module to see what it does."),1000,21,S.MUTED)
  return
 for i in 2:
  var key:String=[current,selected][i]
  var c:=Vector2(338+602*i,285)
  var tint:=S.AQUA if i==0 else S.GOLD
  box(Rect2(c-Vector2(296,112),Vector2(592,224)),WELL,Color(tint,.35),19)
  dots(Rect2(c-Vector2(271,87),Vector2(542,174)),tint)
  for radius in [71,94]:draw_circle(c,radius,Color(tint,.13),false,1.5,true)
  draw_texture_rect(PLATES[key],Rect2(c-Vector2(211,115),Vector2(422,230)),false)
  var state:="Active ship" if i==0 else "For sale"
  if i and pc.ship.store.parked.has(key):
   var s=pc.ship.store
   state=pc.ship.flight.NAMES[s.BERTH_KEYS.find(s.parked[key].berth)]
  text(c+Vector2(-275,92),state,235,18,tint)
  text(c+Vector2(91,-80),Fleet.MODELS[key].title,182,18,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 var stats:=[["user","Passenger seats","seats"],["ore","Ore per deposit","yield_ore"],["cargo","Yard sale limit","lot"],["boost","Acceleration","thrust"],["ship","Turn rate","turn"]]
 for j in stats.size():
  var data:Array=stats[j]
  var y:=425.+j*38.
  var peak:=maxf(Fleet.MODELS[current][data[2]],Fleet.MODELS[selected][data[2]])
  S.Icons.draw(self,data[0],Vector2(544,y),23,S.MUTED)
  text(Vector2(569,y+7),data[1],188,20,S.INK)
  for i in 2:
   var raw:float=Fleet.MODELS[[current,selected][i]][data[2]]
   var tone:=S.AQUA if i==0 else S.GOLD
   var span:=361.*raw/peak
   box(Rect2(140+i*637,y-5,361,10),FACE,FACE,5)
   box(Rect2(501-span if i==0 else 777.,y-5,span,10),tone,tone,5)
   center(Vector2(86+i*1107,y+7),"%d%%"%roundi(100*raw) if j>=3 else str(int(raw)),86,21,tone)
