# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Compare both vessels at pad scale, using stills of the in-game hulls.
## Opening the comparison never needs another 3D world or a network request.
const Fleet=preload("fleet.gd")
const S=preload("terminal_style.gd")
const PLATES={"saucer":preload("res://assets/ship/saucer.webp"),"bison":preload("res://assets/ship/bison.webp")}
var current:String
var selected:String
var states:={}

static func list(pc) -> void:
 var s=pc.ship.store
 for key in Fleet.MODELS:
  var model:Dictionary=Fleet.MODELS[key]
  var state:String="On contract" if pc.ship.flight.avionics.world.company.reserved()==key else "Current ship" if s.model==key else "Parked" if s.parked.has(key) else "%d cr"%model.price
  pc.add_entry(model.title+"   ·   "+state,model.role,"",key)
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

func present(pc,id:String) -> void:
 custom_minimum_size=Vector2(620,300)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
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
 if id==current:pc.notice.text="Select a different ship to compare."
 elif reason=="":
  if owned:pc.notice.text="Cargo and furnishings stay on each ship. Your wallet and journal follow you."
  else:pc.notice.text="Purchase only · Your current ship stays active." if not review else "Park the new ship here for %d cr? You can board it later."%next.price
 for key in [current,selected]:
  if key==pc.ship.flight.avionics.world.company.reserved():states[key]="On contract"
  elif key==current:states[key]="Flying now"
  elif owned:states[key]=pc.ship.flight.NAMES[s.BERTH_KEYS.find(s.parked[key].berth)]
  else:states[key]="%d credits"%next.price
 queue_redraw()

static func activate(pc,id:String) -> void:
 var why:=blocked(pc,id)
 if why!="":pc.refresh();pc.notice.text=why;return
 var order:=quote(pc,id)
 if pc.confirmation!=order:pc.confirmation=order;pc.draw_selection();return
 pc.confirmation.clear()
 var result:String=Fleet.change(pc,id) if order.price==0 else pc.wallet.pay(id,order.at)
 pc.refresh();pc.notice.text=result

func ink(x:float,y:float,w:float,text:String,tint:Color,px:int=19,align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
 draw_string(get_theme_default_font(),Vector2(x,y),text,align,w,px,tint)

func _draw() -> void:
 var same:=current==selected
 var cols:=[current] if same else [current,selected]
 for i in cols.size():
  var key:String=cols[i]
  var x:=310. if same else 139.+i*330.
  var tone:=S.AQUA if key==current else S.GOLD
  var width:=310. if same else 268.
  draw_texture_rect(PLATES[key],Rect2(x-width*.5,-9,width,width*6./11.),false)
  ink(x-145,155,290,states[key] if same else Fleet.MODELS[key].title+" · "+states[key],tone,18)
 draw_line(Vector2(0,169),Vector2(617,169),S.LINE)
 var stats:=[["user","Passengers","seats"],["ore","Ore per deposit","yield_ore"],["cargo","Yard sale limit","lot"],["boost","Acceleration","thrust"],["ship","Turn rate","turn"]]
 for j in stats.size():
  var data:Array=stats[j]
  var y:=190.+j*26.
  S.Icons.draw(self,data[0],Vector2(202,y-6),20,S.MUTED)
  ink(222,y,193,data[1],S.MUTED,18,HORIZONTAL_ALIGNMENT_LEFT)
  for i in cols.size():
   var raw:float=Fleet.MODELS[cols[i]][data[2]]
   ink(52.+i*390.,y,119,"%d%%"%roundi(100*raw) if j>=3 else str(int(raw)),S.AQUA if not i else S.GOLD)
