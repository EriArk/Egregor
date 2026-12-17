# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A directory over the public civil atlas and the helm's known contacts.
## Rows store chart and contact IDs separately. Browsing never commits a course.
const Map:=preload("res://scripts/atlas_catalog.gd")
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const Ferries:=preload("public_line.gd")
const TREE:=Rect2(38,145,519,414)
const SHOW:=Rect2(637,491,421,48)
const PAGE:=9
const STEP:=46
var rows:Array[Dictionary]=[]
var index:=0
var top:=0
var open:Dictionary={}
var chosen:=""
var last_map:=-1
var down:=-1
var origin:=Vector2.ZERO
var scroll_start:=0
var dragged:=false
var repeat:=0.
var held:=0
var by_zone:Array[PackedInt32Array]=[]
var contacts:Dictionary={}
var fragment:=false

func enter(c) -> void:
 var atlas:Map=c.scene.catalog
 if by_zone.is_empty():
  for zone in Map.START.size():by_zone.append(PackedInt32Array())
  for i in atlas.zones.size():
   if atlas.zones[i]>=0:by_zone[atlas.zones[i]].append(i)
 fragment=c.helm.a.world.lumi
 contacts.clear()
 for id:int in atlas.ports:
  var known:=PackedInt32Array()
  for contact:int in c.helm.a.chart_contacts(atlas.ports[id]):
   var item:Dictionary=c.helm.a.CATALOG[contact]
   if item.has("site") or item.has("drift"):known.append(contact)
  contacts[id]=known
 var current:int=c.remote if c.remote>=0 and atlas.zones[c.remote]>=0 else c.region
 var zone:=atlas.zones[current]
 var local:bool=c.is_detail() and c.focus in contacts.get(current,[])
 if current!=last_map or local:
  open["c%d"%Map.ALLEGIANCE[zone]]=true
  open["z%d"%zone]=true
  open["r%d"%current]=true
  chosen="r%d"%current
  last_map=current
 if local:chosen="p%d"%c.focus
 if fragment and c.remote==Map.R.Optical.FRAGMENT:chosen="fragment"
 down=-1;held=0;repeat=0.
 rebuild(atlas)

func add(key:String,name:String,level:int,parent:int,id:int,zone:int,icon:String,count:int,contact:=-1) -> int:
 if key==chosen:index=rows.size()
 rows.append({"key":key,"title":name,"level":level,"parent":parent,"id":id,"zone":zone,
  "icon":icon,"count":count,"contact":contact})
 return rows.size()-1

func rebuild(atlas:Map) -> void:
 rows.clear();index=0
 if fragment:add("fragment",Map.R.Optical.TITLE,0,-1,Map.R.Optical.FRAGMENT,-1,"chart",0)
 for group in Map.COALITIONS.size():
  var key:="c%d"%group
  var first:=Map.ALLEGIANCE.find(group)
  var base:=add(key,Map.COALITIONS[group],0,-1,Map.START[first],first,"friends",Map.ALLEGIANCE.count(group))
  if not open.has(key):continue
  for z in Map.START.size():
   if Map.ALLEGIANCE[z]!=group:continue
   var sector:=add("z%d"%z,Map.SECTORS[z]+" sector",1,base,Map.START[z],z,"chart",by_zone[z].size())
   if not open.has(rows[sector].key):continue
   for id in by_zone[z]:
    var places:PackedInt32Array=contacts.get(id,PackedInt32Array())
    var node:=add("r%d"%id,atlas.title(id),2,sector,id,z,"globe",places.size())
    if not open.has(rows[node].key):continue
    for contact in places:
     var item:Dictionary=Map.R.CONTACTS[contact]
     var icon:="modules" if item.kind=="relic" else Symbols.contact(item.kind)
     add("p%d"%contact,item.name,3,node,id,z,icon,0,contact)
 select(index)

func select(i:int) -> void:
 index=clampi(i,0,rows.size()-1)
 chosen=rows[index].key
 top=clampi(top,maxi(0,index-PAGE+1),mini(index,maxi(0,rows.size()-PAGE)))

func expand(c,yes:bool) -> void:
 var row:=rows[index]
 if not yes and not open.has(chosen):
  if row.parent>=0:select(row.parent)
  return
 if row.count==0:return
 if yes and open.has(chosen):select(index+1);return
 if yes:open[chosen]=true
 else:open.erase(chosen)
 rebuild(c.scene.catalog)

func reveal(c) -> void:
 var row:=rows[index]
 if row.contact>=0 and row.contact not in c.helm.a.chart_contacts(row.id):
  enter(c);return
 c.show_places(false)
 if c.is_detail():c.helm.open("Chart")
 c.inspect(row.id)
 if row.contact>=0:
  c.helm.open("Local")
  c.discard()
  c.focus=row.contact
 elif row.key=="fragment":c.goal=115.
 elif row.level==0:c.goal=525.
 elif row.level==1:c.goal=275.

func navigate(c,dir:String,accept:bool) -> void:
 match dir:
  "Chart":select(index-1)
  "Power":select(index+1)
  "Contacts":expand(c,false)
  "Ship":expand(c,true)
  _:
   if accept:
    if rows[index].count>0:expand(c,not open.has(chosen))
    else:reveal(c)

func tick(c,dt:float) -> void:
 var y:float=c.helm.pilot.sticks.move_stick().y
 var move:=signi(roundi(y)) if absf(y)>.55 else 0
 repeat-=dt
 if move!=0 and (held!=move or repeat<=0.):
  select(index+move)
  repeat=.32 if held!=move else .125
 held=move

func pointer(c,e:InputEvent) -> bool:
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  top=clampi(top+(-2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 2),0,maxi(0,rows.size()-PAGE))
  return true
 if not (e is InputEventScreenDrag or e is InputEventScreenTouch or e is InputEventMouse):return false
 var finger:int=e.index if e is InputEventScreenDrag or e is InputEventScreenTouch else 100
 var p:Vector2=c.to_ui(e.position)
 if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
  if e.pressed:
   if down<0:down=finger;origin=p;scroll_start=top;dragged=false
  elif down==finger:
   down=-1
   if dragged:return true
   if p.y<70:c.tap(p)
   elif SHOW.has_point(p):reveal(c)
   elif TREE.has_point(p):
    var i:=top+floori((p.y-TREE.position.y)/STEP)
    if i<rows.size():
     var same:=index==i
     select(i)
     if rows[i].count>0:expand(c,not open.has(chosen))
     elif same:reveal(c)
 elif down==finger and origin.distance_to(p)>6.:
  dragged=true
  if TREE.has_point(origin):top=clampi(scroll_start+roundi((origin.y-p.y)/STEP),0,maxi(0,rows.size()-PAGE))
 return true

# Public lines use the contact id, not the unrelated surface berth number.
# Use the same world clock as the gangway, including both lines at a transfer.
static func departures(contact:int,now:int,plan:="") -> PackedStringArray:
 var trips:=PackedStringArray()
 for line in Ferries.ROUTES.size():
  if line==Ferries.LINK and plan=="":continue
  if contact not in Ferries.ROUTES[line]:continue
  var dest:int=Ferries.other(contact,line)
  var wait:=Ferries.wait_at(contact,now,line,plan)
  var state:="Boarding" if wait==0 else "Arrives in %d:%02d"%[wait/60,wait%60]
  trips.append("%s · %s  →  %s   /   %s"%[Ferries.PIERS[line],Ferries.NAMES[line],Map.R.CONTACTS[dest].name,state])
 return trips

func draw(c) -> void:
 var row:=rows[index]
 var zone:int=row.zone
 var bloc:int=Map.ALLEGIANCE[zone] if zone>=0 else -1
 var tint:Color=Map.COLOURS[bloc] if bloc>=0 else c.GOLD
 var atlas:Map=c.scene.catalog
 c.draw_rect(Rect2(24,90,550,488),c.PANEL)
 c.label(Vector2(46,126),"Known places",c.INK,24)
 c.label(Vector2(375,124),"%d settled regions"%Map.SETTLED,c.DIM,17)
 for i in range(top,mini(top+PAGE,rows.size())):
  var item:=rows[i]
  var y:=TREE.position.y+(i-top)*STEP
  var x:float=54.+26.*item.level
  var color:Color=Map.COLOURS[Map.ALLEGIANCE[item.zone]] if item.zone>=0 else c.GOLD
  if i==index:
   c.draw_rect(Rect2(38,y,512,43),Color(color,.14))
   c.draw_rect(Rect2(38,y,3,43),color)
  if item.count>0:
   var a:=Vector2(x+5,y+22)
   var arrow:=Vector2.DOWN if open.has(item.key) else Vector2.RIGHT
   var side:=arrow.orthogonal()
   c.draw_polyline([a-arrow*3.+side*5.,a+arrow*2.,a-arrow*3.-side*5.],c.DIM,2.,true)
   c.label(Vector2(513,y+28),str(item.count),color,16)
  Symbols.draw(c,item.icon,Vector2(x+34,y+22),21.,color)
  c.draw_string(ThemeDB.fallback_font,Vector2(x+56,y+29),item.title,HORIZONTAL_ALIGNMENT_LEFT,446.-x,19,color if item.level==0 else c.INK)
 var bar:=TREE.size.y/rows.size()
 c.draw_rect(Rect2(562,TREE.position.y+bar*top,3,bar*mini(rows.size(),PAGE)),c.BORDER)
 c.draw_rect(Rect2(596,90,532,488),c.PANEL)
 c.draw_rect(Rect2(596,90,532,3),tint)
 Symbols.draw(c,row.icon,Vector2(649,146),32.,tint)
 c.draw_string(ThemeDB.fallback_font,Vector2(684,155),row.title,HORIZONTAL_ALIGNMENT_LEFT,417.,27,c.INK)
 if row.key=="fragment":
  var pos:=atlas.positions[row.id]
  c.label(Vector2(637,209),"LIGHT RETURN    /    PRISM SHOAL",tint,17)
  c.label(Vector2(637,258),"A harbour on the opposite rim.",c.INK,22)
  c.label(Vector2(637,295),"Three vessels answered the beacon.",c.INK,20)
  c.label(Vector2(637,350),"%s     X %+.0f    Y %+.0f    Z %+.0f"%[atlas.title(row.id),pos.x,pos.y,pos.z],c.DIM,18)
  c.label(Vector2(637,394),"No known jump corridor",tint,19)
  c.button(SHOW,"Show on map",true)
  return
 # Miniature from the same territory polygons and point IDs as the 3D view.
 for z in atlas.sectors.size():
  var outline:=PackedVector2Array()
  for point in atlas.sectors[z]:outline.append(Vector2(1227,244)+point*Vector2(.96,.79))
  var dye:Color=Map.COLOURS[Map.ALLEGIANCE[z]]
  var selected:bool=z==zone or (row.level==0 and Map.ALLEGIANCE[z]==bloc)
  c.draw_colored_polygon(outline,Color(dye,.24 if selected else .042))
  outline.append(outline[0])
  c.draw_polyline(outline,Color(dye,.9 if selected else .36),1.35,true)
  for i in by_zone[z]:
   var p:=atlas.positions[i]
   var mark:=Vector2(1227,244)+Vector2(p.x*.96,p.z*.79)
   c.draw_circle(mark,2.5,Color(dye,.98 if selected else .48),true,-1.,true)
   if i==row.id and row.level>=2:c.marker_ring(mark,7.,c.INK)
 var about:PackedStringArray=[]
 if row.level==0:
  var total:=0
  for z in Map.START.size():
   if Map.ALLEGIANCE[z]==bloc:total+=by_zone[z].size()
  about.append("Coalition   /   %d sectors   ·   %d regions"%[row.count,total])
 elif row.level==1:about.append("%s   /   %d settled regions"%[Map.COALITIONS[bloc],row.count])
 else:about.append("%s   /   %s sector"%[Map.COALITIONS[bloc],Map.SECTORS[zone]])
 var a=c.helm.a
 if row.contact>=0:
  var entry:Dictionary=a.CATALOG[row.contact]
  about.append(atlas.title(row.id)+"   /   "+str(entry.kind).capitalize().replace("Belt","Asteroid belt"))
  if a.world.districts.has(row.contact):about.append(a.world.districts[row.contact].title)
  elif entry.has("industry"):about.append(str(entry.industry).replace("_"," ").capitalize())
  elif entry.has("drift"):about.append(entry.plan.seams)
  else:about.append("Landing available" if entry.has("site") else "Flyby")
 if row.level<=1:
  var names:=PackedStringArray()
  if row.level==0:
   for z in Map.START.size():
    if Map.ALLEGIANCE[z]==bloc:names.append(Map.SECTORS[z])
  else:
   for id in by_zone[zone]:names.append(atlas.title(id))
  var wrap:=2 if row.level==1 and zone==0 else 4
  about.append("   ·   ".join(names.slice(0,wrap)))
  if names.size()>wrap:about.append("   ·   ".join(names.slice(wrap)))
 elif not atlas.ports.has(row.id):about.append("Outside jump network")
 elif row.id==a.sector:
  if row.contact>=0:about.append(Map.R.range_text(c.helm.f.location.distance_to(a.position_of(row.contact)))+" from ship")
  else:about.append("Current region   ·   %d known places"%row.count)
 else:
  var hops:=Map.R.passage(a.sector,row.id).size()
  about.append("%d %s   ·   %d fuel"%[hops,"jump" if hops==1 else "jumps",hops*int(a.JUMP_COST)])
 var lines:=departures(row.contact,a.world.now,a.world.corridor)
 if not lines.is_empty():
  about[1]+="   ·   "+about[2]
  about.remove_at(2)
 for i in about.size():
  c.draw_string(ThemeDB.fallback_font,Vector2(637,365+i*27),about[i],HORIZONTAL_ALIGNMENT_LEFT,451.,18,tint if i==0 else c.INK)
 for i in lines.size():
  Symbols.draw(c,"ship",Vector2(648,442+i*25),19,tint)
  c.draw_string(ThemeDB.fallback_font,Vector2(668,448+i*25),lines[i],HORIZONTAL_ALIGNMENT_LEFT,433.,17,c.INK)
 c.button(SHOW,"Show on map",true)
