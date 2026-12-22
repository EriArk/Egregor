# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Only the public terminal. The ship's own instruments still own the quotes,
## the projected levels and the selected socket when returning from a fitting.
const Parts=preload("yard_catalog.gd")
const Plate=preload("salvage_plate.gd")
const Plant=preload("ship_plant.gd")
const TONES:=[P.SOFT,P.BLUE,P.PEACH,P.LILAC]
const INKS:=[P.HEAD,OCEAN,HONEY,PLUM]
const STATS:=[["user","Passenger seats","seats"],["ore","Ore per deposit","yield_ore"],["cargo","Yard sale limit","lot"],["boost","Acceleration","thrust"],["ship","Turn rate","turn"]]
var gauges:Array[Button]=[]
var systems:Array[Button]=[]
var module_buttons:Array[Button]=[]
var samples:Array[Control]=[]

func setup(computer):
 capacity=Parts.KITS.size()
 super.setup(computer)
 var service=pc.service_panel
 for i in service.METERS.size():
  gauges.append(hit(Rect2(780,195+i*61,401,57),service.METERS[i],pc.select.bind(service.SERVICE[i])))
 for i in Plant.PARTS.size():
  var r:=Rect2(110+i%2*390,212+68*(i/2)+34*(i%2),175,58)
  systems.append(hit(r,Plant.TITLES[i],pc.select.bind(2)))
 for i in capacity:
  var r:=Rect2(99+(i/3)*300,410+(i%3)*64,287,56)
  module_buttons.append(hit(r,"",pc.yard.choose_slot.bind(i)))
 for i in 3:
  var art:=Plate.new()
  add_child(art);samples.append(art)
  art.size=Vector2(49,49);art.position=Vector2(784,285+56*i)

func present():
 var fleet:bool=pc.page==pc.FLEET
 var repair:bool=pc.page==pc.MAINTENANCE
 if fleet:
  pc.yard.present()
  if pc.yard.focus_slot>=0:
   pc.action.text="View module"
 if repair:pc.service_panel.present()
 if pc.page==2 and pc.confirmation.has("yard"):
  pc.action.text="Confirm · 0 cr"
  pc.notice.text="Use the listed parts from cargo?"
 elif pc.page==2 and pc.confirmation.has("fit"):
  pc.parts_button.hide()
  pc.notice.text="Pay with credits and keep the cargo?"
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
 if pc.page==2:
  var key:String=pc.items[pc.index].id
  if key not in pc.ship.flight.avionics.installed and pc.workshop.units("upgrade",key)==0:
   needs=Parts.FITTINGS[key].parts.keys()
 for i in samples.size():
  var art=samples[i]
  art.visible=i<needs.size()
  if art.visible:
   art.sku=needs[i];art.queue_redraw()
 if pc.parts_button.visible:
  pc.exchange.auxiliary=pc.parts_button
  pc.parts_button.text="Use parts · 0 cr"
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
 box(rect,P.SOFT if active else P.PAPER,P.SEA if active else P.RULE,20,3 if active else 1)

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
  P.print_at(self,r.position+Vector2(38,23),Plant.TITLES[i],129,16,ink)
  P.pill(self,Rect2(r.position+Vector2(13,37),Vector2(85,8)),Color(ink,.2))
  if health>0:P.pill(self,Rect2(r.position+Vector2(13,37),Vector2(maxf(5,.85*health),8)),ink)
  P.print_at(self,r.position+Vector2(102,47),"%d%%"%floori(health),62,17,ink,2)
 for i in pc.items.size():
  var item:Dictionary=pc.items[i]
  tile(i,item.verb,"+6 cr" if item.has("shift") else ("%d cr"%item.price if item.price else "Ready"),item.symbol,TONES[i],INKS[i])
 heading("Service estimate","list",P.BLUE,OCEAN)
 for i in gauges.size():
  var r:=gauges[i].get_rect()
  var v:Array=service.values[i]
  var changed:bool=v[1]>v[0]
  var tint:=P.HEAD if changed else P.MUTED
  if changed:box(r,P.SOFT,P.SOFT,15)
  S.Icons.draw(self,["fuel","ship","modules","launch"][i],r.position+Vector2(28,28),27,tint)
  P.print_at(self,r.position+Vector2(52,25),service.METERS[i],125,19,INK)
  var fmt:String=["%.1f","%d%%","%d%%","%d"][i]
  var value:=fmt%v[0]+("  →  "+fmt%v[1] if changed else "  /  "+fmt%v[2])
  P.print_at(self,r.position+Vector2(180,25),value,204,19,tint,2)
  var bar:=Rect2(r.position+Vector2(52,36),Vector2(332,9))
  P.pill(self,bar,P.RULE)
  for k in [1,0]:
   if v[k]>0:P.pill(self,Rect2(bar.position,Vector2(maxf(6,bar.size.x*v[k]/v[2]),9)),P.SEA if k==0 else Color("88ce9f"))
 var repair:bool=pc.wallet.shift_step<0 and pc.items[pc.index].id in ["service","repair"]
 var status:="All systems healthy" if not damaged else "%d damaged system%s"%[damaged,"s" if damaged>1 else ""]
 if repair and damaged:status+="  →  repaired"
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
  if not aboard:centered(c.x,y+78,model.role,253,20,P.MUTED)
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
   heading("Outfitting","modules")
   var count:=0
   for row in yard.module_rows:
    if row.id in pc.ship.flight.avionics.installed:count+=1
   var at:=Vector2(980,316)
   draw_arc(at,83,0,TAU,96,P.PAPER,15,true)
   if count>0:draw_arc(at,83,-PI/2,-PI/2+TAU*count/module_buttons.size(),96,P.SEA,15,true)
   centered(at.x,320,"%d / %d"%[count,module_buttons.size()],134,34,P.HEAD)
   centered(at.x,347,"installed",130,18,P.MUTED)
   note()
  return
 heading("Compare ships","tune",P.BLUE,OCEAN)
 for i in 2:
  var model:Dictionary=models[[yard.current,yard.selected][i]]
  centered(1006+i*127,218,model.title,107,18,OCEAN if i==0 else P.HEAD)
 for i in STATS.size():
  var stat:Array=STATS[i]
  var y:=249.+i*46
  if i%2==0:box(Rect2(780,y-21,401,42),P.PAPER,P.PAPER,13)
  S.Icons.draw(self,stat[0],Vector2(801,y),21,P.MUTED)
  P.print_at(self,Vector2(820,y+7),stat[1],154,18,INK)
  var before:float=models[yard.current][stat[2]]
  var after:float=models[yard.selected][stat[2]]
  for j in 2:
   var num:=before if j==0 else after
   var ink:=OCEAN if j==0 else P.HEAD if after>=before else RUST
   centered(1006+j*127,y+7,"%d%%"%roundi(100*num) if i>=3 else str(int(num)),67,19,ink)
  S.Icons.draw(self,"next",Vector2(1069,y),19,P.MUTED)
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
  P.print_at(self,r.position+Vector2(96,54),item.name,178,21,INK)
  if fitted:S.Icons.draw(self,"assigned",r.position+Vector2(107,81),22,P.SEA)
  P.print_at(self,r.position+Vector2(124 if fitted else 96,88),item.measure,148,20,P.HEAD if fitted else HONEY)

func outfitting_status(item:Dictionary):
 var installed:bool=item.id in pc.ship.flight.avionics.installed
 var kit:bool=pc.workshop.units("upgrade",item.id)>0
 var model:String=pc.Ships.Fleet.MODELS[pc.ship.store.model].title
 box(Rect2(780,292,401,145),P.SOFT if installed else P.PAPER,P.RULE,24)
 hull(pc.ship.store.model,Vector2(980,348),205)
 centered(980,419,"Installed on "+model if installed else "Kit in inventory" if kit else "Fit for %s"%item.measure,377,20,P.HEAD)
 if pc.page==2:note("Use one kit from inventory." if kit and not installed else "")

func draw_outfitting():
 paper("Outfitting","modules",pc.latest_label.text)
 var item:Dictionary=pc.items[pc.index]
 for i in pc.items.size():draw_slot(buttons[i].get_rect(),pc.items[i],i==pc.index,i)
 var hue:int=pc.index%4
 heading(item.name,item.symbol,TONES[hue],INKS[hue])
 P.lines(self,Rect2(780,196,401,65),item.body,21,INK)
 if not samples[0].visible:
  outfitting_status(item);return
 divider(255)
 P.print_at(self,Vector2(780,279),"Parts from cargo",230,18,P.HEAD)
 P.print_at(self,Vector2(1011,279),"Have / need",170,17,P.MUTED,2)
 var needed:Dictionary=Parts.FITTINGS[item.id].parts
 for i in needed.size():
  var sku:String=needed.keys()[i]
  var have:int=pc.ship.store.drift.stock.get(sku,0)
  var need:int=needed[sku]
  var y:=310.+i*56.
  P.print_at(self,Vector2(845,y+1),Parts.NAMES[sku],215,19,INK)
  P.print_at(self,Vector2(845,y+22),Parts.source(sku),215,16,P.MUTED,0,800)
  P.pill(self,Rect2(1079,y-12,102,36),P.SOFT if have>=need else P.PEACH)
  centered(1130,y+13,"%d / %d"%[have,need],90,18,P.HEAD if have>=need else RUST)
 if pc.parts_button.visible:
  var keys=pc.ship.prompts
  if not pc.action.visible:
   P.hint(self,Vector2(P.FOOTER.position.x,P.FOOTER.get_center().y),keys.menu_key(true) if keys.gamepad else "Enter","Use parts",keys.gamepad)
   P.lines(self,Rect2(780,474,401,54),message,18,P.HEAD)
  elif not pc.parts_button.disabled:
   P.hint(self,Vector2(269,P.FOOTER.get_center().y),keys.glyph("quick_ship"),"Use parts",keys.gamepad)
  else:
   P.print_at(self,Vector2(780,464),message,401,17,P.MUTED)
 else:note()
