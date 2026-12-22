# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Each marker selects a row from the live council data. Only the normal
## action can reserve a shift, submit a vote or open a freight order.
const Line=preload("public_line.gd")
const Office=preload("transit_office.gd")
const PORTS:=[0,1,15,19,14]
const STAGES:=["Construction","Services","Network"]
const CENTRES:=[Vector2(178,292),Vector2(178,455),Vector2(333,373),Vector2(484,373),Vector2(605,457)]
const COLOURS:=[OCEAN,PLUM,HONEY,P.SEA]
var nodes:Array[Button]=[]
var ids:Array[int]=[]
var tabs:Array[Button]=[]
var overview:Button
var cancel:Button
var stage:=0
var groups:Array[Array]=[]

func setup(computer):
 super.setup(computer)
 for i in Office.JOBS.size():nodes.append(hit(Rect2(),"",inspect.bind(i)))
 for i in STAGES.size():tabs.append(hit(Rect2(),STAGES[i],open_group.bind(i)))
 overview=hit(Rect2(513,135,173,44),"Overview",pc.select.bind(0))
 cancel=hit(Rect2(780,479,401,44),"Review release",review_release)

func inspect(i:int):
 if i<ids.size() and ids[i]>=0:pc.select(ids[i])

func open_group(i:int):
 for idx in groups[i]:
  if idx>=0:pc.select(idx);return

func review_release():
 var idx:int=pc.items.find_custom(func(r):return r.item=="cancel")
 if idx>=0:pc.select(idx)

func present():
 arrange_counter()
 for b in buttons+arrows+nodes+tabs:b.hide()
 var row:Dictionary=pc.items[pc.index]
 var office=pc.captain_freight.office
 var opened:bool=pc.ship.flight.avionics.world.corridor!=""
 var stops:=PORTS.map(func(site):return "port-"+str(site))
 groups.clear()
 for keys in [Office.JOBS.keys(),Line.PLANS.keys(),stops]:
  var group:Array[int]=[]
  for key in keys:group.append(pc.items.find_custom(func(r):return r.item==key))
  groups.append(group)
 stage=2 if opened else (1 if office.state.get("phase")=="ballot" else 0)
 if row.item=="cancel":stage=0
 for i in groups.size():
  if pc.index in groups[i]:stage=i
 ids.assign(groups[stage])
 var used:=0
 for i in groups.size():
  if groups[i].any(func(idx):return idx>=0):used+=1
 var x:=99.
 for i in groups.size():
  if not groups[i].any(func(idx):return idx>=0):continue
  var pitch:=597./used
  tabs[i].position=Vector2(x,192);tabs[i].size=Vector2(pitch-10,42);tabs[i].show()
  x+=pitch
 overview.visible=used>0
 cancel.visible=stage==0 and row.item!="cancel" and pc.items.any(func(r):return r.item=="cancel") and row.item==office.mine()
 for i in ids.size():
  var b:=nodes[i]
  if ids[i]<0:continue
  b.show();b.accessibility_name=pc.items[ids[i]].name
  match stage:
   0:
    b.position=Vector2(99+i%2*300,251+(i/2)*88);b.size=Vector2(287,78)
   1:
    b.position=Vector2(99,251+i*118);b.size=Vector2(587,107)
   2:
    b.position=CENTRES[i]-Vector2(66,31);b.size=Vector2(132,90)
 pc.atlas_count.text=pc.wallet.caption()

func _draw():
 if not visible or pc.instrument!=self or pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 paper("Linden interchange","ticket","Lantern Biostation  ·  Meridian Rift")
 if overview.visible:
  P.pill(self,overview.get_rect(),P.SOFT if pc.index==0 else P.PAPER)
  S.Icons.draw(self,"list",Vector2(540,157),21,P.HEAD)
  centered(613,164,"Overview",123,18,P.HEAD)
  for i in tabs.size():
   var b:=tabs[i]
   if not b.visible:continue
   P.pill(self,b.get_rect(),P.SEA if stage==i else P.PAPER)
   centered(b.get_rect().get_center().x,219,STAGES[i],b.size.x-12,19,P.CREAM if stage==i else INK)
  match stage:
   0:construction()
   1:plans()
   2:network()
 else:
  S.Icons.draw(self,"radio",Vector2(392,351),90,P.SEA)
  centered(392,460,"Council dispatch",521,25,P.HEAD)
 details(row)

func construction():
 var office=pc.captain_freight.office
 var done:Dictionary=office.state.get("done",{})
 var active:Dictionary=office.state.get("active",{})
 for i in ids.size():
  if ids[i]<0:continue
  var item:Dictionary=pc.items[ids[i]]
  var r:=nodes[i].get_rect()
  var chosen:bool=ids[i]==pc.index
  var complete:bool=item.item in done
  var busy:bool=item.item in active
  var label:String=item.measure
  if complete:label="Completed"
  elif busy:label="Your crew" if office.mine()==item.item else "In progress"
  elif not item.has("goal") or item.goal<0:label="Waiting"
  box(r,P.SOFT if chosen else P.PAPER,P.SEA if chosen else P.RULE,19,3 if chosen else 1)
  var c:=r.position+Vector2(38,39)
  draw_circle(c,25,P.SOFT if complete else (P.SUN if busy else P.BLUE),true,-1,true)
  S.Icons.draw(self,"assigned" if complete else item.symbol,c,28,P.HEAD if complete else (HONEY if busy else OCEAN))
  P.print_at(self,r.position+Vector2(76,34),item.name.get_slice("   ·   ",0),197,20,INK)
  P.print_at(self,r.position+Vector2(76,59),label,197,17,P.HEAD if complete else P.MUTED)

func plans():
 var office=pc.captain_freight.office
 var w=pc.ship.flight.avionics.world
 for i in ids.size():
  if ids[i]<0:continue
  var key:String=pc.items[ids[i]].item
  var plan:Dictionary=Line.PLANS[key]
  var r:=nodes[i].get_rect()
  var chosen:bool=ids[i]==pc.index
  box(r,P.SOFT if chosen else P.PAPER,P.SEA if chosen else P.RULE,21,3 if chosen else 1)
  P.print_at(self,r.position+Vector2(24,37),plan.title,278,24,INK)
  var votes:int=office.state.get("options",{}).get(key,0)
  var status:="In service" if w.corridor==key else ("Your vote" if office.state.get("choice")==key else "Proposed" if office.state.get("phase")=="works" else "1 vote" if votes==1 else "%d votes"%votes)
  P.pill(self,Rect2(r.position+Vector2(387,13),Vector2(178,35)),P.CREAM)
  centered(r.end.x-111,r.position.y+37,status,159,18,P.HEAD)
  for j in 3:
   var at:=r.position+Vector2(38+j*190,75)
   var n:int=plan.cargo
   var caption:String=["%d s flight"%plan.time,"%d seats"%plan.seats,"%d crate%s"%[n,"s" if n!=1 else ""]][j]
   S.Icons.draw(self,["clock","friends","cargo"][j],at,25,COLOURS[j])
   P.print_at(self,at+Vector2(25,7),caption,134,19,INK)

func network():
 box(Rect2(99,251,587,343),Color("e5efdf"),P.RULE,20)
 dots(Rect2(112,263,557,315),P.HEAD,16)
 for i in Line.ROUTES.size():
  var edge:Array=Line.ROUTES[i]
  var a:Vector2=CENTRES[PORTS.find(edge[0])]
  var b:Vector2=CENTRES[PORTS.find(edge[1])]
  draw_line(a,b,COLOURS[i],8,true)
  var at:Vector2=(a+b)*.5+[Vector2(0,-28),Vector2(0,-24),Vector2(14,-20),Vector2(0,-32)][i]
  P.pill(self,Rect2(at-Vector2(45,15),Vector2(90,30)),COLOURS[i])
  centered(at.x,at.y+6,Line.NAMES[i],78,17,P.CREAM)
 for i in ids.size():
  if ids[i]<0:continue
  var selected:bool=ids[i]==pc.index
  var c:Vector2=CENTRES[i]
  draw_circle(c,27,P.SEA if selected else P.CREAM,true,-1,true)
  S.Icons.draw(self,pc.items[ids[i]].symbol,c,29,P.CREAM if selected else INK)
  P.pill(self,Rect2(c.x-64,c.y+30,128,31),P.SEA if selected else P.CREAM)
  centered(c.x,c.y+52,pc.TransitDesk.SHORT[PORTS[i]],119,18,P.CREAM if selected else INK)
 centered(392,565,"Pier 05  ·  "+Line.PLANS[pc.ship.flight.avionics.world.corridor].title,518,20,P.HEAD)

func details(row:Dictionary):
 var data:Dictionary=pc.captain_freight.office.state
 heading(row.name.get_slice("   ·   ",0),row.symbol,P.BLUE,OCEAN)
 P.print_at(self,Vector2(780,218),pc.figures.text,401,20,P.HEAD)
 var y:=245
 if row.has("traffic"):
  var widget=pc.previews.get_child(0)
  for i in widget.counters.size():
   var info:Array=widget.counters[i]
   var r:=Rect2(780+136*i,236,129,74)
   box(r,P.PAPER,P.RULE,16)
   S.Icons.draw(self,info[0],r.position+Vector2(30,25),24,P.HEAD)
   centered(r.position.x+82,270,str(info[1]),74,22,INK)
   centered(r.position.x+65,298,info[2],119,16,P.MUTED)
  y=323
 elif row.item not in Line.PLANS and not data.is_empty() and stage==0:
  var completed:int=data.get("done",{}).size()
  for i in Office.JOBS.size():
   P.pill(self,Rect2(780+51*i,236,44,9),P.SEA if i<completed else P.RULE)
  y=264
 else:divider(235)
 var bottom:=469 if cancel.visible or message!="" else 522 if pc.action.visible else 591
 P.lines(self,Rect2(780,y,401,bottom-y),pc.description.text,20,INK)
 if cancel.visible:
  P.pill(self,cancel.get_rect(),P.PEACH)
  centered(980,507,"Review cancellation",352,18,RUST)
 else:note()
