# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A directory over the public civil atlas and the helm's known contacts.
## Rows store chart and contact IDs separately. Browsing never commits a course.
const Paper:=preload("res://scripts/world_paper.gd")
const Pointer:=preload("res://scripts/menu_pointer.gd")
const Landings:=preload("atlas_landings.gd")
const Map:=preload("res://scripts/atlas_catalog.gd")
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const Ferries:=preload("public_line.gd")
const Crossing:=preload("atlas_ferry.gd")
const Card:=preload("atlas_card.gd")
const Pilot:=preload("passage_pilot.gd")
const Parts:=preload("yard_catalog.gd")
const TREE:=Rect2(38,145,519,414)
const SHOW:=Rect2(627,510,238,48)
const PLAN:=Rect2(877,510,217,48)
const CENTRE:=Vector2(1174,220)
const SCALE:=Vector2(.8,.65)
const PAGE:=9
const STEP:=46
var card:=Card.new()
var comparing:=false:
 set(value):
  if comparing==value:return
  comparing=value
  down=-1;reading=0;read_repeat=0.
  # The helm can dismiss the timetable directly with Back.
  if not value and not rows.is_empty():show_selection()
var search:=preload("atlas_search.gd").new()
var visible_scope:=[]
var rows:Array[Dictionary]=[]
var index:=0
var top:=0
var open:Dictionary={}
var chosen:=""
var last_map:=-1
var last_focus:=-1
var down:=-1
var press_device:=-1
var origin:=Vector2.ZERO
var scroll_start:=0
var dragged:=false
var pressed_action:=""
var repeat:=0.
var held:=0
var read_repeat:=0.
var reading:=0
var by_zone:Array[PackedInt32Array]=[]
var contacts:Dictionary={}
var fragment:=false

func enter(c) -> void:
 search.close(c,true)
 comparing=false
 var current_scope:=scope(c)
 if not visible_scope.is_empty() and visible_scope[-1]!=current_scope[-1]:
  open.clear();chosen="";last_map=-1;last_focus=-1;top=0;card.first=0
 visible_scope=current_scope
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
   if item.has("site") or item.has("drift") or item.has("stand_off"):known.append(contact)
  contacts[id]=known
 var current:int=c.remote if c.remote>=0 and atlas.zones[c.remote]>=0 else Map.chart_id(c.region)
 var zone:=atlas.zones[current]
 var local:bool=c.is_detail() and c.focus in contacts.get(current,[])
 var highlight:int=c.focus if local else -1
 if current!=last_map or highlight!=last_focus:
  open["c%d"%Map.ALLEGIANCE[zone]]=true
  open["z%d"%zone]=true
  open["r%d"%current]=true
  var key:String="p%d"%highlight if local else "r%d"%current
  if chosen!=key:card.first=0
  chosen=key
  last_map=current;last_focus=highlight
 if fragment and c.remote==Map.R.Optical.FRAGMENT:
  if chosen!="fragment":card.first=0
  chosen="fragment"
 down=-1;held=0;repeat=0.;reading=0;read_repeat=0.
 rebuild(atlas)

func scope(c)->Array:
 var a=c.helm.a
 return [a.sector,a.enabled[2],a.world.lumi,c.helm.f.get_parent().profile]

func find_matches(query:String)->void:
 if not search.active:return
 comparing=false
 if search.field.text!=query:search.field.text=query
 rows=search.matches(query)
 top=0;index=0;card.first=0;down=-1
 if rows.is_empty():chosen="";card.arrange([])
 else:select(0)

func keyboard(c,e:InputEventKey)->bool:
 if not e.pressed:return false
 match e.physical_keycode if e.physical_keycode else e.keycode:
  KEY_ESCAPE:
   if not e.echo:search.close(c)
  KEY_ENTER,KEY_KP_ENTER:
   if not e.echo:reveal(c)
  KEY_DOWN,KEY_UP:
   search.field.release_focus()
  KEY_TAB:
   if not e.echo:c.show_places(false)
  _:return false
 return true

func add(key:String,name:String,level:int,parent:int,id:int,zone:int,icon:String,count:int,contact:=-1) -> int:
 if key==chosen:index=rows.size()
 rows.append({"key":key,"title":name,"level":level,"parent":parent,"id":id,"zone":zone,
  "icon":icon,"count":count,"contact":contact})
 return rows.size()-1

func rebuild(atlas:Map,all:=false) -> void:
 rows.clear();index=0
 if fragment:add("fragment",Map.R.Optical.TITLE,0,-1,Map.R.Optical.FRAGMENT,-1,"chart",0)
 for group in Map.COALITIONS.size():
  var key:="c%d"%group
  var first:=Map.ALLEGIANCE.find(group)
  var base:=add(key,Map.COALITIONS[group],0,-1,Map.START[first],first,"friends",Map.ALLEGIANCE.count(group))
  if not all and not open.has(key):continue
  for z in Map.START.size():
   if Map.ALLEGIANCE[z]!=group:continue
   var sector:=add("z%d"%z,Map.SECTORS[z]+" sector",1,base,Map.START[z],z,"chart",by_zone[z].size())
   if not all and not open.has(rows[sector].key):continue
   for id in by_zone[z]:
    var places:PackedInt32Array=contacts.get(id,PackedInt32Array())
    var node:=add("r%d"%id,atlas.title(id),2,sector,id,z,"globe",places.size())
    if not all and not open.has(rows[node].key):continue
    for contact in places:
     var item:Dictionary=Map.R.CONTACTS[contact]
     var icon:="modules" if item.kind=="relic" else Symbols.contact(item.kind)
     add("p%d"%contact,item.name,3,node,id,z,icon,0,contact)
 select(index)

func select(i:int) -> void:
 if rows.is_empty():return
 index=clampi(i,0,rows.size()-1)
 if chosen!=rows[index].key:card.first=0;comparing=false;down=-1
 chosen=rows[index].key
 show_selection()

func show_selection()->void:
 top=clampi(top,maxi(0,index-PAGE+1),mini(index,maxi(0,rows.size()-PAGE)))

func in_view()->bool:
 return index>=top and index<mini(top+PAGE,rows.size())

# Pointer scrolling browses without picking a different destination. The first
# command after the selection leaves the page only brings its row back.
func refocus(c)->bool:
 if rows.is_empty() or in_view():return false
 down=-1
 show_selection()
 c.queue_redraw()
 return true

func ready_for_action(c)->bool:
 if c.composing():return false
 if scope(c)!=visible_scope:enter(c);return false
 var key:=chosen
 search.sync(c)
 if key!=chosen or rows.is_empty() or refocus(c):return false
 var row:=rows[index]
 if row.contact>=0 and row.contact not in c.helm.a.chart_contacts(c.scene.catalog.ports[row.id]):
  enter(c);return false
 return true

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
 if not ready_for_action(c):return
 var row:=rows[index]
 if search.active:last_map=-1
 c.show_places(false)
 if c.is_detail():c.helm.open("Chart")
 c.inspect(row.id)
 if row.has("slot") and c.remote==row.id:
  c.start_sounding(row.slot)
  return
 if row.contact>=0 and not c.helm.f.expedition.away():
  c.helm.open("Local")
  c.discard()
  c.focus=row.contact
 elif row.key=="fragment":c.goal=115.
 elif row.level==0:c.goal=525.
 elif row.level==1:c.goal=275.

func plan_action(c)->String:
 if rows.is_empty():return ""
 var id:int=rows[index].contact
 if id not in Map.R.BERTH_CONTACT or c.helm.f.expedition.away() or id==c.ticket.Plan.here(c.helm.f):return ""
 if c.helm.f.remote_helm or c.helm.f.get_parent().crew.bridge.guest:return ""
 return "Resume trip" if c.helm.a.itinerary.goal()==id else "Flight plan"

func plan(c)->void:
 if not ready_for_action(c):return
 var action:=plan_action(c)
 if action.is_empty():return
 # Keep Places open behind the offer. Cancelling it returns to the same
 # scroll positions and leaves both the camera and the live course alone.
 down=-1
 c.ticket.open(c,rows[index].contact,action=="Resume trip")
 if c.ticket.active and search.active:search.field.hide()

func has_ferry(c)->bool:
 return not rows.is_empty() and Crossing.available(c,rows[index].contact)

func compare(c)->void:
 if not ready_for_action(c) or not has_ferry(c):return
 comparing=not comparing
 c.queue_redraw()

func action_at(c,at:Vector2)->String:
 if rows.is_empty() or not Card.SHOW.has_point(at):return ""
 if has_ferry(c):
  if Crossing.TIMES.has_point(at):return "times"
  if Crossing.MAP.has_point(at):return "show"
  return "plan" if Crossing.PLAN.has_point(at) else ""
 if SHOW.has_point(at) or plan_action(c).is_empty():return "show"
 return "plan" if PLAN.has_point(at) else ""

func navigate(c,dir:String,accept:bool) -> void:
 if dir=="" and not accept:return
 if scope(c)!=visible_scope:enter(c);return
 if c.composing():c.typing.navigate(dir,accept);return
 if refocus(c):return
 down=-1
 if search.active:
  if accept:reveal(c);return
  search.sync(c)
  if dir=="Chart" and index==0:c.compose(search.field);return
  if dir in ["Contacts","Ship"]:search.cycle(c,-1 if dir=="Contacts" else 1);return
 if rows.is_empty():return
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
 if visible_scope!=scope(c):enter(c)
 if search.active:
  search.sync(c)
  search.resize(c)
  if c.composing() or search.field.has_focus():return
 var y:float=0. if c.digital_navigation() else c.helm.pilot.sticks.move_stick().y
 var move:=signi(roundi(y)) if absf(y)>.55 else 0
 repeat-=dt
 if move!=0 and (held!=move or repeat<=0.):
  if not refocus(c):select(index+move)
  repeat=.32 if held!=move else .125
 held=move
 if comparing or card.limit==0:return
 var look:float=0. if Pointer.steering() else c.helm.pilot.sticks.look_stick().y
 var direction:=signi(roundi(look)) if absf(look)>.55 else 0
 if Input.is_physical_key_pressed(KEY_PAGEUP):direction=-1
 if Input.is_physical_key_pressed(KEY_PAGEDOWN):direction=1
 read_repeat-=dt
 if direction!=0 and (reading!=direction or read_repeat<=0.):
  card.scroll(direction)
  read_repeat=.32 if reading!=direction else .125
 reading=direction

func tree_row(i:int)->Rect2:
 return Rect2(TREE.position+Vector2.DOWN*(i-top)*STEP,Vector2(TREE.size.x,STEP-2))

func hit(c,p:Vector2)->String:
 if c.BACK.has_point(p):return "back"
 if c.MAP_TAB.has_point(p):return "map"
 if not search.active and search.BOX.has_point(p):return "search"
 if search.active and search.TYPE.has_point(p):return "type"
 if search.active and search.LEFT.has_point(p):return "left"
 if search.active and search.RIGHT.has_point(p):return "right"
 if TREE.has_point(p):
  var i:=top+floori((p.y-TREE.position.y)/STEP)
  if i<rows.size() and tree_row(i).has_point(p):return "row/"+rows[i].key
 var command:=action_at(c,p)
 return command+"/"+chosen if command!="" else ""

func pointer(c,e:InputEvent) -> bool:
 if not (e is InputEventScreenDrag or e is InputEventScreenTouch or e is InputEventMouse):return false
 var finger:int=e.index if e is InputEventScreenDrag or e is InputEventScreenTouch else 100
 var p:Vector2=c.to_ui(e.position)
 if down>=0 and e.device!=press_device:return true
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
  down=-1;c.helm.back();return true
 if search.active and search.BOX.has_point(p) and down<0:return false
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  down=-1
  var step:=-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1
  if p.x>=596:
   if not comparing:card.scroll(step)
  else:top=clampi(top+step*2,0,maxi(0,rows.size()-PAGE))
  return true
 if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
  if e.pressed:
   if down>=0:dragged=true
   else:
    press_device=e.device
    if search.active:search.field.release_focus()
    down=finger;origin=p;scroll_start=card.first if p.x>=596 else top;dragged=false
    pressed_action=hit(c,p)
  elif down==finger:
   down=-1
   if dragged or e.canceled or origin.distance_to(p)>18. or pressed_action.is_empty() or pressed_action!=hit(c,p):return true
   if not search.active and search.BOX.has_point(p):search.start(c,true)
   elif search.active and search.TYPE.has_point(p):c.compose(search.field)
   elif search.active and search.LEFT.has_point(p):search.cycle(c,-1)
   elif search.active and search.RIGHT.has_point(p):search.cycle(c,1)
   elif p.y<70:c.tap(p)
   elif action_at(c,p)!="":
    if pressed_action.begins_with("plan/"):plan(c)
    elif pressed_action.begins_with("times/"):compare(c)
    else:reveal(c)
   elif TREE.has_point(p):
    var i:=top+floori((p.y-TREE.position.y)/STEP)
    if i<rows.size():
     var same:=index==i
     select(i)
     if not search.active and rows[i].count>0:expand(c,not open.has(chosen))
     elif same:reveal(c)
 elif down==finger and origin.distance_to(p)>6.:
  dragged=true
  if TREE.has_point(origin):top=clampi(scroll_start+roundi((origin.y-p.y)/STEP),0,maxi(0,rows.size()-PAGE))
  elif not comparing and origin.x>=596 and origin.y<SHOW.position.y:
   card.first=clampi(scroll_start+roundi((origin.y-p.y)/27.),0,card.limit)
 return true

# Public lines use the contact id, not the unrelated surface berth number.
# Use the same world clock as the gangway, including both lines at a transfer.
static func timetable(contact:int,now:int,plan:="") -> Array[Dictionary]:
 var trips:Array[Dictionary]=[]
 for line in Ferries.ROUTES.size():
  if line==Ferries.LINK and plan not in Ferries.PLANS:continue
  if contact not in Ferries.ROUTES[line]:continue
  var dest:int=Ferries.other(contact,line)
  var wait:=Ferries.wait_at(contact,now,line,plan)
  trips.append({"route":"%s · %s  →  %s"%[Ferries.PIERS[line],Ferries.NAMES[line],Map.R.CONTACTS[dest].name],"wait":wait})
 return trips

static func departures(contact:int,now:int,plan:="") -> PackedStringArray:
 var trips:=PackedStringArray()
 for trip in timetable(contact,now,plan):
  var state:="Boarding" if trip.wait==0 else "Arrives in %d:%02d"%[trip.wait/60,trip.wait%60]
  trips.append(trip.route+"   /   "+state)
 return trips

func details(c,row:Dictionary,tint:Color)->Array[Dictionary]:
 var atlas:Map=c.scene.catalog
 var a=c.helm.a
 var zone:int=row.zone
 var bloc:int=Map.ALLEGIANCE[zone] if zone>=0 else -1
 var lines:Array[Dictionary]=[]
 var title:=display_name(row)
 if Card.font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>417.:
  lines.append(Card.entry(title,c.INK))
 if row.level<=1:
  var names:=PackedStringArray()
  var count:=0
  if row.level==0:
   for z in Map.START.size():
    if Map.ALLEGIANCE[z]==bloc:
     names.append(Map.SECTORS[z]);count+=by_zone[z].size()
   lines.append(Card.entry(Card.t("Coalition   /   %d sectors   ·   %d regions")%[row.count,count],tint))
  else:
   for id in by_zone[zone]:names.append(atlas.title(id))
   lines.append(Card.entry(Map.COALITIONS[bloc]+"   /   "+Card.t("%d settled regions")%row.count,tint))
  lines.append(Card.entry("   ·   ".join(names),c.INK))
  return lines
 if zone>=0:lines.append(Card.entry(Map.COALITIONS[bloc]+"   /   "+Card.t("%s sector")%Map.SECTORS[zone],tint))
 else:lines.append(Card.entry(Card.t("Pilot's logbook"),tint))
 if not atlas.ports.has(row.id):
  Landings.describe(c,row,lines)
  return lines
 var region:int=atlas.ports[row.id]
 if c.helm.f.expedition.away():
  lines.push_front(Card.entry(Card.t("Return to the jump network first"),c.GOLD))
 elif row.contact<0:
  if region==a.sector:
   lines.append(Card.entry(Card.t("Current region   ·   %d known places")%row.count,c.INK))
  else:
   var hops:=Map.R.passage(a.sector,region).size()
   lines.append(Card.entry(Card.t("Jumps %d   ·   Fuel %d")%[hops,hops*int(a.JUMP_COST)],c.INK))
 if row.contact<0:return lines
 var entry:Dictionary=a.CATALOG[row.contact]
 var kind:=Card.t("Asteroid belt" if entry.kind=="belt" else str(entry.kind).capitalize())
 var place:=atlas.title(row.id)+"   /   "+kind
 if a.world.districts.has(row.contact):place+="   ·   "+str(a.world.districts[row.contact].title)
 elif entry.has("industry"):place+="   ·   "+Card.t(str(entry.industry).capitalize())
 lines.append(Card.entry(place,c.INK))
 var arrival:=Card.t("Landing available" if entry.has("site") else "Flyby")
 if entry.kind=="station":arrival=Card.t("Docking available")
 if entry.has("drift"):arrival=Card.t("Spacewalk")
 if not c.helm.f.expedition.away():
  if region==a.sector:
   var metres:float=c.helm.f.location.distance_to(a.position_of(row.contact))
   var distance:=Card.t("%.1f km")%(metres/1000.) if metres>=1000. else Card.t("%d m")%roundi(metres)
   if Card.L.current() in ["ru","es","pt_BR"]:distance=distance.replace(".",",")
   arrival+="   ·   "+Card.t("%s from ship")%distance
  lines.append(Card.entry(arrival,c.INK))
  if entry.has("site") or entry.has("drift") or entry.has("stand_off"):
   lines.append(Card.entry(Pilot.cost_line(c.helm.f,row.contact),c.INK))
 if entry.has("drift"):
  var materials:=PackedStringArray()
  for sku:String in entry.plan.resources:materials.append(Card.L.t(Parts.NAMES[sku],"devices"))
  lines.append(Card.entry("  /  ".join(materials),c.GOLD))
 for trip in timetable(row.contact,a.world.now,a.world.corridor):
  var state:=Card.t("Boarding") if trip.wait==0 else Card.t("Arrives in %d:%02d")%[trip.wait/60,trip.wait%60]
  lines.append(Card.entry(trip.route,c.INK,17,"ship",state))
 return lines

func display_name(row:Dictionary)->String:
 return Card.t("%s sector")%Map.SECTORS[row.zone] if row.level==1 else row.title

func draw_hints(c,pad:bool,tab:String)->void:
 if c.composing():
  c.legend([["← → ↑ ↓",Card.paper("Keyboard")],[c.confirm_key(),Card.L.t("Select","passage")],
   [c.helm.prompts.menu_key(false) if pad else "Esc",Card.t("Back")]])
  return
 if search.active and search.field.has_focus():
  c.legend([["Enter",Card.t("Show on map")],["↓",Card.paper("Results")],["Esc",Card.t("Back")]])
  return
 var hints:=[["↑ ↓",Card.paper("Results" if search.active else "Browse")],
  ["← →",Card.paper("Filter" if search.active else "Fold / expand")],
  [c.confirm_key(),Card.t("Show on map") if search.active else Card.L.t("Select","passage")]]
 if search.active and index==0:hints.append(["↑",Card.paper("Keyboard")])
 if not search.active:hints.append([c.helm.prompts.button_name(JOY_BUTTON_Y) if pad else "M",Card.t("Show on map")])
 else:hints.append([c.helm.prompts.glyph("previous_item") if pad else "Esc",Card.t("Back")])
 if has_ferry(c):hints.append([c.helm.prompts.button_name(JOY_BUTTON_LEFT_STICK) if pad else "T",Card.t("Shuttles")])
 var plan:=plan_action(c)
 if not plan.is_empty():hints.append([c.helm.prompts.glyph("next_item") if pad else "Ctrl+Enter",Card.L.t(plan,"passage")])
 if not comparing and card.limit>0:
  if not pad or not Pointer.steering():hints.append(["RS" if pad else "PgUp / PgDn",Card.paper("Details")])
  if pad and c.pointer_enabled():hints.append([c.helm.prompts.button_name(JOY_BUTTON_RIGHT_STICK),Card.paper("Scroll" if Pointer.steering() else "Pointer")])
 hints.append([tab,Card.t("Map")])
 c.legend(hints)

func draw(c) -> void:
 Paper.card(c,Rect2(22,81,553,495))
 search.heading(c,rows.size())
 if c.composing():
  Paper.card(c,Rect2(24,166,1104,412),Paper.FERN)
  Card.caption(c,Rect2(110,181,932,46),Card.t("Name, EG code or material"),Paper.HEAD,24)
  Card.caption(c,Rect2(124,477,904,54),Card.paper("Results")+"  ·  "+str(rows.size()),Paper.HEAD,22)
  return
 if rows.is_empty():
  c.draw_circle(Vector2(297,240),42,Paper.SOFT,true,-1,true)
  Symbols.draw(c,"scan",Vector2(297,240),45,Paper.HEAD)
  Card.label(c,Vector2(48,332),Card.t("No known matches"),c.INK,24,498,HORIZONTAL_ALIGNMENT_CENTER)
  Card.label(c,Vector2(48,369),Card.t("Change the search or filter"),c.DIM,20,498,HORIZONTAL_ALIGNMENT_CENTER)
  return
 var row:=rows[index]
 var zone:int=row.zone
 var bloc:int=Map.ALLEGIANCE[zone] if zone>=0 else -1
 var tint:Color=Paper.TONES[bloc] if bloc>=0 else c.GOLD
 var atlas:Map=c.scene.catalog
 if not search.active:
  Card.label(c,Vector2(46,126),Card.t("Known places"),c.INK,24,277)
  Card.label(c,Vector2(330,124),Card.t("%d settled regions")%Map.SETTLED,c.DIM,17,217,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in range(top,mini(top+PAGE,rows.size())):
  var item:=rows[i]
  var r:=tree_row(i)
  var y:=r.position.y
  var x:float=34. if search.active else 54.+26.*item.level
  var group:int=Map.ALLEGIANCE[item.zone] if item.zone>=0 else 1
  var color:Color=Paper.TONES[group]
  if i==index or r.has_point(c.hover):
   Card.surface(c,r,i==index,r.has_point(c.hover),false,false,not search.active or not search.field.has_focus())
  if item.count>0 and not search.active:
   var a:=Vector2(x+5,y+22)
   var arrow:=Vector2.DOWN if open.has(item.key) else Vector2.RIGHT
   var side:=arrow.orthogonal()
   c.draw_polyline([a-arrow*3.+side*5.,a+arrow*2.,a-arrow*3.-side*5.],c.DIM,2.,true)
   var badge:=Rect2(500,y+8,45,28)
   Paper.pill(c,badge,Paper.LIGHTS[group])
   Card.caption(c,badge,str(item.count),color,16)
  c.draw_circle(Vector2(x+34,y+22),16,Paper.HEAD if i==index else Paper.LIGHTS[group],true,-1,true)
  Symbols.draw(c,item.icon,Vector2(x+34,y+22),21.,Paper.CREAM if i==index else color)
  if search.active and item.contact>=0:
   Card.label(c,Vector2(x+57,y+29),display_name(item),c.INK,19,256.)
   Card.label(c,Vector2(354,y+28),atlas.title(item.id),c.DIM,16,184.,HORIZONTAL_ALIGNMENT_RIGHT)
  else:Card.label(c,Vector2(x+57,y+29),display_name(item),color if item.level==0 else c.INK,19,440.-x)
 if rows.size()>PAGE:
  var height:=maxf(20.,TREE.size.y*PAGE/rows.size())
  var offset:=(TREE.size.y-height)*top/(rows.size()-PAGE)
  Paper.pill(c,Rect2(562,TREE.position.y,5,TREE.size.y),Paper.RULE)
  Paper.pill(c,Rect2(562,TREE.position.y+offset,5,height),Paper.SEA)
  if not in_view():
   var above:=index<top
   var mark:=Vector2(564,TREE.position.y+8. if above else TREE.end.y-8.)
   c.draw_circle(mark,8.,Paper.HONEY,true,-1,true)
   c.draw_polyline([mark+Vector2.LEFT*4.,mark+Vector2(0,-4 if above else 4),mark+Vector2.RIGHT*4.],Paper.DARK,2.,true)
 Paper.card(c,Rect2(594,81,537,495))
 var action:=plan_action(c)
 if has_ferry(c):
  c.button(Crossing.MAP,"On map",in_view() and not comparing,false)
  c.button(Crossing.TIMES,"Shuttles",in_view() and comparing,false)
  c.button(Crossing.PLAN,action)
  if comparing:
   Crossing.draw(c,row.contact)
   return
 else:
  comparing=false
  c.button(Card.SHOW if action.is_empty() else SHOW,"Show on map",in_view(),false)
  if not action.is_empty():c.button(PLAN,action)
 c.draw_circle(Vector2(649,120),24,Paper.LIGHTS[bloc] if bloc>=0 else Paper.PEACH,true,-1,true)
 Symbols.draw(c,row.icon,Vector2(649,120),32.,tint)
 Card.label(c,Vector2(684,129),display_name(row),c.INK,27,417.)
 if row.key=="fragment":
  card.arrange([])
  var pos:=atlas.positions[row.id]
  Card.label(c,Vector2(637,209),Card.t("LIGHT RETURN    /    PRISM SHOAL"),tint,17,451)
  Card.label(c,Vector2(637,258),Card.t("A harbour on the opposite rim."),c.INK,22,451)
  Card.label(c,Vector2(637,295),Card.t("Three vessels answered the beacon."),c.INK,20,451)
  Card.label(c,Vector2(637,350),"%s     X %+.0f    Y %+.0f    Z %+.0f"%[atlas.title(row.id),pos.x,pos.y,pos.z],c.DIM,18,451)
  Card.label(c,Vector2(637,394),Card.t("No known jump corridor"),tint,19,451)
  return
 if zone<0:
  Landings.draw_log(c,atlas,row)
  card.arrange(details(c,row,tint))
  card.draw(c,tint)
  return
 Paper.card(c,Rect2(616,148,491,146),Paper.FERN,18,false)
 # Miniature from the same territory polygons and point IDs as the 3D view.
 for z in atlas.sectors.size():
  var outline:=PackedVector2Array()
  for point in atlas.sectors[z]:outline.append(CENTRE+point*SCALE)
  var dye:Color=Paper.TONES[Map.ALLEGIANCE[z]]
  var selected:bool=z==zone or (row.level==0 and Map.ALLEGIANCE[z]==bloc)
  c.draw_colored_polygon(outline,Color(dye,.24 if selected else .042))
  outline.append(outline[0])
  c.draw_polyline(outline,Color(dye,.9 if selected else .36),1.35,true)
  for i in by_zone[z]:
   var p:=atlas.positions[i]
   var mark:=CENTRE+Vector2(p.x,p.z)*SCALE
   c.draw_circle(mark,2.5,Color(dye,.98 if selected else .48),true,-1.,true)
   if i==row.id and row.level>=2:c.marker_ring(mark,7.,Paper.SUN)
 card.arrange(details(c,row,tint))
 card.draw(c,tint)
