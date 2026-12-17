# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Warehouse and public carrier quotes have distinct authorities. Never
## substitute local inventories, unit prices or demand for network values.
const TONES:=[LEAF,S.GOLD,S.LILAC,ICE]
const MARKS:=["tea","modules","scan","fuel"]
var line:Dictionary={}
var lot:Dictionary={}
var links:Array[Button]=[]
var pinned:Array[int]=[]

func setup(computer):
 super.setup(computer)
 for i in 3:links.append(hit(Rect2(67,268+91*i,465,79),"",locate.bind(i)))

func locate(i:int):
 if i<pinned.size() and pinned[i]>=0:pc.select(pinned[i])

func present():
 display(87,88,Vector2(597,389))
 var row:Dictionary=pc.items[pc.index]
 line=row.get("production",{})
 lot=row.get("freight_preview",{})
 pinned.clear()
 for i in links.size():
  var b:=links[i]
  b.hide()
  if row.id!="stock":continue
  var j:int=pc.items.find_custom(func(r):return r.get("freight_preview",{}).get("kind")==i)
  pinned.append(j)
  if j>=0:
   b.accessibility_name=pc.items[j].name
   b.show()

func product_icon(kind:int,product:String)->String:
 return "fish" if product=="Chilled catch" else MARKS[kind]

func card(row:Dictionary)->Array:
 if row.has("production"):return ["work",S.GOLD,row.name,row.measure.get_slice(" · ",0)]
 if row.has("freight_preview"):
  var f:Dictionary=row.freight_preview
  return [product_icon(f.kind,f.cargo),TONES[f.kind],row.name,"%s   ·   %d cr"%[row.measure,f.fee] if f.has("fee") else row.measure]
 if row.has("shipment"):
  var loadout:Dictionary=row.shipment
  return ["cargo",S.AQUA,loadout.cargo+" × "+str(loadout.units),"%s   ·   %d cr"%[row.measure,loadout.fee]]
 if row.has("peer"):return ["course",ICE,row.name,row.measure]
 var icon:String={"stock":"cargo","community":"friends","dispatch":"radio","fuel-supply":"fuel","local-credits":"bag","basket":"tea","warehouse":"cargo","trade-link":"course","district":"island"}.get(row.id,row.get("symbol","station"))
 var tint:Color={"community":LEAF,"basket":LEAF,"local-credits":S.GOLD,"fuel-supply":ICE,"foundry":S.GOLD,"company":S.LILAC}.get(row.id,S.AQUA)
 return [icon,tint,row.name,row.measure.get_slice("\n",0)]

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 ribbon()
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 box(Rect2(42,192,1194,399),WELL,S.LINE,18)
 if not line.is_empty():production(row);return
 if row.id=="stock":stockroom(w,row);return
 if not lot.is_empty():shipment(w,row);return
 if row.has("peer"):partner(w,row);return
 var bits:=card(row)
 var side:bool=has_chart or row.id=="community" or row.get("district_home",false)
 var width:=486 if side else 1084
 badge(Vector2(109,263),bits[0],bits[1],33)
 strong(Vector2(167,252),pc.title.text,width-89,29,S.INK)
 text(Vector2(167,289),pc.figures.text,width-89,20,bits[1])
 prose(Rect2(78,326,width,239),pc.description.text,21,S.INK)
 if row.id=="community":
  var town=w.life.town(pc.local_port())
  for i in 2:
   var y:=269+133*i
   var value:int=town.comfort if i==0 else town.habitat
   var tone:=LEAF if value>50 else S.GOLD
   label_box(Rect2(634,y,534,91),"friends" if i==0 else "life","Residents" if i==0 else "Habitat","%d%%"%value,tone)
   gauge(Rect2(810,y+44,319,13),value,100,tone)
 elif row.get("district_home",false):
  var p:Dictionary=w.districts[pc.local_port()]
  label_box(Rect2(633,268,535,92),"market","Local demand",p.imports,S.GOLD)
  label_box(Rect2(633,410,535,92),"cargo","For export",p.product,S.AQUA)
  S.Icons.draw(self,"refresh",Vector2(894,385),29,ICE)

func stockroom(w,row:Dictionary):
 var site:int=pc.local_port()
 var port:Dictionary=w.ports[str(site)]
 text(Vector2(75,242),"WAREHOUSE    /    ON HAND",465,18,S.AQUA)
 for i in 3:
  var r:=links[i].get_rect()
  var stock:int=port.stock[i]
  var allocated:int=w.reserved_exports(site,i)
  box(r,FACE,S.LINE)
  badge(r.position+Vector2(37,38),product_icon(i,w.product_name(site,i)),TONES[i])
  strong(r.position+Vector2(76,32),w.product_name(site,i),223,21,S.INK)
  text(r.position+Vector2(300,32),"%d / %d"%[stock,w.MAX_STOCK],118,19,TONES[i],HORIZONTAL_ALIGNMENT_RIGHT)
  gauge(Rect2(r.position+Vector2(76,48),Vector2(340,9)),stock,w.MAX_STOCK,TONES[i])
  if allocated>0:gauge(Rect2(r.position+Vector2(76,61),Vector2(340,5)),allocated,w.MAX_STOCK,S.GOLD)
  if links[i].visible:S.Icons.draw(self,"next",r.position+Vector2(442,39),22,S.INK)
 text(Vector2(74,564),"Gold underline   ·   Reserved for export",464,17,S.MUTED)
 var inbound:=0;var outbound:=0
 for job in w.jobs.values():
  if job.source==site:outbound+=1
  if job.dest==site:inbound+=1
 label_box(Rect2(580,235,292,83),"back","Incoming orders",str(inbound),ICE)
 label_box(Rect2(888,235,296,83),"next","Outgoing orders",str(outbound),S.AQUA)
 text(Vector2(588,372),"EXPORT STOCK",580,18,S.MUTED)
 strong(Vector2(588,412),row.measure,590,27,S.INK)
 prose(Rect2(588,437,590,122),row.body,20,S.AQUA)

func shipment(w,row:Dictionary):
 var f:=lot
 var tone:Color=TONES[f.kind]
 badge(Vector2(112,265),product_icon(f.kind,f.cargo),tone,35)
 strong(Vector2(171,257),"%s   × %d"%[f.cargo,f.units],711,30,S.INK)
 text(Vector2(171,297),row.measure,698,21,tone)
 if f.has("fee"):label_box(Rect2(895,221,296,85),"bag","Carrier fee","%d cr"%f.fee,S.GOLD)
 route(Rect2(78,331,1106,100),w.R.CONTACTS[f.source].name,w.R.CONTACTS[f.dest].name,tone)
 prose(Rect2(87,469,1096,101),row.body,20,S.INK)

func partner(w,row:Dictionary):
 var site:int=pc.local_port()
 var peer:int=row.peer
 strong(Vector2(83,252),row.name,688,29,S.INK)
 text(Vector2(83,292),row.measure,718,20,ICE)
 text(Vector2(793,253),"REGIONAL TRADE",395,17,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 prose(Rect2(84,336,447,225),row.body,20,S.INK)
 var y:=337
 for pair in [[site,peer],[peer,site]]:
  var source:int=pair[0];var dest:int=pair[1]
  var kind:int=w.PORTS[source][0]
  if not w.port_service(dest).get("inputs",{w.PORTS[dest][1]:1}).has(kind):continue
  var r:=Rect2(548,y,644,105)
  box(r,FACE,S.LINE)
  badge(r.position+Vector2(47,52),product_icon(kind,w.product_name(source,kind)),TONES[kind],29)
  strong(r.position+Vector2(99,41),w.product_name(source,kind),487,23,TONES[kind])
  var names:String=w.R.CONTACTS[source].name+"   →   "+w.R.CONTACTS[dest].name
  text(r.position+Vector2(99,76),names,530,20,S.INK)
  y+=117

func production(row:Dictionary):
 strong(Vector2(76,243),row.name,690,30,S.INK)
 text(Vector2(733,242),row.measure,465,21,S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 var inputs:Array=line.inputs
 var count:=maxi(1,inputs.size())
 var pitch:=556./count
 var mid:=Vector2(704,395)
 var output:=Rect2(810,280,388,226)
 draw_line(Vector2(257,396),Vector2(843,396),S.LINE,3.)
 for i in count:
  if i>=inputs.size():break
  var part:Dictionary=inputs[i]
  var kind:int=pc.ship.flight.avionics.world.GOODS.find(part.good)
  var ink:Color=TONES[kind] if kind>=0 else ICE
  var r:=Rect2(76+i*pitch,280,pitch-34,226)
  var x:=r.get_center().x
  box(r,FACE,S.LINE,17)
  badge(Vector2(x,331),MARKS[kind] if kind>=0 else "cargo",ink,31)
  center(Vector2(x,395),str(part.good).capitalize(),r.size.x-18,23,S.INK)
  var ok:bool=part.stock>=part.required
  center(Vector2(x,436),"%d stock  /  %d needed"%[part.stock,part.required],r.size.x-18,20,ink if ok else S.ROSE)
  gauge(Rect2(r.position.x+25,460,r.size.x-50,11),part.stock,part.required,ink if ok else S.ROSE)
  if i>0:
   draw_circle(Vector2(r.position.x-17,395),15,WELL)
   S.Icons.draw(self,"plus",Vector2(r.position.x-17,395),22,S.MUTED)
 draw_circle(mid,61,WELL)
 draw_circle(mid,58,Color(S.AQUA,.12))
 draw_circle(mid,57,S.AQUA,false,2.,true)
 S.Icons.draw(self,"work",mid-Vector2(0,14),38,S.AQUA)
 center(mid+Vector2(0,26),"%d s"%line.cycle,100,20,S.INK)
 S.Icons.draw(self,"next",Vector2(790,395),30,S.AQUA)
 box(output,FACE.lerp(S.AQUA,.08),S.AQUA,17)
 badge(Vector2(865,336),"cargo",S.AQUA,29)
 text(Vector2(914,325),"OUTPUT",232,16,S.MUTED)
 strong(Vector2(914,360),"+%d per batch"%line.quantity,250,23,S.AQUA)
 center(Vector2(1004,405),line.product,354,22,S.INK)
 center(Vector2(1004,441),"%d / %d stored"%[line.stock,line.capacity],332,19,S.MUTED)
 gauge(Rect2(844,460,318,11),line.stock,line.capacity,S.AQUA)
 text(Vector2(78,557),line.get("note","Shared warehouse   ·   Current dispatch report"),1124,20,S.INK)
