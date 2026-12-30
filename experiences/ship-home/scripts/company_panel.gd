# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## A buyer has one shelf slot. The packing choices point to the original
## quotes in pc.items, so neither the pilot nor the view can invent a price.
const A=preload("artel.gd")
const Desk=preload("artel_desk.gd")
const Outside=Desk.Outside
const ShiftPaper=preload("workrooms/paper.gd")
const Photos=preload("resident_portraits.gd")
const Ships=preload("fleet_desk.gd")
const SECTIONS:=["Orders","Team","Fleet","Accounts","Log"]
const SYMBOLS:=["cargo","friends","ship","bag","list"]
const MODES:=["self","staff","supply"]
const TINT:=[P.BLUE,P.PEACH,P.SOFT]
const DYE:=[OCEAN,HONEY,P.HEAD]
const TEAM:=1
const FLEET:=2
const MONEY:=3
const LOG:=4
var tabs:Array[Button]=[]
var links:Array[Button]=[]
var choices:Array[Button]=[]
var rows:Array[int]=[]
var variants:Array[int]=[]
var labels:Array[String]=[]
var option:=-1
var group:=0
var slot:=0
var remembered:Dictionary={}
var profile:=""
var first_slot:=0
var return_hull:=""

func setup(computer):
 super.setup(computer)
 pc.dismissed.connect(clear_return)
 for i in SECTIONS.size():
  tabs.append(hit(Rect2(67+i*169,22,158,48),Services.t(SECTIONS[i]),open_section.bind(i)))
 for i in A.LIMITS.size():
  choices.append(hit(Rect2(),"",change_option.bind(i)))
 # Existing pointer shortcuts now live in the team list and the top tabs.
 links=[buttons[0],buttons[1],tabs[MONEY],tabs[LOG]]

func section(id:String)->int:
 if id in A.ROLES:return TEAM
 if id.begins_with("hull/") or id==Outside.FLEET_CHART:return FLEET
 if id in ["Deposit","Withdraw","cap"]:return MONEY
 if id=="history":return LOG
 return 0

func clear_return():
 return_hull=""

func review(id:String,target:int):
 return_hull=id
 pc.select(target)

func back_to_fleet()->bool:
 if return_hull=="":return false
 var idx:int=pc.items.find_custom(func(r):return r.id==return_hull)
 clear_return()
 if idx<0:return false
 pc.select(idx)
 return true

func open_section(target:int):
 if target==group:return
 clear_return()
 var fallback:=-1
 for i in pc.items.size():
  var id:String=pc.items[i].id
  if section(id)!=target:continue
  if id==remembered.get(target):pc.select(i);return
  if fallback<0:fallback=i
 if fallback>=0:pc.select(fallback)

func cycle(direction:int):
 for n in range(1,SECTIONS.size()):
  var target:=posmod(group+n*direction,SECTIONS.size())
  if tabs[target].visible:open_section(target);return

func refresh_selection():
 var selected:Dictionary=pc.items[pc.index]
 var amount:int=selected.data.get("amount",-1)
 var previous:=remembered.duplicate()
 pc.index=0;pc.refresh()
 remembered=previous
 var idx:int=pc.items.find_custom(func(r):return r.id==selected.id)
 if idx<0 and section(selected.id)==MONEY:idx=pc.items.find_custom(func(r):return r.id=="cap")
 if idx<0:return
 var data:Dictionary=pc.items[idx].data
 if amount in data.get("choices",[]):data.amount=amount
 pc.select(idx)

func choose(i:int):
 if first_slot+i<rows.size():pc.select(rows[first_slot+i])

func turn(direction:int):
 var start:=first_slot+direction*capacity
 if start>=0 and start<rows.size():pc.select(rows[start])

func move_selection(dir:Vector2i):
 if dir.x and labels.size()>1:
  change_option(posmod(option+dir.x,labels.size()));return
 var idx:=slot+dir.x+dir.y
 if idx>=0 and idx<rows.size():pc.select(rows[idx])

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  move_selection(Vector2i.DOWN if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else Vector2i.UP)
  get_viewport().set_input_as_handled()

func change_option(i:int):
 if i<0 or i>=labels.size():return
 if variants.size()>0:pc.select(variants[i])
 else:
  var row:Dictionary=pc.items[pc.index]
  row.data.amount=row.data.choices[i]
  pc.draw_selection()

func present():
 var w=pc.ship.flight.avionics.world
 var book:Dictionary=w.company.book
 var current:Dictionary=pc.items[pc.index]
 group=section(current.id)
 if profile!=pc.ship.profile or book.is_empty():
  remembered.clear();clear_return();profile=pc.ship.profile
 remembered[group]=current.id
 rows.clear();variants.clear();labels.clear();option=-1
 slot=0
 for i in pc.items.size():
  var row:Dictionary=pc.items[i]
  if section(row.id)!=group:continue
  var kind:String=row.id.get_slice("/",0)
  if kind in Outside.MODES:
   if current.id.get_slice("/",0) in Outside.MODES and row.data.dest==current.data.dest:
    variants.append(i)
    labels.append(Desk.t("I’ll fly") if kind==Outside.Shop.CARRY else Desk.t("Send %s")%Outside.worker(row.data.source,"pilot"))
    if i==pc.index:option=variants.size()-1
   if kind==Outside.Shop.CARRY:rows.append(i)
  elif kind in MODES:
   if current.id.get_slice("/",0) in MODES and row.data.dest==current.data.dest:
    variants.append(i)
    labels.append(["Myself","Packer","Repeat"][MODES.find(kind)])
    if i==pc.index:option=variants.size()-1
   if kind=="self":rows.append(i)
  elif group!=LOG:rows.append(i)
  if i==pc.index:slot=maxi(0,rows.size()-1)
 if current.data.has("choices"):
  for amount in current.data.choices:labels.append(str(amount))
  option=current.data.choices.find(current.data.amount)
 arrange_counter()
 first_slot=slot-slot%capacity
 var count:=mini(capacity,rows.size()-first_slot)
 var pitch:=minf(204.,408./maxi(count,1))
 for i in buttons.size():
  var button:=buttons[i]
  button.visible=i<count
  if not button.visible:continue
  var entry:Dictionary=pc.items[rows[first_slot+i]]
  button.accessibility_name=entry.name+"  "+entry.measure
  button.position=P.GRID+Vector2(0,i*pitch)
  button.size=Vector2(P.SHELF.size.x-2*P.INSET,pitch-12)
 for i in 2:
  arrows[i].visible=rows.size()>capacity
  arrows[i].disabled=first_slot==0 if i==0 else first_slot+count>=rows.size()
  arrows[i].position=Vector2(515+i*125,134)
  arrows[i].size=Vector2(46,46)
 for i in tabs.size():
  tabs[i].visible=not book.is_empty() and pc.items.any(func(r):return section(r.id)==i)
 for i in choices.size():
  var button:=choices[i]
  button.visible=labels.size()>1 and i<labels.size()
  if not button.visible:continue
  var span:=409./labels.size()
  button.size=Vector2(span-8,48)
  button.position=Vector2(780+i*span,332 if group==MONEY else 197)
  button.accessibility_name=Services.t("%d cr")%labels[i].to_int() if group==MONEY else Services.t(labels[i])

func _draw():
 if not visible or pc.page!=pc.COMPANY or pc.items.is_empty():return
 var w=pc.ship.flight.avionics.world
 var b:Dictionary=w.company.book
 var row:Dictionary=pc.items[pc.index]
 P.backdrop(self,not pc.ship.outside)
 if group==LOG:P.draw_sheet(self,P.FRAME)
 else:P.panels(self)
 if b.is_empty():
  P.pill(self,Rect2(67,22,274,48),P.HEAD,P.CREAM,2)
  S.Icons.draw(self,"market",Vector2(100,46),24,P.CREAM)
  centered(221,53,Desk.t("Help on the wharf") if row.has("outside_work") else Services.t("My business"),211,22,P.CREAM)
 else:
  for i in tabs.size():
   if not tabs[i].visible:continue
   var r:=tabs[i].get_rect()
   var ink:=P.CREAM if group==i else INK
   P.pill(self,r,P.HEAD if group==i else P.CREAM,P.CREAM,2)
   S.Icons.draw(self,SYMBOLS[i],r.position+Vector2(28,24),24,ink)
   P.print_at(self,r.position+Vector2(45,31),Services.t(SECTIONS[i]),102,20,ink,1)
 P.balance(self,pc.atlas_count.text)
 var hints:Array=[]
 if not b.is_empty():hints.append(["tab_pair","Sections"])
 if labels.size()>1:hints.append(["horizontal",Desk.t("Carrier") if row.has("outside_work") else "Amount" if group==MONEY else "Packing"])
 Services.footer(self,hints)
 if labels.size()>1:
  for i in labels.size():
   var r:=choices[i].get_rect()
   P.pill(self,r,P.SEA if i==option else P.PAPER,P.SEA if i==option else P.RULE,1)
   P.print_at(self,r.position+Vector2(4,31),Services.t(labels[i]),r.size.x-8,19,P.CREAM if i==option else INK,1)
 if group==LOG:ledger(b);return
 shelf(w,b)
 if row.has("outside_work"):
  ShiftPaper.draw(self,w,row)
  return
 match group:
  TEAM:employee(w,row)
  FLEET:vessel(row)
  MONEY:finances(w,row)
  _:
   var key:String=row.id.get_slice("/",0)
   if key=="open":charter(row)
   elif key in MODES:proposal(w,row,key)
   elif key=="dispatch" or key=="flight":voyage(w,row)
   elif key=="stop":contract(w,row)
   elif key in ["packing","carry","deliver"]:locker(w,row)
   else:information(row)

# The three registered marks use their own silhouettes at both icon sizes.
func seal(at:Vector2,radius:float,index:int):
 var ink:Color=DYE[index]
 draw_circle(at,radius,TINT[index],true,-1,true)
 draw_set_transform(at,0,Vector2.ONE*radius/48.)
 if index==0:
  draw_colored_polygon(PackedVector2Array([Vector2(-35,-13),Vector2(-4,-3),Vector2(19,-20),Vector2(10,3),Vector2(-7,17)]),ink)
  draw_polyline(PackedVector2Array([Vector2(-17,22),Vector2(14,-3),Vector2(20,-15),Vector2(33,-14)]),ink,4,true)
  draw_line(Vector2(-23,-5),Vector2(-3,8),P.CREAM,2,true)
 elif index==1:
  draw_colored_polygon(PackedVector2Array([Vector2(0,-32),Vector2(25,-10),Vector2(0,21),Vector2(-25,-10)]),ink)
  draw_line(Vector2(0,-31),Vector2(0,18),P.SUN,3,true)
  draw_line(Vector2(-22,-10),Vector2(22,-10),P.SUN,3,true)
  draw_polyline(PackedVector2Array([Vector2(0,18),Vector2(-6,24),Vector2(1,28),Vector2(-8,34)]),ink,3,true)
 else:
  draw_line(Vector2(-18,30),Vector2(14,-29),ink,3,true)
  for i in 4:
   var p:=Vector2(-13+6*i,20-11*i)
   for side in [-1,1]:
    var a:=Vector2(16*side,-6 if side>0 else -18)
    draw_colored_polygon(PackedVector2Array([p,p+a*.5+Vector2(3,2),p+a,p+a*.5-Vector2(3,4)]),ink)
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func shelf(w,b:Dictionary):
 var title:String=Desk.t("Choose a name") if pc.items[0].id.begins_with("open/") else Desk.t("Find a workroom")
 if pc.items[0].has("outside_work"):
  var local:Dictionary=pc.items[0]
  title=Desk.t("Today’s shift · %s")%Outside.worker(local.data.source,"hand") if local.id.get_slice("/",0) in Outside.MODES else Desk.t("Wharf workshop")
 if b.is_empty():P.badge(self,Vector2(122,157),"market")
 else:
  seal(Vector2(122,157),24,b.mark)
  title=A.MARKS[b.mark]+"   ·   "+Desk.name_at(b.home)
 P.print_at(self,Vector2(157,166),title,343 if arrows[0].visible else 526,26,P.HEAD,0,1000)
 if arrows[0].visible:
  for i in 2:
   var r:=arrows[i].get_rect()
   P.pill(self,r,P.PAPER)
   S.Icons.draw(self,"next" if i else "back",r.get_center(),23,P.RULE if arrows[i].disabled else P.HEAD)
  centered(600,164,"%d / %d"%[1+first_slot/capacity,ceili(float(rows.size())/capacity)],76,18)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var row:Dictionary=pc.items[rows[first_slot+i]]
  var r:=buttons[i].get_rect()
  var selected:=first_slot+i==slot
  P.row(self,r,selected,false,false,23)
  var mid:=r.get_center().y
  var x:=r.position.x
  var key:String=row.id.get_slice("/",0)
  var label:String=row.name
  var sub:String=row.measure
  var badge:=""
  var tint:=P.BLUE
  var ink:=OCEAN
  if key=="open":
   seal(Vector2(x+70,mid),43,row.data.mark)
   label=A.MARKS[row.data.mark];sub=Desk.t("Start a business");x+=130
  elif group==TEAM:
   portrait(row.id,Vector2(x+83,mid),65)
   label=Desk.t(row.data.name);sub=Services.t("Packer") if row.id=="hand" else Desk.t("Pilot")
   badge=Desk.t("Hired") if b[row.id] else Desk.t("Available");tint=P.LILAC;ink=PLUM;x+=171
  elif group==FLEET and row.data.has("hull"):
   hull(row.data.hull,Rect2(x+10,mid-69,201,138))
   x+=227
  else:
   var icon:String=row.symbol
   if key in Outside.MODES:
    label=Outside.port(row.data.dest)
    badge=Outside.price(row.data.lot.pay)
    tint=P.SOFT;ink=P.HEAD
   elif key=="self":
    icon="fish" if w.company.product(w)=="Chilled catch" else ["tea","modules","scan"][w.company.good(w)]
    label=Desk.name_at(row.data.dest)
    var distance:float=w.distance_between(b.home,row.data.dest)
    var span:=Desk.L.t("%.1f km","atlas")%(distance/1000.) if distance>=1000 else Desk.L.t("%d m","atlas")%roundi(distance)
    sub=Desk.t("%s · %s in cruise")%[span,w.R.cruise_time(distance)]
    badge="+"+Outside.price(row.data.pay)
   elif key=="plot":
    label=Desk.name_at(row.data.dest)
    sub=Desk.goods(w.districts[row.data.dest].product) if b.is_empty() and w.districts.has(row.data.dest) else Desk.t("Set destination")
   elif key=="info":label=Desk.t("Work at a wharf")
   elif group==MONEY:tint=P.SUN;ink=HONEY
   elif key=="flight":
    icon="ship";label=A.Fleet.MODELS[b.flight.hull].title
    sub=Desk.t(w.company.person("pilot").name)+"   ·   "+(Desk.goods(w.company.product(w)) if b.flight.phase in ["outbound","unload"] else Desk.t("Empty hold"))
    if rows.size()>1:sub+="   ·   "+Desk.name_at(b.flight.target)
   elif key=="packing":icon="work";sub=Desk.t("On delivery · %d cr")%b.order.pay
   elif key=="dispatch":sub=Desk.t("Send %s")%Desk.t(w.company.person("pilot").name)
   elif key=="stop":label=Desk.t("Repeat trips")
   var radius:=minf(r.size.y*.34,43.)
   var c:=Vector2(x+radius+19,mid)
   draw_circle(c,radius,tint,true,-1,true)
   S.Icons.draw(self,icon,c,radius*1.17,ink)
   x=c.x+radius+17
  var width:=r.end.x-x-18
  if badge!="":
   width-=125
   P.pill(self,Rect2(r.end.x-133,mid-18,116,36),tint)
   centered(r.end.x-75,mid+7,badge,107,19,ink)
  P.print_at(self,Vector2(x,mid-2),label,width,25,INK,0,1000)
  P.print_at(self,Vector2(x,mid+26),sub,width,19,P.HEAD if selected else P.MUTED,0,800)

 if rows.size()==1 and pc.items[pc.index].id in ["flight","packing","stop"]:
  itinerary(b)

# Show only real stops. A recall changes the route immediately and a
# settled order no longer has a destination in the workroom's locker.
func itinerary(b:Dictionary):
 var stops:=[]
 var f:Dictionary=b.flight
 var o:Dictionary=b.order
 if f.is_empty():
  stops=[["cargo","Pickup",b.home],["market","Drop-off",o.get("dest",b.get("agreement",{}).get("dest"))]]
 else:
  if f.phase=="pickup":stops.append(["cargo","Pickup",b.home])
  if f.phase in ["pickup","outbound"]:stops.append(["market","Drop-off",o.dest])
  if f.phase=="unload":stops.append(["cargo","Store goods",b.home])
  stops.append(["ship","Return",f.yard])
 P.print_at(self,Vector2(111,431),Desk.t("Next stops"),528,21,P.HEAD)
 var start:=469
 for i in stops.size():
  var y:=start+48*i
  var stop:Array=stops[i]
  var at:=Vector2(132,y)
  if i>0:draw_line(at-Vector2(0,28),at,P.RULE,3.)
  draw_circle(at,20,P.SUN if i==0 else P.PAPER,true,-1,true)
  S.Icons.draw(self,stop[0],at,24,HONEY if i==0 else P.HEAD)
  P.print_at(self,Vector2(171,y+7),Desk.t(stop[1]),143,18,P.MUTED)
  P.print_at(self,Vector2(316,y+7),Desk.name_at(stop[2]),359,21,INK,2)

func portrait(job:String,at:Vector2,radius:float):
 draw_circle(at,radius,P.LILAC,true,-1,true)
 Photos.draw(self,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.),Desk.employee(pc.ship.flight.avionics.world,job))

func hull(id:String,r:Rect2):
 var texture:Texture2D=Ships.PLATES[id]
 var size_px:=texture.get_size()
 size_px*=minf(r.size.x/size_px.x,r.size.y/size_px.y)
 draw_texture_rect(texture,Rect2(r.get_center()-size_px*.5,size_px),false)

func line_item(y:float,label:String,value:String,accent:=INK):
 P.print_at(self,Vector2(781,y),label,170,19,P.MUTED,0,800)
 P.print_at(self,Vector2(954,y),value,226,21,accent,2)

func total(y:float,label:String,value:String,accent:=P.HEAD,tint:=P.SOFT):
 box(Rect2(780,y,401,55),tint,tint,18)
 P.print_at(self,Vector2(795,y+35),label,187,20,accent)
 P.print_at(self,Vector2(984,y+35),value,181,23,accent,2,1000)

func charter(row:Dictionary):
 heading(Desk.t("Start a business"),"market",P.SUN,HONEY)
 seal(Vector2(980,256),66,row.data.mark)
 centered(980,360,row.name,397,30,P.HEAD)
 line_item(413,Desk.t("Home port"),Outside.port(pc.local_port()))
 line_item(451,Desk.t("Main product"),row.measure.get_slice("   ·   ",0))
 note(Desk.t("Name and port are permanent. No rent. Pay by the shift or flight."))

func employee(w,row:Dictionary):
 var person:Dictionary=row.data
 var pilot:bool=row.id=="pilot"
 heading(Desk.t("Pilot") if pilot else Services.t("Packer"),"user",P.LILAC,PLUM)
 portrait(row.id,Vector2(850,262),63)
 P.print_at(self,Vector2(933,253),Desk.t(person.name),246,29,INK)
 P.print_at(self,Vector2(933,288),count_label(person.experience,"flight" if pilot else "shift"),242,19,P.MUTED)
 total(346,Desk.t("Per flight") if pilot else Desk.t("Per shift"),Outside.price(A.PILOT if pilot else A.SHIFT),PLUM,P.LILAC)
 P.lines(self,Rect2(780,419,401,53),Desk.t("Takes your spare ship from the yard and brings it back.") if pilot else Desk.t("Packs while you fly. Each shift gets a little quicker, down to 15 s."),19,INK)
 note(Desk.duty_note(w.company.book,row.id,Desk.t(person.name)))

func vessel(row:Dictionary):
 var model:Dictionary=A.Fleet.MODELS[row.data.hull]
 heading(Desk.t(model.role),"ship",P.BLUE,OCEAN)
 hull(row.data.hull,Rect2(794,190,372,190))
 total(394,Desk.t("Status"),row.measure,OCEAN,P.BLUE)
 note(row.body)

func proposal(w,row:Dictionary,key:String):
 var o:Dictionary=row.data
 var repeat_order:=key=="supply"
 var units:int=o.get("units",2)
 var packing:=0 if key=="self" else A.SHIFT
 var costs:int=o.ceiling if repeat_order else packing
 heading("%s   × %d"%[Desk.goods(w.company.product(w)),units],"cargo")
 if labels.size()<2:total(196,Desk.t("Pack at"),Desk.name_at(w.company.book.home),OCEAN,P.BLUE)
 line_item(289,Desk.t("Supplies"),Desk.t("Paid by buyer"))
 line_item(328,Desk.t("Packing"),("−"+Outside.price(packing)) if packing else Desk.t("No charge"))
 if repeat_order:line_item(366,Desk.t("Pilot & fuel"),Desk.t("Up to %d cr")%(costs-packing))
 else:line_item(366,Desk.t("Delivery"),Desk.t("Decide after packing"))
 total(401,Desk.t("Net per trip") if repeat_order else Desk.t("If you fly"),"+"+Outside.price(o.pay-costs))
 if repeat_order:note(Desk.t("Reserve %s for %d trips. The cap stays at %d cr per trip.")%[A.Fleet.MODELS[o.hull].title,A.TRIPS,costs])
 elif key=="staff":note(Desk.t("%s packs the order. Pick a ship once the crates are ready.")%Desk.t(w.company.person("hand").name))
 else:note(Desk.t("Pack the crates. Hire a pilot or fly them yourself and pay for your own fuel."))

func route_bar(origin:String,dest:String,progress:float,y:float):
 var left:=Vector2(799,y)
 var right:=Vector2(1163,y)
 draw_dashed_line(left,right,P.RULE,4.,7.)
 var pos:=left.lerp(right,clampf(progress,0.,1.))
 draw_line(left,pos,P.SEA,5,true)
 for point in [left,right]:draw_circle(point,8,P.HEAD,true,-1,true)
 draw_circle(pos,21,P.BLUE,true,-1,true)
 S.Icons.draw(self,"ship",pos,26,OCEAN)
 P.print_at(self,Vector2(781,y+47),origin,192,18,INK)
 P.print_at(self,Vector2(984,y+47),dest,196,18,INK,2)

func voyage(w,row:Dictionary):
 var b:Dictionary=w.company.book
 var live:bool=row.id=="flight"
 var f:Dictionary=b.flight if live else row.data
 var pilot:Dictionary=w.company.person("pilot")
 heading(Desk.t(Desk.PHASES[f.phase]) if live else Services.t("Dispatch"),"ship",P.BLUE,OCEAN)
 hull(f.hull,Rect2(774,187,201,111))
 portrait("pilot",Vector2(1010,243),40)
 P.print_at(self,Vector2(1064,249),Desk.t(pilot.name),117,20,INK)
 if live:
  var t:int=clampi(w.now-f.start+f.offset,0,f.duration)
  route_bar(Desk.name_at(f.origin),Desk.name_at(f.target),float(t)/f.duration,329)
  var sec:int=f.duration-t
  total(408,Desk.t("Next stop in"),"%d:%02d"%[sec/60,sec%60],OCEAN,P.BLUE)
  note(row.body)
 else:
  line_item(320,Desk.t("Destination"),Desk.name_at(b.order.dest))
  line_item(356,Desk.t("Pilot & fuel"),Outside.price(A.PILOT)+" + "+Outside.price(f.cost-A.PILOT))
  line_item(390,Desk.t("Expenses so far"),Outside.price(b.order.spent))
  var net:int=b.order.pay-b.order.spent-f.cost
  total(406,Desk.t("Net after costs"),("+" if net>=0 else "")+Outside.price(net),P.HEAD if net>=0 else RUST,P.SOFT if net>=0 else P.PEACH)
  note(Desk.t("Recall the ship before delivery to keep the cargo. No refund for pilot or fuel."))

func contract(w,row:Dictionary):
 var deal:Dictionary=row.data
 var done:int=A.TRIPS-deal.left
 heading(Desk.t("Supply agreement"),"course",P.BLUE,OCEAN)
 hull(deal.hull,Rect2(776,190,214,121))
 for i in 2:portrait(A.ROLES[i],Vector2(1024+i*96,245),42)
 for i in A.TRIPS:
  var c:=Vector2(839+i*141,353)
  if i:draw_dashed_line(c-Vector2(114,0),c-Vector2(27,0),P.RULE,3.,5.)
  draw_circle(c,26,P.SOFT if i<done else P.SUN if i==done else P.PAPER,true,-1,true)
  S.Icons.draw(self,"cargo" if i<done else "ship",c,31,P.HEAD if i<done else HONEY)
 line_item(420,Desk.t("Delivered"),Desk.t("%d / %d trips")%[done,A.TRIPS])
 line_item(453,Desk.t("Cost limit"),Desk.t("%d cr per trip")%deal.ceiling)
 note(row.body)

func locker(w,row:Dictionary):
 var shop=w.company
 var o:Dictionary=shop.book.order
 var aboard:bool=shop.aboard()
 heading("%s   × %d"%[Desk.goods(shop.product(w)),o.units],"cargo")
 var step:=0 if row.id=="packing" else 2 if aboard else 1
 for i in 3:
  var c:=Vector2(844+i*136,251)
  if i:draw_line(c-Vector2(98,0),c-Vector2(38,0),P.RULE,3.)
  draw_circle(c,36,P.SUN if step==i else P.SOFT if step>i else P.PAPER,true,-1,true)
  S.Icons.draw(self,["work","cargo","ship"][i],c,39,HONEY if step==i else P.HEAD)
  centered(c.x,319,Desk.t(["Packing",shop.storage(w),"Aboard"][i]),130,17)
 line_item(368,Desk.t("Deliver to"),Desk.name_at(o.dest))
 if step==0:total(395,Desk.t("Ready in"),Desk.t("%d s")%maxi(0,o.due-w.now),HONEY,P.PEACH)
 else:total(395,Desk.t("On delivery"),"+"+Outside.price(o.pay))
 note(Desk.t("You can leave port. Your packer will finish the job and put the crates away.") if step==0 else row.body)

func finances(w,row:Dictionary):
 var amount:int=row.data.amount
 var cap:bool=row.id=="cap"
 var delta:=0 if cap else amount if row.id=="Deposit" else -amount
 heading(row.name,row.symbol,P.SUN,HONEY)
 var amounts:=[w.captain_credits,w.company.book.cash]
 for i in 2:
  var current:int=amounts[i]
  var after:int=current+(-delta if i==0 else delta)
  var x:=780+i*211
  box(Rect2(x,198,190,113),P.PAPER if i==0 else P.SOFT,Color.TRANSPARENT,20)
  centered(x+95,232,Desk.t("Personal") if i==0 else Desk.t("Company"),182,19,P.MUTED)
  centered(x+95,265,Outside.price(current),183,24,INK)
  if not cap:centered(x+95,293,Desk.t("After · %d cr")%after,182,18,P.HEAD)
 if not cap:S.Icons.draw(self,"next" if delta>0 else "back",Vector2(980,253),22,P.HEAD)
 if labels.size()==1:centered(980,363,Desk.t("1 credit") if amount else Desk.t("Nothing to transfer"),395,22)
 var limit:int=amount if cap else w.company.book.limit
 var spendable:=mini(limit,w.company.book.cash+delta)
 total(404,Desk.t("Order budget"),Outside.price(spendable) if limit else Desk.t("Paused"),HONEY if cap else P.HEAD,P.PEACH if cap else P.SOFT)
 note(row.body if cap else Desk.t("Local credits only. Spending per order can’t exceed the cap or the till balance."))

func count_label(n:int,noun:String)->String:
 if noun=="flight":return Desk.t("Flights · %d")%n
 if noun=="shift":return Desk.t("Shifts · %d")%n
 return Desk.t("Units sold · %d")%n

func ledger(b:Dictionary):
 P.badge(self,Vector2(122,157),"list")
 P.print_at(self,Vector2(159,166),A.MARKS[b.mark]+"   ·   "+Desk.t("Business log"),471,27,P.HEAD,0,1000)
 for i in 3:
  var x:=667+i*175
  P.pill(self,Rect2(x,137,161,40),TINT[i])
  centered(x+80,163,[count_label(b.shifts,"shift"),count_label(b.runs,"flight"),count_label(b.sold,"unit")][i],153,18,DYE[i])
 for i in b.journal.size():
  var y:int=198+50*i
  var entry:String=b.journal[i]
  if i%2==0:box(Rect2(99,y,1082,46),P.PAPER,P.PAPER,16)
  P.print_at(self,Vector2(124,y+31),entry.get_slice("  ",0),116,18,P.MUTED)
  draw_circle(Vector2(259,y+23),6,P.SEA if i==0 else P.RULE,true,-1,true)
  P.print_at(self,Vector2(289,y+31),Desk.log_line(entry.get_slice("  ",1)),870,21,INK)

func information(row:Dictionary):
 if row.data.has("dest"):
  var w=pc.ship.flight.avionics.world
  var dest:int=row.data.dest
  heading(Desk.name_at(dest),"course",P.BLUE,OCEAN)
  if w.districts.has(dest):
   line_item(232,Desk.t("Local product"),Desk.goods(w.districts[dest].product))
   line_item(284,Desk.t("Region"),Desk.port_text(w.R.NAMES[w.R.CONTACTS[dest].sector]))
  P.lines(self,Rect2(780,325,401,133),Desk.t("Land here and visit the wharf workshop to open your business.") if w.company.book.is_empty() else Desk.t("Set a course for this port on your ship’s chart."),20,INK)
  note();return
 heading(Desk.t("Wharf workshop"),row.symbol)
 P.lines(self,Rect2(780,208,401,240),row.body,22,INK)
 note()
