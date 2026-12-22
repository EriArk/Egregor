# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## The current entry stays open above the index. Preserve the original deck
## charts, freight strips, ticket diagrams and action guards.
var chart:=false

func present():
 arrange(463,130)
 pc.title.hide();pc.description.hide();pc.figures.hide()
 chart=pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=chart
 if chart:
  var h:float=pc.previews.get_child(0).custom_minimum_size.y
  pc.detail.position=Vector2(601,269-h*.5);pc.detail.size=Vector2(616,h)

func category(row:Dictionary)->Array:
 if row.has("service_receipt"):return ["Maintenance","tune",S.AQUA]
 if row.has("letter"):return ["Mail","chat",S.LILAC]
 if row.has("receipt") or row.id in ["delivery-log","orbit-paid"]:return ["Receipts","assigned",S.GOLD]
 if row.has("orchard") and row.orchard=="history":return ["Career","list",S.AQUA]
 if row.has("trip") or row.has("orchard"):return ["Passengers","user",ICE]
 if row.has("shipment"):return ["Freight","cargo",S.AQUA]
 if row.has("plan"):return ["Mission",row.symbol,S.ROSE]
 if row.has("field_op") or row.has("biology"):return ["Research","scan",Color("b8e398")]
 if row.id=="log-empty":return ["Log",row.get("symbol","list"),S.MUTED]
 return ["Journey",row.get("symbol","course"),ICE]

func _draw():
 if not visible or pc.page!=pc.LOGBOOK or pc.items.is_empty():return
 chrome()
 var row:Dictionary=pc.items[pc.index]
 var kind:=category(row)
 var ink:Color=kind[2]
 box(Rect2(42,90,1194,352),WELL,S.LINE,20)
 box(Rect2(42,105,7,322),ink,ink,4)
 badge(Vector2(107,154),kind[1],ink,34)
 text(Vector2(166,138),kind[0].to_upper(),292,17,ink)
 text(Vector2(950,128),"%02d    /    %02d"%[pc.index+1,pc.items.size()],247,19,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 var w=pc.ship.flight.avionics.world
 var divided:bool=chart or row.has("trip") or row.has("receipt") or row.has("letter") or row.id=="delivery-log"
 strong(Vector2(165,176),pc.title.text,409 if divided else 970,31,S.INK)
 var span:=489. if divided else 1106.
 prose(Rect2(84,205,span,63),pc.figures.text,21,ink)
 draw_dashed_line(Vector2(83,270),Vector2(83+span,270),Color(ink,.43),1.5,6)
 prose(Rect2(84,287,span,140),pc.description.text,20,S.INK)
 if not chart and divided:
  box(Rect2(611,151,592,257),FACE,Color(ink,.39),14)
  if row.has("letter"):
   var groups:Array=pc.Mail.available(w.record,pc.local_port())
   for i in 4:
    var at:=Vector2(636+(i%2)*282,176+floori(i*.5)*112)
    var count:int=groups[[0,1,2,4][i]].size()
    box(Rect2(at,Vector2(260,93)),WELL,S.LINE,12)
    S.Icons.draw(self,["station","course","chat","bag"][i],at+Vector2(34,46),32,ink)
    text(at+Vector2(65,54),["Here","Open","Letters","Kept"][i],115,20,S.INK)
    text(at+Vector2(172,57),str(count),62,30,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  elif row.id=="delivery-log":
   var count:=0;var paid:=0
   for entry in w.deliveries:
    if entry.family=="passengers":count+=1
    paid+=int(entry.get("paid",0))
   center(Vector2(908,214),"RECORDED PAYMENTS",515,18,S.MUTED)
   center(Vector2(908,293),"%d cr"%paid,510,51,S.GOLD)
   center(Vector2(908,361),"%d freight   ·   %d passenger runs"%[w.deliveries.size()-count,count],522,23,S.INK)
  else:
   var data:Dictionary=row.get("trip",row.get("receipt",{}))
   var source:int=data.get("origin",data.get("source"))
   route(Rect2(636,187,534,111),w.R.CONTACTS[source].name,w.R.CONTACTS[data.dest].name,ink)
   var units:int=data.get("seats",data.get("units",0))
   var value:="%d seats"%units if row.has("trip") or data.get("family")=="passengers" else "%d units"%units
   if data.has("paid"):value+="   ·   +%d cr"%data.paid
   elif data.has("fare"):value+="   ·   %d cr on arrival"%data.fare
   center(Vector2(907,357),value,529,24,ink)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  var active:bool=first+i==pc.index
  var tag:=category(entry)
  var tint:Color=tag[2]
  var r:=buttons[i].get_rect()
  box(r,S.BG.lerp(tint,.2 if active else .05),tint if active else S.LINE,14,2 if active else 1)
  badge(r.position+Vector2(35,34),tag[1],tint,20)
  text(r.position+Vector2(66,40),tag[0],r.size.x-145,18,tint)
  text(r.position+Vector2(r.size.x-70,40),"%02d"%(first+i+1),48,16,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
  if entry.has("receipt"):
   var receipt:Dictionary=entry.receipt
   strong(r.position+Vector2(19,81),w.R.CONTACTS[receipt.dest].name,r.size.x-38,20,S.INK)
   var value:String=entry.name+"  ·  "+("+%d cr"%receipt.paid if receipt.has("paid") else str(receipt.outcome))
   text(r.position+Vector2(19,111),value,r.size.x-38,18,tint)
  else:prose(Rect2(r.position+Vector2(19,62),Vector2(r.size.x-38,61)),entry.name,21,S.INK)
