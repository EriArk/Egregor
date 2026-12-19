# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Walking plans keep their native geometry. The observatory projects
## destinations at their real positions relative to the other local ports.
var pins:Array[Button]=[]
var points:Array[Vector2]=[]
var keys:Array[int]=[]
var anchors:Array[Vector2]=[]
var stops:=false
var label_width:=174.

func setup(computer):
 capacity=12
 super.setup(computer)
 for i in 12:
  var b:=hit(Rect2(),"",pin.bind(i));pins.append(b);b.gui_input.connect(wheel)

func pin(i:int):
 if i<keys.size():pc.select(keys[i])

func place_pin(i:int,p:Vector2):
 if keys.size()>=pins.size():return
 var b:=pins[keys.size()]
 b.accessibility_name=pc.items[i].name;b.position=p-Vector2(22,22);b.size=Vector2(44,44)
 if not stops:
  b.position=p-Vector2(label_width*.5,26);b.size=Vector2(label_width,78)
 b.show();keys.append(i);points.append(p)

func present():
 stops=pc.page==pc.PORT_MAP
 capacity=4 if stops else pins.size()
 arrange_counter()
 for i in buttons.size():
  var b:=buttons[i]
  if not stops:b.hide();continue
  b.position=Vector2(99+(i%2)*300,464+(i/2)*70)
  b.size=Vector2(287,60)
 pc.title.hide();pc.figures.hide();pc.description.hide()
 pc.reference_slide.hide();pc.slide_caption.hide()
 keys.clear();points.clear();anchors.clear()
 for b in pins:b.hide()
 if stops:
  if not pc.port_chart.visible:return
  pc.detail.show();pc.detail.position=Vector2(114,215);pc.detail.size=Vector2(605,235)
  pc.detail.scale=Vector2.ONE*.92
  var map=pc.port_chart
  if map.trail==null and map.crown.is_empty() and map.district:
   for i in pc.items.size():
    var key:String=pc.items[i].id
    if key in map.district.STOPS:
     var location:Vector2=map.district.POINTS[map.district.STOPS[key][0]]
     place_pin(i,pc.detail.position+map.chart(location)*pc.detail.scale)
  return
 var projected:Array[Vector2]=[]
 var bounds:Rect2
 var ids:Array[int]=[]
 var a=pc.ship.flight.avionics
 for i in range(first,mini(first+capacity,pc.items.size())):
  if not pc.items[i].has("peer"):continue
  var p:Vector3=a.CATALOG[pc.items[i].peer].p
  var point:=Vector2(p.x,p.z)
  bounds=Rect2(point,Vector2.ZERO) if ids.is_empty() else bounds.expand(point)
  projected.append(point);ids.append(i)
 # Assign the closest available label slot, keeping each source dot at
 # the true projection. Two landing pads can be almost coincident here.
 var factor:=minf(452./maxf(1.,bounds.size.x),275./maxf(1.,bounds.size.y))
 var slots:Array[Vector2]=[]
 var columns:=3 if ids.size()<=9 else 4
 label_width=174. if columns==3 else 139.
 for i in columns*3:slots.append(Vector2(107+571./columns*(i%columns+.5),253+126*(i/columns)))
 for i in mini(ids.size(),slots.size()):
  var at:=Vector2(392,390)+(projected[i]-bounds.get_center())*factor
  anchors.append(at)
  var best:Vector2=slots[0]
  for target in slots:
   if target.distance_squared_to(at)<best.distance_squared_to(at):best=target
  slots.erase(best)
  place_pin(ids[i],best)

func icon(row:Dictionary)->String:
 return row.get("symbol",{"journal":"list","berth":"ship","departures":"friends","mess":"tea","pier":"ticket","loading_bay":"cargo","port_service":"work","recall":"ship"}.get(row.id,"pin"))

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 var row:Dictionary=pc.items[pc.index]
 paper("Walking map" if stops else pc.nameplate.text,"chart",pc.latest_label.text)
 var chart:=Rect2(99,198,587,251 if stops else 396)
 if stops:
  box(chart,Color("163d43"),P.HEAD,21,2)
  if not pc.port_chart.visible:
   S.Icons.draw(self,icon(row),Vector2(392,307),74,P.SOFT)
   centered(392,392,row.name,505,22,P.CREAM)
 else:
  box(chart,Color("e1f0e6"),Color("bfd8c9"),21)
  starboard()
 for i in buttons.size():
  var b:=buttons[i]
  if not b.visible:continue
  var entry:Dictionary=pc.items[first+i]
  var active:bool=first+i==pc.index
  var r:=b.get_rect()
  box(r,P.SOFT if active else P.PAPER,P.SEA if active else P.RULE,18,3 if active else 1)
  var at:=r.position+Vector2(33,30)
  draw_circle(at,20,P.SEA if active else P.CREAM,true,-1,true)
  S.Icons.draw(self,icon(entry),at,24,P.CREAM if active else P.HEAD)
  P.print_at(self,at+Vector2(31,7),entry.name,209,20,INK)
 heading(row.name,icon(row),P.BLUE,OCEAN)
 var info:String=pc.figures.text
 if info.is_empty():info="Discoveries" if row.id=="journal" else "On foot"
 var body:String=row.body
 if not stops and pc.desk_key.begins_with("delegation/"):
  info=body.get_slice("\n",0)
  body=body.substr(info.length()).strip_edges()
 box(Rect2(780,198,401,65),P.SOFT,P.SOFT,19)
 S.Icons.draw(self,"pin" if stops else "course",Vector2(814,230),27,P.HEAD)
 P.print_at(self,Vector2(842,238),info,322,21,P.HEAD)
 if not stops and pc.desk_key.begins_with("delegation/"):
  var y:=303
  for line in body.split("\n"):
   var parts:=line.split("   ",false)
   if parts.size()==2:
    S.Icons.draw(self,"next" if parts[0]=="Exports" else "back",Vector2(797,y-6),24,HONEY if parts[0]=="Exports" else PLUM)
    P.print_at(self,Vector2(824,y),parts[0],103,19,P.MUTED)
    P.print_at(self,Vector2(926,y),parts[1],251,21,INK,2)
    divider(y+20)
   else:P.lines(self,Rect2(780,y-19,401,65),line,20,P.HEAD)
   y+=62
 else:
  P.lines(self,Rect2(780,284,401,178),body,22,INK)
 note()

func starboard():
 dots(Rect2(113,213,556,365),P.HEAD,16)
 for rad in [60,118,173]:draw_circle(Vector2(392,390),rad,Color(P.SEA,.2),false,1.3,true)
 for i in keys.size():
  var ink:=P.SEA if keys[i]==pc.index else OCEAN
  draw_line(anchors[i],points[i],Color(ink,.7),1.8,true)
  draw_circle(anchors[i],6,P.CREAM)
  draw_circle(anchors[i],4,ink)
 for i in keys.size():
  var p:=points[i]
  var row:Dictionary=pc.items[keys[i]]
  var active:bool=keys[i]==pc.index
  draw_circle(p,24 if active else 20,P.SEA if active else P.CREAM,true,-1,true)
  S.Icons.draw(self,icon(row),p,28 if active else 23,P.CREAM if active else OCEAN)
  var label:=Rect2(p.x-label_width*.5,p.y+23,label_width,28)
  P.pill(self,label,P.SEA if active else P.CREAM)
  centered(p.x,p.y+43,row.name,label_width-10,18,P.CREAM if active else INK)
