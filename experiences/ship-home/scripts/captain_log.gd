# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The selected entry and its original deck chart stay above the index.
## Reading a receipt never invokes the cargo or payment handlers.
var chart:=false

func present():
 arrange(463,130)
 prepare_archive()
 pc.title.hide();pc.description.hide();pc.figures.hide()
 chart=pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=chart
 if chart:
  var h:float=pc.previews.get_child(0).custom_minimum_size.y
  pc.detail.position=Vector2(601,269-h*.5);pc.detail.size=Vector2(616,h)

func category(row:Dictionary)->Array:
 if row.has("service_receipt"):return ["Maintenance","tune",P.HEAD]
 if row.has("letter"):return ["Mail","chat",PLUM]
 if row.has("receipt") or row.id in ["delivery-log","orbit-paid"]:return ["Receipts","assigned",HONEY]
 if row.has("orchard") and row.orchard=="history":return ["Career","list",P.HEAD]
 if row.has("trip") or row.has("orchard"):return ["Passengers","user",OCEAN]
 if row.has("shipment"):return ["Freight","cargo",P.HEAD]
 if row.has("plan"):return ["Mission",row.symbol,RUST]
 if row.has("field_op") or row.has("biology"):return ["Research","scan",P.HEAD]
 if row.id=="log-empty":return ["Log",row.get("symbol","list"),P.MUTED]
 return ["Journey",row.get("symbol","course"),OCEAN]

func _draw():
 if not visible or pc.page!=pc.LOGBOOK or pc.items.is_empty():return
 archive(Services.t("Captain’s log"),"list",pc.TradePanel.address(pc.latest_label.text))
 var row:Dictionary=pc.items[pc.index]
 var kind:=category(row)
 var ink:Color=kind[2]
 P.card(self,Rect2(42,90,1194,352),P.CREAM,32)
 archive_stamp(Vector2(107,154),kind[1],ink,36)
 P.print_at(self,Vector2(166,138),Services.t(kind[0]),360,20,ink)
 P.print_at(self,Vector2(950,128),"%02d    /    %02d"%[pc.index+1,pc.items.size()],247,19,P.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 var w=pc.ship.flight.avionics.world
 var divided:bool=chart or row.has("trip") or row.has("receipt") or row.has("letter") or row.id=="delivery-log"
 P.print_at(self,Vector2(165,176),Services.t(pc.title.text),409 if divided else 970,31,P.DARK,0,1000)
 var span:=489. if divided else 1106.
 var settled:=row.has("haul_record")
 P.lines(self,Rect2(84,201,span,63),pc.desk.t("Delivery complete") if settled else pc.figures.text,21,ink)
 draw_dashed_line(Vector2(83,270),Vector2(83+span,270),P.RULE,2.,7.)
 P.lines(self,Rect2(84,282,span,145),pc.description.text,25 if settled else 20,P.HEAD if settled else P.DARK)
 if not chart and divided:
  P.card(self,Rect2(611,151,592,257),ink.lerp(P.CREAM,.89),23,false)
  if row.has("letter"):
   var groups:Array=pc.Mail.available(w.record,pc.local_port())
   for i in 4:
    var at:=Vector2(636+(i%2)*282,176+floori(i*.5)*112)
    var count:int=groups[[0,1,2,4][i]].size()
    P.card(self,Rect2(at,Vector2(260,93)),P.CREAM,18,false)
    P.Icons.draw(self,["station","course","chat","bag"][i],at+Vector2(34,46),32,ink)
    P.print_at(self,at+Vector2(65,54),Services.t(["Here","Open","Letters","Kept"][i]),115,20,P.DARK)
    P.print_at(self,at+Vector2(183,57),str(count),58,30,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  elif row.id=="delivery-log":
   var count:=0;var paid:=0
   var records:Array=row.get("records",w.deliveries)
   for entry in records:
    if entry.family=="passengers":count+=1
    paid+=int(entry.get("paid",0))
   centered(908,214,Services.t("Recorded payments"),515,22,P.MUTED)
   centered(908,293,Services.t("%d cr")%paid,510,51,HONEY)
   centered(908,361,Services.t("%d freight   ·   %d passenger runs")%[records.size()-count,count],522,23)
  else:
   var data:Dictionary=row.get("trip",row.get("receipt",{}))
   var source:int=data.get("origin",data.get("source"))
   journey(Rect2(636,187,534,111),pc.Quay.place(pc,source),pc.Quay.place(pc,data.dest),ink)
   var units:int=data.get("seats",data.get("units",0))
   var value:=Services.t("%d seats" if row.has("trip") or data.get("family")=="passengers" else "%d units")%units
   if data.has("paid") and not settled:value+="   ·   +"+Services.t("%d cr")%data.paid
   elif data.has("fare"):value+="   ·   "+Services.t("%d cr on arrival")%data.fare
   centered(907,357,value,529,24,ink)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  var active:bool=first+i==pc.index
  var tag:=category(entry)
  var tint:Color=tag[2]
  var r:=buttons[i].get_rect()
  P.row(self,r,active,false,false,21)
  archive_stamp(r.position+Vector2(35,34),tag[1],tint,20)
  P.print_at(self,r.position+Vector2(66,40),Services.t(tag[0]),r.size.x-145,18,tint)
  P.print_at(self,r.position+Vector2(r.size.x-70,40),"%02d"%(first+i+1),48,16,P.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
  if entry.has("receipt"):
   var receipt:Dictionary=entry.receipt
   P.print_at(self,r.position+Vector2(19,81),pc.Quay.place(pc,receipt.dest),r.size.x-38,21,P.DARK)
   var value:String=entry.name+"  ·  "+("+"+Services.t("%d cr")%receipt.paid if receipt.has("paid") else str(receipt.outcome))
   P.print_at(self,r.position+Vector2(19,111),entry.name if active and settled else value,r.size.x-38,18,tint)
  else:P.lines(self,Rect2(r.position+Vector2(19,60),Vector2(r.size.x-38,65)),Services.t(entry.name),21,P.DARK)
