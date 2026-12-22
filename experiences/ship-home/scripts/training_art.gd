# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lesson diagrams use silhouettes, objects and colours from the corresponding activities.
const Archipelago=preload("res://assets/islands/archipelago.jpg")
const Space=preload("res://assets/academy/cradle.webp")
const Cabin=preload("res://assets/transit/arrival.jpg")
const Ship=preload("res://assets/ship/saucer.webp")
const Plate=preload("fabricator_plate.gd")
const Suit=preload("res://assets/eva-dawn.png")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const INK:=Deck.INK
const MINT:=Deck.AQUA
const GOLD:=Deck.GOLD
const BLUE:=Color("8dcfff")
const DARK:=Color("0b2735")
var board:Control

func fade(rect:Rect2,left:Color,right:Color) -> void:
 var a:=rect.position
 var b:=rect.end
 board.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),PackedColorArray([left,right,right,left]))

func sample(sku:String,center:Vector2,px:float) -> void:
 var slot:int=Plate.SAMPLE_KEYS.find(sku)
 if slot<0:return
 board.draw_texture_rect_region(Plate.SPECIMENS,Rect2(center-Vector2.ONE*px*.5,Vector2.ONE*px),Rect2(Vector2(slot%4,floori(slot/4.))*224,Vector2.ONE*224))

func cartridge(sku:String,center:Vector2,px:float) -> void:
 var ship=board.menu.ship
 var index:int=ship.garden.PLANTS.find(sku)
 var ink:Color=ship.garden.SWATCHES[index] if index>=0 else Color.TRANSPARENT
 var metal:int=ship.fabricator.MATERIALS.find(ship.kit.Catalogue.product(sku))
 if index<0 and metal<0:return
 board.draw_set_transform(center,-.15,Vector2.ONE*px/132)
 Plate.draw_cartridge(board,metal,ink)
 board.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func paint(panel:Rect2,id:String,tab:int) -> void:
 var trip=board.coach.trip
 var active:bool=id=="voyage" and trip.progress.decision=="started"
 var lot:Dictionary={}
 if active and trip.progress.chapter in ["booking","chart","flight","approach","receipt"]:
  lot=board.menu.ship.computer.freight.manifest()
 var sky:bool=id in ["voyage","invite","report","fishing","mining","scanner","charting","biology","tracks","team","buggy"]
 var home:bool=id in ["walk","deck","survival"]
 var diagram:bool=not lot.is_empty() or tab==3 or id in ["contract","cargo","refine","print","collect","meal","desk","engineering","power","repair","power_sim","wand"]
 var center:=Vector2(842,panel.get_center().y)
 var base:=Color("10394b") if sky else Color("141e37")
 board.draw_rect(panel,base)
 var image:=Rect2(320,panel.position.y,808,panel.size.y)
 if diagram:
  for i in range(0,808,24):
   var p:=image.position+Vector2(i,0)
   board.draw_line(p,p+Vector2.DOWN*image.size.y,Color(MINT,.1))
  for i in range(0,int(image.size.y),24):
   var p:=image.position+Vector2(0,i)
   board.draw_line(p,p+Vector2.RIGHT*image.size.x,Color(MINT,.1))
 else:
  var texture:Texture2D=Archipelago if sky else (Cabin if home else Space)
  var dims:=texture.get_size()
  var source:=dims*minf(1.,image.size.aspect()/dims.aspect())
  source.y=source.x/image.size.aspect()
  board.draw_texture_rect_region(texture,image,Rect2((dims-source)*.5,source))
  if not home and id not in ["voyage","invite","report"]:
   board.draw_rect(image,Color("08172c9a"))
 fade(Rect2(320,image.position.y,420,image.size.y),base,Color(base,0))
 if not lot.is_empty():
  _manifest(center+Vector2(0,-31),lot)
 elif active and trip.sample!="" and trip.progress.chapter in ["hold","finish"]:
  _recipe(center+Vector2(0,-35),trip.sample)
 elif id in ["voyage","invite","report"]:
  var craft:=center+Vector2(17,-18 if id=="voyage" else -4)
  board.draw_texture_rect(Ship,Rect2(craft-Vector2(201,110),Vector2(402,220)),false)
 elif id=="meal":
  var kitchen=board.menu.ship.galley
  for i in 3:
   var tile:int=kitchen.BOOK.data.tiles[["salad","ramen","pancakes"][i]]
   var source:=Rect2((tile%8)*256,floori(tile/8.)*164,256,164)
   var plate:=Rect2(center+Vector2(-258+150*i,-70+(-31 if i==1 else 24)),Vector2(216,138))
   board.draw_texture_rect_region(kitchen.DISHES,plate,source)
 elif id=="refine":_recipe(center,"magnetite")
 elif id in ["flight","local","region","route_sim","rings_sim","dock_sim","sortie_sim"]:
  _helm(center,id)
 elif id in ["fishing","mining","scanner","biology"]:
  var sku:="glassfin" if id in ["fishing","biology"] else ("sunbell" if id=="scanner" else "magnetite")
  board.draw_circle(center,105,Color("0b2237cc"),true,-1,true)
  board.draw_arc(center,105,0,TAU,80,MINT,2,true)
  sample(sku,center,202)
  if id=="scanner":
   for x in [-1,1]:
    for y in [-1,1]:
     var corner:=center+Vector2(x,y)*93
     board.draw_polyline(PackedVector2Array([corner-Vector2(29*x,0),corner,corner-Vector2(0,29*y)]),GOLD,4,true)
   board.draw_line(center-Vector2(83,0),center+Vector2(83,0),Color(MINT,.7),2,true)
 elif id=="spacewalk":
  board.draw_texture_rect(Suit,Rect2(center-Vector2(103,99),Vector2(206,198)),false)
 elif tab==3:_parkour(center,id)
 elif id in ["contract","cargo","desk","orbital","collect","print","charting","team"]:
  var nodes:=[["station","Pickup"],["cargo","Transport"],["assigned","Hand over"]]
  if id=="contract":nodes=[["station","Visit port"],["list","Check fee"],["ticket","Reserve"]]
  elif id=="desk":nodes=[["station","Visit port"],["list","View offer"],["manual","Open log"]]
  elif id in ["orbital","charting","team"]:nodes=[["ticket","Accept"],["scan","Investigate"],["assigned","Report"]]
  elif id in ["print","collect"]:nodes=[["work","Blueprint"],["clock","Print"],["bag","Collect"]]
  flow(center,nodes)
 elif id=="repair":flow(center,[["modules","Module"],["tune","Repair tool"],["assigned","Test"]])
 elif id=="rescue_sim":flow(center,[["sos","Find pod"],["ship","Match speed"],["friends","Transfer"]])
 elif id=="wand":flow(center,[["wand","Equip"],["modules","Shape"],["charge","Charge"]])
 elif id in ["power","power_sim","engineering"]:
  flow(center,[["shield","Shields"],["boost","Engines"],["charge","Equipment"]])
 elif id in ["duel_sim","fighter"]:
  board.draw_arc(center,83,0,TAU,80,GOLD,2,true)
  board.symbol("scan",center,141,GOLD);board.symbol("ship",center,45,Deck.ROSE)
 elif not home:
  var entry:Array=board.coach.LESSONS[id]
  board.draw_circle(center,75,Color("0e2533dc"))
  board.symbol(entry[1],center,83,board.accent)
 board.frame(panel.grow(1),Color.TRANSPARENT,Color("376073"),2,2)

func route(y:float) -> void:
 var p=board.coach.trip.progress
 var chapter:int=p.STAGES.find(p.chapter) if p.decision=="started" else 0
 var current:=int(chapter>=2)+int(chapter>=3)+int(chapter>=7)+int(chapter>=10)
 var stages:=[["terminal","Deck"],["ticket","Job"],["ship","Flight"],["scan","Scan"],["bag","Cargo"]]
 if p.field_only and p.decision=="started":stages[1]=["chart","Survey"]
 var box:=Rect2(569,y-23,532,61)
 board.frame(box,Color("0b2235ea"),Color("a3dce778"),21)
 for i in stages.size():
  var pos:=Vector2(623+i*106,y)
  var tint:Color=GOLD if i==current else (MINT if i<current else Color("cce6ef"))
  if i<4:board.draw_dashed_line(pos+Vector2(26,0),pos+Vector2(80,0),Color(tint,.56),2,6)
  board.symbol("assigned" if i<current else stages[i][0],pos,23,tint)
  board.label(pos+Vector2(-44,29),stages[i][1],88,15,tint,true,true)

func _manifest(center:Vector2,lot:Dictionary) -> void:
 var ports=board.menu.ship.flight.avionics.CATALOG
 for i in 2:
  var point:=center+Vector2(-131 if i==0 else 131,-13)
  var tint:Color=MINT if i==0 else GOLD
  var site:int=lot.source if i==0 else lot.dest
  board.frame(Rect2(point-Vector2(106,51),Vector2(212,102)),DARK,Color(tint,.66),13)
  board.symbol("station" if i==0 else "pin",point+Vector2(0,-16),34,tint)
  board.label(point+Vector2(-98,31),ports[site].name,196,19,INK,true,true)
 board.symbol("next",center+Vector2(0,-13),31,INK)
 board.symbol("cargo",center+Vector2(-217,70),23,MINT)
 board.label(center+Vector2(-197,77),"%d × %s"%[lot.units,lot.cargo],266,19,INK,false,true)
 board.label(center+Vector2(72,77),"%d credits"%lot.fee,158,19,GOLD,true,true)

func _recipe(center:Vector2,sku:String) -> void:
 var result:String=board.menu.ship.kit.Catalogue.product(sku)
 for i in 2:
  var pos:=center+Vector2(-126 if i==0 else 126,-10)
  board.frame(Rect2(pos-Vector2(99,70),Vector2(198,155)),DARK,MINT if i==0 else GOLD,16)
  if i==0:sample(sku,pos-Vector2(0,15),113)
  else:cartridge(sku,pos-Vector2(0,15),152)
  board.label(pos+Vector2(-93,69),sku.capitalize() if i==0 else result+" cartridge",186,19,INK,true,true)
 board.symbol("next",center,32,INK)

func flow(center:Vector2,entries:Array) -> void:
 for i in entries.size():
  var pos:=center+Vector2((i-1)*159,-9)
  var shade:Color=[MINT,GOLD,BLUE][i]
  if i>0:board.symbol("next",pos+Vector2(-80,0),31,INK)
  board.draw_circle(pos,51,DARK,true,-1,true)
  board.draw_arc(pos,50,0,TAU,64,shade,2,true)
  board.symbol(entries[i][0],pos,46,shade)
  board.frame(Rect2(pos+Vector2(-70,61),Vector2(140,34)),Color("0a1b29e8"),Color("40556c"),16)
  board.label(pos+Vector2(-68,85),entries[i][1],136,18,INK,true)

func _helm(center:Vector2,id:String) -> void:
 if id in ["region","route_sim"]:
  flow(center,[["station","Start"],["course","Jump"],["pin","Destination"]]);return
 if id in ["local","dock_sim"]:
  var pad:=center+Vector2(110,63)
  board.draw_arc(pad,62,0,TAU,64,MINT,3,true)
  board.symbol("pad",pad,52,MINT)
  board.draw_dashed_line(center+Vector2(-86,-42),pad-Vector2(64,34),GOLD,3,10)
  board.draw_texture_rect(Ship,Rect2(center+Vector2(-228,-124),Vector2(192,105)),false)
  return
 for i in 2:
  var at:=center+Vector2(i*134-6,12-i*40)
  var radius:=84.-i*36.
  board.draw_arc(at,radius,0,TAU,80,MINT if i==0 else GOLD,4,true)
  board.draw_arc(at,radius+8,0,TAU,80,Color(INK,.65),1,true)
 board.draw_texture_rect(Ship,Rect2(center+Vector2(-241,-33),Vector2(224,122)),false)

func _parkour(center:Vector2,id:String) -> void:
 var start:=center+Vector2(-190,54)
 var end:=center+Vector2(190,-24)
 if id=="stride":end.y=start.y
 for point in [start,end]:
  board.frame(Rect2(point+Vector2(-52,6),Vector2(104,18)),MINT,INK,4)
 for i in 22:
  var t:=i/21.
  var pos:=start.lerp(end,t)+Vector2.UP*(90 if id!="stride" else 4)*sin(t*PI)
  board.draw_circle(pos,3.5,GOLD)
 board.symbol(board.coach.LESSONS[id][1],start+Vector2(0,-42),48,MINT)
 board.symbol("assigned",end+Vector2(0,-42),48,GOLD)
