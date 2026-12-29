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
var page_focus:Dictionary={}
const COLUMNS:=2
const STOPS_PER_PAGE:=4

func setup(computer):
 capacity=12
 super.setup(computer)
 visibility_changed.connect(clear_pages)
 for i in 12:
  var b:=hit(Rect2(),"",pin.bind(i));pins.append(b);b.gui_input.connect(wheel)

func clear_pages():
 if not is_visible_in_tree():page_focus.clear()

# Keep each column through the page boundary. Only a real, short final
# row may redirect a downward step into the other column.
func stop_index(index:int,dir:Vector2i,count:int)->int:
 var column:=index%COLUMNS+dir.x
 if column<0 or column>=COLUMNS:return index
 var start:=index-index%COLUMNS+dir.y*COLUMNS
 if start<0 or start>=count:return index
 return mini(start+column,count-1)

func move_selection(dir:Vector2i):
 if not stops or pc.items.is_empty():return
 var target:=stop_index(pc.index,dir,pc.items.size())
 if target!=pc.index:pc.select(target)

func turn(dir:int):
 if not stops:super.turn(dir);return
 var start:=first+dir*capacity
 if start<0 or start>=pc.items.size():return
 for i in range(start,mini(start+capacity,pc.items.size())):
  if pc.items[i].id==page_focus.get(start):pc.select(i);return
 pc.select(start)

func walk_measure(words:String)->String:
 if words.is_empty():return port_sign("On foot")
 var distance:=words.get_slice("   ·   ",0)
 if distance.ends_with(" m on foot"):
  return (port_sign("%s m on foot")%distance.trim_suffix(" m on foot"))+words.substr(distance.length())
 return words

func pin(i:int):
 if i<keys.size():pc.select(keys[i])

func place_pin(i:int,p:Vector2):
 if keys.size()>=pins.size():return
 var b:=pins[keys.size()]
 b.accessibility_name=port_sign(pc.items[i].name) if stops else pc.items[i].name
 b.position=p-Vector2(22,22);b.size=Vector2(44,44)
 if not stops:
  b.position=p-Vector2(label_width*.5,26);b.size=Vector2(label_width,78)
 b.show();keys.append(i);points.append(p)

func present():
 stops=pc.page==pc.PORT_MAP
 capacity=STOPS_PER_PAGE if stops else pins.size()
 arrange_counter()
 if stops:
  page_focus[first]=pc.items[pc.index].id
  pc.action.text=port_sign(pc.action.text)
  pc.close_button.text=Services.t("Close")
  pc.services_button.text=Services.t("Local services")
  pc.desk.fit_label(pc.action,22)
  pc.desk.fit_label(pc.close_button,18)
  pc.desk.fit_label(pc.services_button,18)
  arrows[0].accessibility_name=port_sign("Previous page")
  arrows[1].accessibility_name=port_sign("Next page")
 else:page_focus.clear()
 for i in buttons.size():
  var b:=buttons[i]
  if not stops:b.hide();continue
  if not b.visible:continue
  var entry:Dictionary=pc.items[first+i]
  b.accessibility_name=port_sign(entry.name)
  b.position=Vector2(99+(i%COLUMNS)*300,464+(i/COLUMNS)*70)
  b.size=Vector2(287,60)
 pc.title.hide();pc.figures.hide();pc.description.hide()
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
 return row.get("symbol",{"berth":"ship","departures":"friends","mess":"tea","pier":"ticket","loading_bay":"cargo","port_service":"work","recall":"ship"}.get(row.id,"pin"))

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 var row:Dictionary=pc.items[pc.index]
 var hints:Array=[]
 if stops and pc.items.size()>1:hints.append(["grid","Select"])
 if stops and arrows[0].visible:hints.append(["tab_pair","Pages"])
 paper(port_sign("Walking map") if stops else pc.nameplate.text,"chart",pc.latest_label.text,hints)
 var chart:=Rect2(99,198,587,251 if stops else 396)
 if stops:
  box(chart,Color("163d43"),P.HEAD,21,2)
  if not pc.port_chart.visible:
   S.Icons.draw(self,icon(row),Vector2(392,307),74,P.SOFT)
   centered(392,392,port_sign(row.name),505,22,P.CREAM)
 else:
  box(chart,Color("e1f0e6"),Color("bfd8c9"),21)
  starboard()
 for i in buttons.size():
  var b:=buttons[i]
  if not b.visible:continue
  var entry:Dictionary=pc.items[first+i]
  var active:bool=first+i==pc.index
  var r:=b.get_rect()
  P.row(self,r,active,false,false,18)
  var at:=r.position+Vector2(33,30)
  draw_circle(at,20,P.SEA if active else P.CREAM,true,-1,true)
  S.Icons.draw(self,icon(entry),at,24,P.CREAM if active else P.HEAD)
  P.print_at(self,at+Vector2(31,7),port_sign(entry.name),209,20,INK)
 heading(port_sign(row.name) if stops else row.name,icon(row),P.BLUE,OCEAN)
 var info:String=pc.figures.text
 if stops or info.is_empty():info=walk_measure(info)
 var body:String=port_sign(row.body) if stops else row.body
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
