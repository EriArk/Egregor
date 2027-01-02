# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Only the public terminal. The ship's own instruments still own the quotes,
## the projected levels and the selected socket when returning from a fitting.
const Parts=preload("yard_catalog.gd")
const Plate=preload("salvage_plate.gd")
const Plant=preload("ship_plant.gd")
const Labels=preload("ship_service/labels.gd")
const ModuleText=preload("ship_service/module_labels.gd")
const TONES:=[P.SOFT,P.BLUE,P.PEACH,P.LILAC]
const INKS:=[P.HEAD,OCEAN,HONEY,PLUM]
const Comparison=preload("ship_comparison.gd")
var gauges:Array[Button]=[]
var systems:Array[Button]=[]
var module_buttons:Array[Button]=[]
var samples:Array[Control]=[]
var covered:Dictionary={}

func setup(computer):
 capacity=Parts.KITS.size()
 super.setup(computer)
 var service=pc.service_panel
 for i in service.METERS.size():
  gauges.append(hit(Rect2(780,195+i*61,401,57),"",pc.select.bind(service.SERVICE[i])))
 for i in Plant.PARTS.size():
  var r:=Rect2(110+i%2*390,212+68*(i/2)+34*(i%2),175,58)
  systems.append(hit(r,"",pc.select.bind(2)))
 for i in capacity:
  var r:=Rect2(99+(i/3)*300,410+(i%3)*64,287,56)
  module_buttons.append(hit(r,"",pc.yard.choose_slot.bind(i)))
 for i in 3:
  var art:=Plate.new()
  add_child(art);samples.append(art)
  art.size=Vector2(49,49);art.position=Vector2(784,285+56*i)

# The original button must stay logically visible for current_terms() and
# activate(). The full-sheet paper owns all input until reset, including Back.
func review_buttons(opened:bool):
 if opened:
  for b:Button in [pc.action,pc.parts_button]:
   covered[b]=b.modulate.a
   b.modulate.a=0.
 else:
  for b:Button in covered:b.modulate.a=covered[b]
  covered.clear()
 queue_redraw()

# Compare the order with the live yard and the same spendable funds as pay().
# No price parsing, reservations or cached account estimates.
func fitting_terms(sku:String)->Dictionary:
 if sku not in Parts.FITTINGS or pc.has_free_kit(sku) or pc.workshop.busy:return {}
 var site:int=pc.freight_port()
 if pc.wallet.pending() or pc.wallet.blocked(sku,site)!="":return {}
 var cost:int=pc.wallet.price(sku,site,-1)
 if pc.confirmation!={"fit":sku,"site":site,"price":cost}:return {}
 var split:Dictionary=pc.wallet.payment_split(cost)
 if split.is_empty():return {}
 var funds:Dictionary=pc.wallet.readout()
 return {"split":split,"account":pc.captain_freight.account_id if split.account>0 else "",
  "left":funds.total-cost if funds.state in ["offline","confirmed"] else -1}

func present():
 var fleet:bool=pc.page==pc.FLEET
 var repair:bool=pc.page==pc.MAINTENANCE
 if fleet:
  pc.yard.present()
  if pc.yard.focus_slot>=0:
   pc.action.text="View module"
 if repair:
  pc.service_panel.present()
  pc.service_panel.name_controls(gauges,systems)
 if pc.page==2 and pc.confirmation.has("yard") and not pc.confirmation.yard.has("move"):
  pc.action.text="Confirm · 0 cr"
  pc.notice.text="Use the listed parts from cargo?"
 elif pc.page==2 and pc.confirmation.has("fit"):
  pc.parts_button.hide()
  pc.notice.text=ModuleText.t("Install this module with credits?")
 if pc.page==2 and pc.index>=0 and pc.index<pc.items.size() and Parts.FITTINGS.has(pc.items[pc.index].id):
  # The review reads these display controls, not the painted module rack.
  var sku:String=pc.items[pc.index].id
  pc.title.text=ModuleText.title(sku)
  pc.description.text=ModuleText.effect(sku)
  if pc.action.text=="Fit module":pc.action.text=Labels.L.t("Fit module","quay-jobs")
  if pc.confirmation.get("module")==sku and Labels.L.current()!="en":
   if pc.notice.text=="Install "+Parts.FITTINGS[sku].name+" using one kit.":
    pc.notice.text=Services.t("Use one kit from inventory.")
 arrange_counter()
 var aboard:bool=fleet and pc.yard.current==pc.yard.selected
 for i in module_buttons.size():
  module_buttons[i].visible=aboard
  if aboard:module_buttons[i].accessibility_name=pc.yard.module_rows[i].name+"  "+pc.yard.module_rows[i].measure
 for b in systems+gauges:b.visible=repair
 for i in pc.items.size():
  var b:=buttons[i]
  if repair:
   b.position=Vector2(99+i%2*300,426+i/2*89);b.size=Vector2(287,79)
  elif fleet:
   b.position=Vector2(99+i*300,198);b.size=Vector2(287,197 if aboard else 396)
  else:
   b.position=Vector2(99+(i/3)*300,198+(i%3)*136);b.size=Vector2(287,124)
 var needs:Array=[]
 if pc.page==2 and not pc.confirmation.has("fit"):
  var key:String=pc.items[pc.index].id
  if key not in pc.ship.flight.avionics.installed and not pc.has_free_kit(key):
   needs=Parts.FITTINGS[key].parts.keys()
 for i in samples.size():
  var art=samples[i]
  art.visible=i<needs.size()
  if art.visible:
   art.sku=needs[i];art.queue_redraw()
 if pc.parts_button.visible:
  pc.exchange.auxiliary=pc.parts_button
  if not pc.parts_offer.has("move"):pc.parts_button.text="Use parts · 0 cr"
  if pc.action.disabled and not pc.parts_button.disabled:
   pc.action.hide()
   pc.desk.style_button(pc.parts_button,P.ACTION,"work",true)
  else:
   pc.desk.style_button(pc.parts_button,pc.exchange.SECONDARY,"work")
   pc.parts_button.get_theme_stylebox("normal").bg_color=P.PAPER

func choose(i:int):
 if pc.page==pc.FLEET:pc.yard.focus_slot=-1
 super.choose(i)

func move_cursor(dir:Vector2i)->bool:
 if pc.page==pc.FLEET:
  if pc.yard.select_module(dir):return true
  if dir.x:pc.step(dir.x)
  return true
 # Service tiles run across the page, the two module racks run down it.
 var n:int=pc.index
 if pc.page==pc.MAINTENANCE:
  if dir.x:n=n-n%2+int(dir.x>0)
  else:n=n%2+2*int(dir.y>0)
 elif pc.page==2:
  if dir.x:n=n%3+3*int(dir.x>0)
  else:n=n-n%3+clampi(n%3+dir.y,0,2)
 if n!=pc.index:pc.select(n)
 return true

func _draw():
 if not visible or pc.instrument!=self or pc.items.is_empty():return
 if pc.page==pc.MAINTENANCE:draw_service()
 elif pc.page==pc.FLEET:draw_fleet()
 elif pc.page==2:draw_outfitting()

func hull(id:String,c:Vector2,w:float):
 var plate:Texture2D=pc.Ships.PLATES[id]
 var size_px:=plate.get_size()*(w/plate.get_width())
 draw_texture_rect(plate,Rect2(c-size_px*.5,size_px),false)

func emblem(at:Vector2,icon:String,i:int,rad:float):
 draw_circle(at,rad,TONES[i],true,-1,true)
 S.Icons.draw(self,icon,at,rad*1.18,INKS[i])

func card(rect:Rect2,active:bool):
 P.row(self,rect,active,false,false,20)

func draw_service():
 var service=pc.service_panel
 var a=pc.ship.flight.avionics
 paper("Repair & refuel","tune",pc.latest_label.text)
 var board:=Rect2(99,198,587,215)
 box(board,Color("20524f"),Color("163e40"),22,2)
 dots(board.grow(-12),P.CREAM,16)
 var c:=board.get_center()
 for rad in [72,95]:draw_circle(c,rad,Color(P.SOFT,.23),false,1.5,true)
 hull(pc.ship.store.model,c,276)
 var damaged:=0
 for i in systems.size():
  var r:=systems[i].get_rect()
  var health:float=a.plant.health[Plant.PARTS[i]]
  var ink:=P.HEAD if health>=100 else RUST if health<50 else HONEY
  var bg:=P.CREAM if health>=100 else P.PEACH if health<50 else P.SUN
  if health<100:damaged+=1
  box(r,bg,bg,14)
  S.Icons.draw(self,service.icons[i],r.position+Vector2(21,17),19,ink)
  P.print_at(self,r.position+Vector2(38,23),Labels.t(Plant.TITLES[i]),129,16,ink)
  P.pill(self,Rect2(r.position+Vector2(13,37),Vector2(85,8)),Color(ink,.2))
  if health>0:P.pill(self,Rect2(r.position+Vector2(13,37),Vector2(maxf(5,.85*health),8)),ink)
  P.print_at(self,r.position+Vector2(102,47),"%d%%"%floori(health),62,17,ink,2)
 for i in pc.items.size():
  var item:Dictionary=pc.items[i]
  tile(i,item.verb,Labels.price(item),item.symbol,TONES[i],INKS[i])
 heading(Labels.t("Ship service"),"list",P.BLUE,OCEAN)
 for i in gauges.size():
  var r:=gauges[i].get_rect()
  var v:Array=service.values[i]
  var changed:bool=v[1]>v[0]
  var tint:=P.HEAD if changed else P.MUTED
  if changed:box(r,P.SOFT,P.SOFT,15)
  S.Icons.draw(self,["fuel","ship","modules","launch"][i],r.position+Vector2(28,28),27,tint)
  P.print_at(self,r.position+Vector2(52,25),Labels.t(service.METERS[i]),125,19,INK)
  P.print_at(self,r.position+Vector2(180,25),Labels.reading(i,v),204,19,tint,2)
  var bar:=Rect2(r.position+Vector2(52,36),Vector2(332,9))
  P.pill(self,bar,P.RULE)
  for k in [1,0]:
   if v[k]>0:P.pill(self,Rect2(bar.position,Vector2(maxf(6,bar.size.x*v[k]/v[2]),9)),P.SEA if k==0 else Color("88ce9f"))
 var repair:bool=pc.wallet.shift_step<0 and pc.items[pc.index].id in ["service","repair"]
 var status:=Labels.t("All systems healthy")
 if damaged:status=Labels.t("Damaged systems  %d%s")%[damaged,"  →  0" if repair else ""]
 P.print_at(self,Vector2(780,463),status,401,18,RUST if damaged and not repair else P.HEAD)
 note()

func draw_fleet():
 paper("Shipyard","ship",pc.latest_label.text)
 var yard=pc.yard
 var aboard:bool=yard.selected==yard.current
 var models:Dictionary=yard.Fleet.MODELS
 for i in pc.items.size():
  var item:Dictionary=pc.items[i]
  var model:Dictionary=models[item.id]
  var r:=buttons[i].get_rect()
  var c:=r.get_center()
  card(r,i==pc.index and yard.focus_slot<0)
  var y:=r.position.y
  centered(c.x,y+(31 if aboard else 49),model.title,258,22 if aboard else 28)
  if not aboard:centered(c.x,y+78,Comparison.t(model.role),253,20,P.MUTED)
  var mid:=Vector2(c.x,y+(94 if aboard else 197))
  var hue:=P.HEAD if item.id==yard.current else OCEAN
  for rad in [66,86]:
   draw_circle(mid,rad*(.61 if aboard else 1.),Color(hue,.17),false,1.5,true)
  hull(item.id,mid,199 if aboard else 286)
  var status:String=item.status
  var active:bool=item.id==yard.current
  var line:=y+(167 if aboard else 324)
  P.pill(self,Rect2(c.x-96,line-18,192,36),P.HEAD if active else P.SUN)
  centered(c.x,line+7,status,169,19,P.CREAM if active else INK)
  if not aboard:
   var s=pc.ship.store
   if s.parked.has(item.id):
    var berth:int=s.BERTH_KEYS.find(s.parked[item.id].berth)
    if berth>=0:centered(c.x,y+369,pc.ship.flight.NAMES[berth],255,18,P.MUTED)
 if aboard:
  for i in module_buttons.size():
   draw_slot(module_buttons[i].get_rect(),yard.module_rows[i],i==yard.focus_slot,i,true)
  if yard.focus_slot>=0:
   var item:Dictionary=yard.module_rows[yard.focus_slot]
   heading(item.name,item.symbol)
   P.lines(self,Rect2(780,204,401,80),item.body,22,INK)
   outfitting_status(item)
  else:
   heading(Services.t("Outfitting"),"modules")
   var count:=0
   for row in yard.module_rows:
    if row.id in pc.ship.flight.avionics.installed:count+=1
   var at:=Vector2(980,316)
   draw_arc(at,83,0,TAU,96,P.PAPER,15,true)
   if count>0:draw_arc(at,83,-PI/2,-PI/2+TAU*count/module_buttons.size(),96,P.SEA,15,true)
   centered(at.x,320,"%d / %d"%[count,module_buttons.size()],134,34,P.HEAD)
   centered(at.x,347,"installed" if Labels.L.current()=="en" else Labels.L.t("Fitted","kit-folio"),130,18,P.MUTED)
   note()
  return
 Comparison.draw(self,yard.current,yard.selected)
 note()

func draw_slot(r:Rect2,item:Dictionary,focus:bool,i:int,compact:=false):
 card(r,focus)
 var fitted:bool=item.id in pc.ship.flight.avionics.installed
 var c:=r.get_center()
 if compact:
  emblem(Vector2(r.position.x+29,c.y),item.symbol,i%4,20)
  P.print_at(self,Vector2(r.position.x+59,c.y+7),item.name,182,18,INK)
  S.Icons.draw(self,"assigned" if fitted else "next",Vector2(r.end.x-25,c.y),20,P.SEA if fitted else P.MUTED)
 else:
  emblem(Vector2(r.position.x+49,c.y),item.symbol,i%4,33)
  P.print_at(self,r.position+Vector2(96,54),ModuleText.title(item.id),178,21,INK)
  if fitted:S.Icons.draw(self,"assigned",r.position+Vector2(107,81),22,P.SEA)
  P.print_at(self,r.position+Vector2(124 if fitted else 96,88),ModuleText.measure(item.measure),148,20,P.HEAD if fitted else HONEY)

func outfitting_status(item:Dictionary):
 var installed:bool=item.id in pc.ship.flight.avionics.installed
 var kit:bool=pc.has_free_kit(item.id)
 var model:String=pc.Ships.Fleet.MODELS[pc.ship.store.model].title
 box(Rect2(780,292,401,145),P.SOFT if installed else P.PAPER,P.RULE,24)
 hull(pc.ship.store.model,Vector2(980,348),205)
 if not covered.is_empty() and pc.papers.terms.order.has("fit"):
  centered(980,419,model,377,20,P.HEAD)
  if pc.papers.outdated:return
  draw_note(ModuleText.t("No cargo parts needed."))
  var left:int=pc.papers.terms.fitting.left
  if left>=0:
   var line:=Labels.L.t("After payment · %s","kit-folio")%(Labels.t("%d cr")%left)
   centered(980,568,line,401,24,P.HEAD)
  return
 centered(980,419,ModuleText.status(item.measure,model,installed,kit),377,20,P.HEAD)
 if not covered.is_empty():return
 if pc.page==2 and (not pc.parts_button.visible or not pc.action.visible):
  var fallback:=Services.t("Use one kit from inventory.") if kit and not installed else ""
  draw_note(ModuleText.notice(message) if message!="" else fallback)

func draw_outfitting():
 var hints:Array=[]
 if pc.parts_button.visible and not pc.parts_button.disabled:
  var verb:="Transfer module" if pc.parts_offer.has("move") else "Use parts"
  hints.append(["quick_ship" if pc.action.visible else "ui_accept",verb])
 paper("Outfitting","modules",pc.TradePanel.address(pc.latest_label.text),hints)
 var item:Dictionary=pc.items[pc.index]
 if covered.is_empty():
  for i in pc.items.size():draw_slot(buttons[i].get_rect(),pc.items[i],i==pc.index,i)
 var hue:int=pc.index%4
 heading(ModuleText.title(item.id),item.symbol,TONES[hue],INKS[hue])
 P.lines(self,Rect2(780,196,401,65),ModuleText.effect(item.id),21,INK)
 if not samples[0].visible:
  outfitting_status(item);return
 divider(255)
 P.print_at(self,Vector2(780,279),ModuleText.t("Parts from cargo"),230,18,P.HEAD)
 P.print_at(self,Vector2(1011,279),"Have / need" if Labels.L.current()=="en" else Labels.L.t("Held / Need","activities-paper"),170,17,P.MUTED,2)
 var needed:Dictionary=Parts.FITTINGS[item.id].parts
 for i in needed.size():
  var sku:String=needed.keys()[i]
  var have:int=pc.ship.store.drift.stock.get(sku,0)
  var need:int=needed[sku]
  var y:=310.+i*56.
  P.print_at(self,Vector2(845,y+1),ModuleText.material(sku),215,19,INK)
  P.print_at(self,Vector2(845,y+22),ModuleText.origin(sku),215,16,P.MUTED,0,800)
  P.pill(self,Rect2(1079,y-12,102,36),P.SOFT if have>=need else P.PEACH)
  centered(1130,y+13,"%d / %d"%[have,need],90,18,P.HEAD if have>=need else RUST)
 if not covered.is_empty():return
 if pc.parts_button.visible and pc.action.visible:
  if pc.parts_button.disabled:P.print_at(self,Vector2(780,464),ModuleText.notice(message),401,17,P.MUTED)
 else:draw_note(ModuleText.notice(message))
