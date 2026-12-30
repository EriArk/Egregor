# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Fold=preload("res://scripts/fold_space.gd")
const Dig=preload("res://scripts/cluster_fields.gd")
const Ark=preload("res://scripts/ruin_ark.gd")
const Machine=preload("res://scripts/relic_machine.gd")
const City=preload("res://scripts/city_formation.gd")
const Bloom=preload("res://scripts/crown_bloom.gd")
# A portable walking map (Home._open_walk_menu -> Wayfinder), never
# a cockpit instrument. Wayfinder projects its own hit targets via chart().
const Style=preload("res://scripts/world_paper.gd")
const L=preload("game_language.gd")

static func t(text:String)->String:return L.t(text,"atlas-paper")

var trail
var trail_stop:=-1
var trail_here:Vector3
var district
var foot:=Vector2.ZERO
var selected:=""
var ship_parked:=true

func focus_stop(port,position_on_deck:Vector2,stop:String,parked:=true) -> void:
 trail=null;crown.clear();district=port;foot=position_on_deck;selected=stop;ship_parked=parked;queue_redraw()

# The axial dock is at the left. Starboard points up on this deck plan.
func chart(p:Vector2) -> Vector2:return Vector2(97,86)+Vector2(p.y,-p.x)*9.0

func deck(rect:Rect2) -> void:
 var a:=chart(rect.position);var b:=chart(rect.end)
 var shape:=Rect2(a,b-a).abs()
 draw_style_box(Style.frame(Style.SELECTED,Style.HEAD,0,0,6,1),shape)

func _draw() -> void:
 Style.card(self,Rect2(Vector2.ZERO,size),Style.CREAM,17,false)
 if trail is Fold:draw_vault();return
 if trail is Dig:draw_trail();return
 if trail is Ark:draw_ark();return
 if trail is Machine:draw_machine();return
 if trail:draw_trail();return
 if not crown.is_empty():draw_crown();return
 if not district:return
 var dock:=chart(Vector2.ZERO)
 draw_circle(dock,81,Style.SELECTED,true,-1,true)
 draw_arc(dock,81,0,TAU,64,Style.MUTED,1.4,true)
 deck(Rect2(-1.7,7,3.4,6));deck(Rect2(-4.1,13,8.2,13.4));deck(district.WING);deck(district.MESS)
 var font:=Style.face(800)
 for edge:Array in district.EDGES:
  draw_line(chart(district.POINTS[edge[0]]),chart(district.POINTS[edge[1]]),Style.LINE,1.4,true)
 if district.STOPS.has(selected):
  var path:PackedVector2Array=district.route(foot,selected)
  for i in range(1,path.size()):
   draw_line(chart(path[i-1]),chart(path[i]),Style.GOLD,5,true)
   draw_line(chart(path[i-1]),chart(path[i]),Style.SUN,2.5,true)
 var labels:={"berth":Vector2(74,126),"departures":Vector2(64,217),"port_service":Vector2(391,153),"loading_bay":Vector2(391,64),"mess":Vector2(391,214),"pier":Vector2(170,18)}
 for key:String in district.STOPS:
  var stop:Vector2=chart(district.POINTS[district.STOPS[key][0]])
  var label:Vector2=labels[key]
  var title:=t("Landing pad" if key=="berth" and not ship_parked else district.STOPS[key][1])
  var width:=193. if key=="departures" else (121. if key=="berth" else 203.)
  if key!="berth":
   var tip:=label+Vector2(minf(width,font.get_string_size(title,0,-1,17).x)+5,-5) if key=="departures" else label+Vector2(-6,-5)
   draw_polyline(PackedVector2Array([stop,Vector2(stop.x+(tip.x-stop.x)*0.38,tip.y),tip]),Style.MUTED,1,true)
  if key==selected:
   draw_circle(stop,10,Style.SUN,true,-1,true)
   draw_arc(stop,11,0,TAU,28,Style.GOLD,2.,true)
  draw_circle(stop,6 if selected==key else 4,Style.HEAD if key==selected else Style.MUTED,true,-1,true)
  Style.print_at(self,label,title,width,17,Style.HEAD if selected==key else Style.DARK)
 draw_circle(chart(foot),6,Style.SURFACE,true,-1,true)
 draw_circle(chart(foot),4,Color("117d87"),true,-1,true)
 draw_circle(Vector2(430,21),4,Color("117d87"))
 Style.print_at(self,Vector2(441,27),t("You are here"),150,16,Style.MUTED)

var crown:={}
var coast_line:=PackedVector2Array()

func focus_crown(ship,pick:int) -> void:
 trail=null
 var g=ship.region_session.garden
 foot=g.xz(ship.echoes.to_local(ship.walker.global_position))
 var points:={-1:g.PAD}
 for id in g.entities:
  var e:Dictionary=g.entities[id]
  if e.kind==2:points[id]=g.xz(e.p)
 coast_line.clear()
 for i in 112:
  var a:=TAU*i/112.
  coast_line.append(g.coast.polar(a,g.terrain[0]*g.coast.headland(a,g.terrain[1])))
 crown={"pick":pick,"points":points};queue_redraw()

func draw_crown() -> void:
 var center:=Vector2(125,112)
 var font:=Style.face(800)
 var target:Vector2=crown.points.get(crown.pick,foot)
 var stops:=Bloom.Lodge.STOPS
 if stops.has(crown.pick):target=Bloom.xz(stops[crown.pick][1])
 var origin:=(foot+target)*.5
 var span:=maxf(36.,foot.distance_to(target)*.62)
 var magnify:=89./span
 var offset:=Vector2(438,112)
 draw_circle(center,109,Style.SELECTED)
 var curve:=PackedVector2Array()
 for v in coast_line:curve.append(center+v*.198)
 draw_colored_polygon(curve,Color("5eb5a5"))
 for radius in [18.,33.,49.,65.]:
  var contour:=PackedVector2Array()
  for i in coast_line.size():
   var dir:=coast_line[i].normalized()
   var a:=dir.angle()
   var level:float=radius-.198*(13.*sin(4.*a)+8.*sin(3.*a))
   contour.append(center+dir*minf(level,.174*coast_line[i].length()))
  contour.append(contour[0])
  draw_polyline(contour,Color("c0fce480"),1.2,true)
 curve.append(curve[0]);draw_polyline(curve,Style.MUTED,1.5,true)
 for radius in [36,67,99]:
  draw_arc(offset,radius,0,TAU,64,Style.LINE,1.4,true)
 draw_dashed_line(offset-Vector2(102,0),offset+Vector2(102,0),Style.LINE)
 draw_dashed_line(offset-Vector2(0,102),offset+Vector2(0,102),Style.LINE)
 draw_string(font,Vector2(431,15),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.MUTED)
 Style.print_at(self,Vector2(542,117),L.t("%d m","atlas")%roundi(span),58,16,Style.MUTED)
 for zoom in [false,true]:
  var player:=offset+(foot-origin)*magnify if zoom else center+foot*.198
  var aim:=offset+(target-origin)*magnify if zoom else center+target*.198
  if zoom:
   for lane in Bloom.Lodge.LANES:
    var a:=offset+(Bloom.xz(lane[0])-origin)*magnify
    var b:=offset+(Bloom.xz(lane[1])-origin)*magnify
    if maxf(a.distance_to(offset),b.distance_to(offset))<97.:draw_line(a,b,Style.MUTED,2.)
  for code in stops:
   if not zoom and code!=crown.pick:continue
   var point:=offset+(Bloom.xz(stops[code][1])-origin)*magnify if zoom else aim
   if zoom and point.distance_to(offset)>100.:continue
   var radius:=7. if zoom else 4.
   var badge:=PackedVector2Array()
   for i in 4:badge.append(point+Vector2.UP.rotated(i*PI*.5)*radius)
   draw_colored_polygon(badge,Style.GOLD if code==crown.pick else Style.INK)
   if code==crown.pick:draw_arc(point,radius+3.,0,TAU,24,Style.INK,2.,true)
  if crown.pick!=0:draw_dashed_line(player,aim,Style.INK,2.,6.)
  for id in crown.points:
   var v:Vector2=crown.points[id]
   var point:=offset+(v-origin)*magnify if zoom else center+v*.198
   if zoom and point.distance_to(offset)>103.:continue
   var r:=8. if zoom else 4.
   if id==-1:
    draw_rect(Rect2(point-Vector2.ONE*r,Vector2.ONE*r*2),Style.INK)
   else:
    draw_circle(point,r+1.,Style.PAPER)
    for k in 5:draw_circle(point+Vector2.UP.rotated(k*TAU/5.)*r*.6,r*.44,Bloom.COLORS[Bloom.primary(id)].darkened(.23))
    draw_circle(point,r*.34,Color("ffc564"))
   if id==crown.pick:draw_arc(point,r+4.,0,TAU,32,Style.INK,2.,true)
  draw_circle(player,6.,Style.PAPER);draw_circle(player,4.,Color("087980"))

func focus_trail(plan,at:Vector3,stop:int) -> void:
 district=null;crown.clear()
 trail=plan;trail_stop=stop;trail_here=at
 queue_redraw()

func chart_trail(p:Vector3) -> Vector2:
 return trail.project(p)

func draw_trail() -> void:
 var bounds:=Rect2(Vector2.ZERO,Vector2.ZERO)
 for node in trail.nodes:bounds=bounds.expand(chart_trail(node.p))
 var zoom:=(size-Vector2(162,76))/bounds.size
 var project:=func(p:Vector3)->Vector2:return size*.5+(chart_trail(p)-bounds.get_center())*zoom
 for water in trail.waters:
  var rim:=PackedVector2Array()
  for p in water:rim.append(project.call(p))
  draw_colored_polygon(rim,Style.BLUE)
  rim.append(rim[0]);draw_polyline(rim,Style.TONES[3],1.5,true)
 var city:=trail is City
 if city:
  for gap in trail.gap_lines:
   var a:Vector2=project.call(gap[0]);var b:Vector2=project.call(gap[1])
   draw_dashed_line(a,b,Style.ROSE,2.,4.)
  for id in trail.lots.values():
   var center:Vector2=project.call(trail.nodes[id].p)
   var extent:=Vector2(8.,8.)*zoom
   draw_rect(Rect2(center-extent,extent*2.),Style.SELECTED)
 var path:PackedVector2Array
 for span in trail.spans:
  path=PackedVector2Array()
  for p in span.points:path.append(project.call(p))
  draw_polyline(path,Style.LINE,8.,true)
  draw_polyline(path,Style.TONES[3] if span.kind in ["stair","flyover"] else Style.MUTED,2.,true)
 path=PackedVector2Array()
 for p in trail.route(trail_here,trail_stop):path.append(project.call(p))
 if path.size()>1:
  draw_polyline(path,Style.GOLD,6.,true)
  draw_polyline(path,Style.SUN,3.,true)
 for i in trail.nodes.size():
  var node:Dictionary=trail.nodes[i]
  if node.kind in ["entry","turn","junction","loop"] or node.kind.begins_with("quay_turn_") or node.kind.begins_with("civic_"):continue
  var pt:Vector2=project.call(node.p)
  var tone:Color=Style.GOLD if i==trail_stop else Style.MUTED
  draw_circle(pt,15.,Style.SUN if i==trail_stop else Style.SELECTED)
  draw_arc(pt,15.,0,TAU,32,tone,2.,true)
  if node.kind.begins_with("layer"):
   if trail.connected(i):draw_polyline(PackedVector2Array([pt+Vector2(-7,0),pt+Vector2(-2,5),pt+Vector2(7,-5)]),Style.GOLD,2.6,true)
   elif trail.laws[node.glyph]==0:
    draw_arc(pt,6,0,TAU,24,Style.INK,1.8,true)
    draw_circle(pt,2.,Style.INK)
   else:
    for dx in [-4.,2.]:draw_polyline(PackedVector2Array([pt+Vector2(dx-2.,-5),pt+Vector2(dx+3.,0),pt+Vector2(dx-2.,5)]),Style.INK,2.1,true)
  elif node.kind=="scope":
   draw_line(pt+Vector2(-7,3),pt+Vector2(7,-6),Style.INK,5.)
   for x in [-5.,5.]:draw_line(pt,pt+Vector2(x,8),Style.INK,1.8)
  elif node.kind=="samples":
   draw_polyline(PackedVector2Array([pt+Vector2(-3,-8),pt+Vector2(-3,-3),pt+Vector2(-8,7),pt+Vector2(8,7),pt+Vector2(3,-3),pt+Vector2(3,-8)]),Style.INK,2.)
   draw_line(pt+Vector2(-5,2),pt+Vector2(5,2),Style.INK,2.)
  elif node.kind=="rays":
   draw_colored_polygon(PackedVector2Array([pt+Vector2(-9,-2),pt+Vector2(0,-6),pt+Vector2(9,-2),pt+Vector2(0,4)]),Style.INK)
   draw_line(pt,pt+Vector2(-2,9),Style.INK,2.)
  elif node.kind=="iris":
   draw_rect(Rect2(pt-Vector2(9,6),Vector2(18,12)),Style.INK,false,1.8)
   draw_dashed_line(pt+Vector2(3,-5),pt+Vector2(3,5),Style.INK,1.7,2.)
  elif node.kind=="council":
   draw_arc(pt+Vector2(0,1),8.,PI,TAU,18,Style.INK,2.,true)
   for x in [-6.,0.,6.]:draw_line(pt+Vector2(x,1),pt+Vector2(x,7),Style.INK,1.9)
   draw_line(pt+Vector2(-9,8),pt+Vector2(9,8),Style.INK,2.)
  elif node.kind=="records":
   for y in [-5,0,5]:draw_rect(Rect2(pt+Vector2(-8,y-1),Vector2(16,3)),Style.INK)
  elif node.kind=="envoys":
   draw_line(pt+Vector2(-6,-9),pt+Vector2(-6,9),Style.INK,2.)
   draw_colored_polygon(PackedVector2Array([pt+Vector2(-6,-8),pt+Vector2(9,-3),pt+Vector2(-6,2)]),Style.INK)
  elif node.kind=="bakery":
   draw_arc(pt+Vector2(0,3),8.,PI,TAU,16,Style.INK,2.1,true)
   draw_line(pt+Vector2(-8,4),pt+Vector2(8,4),Style.INK,2.,true)
   for x in [-4.,0.,4.]:draw_line(pt+Vector2(x,-3),pt+Vector2(x-1,0),Style.INK,1.8,true)
  elif node.kind=="cafe":
   draw_rect(Rect2(pt+Vector2(-7,-4),Vector2(11,8)),Style.INK,false,2.)
   draw_arc(pt+Vector2(4,0),3.,-PI*.5,PI*.5,8,Style.INK,2.,true)
   draw_line(pt+Vector2(-8,7),pt+Vector2(7,7),Style.INK,2.,true)
  elif node.kind=="tide_clock":
   draw_arc(pt,8,0,TAU,24,Style.INK,2.,true)
   draw_polyline(PackedVector2Array([pt+Vector2(0,-6),pt,pt+Vector2(4,1)]),Style.INK,2.,true)
  elif node.kind=="pasture":
   draw_arc(pt,6,0,PI,12,Style.INK,2.,true)
   for s in [-1.,1.]:draw_line(pt+Vector2(6*s,0),pt+Vector2(9*s,-6),Style.INK,2.5,true)
  elif node.kind=="creamery":
   draw_polyline(PackedVector2Array([pt+Vector2(-7,6),pt+Vector2(-7,-2),pt+Vector2(0,-8),pt+Vector2(7,-2),pt+Vector2(7,6),pt+Vector2(-7,6)]),Style.INK,2.,true)
  elif node.kind=="seam":
   draw_polyline(PackedVector2Array([pt+Vector2(-8,0),pt+Vector2(1,-9),pt+Vector2(8,1),pt+Vector2(-3,8),pt+Vector2(-8,0)]),Style.INK,2.,true)
  elif node.kind=="rim":
   for r in [3.,8.]:draw_arc(pt,r,0,TAU,24,Style.INK,2.,true)
  elif node.kind=="smelter":
   for x in [-7.,1.]:draw_rect(Rect2(pt+Vector2(x,-7),Vector2(5,14)),Style.INK)
  elif node.kind=="cage":
   for s in [-1.,1.]:draw_polyline(PackedVector2Array([pt+Vector2(-6,s*2),pt+Vector2(0,s*8),pt+Vector2(6,s*2)]),Style.INK,2.,true)
  elif node.kind in ["cave","west","east"]:
   draw_arc(pt+Vector2(0,4),8.,PI,TAU,12,Style.INK,2.6,true)
   draw_line(pt+Vector2(-9,5),pt+Vector2(9,5),Style.INK,1.8,true)
  elif node.kind in ["spring","pool","lookout"]:
   for height in [-3,3]:
    draw_polyline(PackedVector2Array([pt+Vector2(-9,height),pt+Vector2(-4,height-2),pt+Vector2(4,height+2),pt+Vector2(9,height)]),Style.INK,2.,true)
  elif node.kind=="column":
   for x in [-6.,0.,6.]:
    draw_line(pt+Vector2(x,6),pt+Vector2(x,absf(x)-8.),Style.INK,3.,true)
  elif node.kind=="cross":
   for y in [-4.,4.]:draw_line(pt+Vector2(-8,y),pt+Vector2(8,y),Style.INK,2.,true)
  elif node.kind=="archive":
   for dx:float in [-5.,0.,5.]:draw_line(pt+Vector2(dx,-6.),pt+Vector2(dx,6.),Style.INK,3.,true)
  elif node.kind=="echo":
   draw_circle(pt,3.,Style.INK)
   draw_arc(pt,8.,-2.,2.,24,Style.INK,2.,true)
  elif node.kind=="gallery":
   draw_arc(pt,6.,PI,TAU,16,Style.INK,2.,true)
   draw_line(pt+Vector2(-8,4),pt+Vector2(8,4),Style.INK,2.,true)
   draw_circle(pt+Vector2(0,7),1.6,Style.INK)
  elif node.kind in ["court","skywalk"]:
   draw_line(pt+Vector2(-8,-4),pt+Vector2(8,-4),Style.INK,2.,true)
   draw_arc(pt+Vector2(0,6),7.,PI,TAU,16,Style.INK,2.,true)
  elif node.kind=="pad":
   draw_arc(pt,7.,0,TAU,24,Style.INK,2.,true)
  else:
   draw_line(pt+Vector2(0,8),pt-Vector2(0,4),Style.INK,2.,true)
   draw_polyline(PackedVector2Array([pt+Vector2(-7,-4),pt+Vector2(0,2),pt+Vector2(7,-4)]),Style.INK,2.,true)
   if node.kind!="fork":draw_circle(pt-Vector2(0,5),5.,Style.INK)
  var below:bool=node.kind in ["pad","cave","heart","garden"]
  if trail.cut.has_area():below=node.kind in ["pad","west","east","cross"]
  if city:below=node.kind in ["archive","pad","skywalk"]
  var label_at:=pt+Vector2(-72,33 if below else -21)
  if node.kind=="botany":label_at=pt+Vector2(-125.,4.)
  if node.kind=="rays":label_at=pt+Vector2(-72.,33.)
  if node.kind=="council":label_at=pt+Vector2(-72,34)
  if node.kind=="iris":label_at=pt+Vector2(-72,34 if not city else -21)
  if node.kind=="envoys":label_at=pt+Vector2(-72,34)
  if node.kind=="bakery":label_at=pt+Vector2(-128.,5.)
  if node.kind=="cafe":label_at=pt+Vector2(-30.,5.)
  if node.kind=="lookout":label_at=pt+Vector2(-72.,34.)
  if city and node.kind in ["pasture","creamery"]:label_at=pt+Vector2(-136.,5.)
  if city and node.kind in ["court","skywalk"]:label_at=pt+Vector2(-138.,6.)
  var name:=t(node.name)
  var font:=Style.face(800)
  var px:=16
  while px>14 and font.get_string_size(name,0,-1,px).x>144.:px-=1
  var label_width:=minf(144.,font.get_string_size(name,0,-1,px).x)
  var box:=Rect2(label_at+Vector2(68.-label_width*.5,-16),Vector2(label_width+8.,21.))
  box.position=box.position.clamp(Vector2.ONE,size-box.size-Vector2.ONE)
  Style.pill(self,box,Style.SUN if i==trail_stop else Style.CREAM)
  draw_string(font,box.position+Vector2(4,16),name,HORIZONTAL_ALIGNMENT_CENTER,label_width,px,Style.INK)
 var pilot:Vector2=project.call(trail_here)
 pilot=pilot.clamp(Vector2.ONE*8.,size-Vector2.ONE*8.)
 draw_circle(pilot,6.,Style.SURFACE,true,-1,true)
 draw_circle(pilot,4.,Style.HEAD,true,-1,true)

# Unroll the helix into rows. Consecutive lift stops line up vertically.
func draw_machine() -> void:
 var dots:=PackedVector2Array()
 var font:=Style.face(800)
 var row:float=size.y/trail.decks
 var active:=Style.SEA
 var pilot:=Vector2.ZERO
 var nearest:=INF
 for i in trail.nodes.size():
  var n:Dictionary=trail.nodes[i]
  var level:int=n.deck
  var col:int=i%4 if level%2==0 else 3-i%4
  var p:=Vector2(51.+(size.x-94.)*col/3.,size.y-row*(level+.5)-6.)
  dots.append(p)
  if i%4==0:
   draw_string(font,Vector2(0,p.y+5.),str(level+1).pad_zeros(2),HORIZONTAL_ALIGNMENT_LEFT,32,14,Style.MUTED)
   if level>0:draw_dashed_line(p,dots[i-1],active if trail.unlocked(level-1) else Style.MUTED,2.,5.)
  else:draw_line(dots[i-1],p,Style.LINE,5.,true)
  if i>0:
   var a:Vector3=trail.nodes[i-1].p
   var closest:=Geometry3D.get_closest_point_to_segment(trail_here,a,n.p)
   if trail_here.distance_squared_to(closest)<nearest:
    nearest=trail_here.distance_squared_to(closest)
    pilot=dots[i-1].lerp(p,a.distance_to(closest)/a.distance_to(n.p))
 for i in dots.size():
  var pt:=dots[i]
  var n:Dictionary=trail.nodes[i]
  var on:bool=trail.connected(i) or (trail.lifts.has(i) and trail.unlocked(mini(i,trail.lifts[i])/4)) or (n.kind in ["gate","crown"] and trail.complete())
  var dye:Color=active if on else Style.MUTED
  draw_circle(pt,12.,Style.SELECTED)
  if i==trail_stop:draw_arc(pt,15.,0.,TAU,28,Style.GOLD,2.,true)
  if n.glyph==0:
   var line:=PackedVector2Array()
   for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:line.append(pt+axis*9.)
   draw_polyline(line,dye,2.,true)
  elif trail.lifts.has(i):
   var d:=Vector2.UP if trail.lifts[i]>i else Vector2.DOWN
   draw_line(pt-d*7.,pt+d*7.,dye,2.,true)
   draw_polyline(PackedVector2Array([pt-Vector2(6,0),pt+d*7.,pt+Vector2(6,0)]),dye,2.,true)
  else:draw_arc(pt,8.,0.,TAU,26,dye,2.,true)
  var label:String=n.name if n.glyph<0 or i<=2 else L.t(Machine.GLYPHS[n.glyph],"frontier-relic")
  Style.print_at(self,pt+Vector2(-45.,26.),t(label),90,15,Style.GOLD if trail_stop==i else Style.INK,HORIZONTAL_ALIGNMENT_CENTER)
 draw_circle(pilot,6.,Style.PAPER);draw_circle(pilot,3.7,Color("087980"))

func draw_vault() -> void:
 if trail.active>=0 or trail.inner.has(trail_stop):
  draw_cell(trail.active if trail.active>=0 else trail.inner[trail_stop])
  return
 var font:=Style.face(800)
 var width:float=(size.x-64.)/trail.legs.size()
 var center:=Vector2(32.,size.y*.49)
 var active:=Style.SEA
 for n in trail.wings.size():
  draw_stair(n,center,width)
 for i in trail.legs.size():
  var leg:Dictionary=trail.legs[i]
  var a:Vector2=center+Vector2.RIGHT*i*width
  var p:=a+Vector2.RIGHT*width*.5
  var ink:Color=active if leg.face==trail.face else Style.MUTED
  draw_line(a,a+Vector2.RIGHT*width,ink,2.,true)
  draw_circle(p,21.,Style.SURFACE)
  draw_arc(p,19.,0.,TAU,32,ink,1.6,true)
  var down:=Vector2.DOWN.rotated(leg.face*Fold.QUARTER)
  var side:=down.orthogonal()
  draw_line(p-down*10.,p+down*8.,ink,2.,true)
  draw_polyline(PackedVector2Array([p+side*6.,p+down*8.,p-side*6.]),ink,2.,true)
  draw_line(p+down*12.-side*7.,p+down*12.+side*7.,ink,2.,true)
  Style.print_at(self,p+Vector2(-width*.5,-32.),t(Fold.TYPES[leg.kit]),width,15,Style.INK,HORIZONTAL_ALIGNMENT_CENTER)
  draw_string(font,p+Vector2(-width*.5,41.),L.t("%d m","atlas")%int(leg.length),HORIZONTAL_ALIGNMENT_CENTER,width,14,ink)
  var progress:float=(trail.nodes[i].p.z-trail_here.z)/leg.length
  if absf(trail_here.x)<20. and progress>=0 and progress<=1:
   var mark:=a+Vector2(width*progress,-63.)
   draw_circle(mark,6.,Style.INK);draw_line(mark,mark+Vector2.DOWN*12.,Style.INK,2.)
 for i in trail.legs.size()+1:
  var p:Vector2=center+Vector2.RIGHT*width*i
  var tone:Color=Style.GOLD if trail_stop==i else Style.INK
  draw_circle(p,11.,Style.SELECTED)
  draw_arc(p,11.,0.,TAU,24,tone,1.6,true)
  var symbol:="↩" if i==0 or i==trail.legs.size() else str(i)
  draw_string(font,p+Vector2(-11.,5.),symbol,HORIZONTAL_ALIGNMENT_CENTER,22.,14,tone)
  if trail_stop==i:draw_string(font,p+Vector2(-56.,62.),trail.nodes[i].name,HORIZONTAL_ALIGNMENT_CENTER,112.,15,tone)

func draw_stair(n:int,center:Vector2,width:float) -> void:
 var wing:Dictionary=trail.wings[n]
 var signum:float=-wing.sign
 var left:Vector2=center+Vector2.RIGHT*wing.a*width
 var right:Vector2=center+Vector2.RIGHT*wing.b*width
 var rise:=Vector2.DOWN*signum*minf(112.,size.y*.5-32.)
 var a:=left+rise;var b:=right+rise
 var color:Color=Style.SEA if n==0 else Style.TONES[2]
 var mid:=a.lerp(b,.5)
 draw_polyline(PackedVector2Array([left,a,b,right]),color,1.6,true)
 for end in [a,b]:
  draw_circle(end,6.,Style.SURFACE)
  draw_arc(end,6.,0.,TAU,20,color,2.,true)
 var selected:bool=trail_stop==wing.seal or trail_stop==wing.hall
 var ink:=Style.GOLD if selected else color
 Style.pill(self,Rect2(mid-Vector2(61,13),Vector2(122,26)),Style.SUN if selected else Style.CREAM)
 var glyph:=mid+Vector2(-52.,6.)
 var steps:=PackedVector2Array([glyph])
 for i in 3:
  glyph+=Vector2.RIGHT*5.;steps.append(glyph)
  glyph+=Vector2.UP*4.;steps.append(glyph)
 draw_polyline(steps,ink,2.,true)
 Style.print_at(self,mid+Vector2(-32.,5.),t(Fold.SIGN[n]+" stairs"),90,15,ink,HORIZONTAL_ALIGNMENT_CENTER)
 var here:bool=absf(trail_here.x-wing.base.x)<23.
 var pin:=mid+Vector2(0.,signum*19.)
 if wing.open:
  var jewel:=mid+Vector2(0.,signum*20.)
  var gem:=PackedVector2Array()
  for j in 5:gem.append(jewel+Vector2.UP.rotated(j*PI*.5)*6.)
  draw_polyline(gem,ink,2.,true)
  if here and trail_here.z< -120.:pin=jewel
  else:pin=mid-Vector2(0.,signum*20.)
 if here:
  draw_circle(pin,4.,Style.INK)

func draw_cell(idx:int) -> void:
 var cell:Dictionary=trail.chambers[idx]
 var s:=minf((size.x-160.)/(2.*cell.radius+12.),(size.y-90.)/cell.radius)
 var mid:=Vector2(size.x*.5,size.y*.5-cell.side*cell.radius*s*.44)
 var rim:=PackedVector2Array()
 var mint:=Style.SEA
 var span:float=cell.radius*s
 for p:Vector3 in cell.rim:
  var d:Vector3=p-cell.center
  rim.append(mid+Vector2(-d.z,d.x)*s)
 draw_polyline(rim,Style.LINE,8.,true)
 draw_polyline(rim,mint,2.,true)
 var a:=rim[0];var b:=rim[-1]
 var ends:=[a-Vector2.RIGHT*s*6.,b+Vector2.RIGHT*s*6.]
 var state:="Bridge ready" if cell.joined else "Gap"
 if trail.active==idx and trail.travel>0.:state="Moving"
 var color:Color=Style.GOLD if cell.joined else Style.MUTED
 for j in 12:
  var y:=0. if cell.joined else (-4. if j%2 else 4.)
  var u:=a.lerp(b,(j+.52)/12.)+Vector2.DOWN*y
  draw_rect(Rect2(u-Vector2(span/14.,3.),Vector2(span/7.,6.)),color)
 Style.print_at(self,mid+Vector2(-span,cell.side*span*.4+5.),t(state),span*2.,16,color,HORIZONTAL_ALIGNMENT_CENTER)
 for j in 2:
  var end:Vector2=ends[j]
  var button:Vector2=b if j else a
  draw_line(end,button,Style.INK,2.,true)
  draw_circle(button,10.,Style.SURFACE)
  draw_arc(button,9.,0.,TAU,24,Style.GOLD,2.,true)
  for i in 4:
   var spoke:=Vector2.RIGHT.rotated(i*PI*.5)
   draw_line(button+spoke*3.,button+spoke*12.,Style.GOLD,2.,true)
  var mark:Color=mint if not j else Style.GOLD
  draw_circle(end,7.,mark)
  if (j==0 and trail_stop==cell.entry) or (j==1 and trail_stop==cell.goal):
   draw_arc(end,11.,0.,TAU,20,mark,1.6,true)
  var caption:="Back" if not j else ("Heart" if cell.last else "Deeper")
  Style.print_at(self,end+Vector2(-40.,-cell.side*22.+5.),t(caption),80,16,mark,HORIZONTAL_ALIGNMENT_CENTER)
 if cell.has("regulator"):
  var pin:Vector3=trail.nodes[cell.regulator].p-cell.center
  var when:=mid+Vector2(-pin.z,pin.x)*s
  draw_line(b,when,Style.GOLD,2.,true)
  draw_circle(when,11.,Style.SURFACE)
  draw_arc(when,10.,0.,TAU,24,Style.GOLD if trail_stop==cell.regulator else Style.SEA,2.5,true)
  draw_polyline(PackedVector2Array([when+Vector2.UP*7,when,when+Vector2(5,2)]),Style.INK,1.8,true)
  Style.print_at(self,when+Vector2(-54.,-cell.side*22.+5.),Fold.Ledger.t("badge"),108.,16,Style.SEA,HORIZONTAL_ALIGNMENT_CENTER)
 if trail.active==idx:
  var d:Vector3=trail_here-cell.center
  var here:=mid+Vector2(-d.z,d.x)*s
  draw_circle(here,7.,Style.SURFACE);draw_circle(here,4.,Style.INK)

func draw_ark() -> void:
 var font:=Style.face(800)
 var mint:=Style.SEA
 var step:float=(size.y-48.)/trail.decks
 var dots:Dictionary={}
 for i in trail.decks:
  var lane:float=(size.x-204.)*(.5 if i%2==0 else -.5)
  var mid:=Vector2(size.x*.5+40.,size.y-20.-step*(i+.5))
  var level:Dictionary=trail.tier[i]
  dots[level.entry]=mid-Vector2.RIGHT*lane
  dots[level.exit]=mid+Vector2.RIGHT*lane
  dots[level.pump]=mid-Vector2.DOWN*step*.31
  dots[level.nest]=mid+Vector2.DOWN*step*.31
  draw_string(font,Vector2(5.,mid.y+5.),"L"+str(i+1),HORIZONTAL_ALIGNMENT_LEFT,32.,15,Style.MUTED)
 dots[0]=Vector2(28.,size.y-17.)
 dots[1]=Vector2(71.,size.y-17.)
 var best:=INF;var here:=Vector2.ZERO
 for edge in trail.spans:
  var a:Vector2=dots[edge.a];var b:Vector2=dots[edge.b]
  draw_line(a,b,mint if edge.kind=="lift" else Style.LINE,2.4,true)
  for j in range(1,edge.points.size()):
   var point:Vector3=Geometry3D.get_closest_point_to_segment(trail_here,edge.points[j-1],edge.points[j])
   var d:=trail_here.distance_squared_to(point)
   if d>=best:continue
   best=d
   var fraction:float=point.distance_to(edge.points[j-1])/edge.points[j-1].distance_to(edge.points[j])
   here=a.lerp(b,(j-1.+fraction)/(edge.points.size()-1))
 for id:int in dots:
  var n:Dictionary=trail.nodes[id]
  var p:Vector2=dots[id]
  var pen:Color=mint if trail.live(n.deck) else Style.MUTED
  draw_circle(p,8.,Style.SURFACE)
  if id==trail_stop:draw_circle(p,12.,Style.GOLD,false,1.7,true)
  if n.glyph==0:
   var diamond:=PackedVector2Array()
   for j in 5:diamond.append(p+Vector2.UP.rotated(j*PI*.5)*8.)
   draw_polyline(diamond,pen,2.,true)
  elif n.glyph==1:
   for j in 4:draw_circle(p+Vector2.UP.rotated(j*PI*.5)*4.,3.,pen)
  elif trail.lifts.has(id):
   var side:=1. if trail.lifts[id]>id else -1.
   draw_polyline(PackedVector2Array([p+Vector2(-6.,side*3.),p+Vector2(0.,-side*4.),p+Vector2(6.,side*3.)]),mint,2.,true)
  else:draw_circle(p,7.,Style.INK,false,1.5,true)
 draw_circle(here,4.,Style.INK)
 Style.print_at(self,Vector2(12.,17.),t("◇ Drive    ✤ Habitat    ◯ Gate"),size.x-24.,15,Style.INK)
