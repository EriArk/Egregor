# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Two views of the same berth. Offers are queried only when opening a desk.
const Proceeds=preload("haul/proceeds.gd")
const S=preload("terminal_style.gd")
const Ports=preload("school_map/words.gd")
const PortNews=preload("broadcast/harbour.gd")
const Paper=preload("res://scripts/world_paper.gd")
const L=preload("game_language.gd")
const SYMBOLS={
 "tailor":["wardrobe","Clothing shop"],"bazaar":["bag","Enter Bazaar"],
 "services":["station","Station services"],"repair":["tune","Repair & refuel"],
 "exit":["exit","Disembark"],"launch":["launch","Launch"],
 "freight":["cargo","Freight"],"jobs":["list","Mission board"],"riders":["user","Passenger lounge"],
 "stock":["cargo","Freight exchange"],"gear":["modules","Outfitting"],
 "foundry":["ore","Salvage foundry"],"fleet":["ship","Shipyard"],"yard":["work","Production"],"science":["scan","Research"],
 "people":["chat","Contacts"],"news":["radio","Local information"],
 "recall":["ship","My ship"],"transit":["ticket","Public transit"],"production":["work","Production"],"back":["back","Back"]}
const SUBTITLES={
 "tailor":"Outfits & individual pieces","bazaar":"Shops, stalls & festivals",
 "repair":"Fuel, hull & ammunition","jobs":"Contracts & routes","riders":"Charter flights","stock":"Cargo & consignments",
 "foundry":"Hull scrap & spares","gear":"Kits & upgrades","fleet":"Buy or change ships","yard":"Parts & supply orders","production":"Supply & demand",
 "science":"Surveys & samples","people":"Local representatives","news":"Economy & traffic",
 "recall":"Call to this landing pad","transit":"Tickets & boarding"}
signal chosen(key:String)
var pc
var berth:=-1
var full:=false
var keys:Array[String]=[]
var boxes:Array[Rect2]=[]
var cursor:=0
var press:=-1
var contact:=Vector2i(-1,-1)
var before_back:=0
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
var inspection

func _ready() -> void:
 size=Vector2(1280,720);hide()

# Keep the names used on the chart and the freight manifest intact.
func _localized()->bool:
 return pc!=null and L.current()!="en"

func _text(source:String,domain:="dock")->String:
 return L.t(source,domain) if _localized() else source

func _services()->String:
 return _text("Station services") if station else _text("Local services","mission")

func _goods(source:String)->String:
 if source in ["Components","Provisions","Samples","Fuel Canisters"]:
  return _text(source,"mission")
 return _text(source)

func _directory(source:String)->String:
 if not _localized():return source
 match source:
  "Relief crew needed · %d batches ready":return PortNews.t("Materials for %d batches. Relief crew needed.")
  "Relief on hold · output needs collecting":return PortNews.t("Make room for the output before calling in a crew.")
  "Relief needs %s":return PortNews.t("For a relief shift we still need %s")
  "Mission board","Freight exchange","Research":return L.t(source,"payday")
  "Passenger lounge":return L.t(source,"mission")
  "My ship":return L.t(source,"atlas")
  "Hull","Shields":return L.t(source,"helm")
  "provisions","components","samples","fuel canisters":
   return _goods(source.capitalize())
 return L.t(source,"station")

func preflight(computer,missing:Array):
 inspection=preload("launch_inspection.gd").new()
 inspection.show_at(self,computer,missing)

func present(computer,expanded:bool,preferred:="") -> void:
 inspection=null
 pc=computer;full=expanded
 if full and not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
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
 var industry:String=trade.get("title","Orbital port" if station else district.get("title","Island depot"))
 region=(PortNews.place(a.SECTORS[location.sector])+"   /   "+PortNews.product(industry)) if _localized() else a.SECTORS[location.sector]+"   /   "+industry
 keys.clear();boxes.clear();press=-1;before_back=0;note=""
 shipment=pc.freight.at_desk()
 guidance=""
 if not visitor and not pc.ship.crew.bridge.guest:
  var lot:Dictionary=pc.freight.manifest()
  if not lot.is_empty() and shipment.is_empty():
   var dest:int=lot.dest if lot.stage==2 else lot.source
   guidance=_text("Deliver to %s" if lot.stage==2 else "Collect at %s")%Ports.port_name(dest)+"   ·   "+Proceeds.cash(pc,lot)
  elif not w.orbital.job.is_empty():
   var caption:String=w.orbital.Pay.OreWords.title(w.orbital.job) if w.orbital.job.family=="mining" else _text(w.orbital.job.title)
   guidance=caption+"   ·   "+Ports.port_name(w.orbital.destination())
  elif shipment.is_empty() and pc.freight.starting():
   var first:=_text("Find work") if pc.use_shared_freight() else _text("First job","voyage")
   guidance=first+"   ·   "+_services()+"   →   "+_text("Mission board","payday")
 if full:
  headline=_directory("Regional bulletin")
  detail=w.bulletin(location.sector).strip_edges().get_slice("\n",0)
  if not district.is_empty():
   headline=_text(district.title)
   detail=_directory("Ships   ·   %s\nNeeds   ·   %s\n%d residents   /   %s")%[_text(district.product),_directory(district.imports),district.people,_directory(district.tier)]
  elif not trade.is_empty():
   var report:Dictionary=pc.service_report(w,berth,_directory)
   headline=PortNews.product(report.name) if _localized() else report.name;detail=report.measure+"\n"+str(report.body).get_slice("\n",0)
  elif detail=="No recent arrivals.":
   var stock:Dictionary=pc.warehouse_rows(w,berth)[0]
   headline=stock.name;detail=stock.measure+"\n"+str(stock.body).get_slice("\n",0)
   if _localized():
    var kind:int=w.PORTS[berth][0]
    var fixed:int=w.reserved_exports(berth,kind)
    headline=L.t(stock.name,"payday")
    detail=pc.ship.training.trip.payday.stock_label(stock.measure)+"\n"+PortNews.goods(w.GOODS[kind])+" · "+PortNews.t("Free · %d / Set aside · %d")%[w.ports[str(berth)].stock[kind]-fixed,fixed]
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
  keys.append("news")
  if w.R.services_hulls(berth) and not visitor:keys.append("repair")
  columns=2
  var height:float=(Paper.SHELF.end.y-Paper.INSET-Paper.GRID.y+10)/ceili(keys.size()/2.0)
  for i in keys.size():
   var span:=i%2==0 and i==keys.size()-1
   boxes.append(Rect2(Paper.GRID+Vector2((i%2)*300,(i/2)*height),Vector2(587 if span else 287,height-10)))
  keys.append("back");boxes.append(Paper.BACK)
 else:
  compact_layout(not shipment.is_empty())
 cursor=maxi(0,keys.find(preferred))
 if not full and not shipment.is_empty() and preferred=="services":cursor=0
 show();queue_redraw()

func compact_layout(with_freight:bool):
 keys.append("services")
 if pc.ship.flight.Regions.services_hulls(berth):keys.append("repair")
 keys.append_array(["exit","launch"])
 columns=2 if keys.size()==4 else 3
 for i in keys.size():boxes.append(Rect2(340+(i%2)*306,394+i/2*68,294,58) if columns==2 else Rect2(238+i*272,394,258,58))
 if with_freight:
  keys.push_front("freight")
  boxes.push_front(Rect2(340 if columns==2 else 238,321,600 if columns==2 else 802,58))
 keys.append("back");boxes.append(Rect2(810 if columns==2 else 910,307 if not with_freight else 234,130,48))

func refresh_assignment() -> void:
 if not visible or inspection or full or pc.freight.at_desk()==shipment:return
 var chosen_key:=keys[cursor]
 var message:=note
 present(pc,false,chosen_key)
 note=message
 if chosen_key in keys:cursor=keys.find(chosen_key)

func turn(x:int,y:int) -> void:
 if inspection:
  cursor=clampi(cursor+x+y*columns,0,keys.size()-1);queue_redraw();return
 press=-1
 var back:=keys.size()-1
 var first:=int(keys[0]=="freight")
 var next:=cursor+x+y*columns
 if cursor==back:
  next=before_back
 elif y<0 and cursor<first+columns:
  next=0 if first==1 and cursor>0 else back
 elif y>0 and first==1 and cursor==0:
  next=first
 elif y>0:
  next=mini(next,back-1)
 elif x!=0:
  next=clampi(next,0,back-1)
 if next==back:before_back=cursor
 cursor=clampi(next,0,back)
 queue_redraw()

func handle(event:InputEvent) -> void:
 if not inspection and event.is_pressed():press=-1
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
 var finger:=Vector2i(event.device,event.index if event is InputEventScreenTouch else -1)
 if not inspection:
  if event is InputEventMouseMotion:
   mouse_default_cursor_shape=CURSOR_POINTING_HAND if hit>=0 else CURSOR_ARROW
  if press>=0 and contact!=finger:
   # A new input device may replace a cancelled virtual press. A second
   # finger on the same screen must never replace the original contact.
   if not event.is_pressed() or (contact.y>=0 and finger.y>=0 and contact.x==finger.x):
    accept_event();return
   press=-1
 if hit>=0 and hit!=cursor:
  if not inspection and keys[hit]=="back":before_back=cursor
  cursor=hit;queue_redraw()
 if event is InputEventMouseMotion:return
 accept_event()
 if event.pressed:
  press=hit;contact=finger
 else:
  var selected:=press;press=-1
  if selected>=0 and selected==hit and not event.canceled:choose(keys[hit])

func _notification(what:int):
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED] or (what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):press=-1

func choose(key:String) -> void:
 if key not in keys:return
 if inspection:
  if key=="back" or not inspection.valid(pc.ship) or not inspection.matches(self):chosen.emit("back")
  else:chosen.emit(key)
  return
 if berth!=pc.local_port() or visitor!=pc.visiting():chosen.emit("back");return
 if key=="freight" and pc.freight.at_desk()!=shipment:refresh_assignment();return
 chosen.emit(key)

func hints() -> Array:
 if inspection:
  var labels=preload("deck_labels.gd")
  return [["vertical",labels.t("Select")],["interact",labels.t("Go to socket") if keys[cursor]!="back" else labels.t("Back")],["cancel_ship",labels.t("Back")]]
 return [["vertical",_text("Choose")],["interact",_text("Select","devices")],["cancel_ship",_text("Back","devices")]]

func _draw() -> void:
 if visible and inspection:
  inspection.draw(self);return
 if not visible or berth<0:return
 if full:dashboard();return
 var b:=Rect2(318,285,644,302) if columns==2 else Rect2(215,285,850,234)
 if not shipment.is_empty():b=b.grow_individual(0,73,0,0)
 Paper.card(self,b)
 var t:=b.position+Vector2(22,48)
 Paper.badge(self,t+Vector2(25,0),"station" if station else "island")
 Paper.print_at(self,t+Vector2(62,-1),Ports.port_name(berth),b.size.x-248,29,Paper.HEAD,0,1000)
 Paper.print_at(self,t+Vector2(62,29),region,b.size.x-248,19,Paper.MUTED)
 var status:=_text(note) if note!="" else (guidance if guidance!="" else _text("Docked")+"   ·   "+ship_state())
 Paper.lines(self,Rect2(b.position.x+24,b.end.y-54,b.size.x-48,47),status,19,Paper.HEAD,850,HORIZONTAL_ALIGNMENT_CENTER)
 for i in keys.size():
  var key:=keys[i]
  var data:Array=SYMBOLS[key]
  var text:String=data[1]
  match key:
   "services":text=_services()
   "exit":text=_text(text)
   "launch":text=_text(text,"helm")
   "back":text=_text(text,"devices")
   "repair":text=_text("Ship service")
   "freight":
    var verb:=_text("Unload freight" if shipment.stage==2 else "Load freight")
    text="%s   ·   %s × %d   ·   %s"%[verb,_goods(shipment.cargo),shipment.units,Proceeds.cash(pc,shipment)]
  var r:=boxes[i]
  var at:=Vector2(r.position.x,r.get_center().y)
  Paper.row(self,r,i==cursor)
  var hue:Color={"services":Paper.SOFT,"repair":Paper.BLUE,"exit":Paper.LILAC,"launch":Paper.PEACH,"freight":Paper.SUN}.get(key,Paper.CREAM)
  if key!="back":draw_circle(at+Vector2(32,0),20,hue,true,-1,true)
  var gap:=44 if key=="back" else 60
  Paper.Icons.draw(self,data[0],at+Vector2(24 if key=="back" else 32,0),24,Paper.DARK)
  Paper.print_at(self,at+Vector2(gap,7),text,r.size.x-gap-10,19 if key=="back" else 21,Paper.HEAD if i==cursor else Paper.DARK)

func ship_state() -> String:
 var a=pc.ship.flight.avionics
 return _text("Hull %d%%     Shields %d%%     Fuel %d%%")%[roundi(a.hull),roundi(a.shield),floori(100.*a.fuel/a.TANK)]

func dashboard() -> void:
 var a=pc.ship.flight.avionics
 Paper.backdrop(self);Paper.panels(self)
 Paper.header(self,pc.wallet.caption(),keys[cursor]=="back")
 if keys[cursor]=="back":Paper.pill(self,Paper.BACK.grow(2),Color.TRANSPARENT,Paper.HONEY,3)
 var port_title:=Ports.port_name(berth)
 var name_width:=minf(393,Paper.face().get_string_size(port_title,0,-1,23).x+76)
 Paper.pill(self,Rect2(Paper.HEADER.position,Vector2(name_width,48)),Paper.HEAD,Paper.CREAM,2)
 S.Icons.draw(self,"station" if station else "island",Vector2(97,46),30,Paper.CREAM)
 Paper.print_at(self,Vector2(122,54),port_title,name_width-68,23,Paper.CREAM)
 Paper.print_at(self,Vector2(164+name_width,53),region.get_slice("/",0).strip_edges(),725-name_width,21,Paper.CREAM)
 Paper.badge(self,Vector2(122,157),"modules")
 Paper.print_at(self,Vector2(156,168),_text("Station services") if station else _directory("Island services"),520,31,Paper.HEAD,0,1000)
 for i in keys.size()-1:service(i)
 Paper.badge(self,Vector2(803,157),"radio")
 Paper.print_at(self,Vector2(838,166),headline,344,25,Paper.HEAD,0,1000)
 projection()
 Paper.lines(self,Rect2(780,379,401,89),detail,20)
 draw_dashed_line(Vector2(780,472),Vector2(1181,472),Paper.RULE,2,5)
 for i in 3:
  var y:=498+i*39
  var value:float=clampf([a.hull,a.shield,100.*a.fuel/a.TANK][i],0.,100.)
  var tone:Color=[Paper.SEA,Color("8671b1"),Color("d49736")][i]
  S.Icons.draw(self,["ship","shield","fuel"][i],Vector2(795,y),25,tone)
  Paper.print_at(self,Vector2(820,y+7),_directory(["Hull","Shields","Fuel"][i]),76 if _localized() else 83,19)
  Paper.pill(self,Rect2(903,y-6,207,12),Color("e5dec3"))
  if value>0:Paper.pill(self,Rect2(903,y-6,2.07*value,12),tone)
  Paper.print_at(self,Vector2(1113,y+7),"%d%%"%roundi(value),68,18,Paper.TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
 Paper.footer(self,pc.ship.prompts,"" if keys[cursor]=="back" else _directory("Open"))
 var status:=note
 if visitor:status=_directory("Ship parked at %s")%Ports.port_name(pc.freight_port()) if pc.freight_port()>=0 else _directory("Ship away")
 Paper.print_at(self,Vector2(283,684),status,750,18,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)

func service(i:int) -> void:
 var key:=keys[i]
 var data:Array=SYMBOLS[key]
 var caption:String=SUBTITLES.get(key,"")
 if key=="news" and not district.is_empty():
  data=["chart","Trade directory"];caption="Partners & local news"
 if key=="jobs" and not shipment.is_empty():caption="Ready to unload" if shipment.stage==2 else "Reserved freight here"
 var r:=boxes[i]
 var y:=r.get_center().y
 var left:=r.position.x
 var focus:=i==cursor
 Paper.row(self,r,focus,false,false,21)
 var hue:Color=[Paper.SUN,Paper.PEACH,Paper.LILAC,Paper.BLUE][i%4]
 draw_circle(Vector2(left+35,y),22,hue,true,-1,true)
 S.Icons.draw(self,data[0],Vector2(left+35,y),28,Paper.DARK)
 var width:=r.size.x-83
 var small:=r.size.y<53
 Paper.print_at(self,Vector2(left+69,y+(7 if small else -2)),_directory(data[1]),width,20,Paper.HEAD if focus else Paper.DARK)
 if not small:Paper.print_at(self,Vector2(left+69,y+17),_directory(caption),width,16,Paper.MUTED,0,750)

func projection() -> void:
 # Keep the berth-specific hologram within its postcard.
 var core:=Vector2(980,283)
 draw_style_box(S.frame(Color("133545"),Color("274e51"),0,0,22,2),Rect2(780,198,401,170))
 var seed_value:=berth+1
 for i in range(36,0,-1):draw_circle(core,i*2,Color(S.AQUA,.009))
 for i in 62:
  var v:=Vector2(794+posmod(i*131+seed_value*53,372),211+posmod(i*i*17+seed_value,144))
  draw_circle(v,1.6 if i%8==0 else .8,Color(S.INK,.45))
 for ring in [178,144]:
  draw_set_transform(core,-.15+sin(seed_value)*.18,Vector2(.94,.36))
  draw_arc(Vector2.ZERO,ring,0,TAU,92,S.LINE,1.8,true)
 draw_circle(Vector2(125,-64),6,S.GOLD)
 draw_set_transform(core,-.15+sin(seed_value)*.18,Vector2.ONE*.85)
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
  draw_set_transform(core,0,Vector2.ONE*.83);S.Icons.draw(self,"island",Vector2(0,-33),115,S.AQUA)
 draw_set_transform(Vector2.ZERO)
