# SPDX-License-Identifier: GPL-3.0-or-later
extends "outfit_diagram.gd"
## Compare both vessels at pad scale, using stills of the in-game hulls.
## Opening the comparison never needs another 3D world or a network request.
const Fleet=preload("fleet.gd")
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
  var state:String="On contract" if pc.ship.flight.avionics.world.company.reserved()==key else "Current ship" if s.model==key else "Parked" if s.parked.has(key) else "%d cr"%model.price
  pc.add_entry(model.title+"   ·   "+state,model.role,"",key)
  pc.items.back().status=state
  pc.items.back().symbol="cargo" if key==Fleet.INDUSTRIAL else "ship"

static func quote(pc,id:String) -> Dictionary:
 var store=pc.ship.store
 return {"vessel":id,"from":store.model,"at":pc.freight_port(),"price":0 if Fleet.owned(store,id) else Fleet.MODELS[id].price}

static func blocked(pc,id:String) -> String:
 if pc.wallet.pending():return pc.wallet.PENDING
 if Fleet.owned(pc.ship.store,id):return Fleet.switch_block(pc,id)
 var reason:=Fleet.purchase_block(pc,id)
 if reason!="":return reason
 var missing:int=Fleet.MODELS[id].price-pc.wallet.total()
 if missing>0:return "Need %d more credits."%missing
 return ""

func present():
 var id:String=pc.items[pc.index].id
 if selected!=id:focus_slot=-1
 for b in module_buttons:b.visible=id==pc.ship.store.model
 var s=pc.ship.store
 current=s.model;selected=id
 var owned:=Fleet.owned(s,id)
 var next:Dictionary=Fleet.MODELS[id]
 var order:=quote(pc,id)
 var reason:=blocked(pc,id)
 if pc.confirmation!=order or reason!="":pc.confirmation.clear()
 var review:bool=not pc.confirmation.is_empty()
 pc.figures.hide();pc.description.hide()
 pc.title.text=next.title+"   ·   "+next.role
 pc.action.visible=id!=current;pc.action.disabled=reason!=""
 if owned:pc.action.text=("Confirm change" if review else "Board "+next.title)
 else:pc.action.text=("Confirm · %d cr" if review else "Buy · %d cr")%next.price
 pc.notice.text=reason
 if id==current:
  module_rows.clear()
  for key in Parts.KITS:module_rows.append(pc.module_row(key))
  pc.action.show();pc.action.disabled=false;pc.action.text="Open outfitting"
  pc.notice.text="Choose a module to check its price, parts and installation options."
 elif reason=="":
  if owned:pc.notice.text="Cargo and furnishings stay on each ship. Your wallet and journal follow you."
  else:pc.notice.text="Purchase only · Your current ship stays active." if not review else "Park the new ship here for %d cr? You can board it later."%next.price
 queue_redraw()

static func activate(pc,id:String) -> void:
 if id==pc.ship.store.model:
  pc.yard.choose_slot(maxi(pc.yard.focus_slot,0));return
 var why:=blocked(pc,id)
 if why!="":pc.refresh();pc.notice.text=why;return
 var order:=quote(pc,id)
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
  text(Vector2(174,515),Parts.FITTINGS[k].name if k!="" else "Hull outfitting",1000,26,S.INK)
  text(Vector2(174,553),Parts.FITTINGS[k].effect if k!="" else "Open a slot on your ship to see its blueprint and required components.",1000,21,S.MUTED)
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
