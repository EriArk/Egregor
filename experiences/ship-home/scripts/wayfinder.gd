# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Walking plans keep their native geometry. The observatory projects
## destinations at their real positions relative to the other local ports.
var pins:Array[Button]=[]
var points:Array[Vector2]=[]
var keys:Array[int]=[]
var anchors:Array[Vector2]=[]
var stops:=false

func setup(computer):
 super.setup(computer)
 for i in 12:
  var b:=hit(Rect2(),"",pin.bind(i));pins.append(b);b.gui_input.connect(wheel)

func pin(i:int):
 if i<keys.size():pc.select(keys[i])

func place_pin(i:int,p:Vector2):
 if keys.size()>=pins.size():return
 var b:=pins[keys.size()]
 b.accessibility_name=pc.items[i].name;b.position=p-Vector2(22,22);b.size=Vector2(44,44)
 b.show();keys.append(i);points.append(p)

func present():
 display(504,85)
 keys.clear();points.clear();anchors.clear()
 for b in pins:b.hide()
 stops=pc.page==pc.PORT_MAP
 if stops:
  pc.detail.show();pc.detail.position=Vector2(68,123);pc.detail.size=Vector2(605,235)
  pc.detail.scale=Vector2.ONE*1.34
  var map=pc.port_chart
  if map.trail==null and map.crown.is_empty() and map.district:
   for i in pc.items.size():
    var key:String=pc.items[i].id
    if key in map.district.STOPS:
     var location:Vector2=map.district.POINTS[map.district.STOPS[key][0]]
     place_pin(i,pc.detail.position+map.chart(location)*1.34)
  return
 var projected:Array[Vector2]=[]
 var bounds:Rect2
 var ids:Array[int]=[]
 var a=pc.ship.flight.avionics
 for i in pc.items.size():
  if not pc.items[i].has("peer"):continue
  var p:Vector3=a.CATALOG[pc.items[i].peer].p
  var point:=Vector2(p.x,p.z)
  bounds=Rect2(point,Vector2.ZERO) if ids.is_empty() else bounds.expand(point)
  projected.append(point);ids.append(i)
 # Assign the closest available label slot, keeping each source dot at
 # the true projection. Two landing pads can be almost coincident here.
 var factor:=minf(529./maxf(1.,bounds.size.x),208./maxf(1.,bounds.size.y))
 var slots:Array[Vector2]=[]
 for i in 12:slots.append(Vector2(144+173*(i%4),145+112*(i/4)))
 for i in mini(ids.size(),slots.size()):
  var at:=Vector2(406,267)+(projected[i]-bounds.get_center())*factor
  anchors.append(at)
  var best:Vector2=slots[0]
  for target in slots:
   if target.distance_squared_to(at)<best.distance_squared_to(at):best=target
  slots.erase(best)
  place_pin(ids[i],best)

func card(row:Dictionary)->Array:
 var symbol:String=row.get("symbol",{"journal":"list","berth":"ship","departures":"friends","mess":"tea","pier":"ticket","loading_bay":"cargo","port_service":"work","recall":"ship"}.get(row.id,"pin"))
 return [symbol,S.GOLD if row.id=="journal" else S.AQUA,row.name,row.measure if not row.measure.is_empty() else "Local map"]

func _draw():
 if not visible or pc.items.is_empty() or pc.instrument!=self:return
 ribbon()
 var r:Dictionary=pc.items[pc.index]
 var row:=card(r)
 box(Rect2(42,93,1194,390),WELL,S.LINE,16)
 var x:=915 if stops else 773
 var span:=1208-x
 box(Rect2(x-10,105,span+23,365),FACE,S.LINE,14)
 if not stops:starboard()
 badge(Vector2(x+32,149),row[0],row[1])
 text(Vector2(x+73,157),"ON FOOT" if stops else "REGIONAL PORT",span-82,17,S.AQUA)
 strong(Vector2(x+17,222),r.name,span-30,28,S.INK)
 text(Vector2(x+17,258),pc.figures.text,span-31,21,S.GOLD)
 draw_line(Vector2(x+17,280),Vector2(1189,280),S.LINE,2.)
 prose(Rect2(x+17,302,span-30,149),r.body,19,S.INK)

func starboard():
 dots(Rect2(62,117,682,336),ICE,19)
 for radius in [60,112,169]:draw_circle(Vector2(406,276),radius,S.LINE,false,1.,true)
 for i in keys.size():
  var ink:=S.GOLD if keys[i]==pc.index else ICE
  draw_line(anchors[i],points[i],Color(ink,.75),1.6,true)
  draw_circle(anchors[i],5,WELL)
  draw_circle(anchors[i],3,ink)
 for i in keys.size():
  var p:=points[i]
  var row:Dictionary=pc.items[keys[i]]
  var selected:bool=keys[i]==pc.index
  var tone:=S.GOLD if selected else ICE
  if selected:draw_circle(p,31,tone,false,1.8,true)
  badge(p,row.get("symbol","station"),tone,23 if selected else 18)
  var nameplate:=Rect2(p.x-75,p.y+33,150,28)
  box(nameplate,WELL,tone if selected else S.LINE,6)
  center(p+Vector2(0,53),row.name,141,17,tone)
 text(Vector2(73,462),"REGIONAL POSITIONS    /    XZ",360,15,S.MUTED)
