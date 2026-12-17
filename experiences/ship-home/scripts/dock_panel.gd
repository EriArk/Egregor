# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Two views of the same berth. Offers are queried only when opening a desk.
const S=preload("terminal_style.gd")
const SYMBOLS={
 "tailor":["wardrobe","Clothing shop"],"bazaar":["bag","Enter Bazaar"],
 "atlas":["chart","Field atlas"],"services":["station","Station services"],"repair":["tune","Repair & refuel"],
 "exit":["exit","Disembark"],"launch":["launch","Launch"],
 "freight":["cargo","Freight"],"jobs":["list","Mission board"],"riders":["user","Passenger lounge"],
 "stock":["cargo","Freight exchange"],"gear":["modules","Outfitting"],
 "foundry":["ore","Salvage foundry"],"fleet":["ship","Shipyard"],"yard":["work","Production"],"science":["scan","Research"],
 "people":["chat","Contacts"],"news":["radio","Local information"],
 "recall":["ship","My ship"],"transit":["ticket","Public transit"],"production":["work","Production"],"back":["back","Back"]}
const SUBTITLES={
 "tailor":"Outfits & individual pieces","bazaar":"Shops, stalls & festivals",
 "jobs":"Contracts & routes","riders":"Charter flights","stock":"Cargo & consignments",
 "foundry":"Hull scrap & spares","gear":"Kits & upgrades","fleet":"Buy or change ships","yard":"Parts & supply orders","production":"Supply & demand",
 "science":"Surveys & samples","people":"Local representatives","news":"Economy & traffic",
 "recall":"Call to this landing pad","transit":"Tickets & boarding","atlas":"Scans & discoveries"}
signal chosen(key:String)
var pc
var berth:=-1
var full:=false
var keys:Array[String]=[]
var boxes:Array[Rect2]=[]
var cursor:=0
var press:=-1
var note:=""
var location:Dictionary
var district:Dictionary
var trade:Dictionary
var headline:=""
var detail:=""
var region:=""
var station:=false
var visitor:=false
var columns:=2
var shipment:Dictionary={}
var guidance:=""

func _ready() -> void:
 size=Vector2(1280,720);hide()

func present(computer,expanded:bool,preferred:="") -> void:
 pc=computer;full=expanded
 berth=pc.local_port();visitor=pc.visiting()
 if berth<0:hide();return
 # The native dispatcher has no account observer. Refresh its manifest once
 # on reaching a new port so the shortcut need not wait for a visit to stock.
 var feed=pc.captain_freight
 if pc.shared_dispatch.port>0 and not visitor and feed.site!=berth and not feed.writing:
  feed.poll(pc.ship.profile,pc.shared_dispatch.port,berth)
 var a=pc.ship.flight.avionics
 var w=a.world
 location=a.CATALOG[berth];station=location.kind=="station"
 trade=w.port_service(berth)
 district=w.districts.get(berth,{})
 region=a.SECTORS[location.sector]+"   /   "+str(trade.get("title","Orbital port" if station else district.get("title","Island depot")))
 keys.clear();boxes.clear();press=-1;note=""
 shipment=pc.freight.at_desk()
 guidance=""
 if not visitor and not pc.ship.crew.bridge.guest:
  var lot:Dictionary=pc.freight.manifest()
  if not lot.is_empty() and shipment.is_empty():
   var dest:int=lot.dest if lot.stage==2 else lot.source
   guidance=("Deliver to " if lot.stage==2 else "Collect at ")+a.CATALOG[dest].name+"   ·   %d cr"%lot.fee
  elif not w.orbital.job.is_empty():
   guidance=w.orbital.job.title+"   ·   "+a.CATALOG[w.orbital.destination()].name
  elif shipment.is_empty() and pc.freight.starting():
   guidance=("Find work" if pc.use_shared_freight() else "First job")+"   ·   "+("Station" if station else "Local")+" services   →   Mission board"
 if full:
  headline="Regional bulletin"
  detail=w.bulletin(location.sector).strip_edges().get_slice("\n",0)
  if not district.is_empty():
   headline=district.title
   detail="Ships   ·   %s\nNeeds   ·   %s\n%d residents   /   %s"%[district.product,district.imports,district.people,district.tier]
  elif not trade.is_empty():
   var report:Dictionary=pc.service_report(w,berth)
   headline=report.name;detail=report.measure+"\n"+str(report.body).get_slice("\n",0)
  elif detail=="No recent arrivals.":
   var stock:Dictionary=pc.warehouse_rows(w,berth)[0]
   headline=stock.name;detail=stock.measure+"\n"+str(stock.body).get_slice("\n",0)
  if berth==pc.ship.flight.Regions.BAZAAR_CONTACT and pc.bazaar_installed():keys.append("bazaar")
  keys.append("jobs")
  keys.append("tailor")
  if visitor:
   keys.append("recall")
   if not w.passage.is_empty():keys.append("transit")
  else:
   if berth in w.Line.ROUTES[w.Line.IRIS] and pc.ship.outside:keys.append("transit")
   if w.Service.station(berth):keys.append("riders")
   keys.append("stock")
   if w.is_yard(berth):keys.append_array(["fleet","gear","yard","foundry"])
   elif not trade.is_empty():keys.append("production")
  if berth==w.Trip.LAB or location.get("industry","") in ["life_sciences","mineral_assay","cartography"] or w.survey.BRIEFS.values().any(func(b):return b[0]==berth):
   keys.append("science")
  if pc.desk.has_contacts(pc,berth):keys.append("people")
  if keys.size()<7:keys.append("atlas")
  keys.append("news")
  var height:=452.0/ceili(keys.size()/2.0)
  for i in keys.size():
   var span:=i%2==0 and i==keys.size()-1
   boxes.append(Rect2(504+(i%2)*372,126+(i/2)*height,729 if span else 357,height-13))
  if station and not visitor:
   keys.append("repair");boxes.append(Rect2(504,584,357,65))
  keys.append("back");boxes.append(Rect2(876 if station and not visitor else 504,584,357 if station and not visitor else 729,65))
 else:
  if berth==pc.ship.flight.Regions.BAZAAR_CONTACT and pc.bazaar_installed():keys.append("bazaar")
  keys.append("services")
  if station:keys.append("repair")
  keys.append_array(["exit","launch"])
  columns=2 if keys.size()==4 else 3
  for i in keys.size():boxes.append(Rect2(340+(i%2)*306,394+i/2*68,294,58) if columns==2 else Rect2(238+i*272,394,258,58))
  if not shipment.is_empty():
   keys.push_front("freight")
   boxes.push_front(Rect2(340 if columns==2 else 238,216,600 if columns==2 else 802,58))
  keys.append("back");boxes.append(Rect2(845 if columns==2 else 950,307,94,42))
 cursor=maxi(0,keys.find(preferred))
 if not full and not shipment.is_empty() and preferred=="services":cursor=0
 show();queue_redraw()

func refresh_assignment() -> void:
 if not visible or full or pc.freight.at_desk()==shipment:return
 var chosen_key:=keys[cursor]
 var message:=note
 present(pc,false,chosen_key)
 note=message
 if chosen_key in keys:cursor=keys.find(chosen_key)

func turn(x:int,y:int) -> void:
 var next:=cursor+x+y*columns
 if not full and not shipment.is_empty() and cursor==0 and y>0:next=1
 if y!=0 and next>=keys.size() and cursor<keys.size()-1:next=keys.size()-1
 if x!=0 or y!=0:cursor=clampi(next,0,keys.size()-1);queue_redraw()

func handle(event:InputEvent) -> void:
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):choose("back")
 elif event.is_action_pressed("ui_right",true):turn(1,0)
 elif event.is_action_pressed("ui_left",true):turn(-1,0)
 elif event.is_action_pressed("ui_down",true):turn(0,1)
 elif event.is_action_pressed("ui_up",true):turn(0,-1)
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):choose(keys[cursor])

func _gui_input(event:InputEvent) -> void:
 if not (event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenTouch):return
 if event.device==InputEvent.DEVICE_ID_EMULATION:return
 if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:return
 var hit:=boxes.find_custom(func(box):return box.has_point(event.position))
 if hit>=0 and hit!=cursor:cursor=hit;queue_redraw()
 if event is InputEventMouseMotion:return
 accept_event()
 if event.pressed:press=hit
 else:
  var selected:=press;press=-1
  if selected>=0 and selected==hit:choose(keys[hit])

func choose(key:String) -> void:
 if key not in keys:return
 if berth!=pc.local_port() or visitor!=pc.visiting():chosen.emit("back");return
 if key=="freight" and pc.freight.at_desk()!=shipment:refresh_assignment();return
 chosen.emit(key)

func hints() -> Array:
 return [["vertical","Choose"],["interact","Select"],["cancel_ship","Back"]]

func ink(at:Vector2,text:String,px:int,tone:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
 draw_string(get_theme_default_font(),at,text,align,width,px,tone)

func _draw() -> void:
 if not visible or berth<0:return
 if full:dashboard()
 else:
  var b:=Rect2(318,285,644,292) if columns==2 else Rect2(215,285,850,224)
  draw_style_box(S.frame(Color("091e2dec"),S.LINE,0,0,18,2),b)
  draw_line(b.position+Vector2(25,0),b.position+Vector2(135,0),S.AQUA,3)
  var t:=b.position+Vector2(28,48)
  S.Icons.draw(self,"station" if station else "island",t+Vector2(14,0),39,S.AQUA)
  ink(t+Vector2(49,-1),location.name,29,S.INK,b.size.x-196)
  ink(t+Vector2(49,31),region,18,S.MUTED,b.size.x-136)
  ink(b.end-Vector2(b.size.x-25,16),note if note!="" else (guidance if guidance!="" else "Docked   /   "+ship_state()),18,S.AQUA,b.size.x-50)
 for i in keys.size():
  var key:=keys[i];var data:Array=SYMBOLS[key]
  var directory:=key=="news" and not district.is_empty()
  if directory:data=["chart","Trade directory"]
  if key=="repair":data=["tune","Ship service"]
  if key=="freight":
   var verb:="Unload freight" if shipment.stage==2 else "Load freight"
   data=["cargo","%s   ·   %s × %d   ·   %d cr"%[verb,shipment.cargo,shipment.units,shipment.fee]]
  if key=="jobs" and not shipment.is_empty():data=["cargo","Mission board"]
  var box:=boxes[i];var focus:=cursor==i
  var tone:Color=S.TONES[i%4]
  var large:=full and key in SUBTITLES
  var compact:=box.size.x<150
  var centre:=box.get_center()
  draw_style_box(S.frame(S.SELECTED if focus else Color(S.SURFACE,.93),S.GOLD if focus else S.LINE,0,0,11,2 if focus else 1),box)
  if focus:draw_line(Vector2(box.position.x,centre.y-13),Vector2(box.position.x,centre.y+13),S.GOLD,4)
  var left:=box.position.x
  if not compact:
   if large:draw_circle(Vector2(left+48,centre.y),31,Color(tone,.09))
   S.Icons.draw(self,data[0],Vector2(left+(48 if large else 33),centre.y),36 if large else 26,tone)
  if large:
   ink(Vector2(left+94,centre.y-6),data[1],23,S.GOLD if focus else S.INK,box.size.x-99)
   var caption:String="Partners & local news" if directory else SUBTITLES[key]
   if key=="jobs" and not shipment.is_empty():caption="Freight ready to unload" if shipment.stage==2 else "Reserved freight here"
   ink(Vector2(left+94,centre.y+23),caption,17,S.MUTED,box.size.x-99)
  else:
   ink(Vector2(left+(22 if compact else 60),centre.y+7),("Local services" if key=="services" and not station else data[1]),18 if compact else 21,S.INK if not focus else S.GOLD,box.size.x-32)

func ship_state() -> String:
 var a=pc.ship.flight.avionics
 return "Hull %d%%     Shields %d%%     Fuel %d%%"%[roundi(a.hull),roundi(a.shield),floori(100.*a.fuel/a.TANK)]

func dashboard() -> void:
 var a=pc.ship.flight.avionics
 draw_rect(Rect2(0,0,1280,720),S.BG)
 S.Icons.draw(self,"station" if station else "island",Vector2(69,59),49,S.AQUA)
 ink(Vector2(115,58),location.name,37,S.INK,750)
 ink(Vector2(117,91),region,21,S.AQUA,810)
 ink(Vector2(938,64),pc.wallet.caption(),23,S.GOLD,296,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_style_box(S.frame(Color("112b39"),S.LINE,0,0,14),Rect2(43,126,434,523))
 projection()
 ink(Vector2(66,383),headline,24,S.INK,390)
 draw_multiline_string(get_theme_default_font(),Vector2(66,417),detail,HORIZONTAL_ALIGNMENT_LEFT,386,19,3,S.MUTED)
 draw_line(Vector2(66,499),Vector2(454,499),S.LINE,1)
 for i in 3:
  var y:=534+i*43
  var v:float=[a.hull,a.shield,100.*a.fuel/a.TANK][i]
  var tone:Color=[S.AQUA,S.LILAC,S.GOLD][i]
  ink(Vector2(68,y),["Hull","Shields","Fuel"][i],20,S.INK,96)
  draw_style_box(S.frame(S.LINE,S.LINE,0,0,5,0),Rect2(162,y-13,221,10))
  if v>0:draw_style_box(S.frame(tone,tone,0,0,5,0),Rect2(162,y-13,2.21*minf(100.,v),10))
  ink(Vector2(391,y),"%d%%"%roundi(v),18,tone,61,HORIZONTAL_ALIGNMENT_RIGHT)
 if visitor:ink(Vector2(43,681),"Ship parked at "+a.CATALOG[pc.freight_port()].name if pc.freight_port()>=0 else "Ship away",18,S.GOLD,1160)
 elif note!="":ink(Vector2(43,681),note,18,S.AQUA,1160)

func projection() -> void:
 # Local hologram. Position of the sun and orbital tracks vary by port.
 var core:=Vector2(258,245)
 var seed_value:=berth+1
 for i in range(36,0,-1):draw_circle(core,i*3,Color(S.AQUA,.009))
 for i in 62:
  var v:=Vector2(60+posmod(i*131+seed_value*53,400),137+posmod(i*i*17+seed_value,204))
  draw_circle(v,1.6 if i%8==0 else .8,Color(S.INK,.45))
 draw_set_transform(core,-.15+sin(seed_value)*.18)
 for ring in [178,144]:
  draw_set_transform(core,-.15+sin(seed_value)*.18,Vector2(1,.44))
  draw_arc(Vector2.ZERO,ring,0,TAU,92,S.LINE,1.8,true)
 draw_circle(Vector2(125,-64),6,S.GOLD)
 draw_set_transform(core,-.15+sin(seed_value)*.18)
 if station:
  for side in [-1,1]:
   draw_line(Vector2(0,0),Vector2(149*side,0),S.MUTED,7)
   for i in 4:
    var x:float=side*(89+16*i)
    draw_style_box(S.frame(Color("27526a"),S.AQUA,0,0,2),Rect2(x-6,-22,12,44))
  draw_line(Vector2(0,-85),Vector2(0,78),S.AQUA,3)
  for i in 5:
   var width:float=[12,29,56,30,14][i]
   var y:float=i*29-72
   draw_style_box(S.frame(S.SELECTED,S.MUTED,0,0,6),Rect2(-width,y,width*2,29))
   draw_line(Vector2(-width+5,y+14),Vector2(width-5,y+14),S.GOLD,2)
  for j in [0,1]:
   draw_set_transform(core+Vector2(0,j*10),-.15+sin(seed_value)*.18,Vector2(1,.38))
   draw_arc(Vector2.ZERO,86,0,TAU if j==0 else PI,88,S.AQUA,5,true)
   draw_arc(Vector2.ZERO,79,0,PI,36,S.GOLD,2,true)
 else:
  draw_colored_polygon(PackedVector2Array([Vector2(-98,6),Vector2(96,6),Vector2(40,47),Vector2(-11,78),Vector2(-46,39)]),S.LINE)
  draw_set_transform(core,0,Vector2(1,.23));draw_circle(Vector2.ZERO,101,S.AQUA)
  draw_set_transform(core);S.Icons.draw(self,"island",Vector2(0,-33),115,S.AQUA)
 draw_set_transform(Vector2.ZERO)
