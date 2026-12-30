# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Each marker selects a row from the live council data. Only the normal
## action can reserve a shift, submit a vote or open a freight order.
const Line=preload("public_line.gd")
const Office=preload("transit_office.gd")
const Plans=preload("linden_plans/schedule.gd")
const Builders=preload("linden_plans/builders.gd")
const PORTS:=[0,1,15,19,14]
const STAGES:=["Construction","Services","Network"]
const CENTRES:=[Vector2(178,292),Vector2(178,455),Vector2(333,373),Vector2(478,373),Vector2(618,457)]
const COLOURS:=[OCEAN,PLUM,HONEY,P.SEA]
var nodes:Array[Button]=[]
var ids:Array[int]=[]
var tabs:Array[Button]=[]
var overview:Button
var cancel:Button
var stage:=0
var groups:Array[Array]=[]
var remembered:Dictionary={}
var pilot:=""
var account:=""
var last_stage:=-1
var last_phase:=""
var check_after:=0

func setup(computer):
 super.setup(computer)
 pc.dismissed.connect(clear_focus)
 for i in Office.JOBS.size():nodes.append(hit(Rect2(),"",inspect.bind(i)))
 for i in STAGES.size():
  var b:=hit(Rect2(),STAGES[i],open_group.bind(i))
  b.mouse_entered.connect(queue_redraw);b.mouse_exited.connect(queue_redraw)
  for state in ["hover","hover_pressed","pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
  tabs.append(b)
 overview=hit(Rect2(513,134,173,P.TAB_HEIGHT),"Overview",open_overview)
 cancel=hit(Rect2(780,479,401,44),"Review release",review_release)

func clear_focus():
 remembered.clear()
 pilot="";account=""
 last_stage=-1
 last_phase=""

# The manifest can disappear without an office reply. While the book is
# open, invalidate stale rows locally. The existing office owns every poll.
func _process(dt:float):
 if not is_visible_in_tree() or pc.instrument!=self or pc.items.is_empty():return
 if pc.notice.text!=message:pc.notice.text=Plans.t(pc.notice.text)
 super._process(dt)
 var now:=Time.get_ticks_msec()
 if now<check_after:return
 check_after=now+250
 if pc.TransitDesk.update_reading(pc):return
 var row:Dictionary=pc.items[pc.index]
 var feed=pc.captain_freight
 if row.works not in ["","route"] and pc.action.visible:
  var blocked:bool=not row.available or Plans.busy(feed)
  if pc.action.disabled!=blocked:
   pc.action.disabled=blocked
   queue_redraw()
 if pc.index==0 and row.phase=="ballot":
  var left:int=feed.office.remaining(int(feed.office.state.left))
  var stamp:=Plans.t("Closes in %s")%Plans.clock_text(left)
  if pc.figures.text!=stamp:
   pc.figures.text=stamp
   queue_redraw()

func inspect(i:int):
 if i<ids.size() and ids[i]>=0:pc.select(ids[i])

# The office refreshes the list before reselecting its old id. Only record
# a row on navigation, never the temporary index shown during that refresh.
func remember_selection():
 if pc.index in ids:remembered[stage]=pc.items[pc.index].id

func open_overview():
 remember_selection()
 last_stage=stage
 pc.select(0)

func open_group(i:int):
 if i<0 or i>=groups.size():return
 remember_selection()
 var first_available:=-1
 for idx:int in groups[i]:
  if idx<0:continue
  if pc.items[idx].id==remembered.get(i):pc.select(idx);return
  if first_available<0:first_available=idx
 if first_available>=0:pc.select(first_available)

func review_release():
 var idx:int=pc.items.find_custom(func(r):return r.item=="cancel")
 if idx>=0:remember_selection();pc.select(idx)

func cycle(direction:int):
 for n in range(1,tabs.size()):
  var target:=posmod(stage+n*direction,tabs.size())
  if tabs[target].visible:open_group(target);return

func back_from_release()->bool:
 if pc.items.is_empty() or pc.items[pc.index].item!="cancel":return false
 var job:String=pc.captain_freight.office.mine()
 var idx:int=pc.items.find_custom(func(r):return r.item==job)
 pc.select(maxi(0,idx))
 return true

func move_selection(dir:Vector2i):
 if not overview.visible:return
 if back_from_release():return
 var slot:=ids.find(pc.index)
 if slot<0:
  if tabs[stage].visible:open_group(stage)
  else:cycle(1)
  return
 # Work cards, ballots and ports use different arrangements. Follow their
 # actual centres, skipping missing jobs and the hidden navigation targets.
 var origin:=nodes[slot].get_rect().get_center()
 var best:=-1
 var distance:=INF
 for i in ids.size():
  if ids[i]<0 or i==slot:continue
  var delta:=nodes[i].get_rect().get_center()-origin
  var along:=delta.dot(Vector2(dir))
  if along<=0.:continue
  var across:=absf(delta.cross(Vector2(dir)))
  if stage!=2 and across>0.:continue
  var score:=along+across*2.
  if score<distance:distance=score;best=i
 if best>=0:inspect(best)
 elif dir.y<0:open_overview()
 elif dir.x>0 and cancel.visible:review_release()

func job_title(row:Dictionary)->String:
 var name_text:String=row.name.get_slice("   ·   ",0)
 return Builders.t(name_text) if row.item in Builders.CARDS else port_sign(name_text)

func present():
 arrange_counter()
 for b in buttons+arrows+nodes+tabs:b.hide()
 var row:Dictionary=pc.items[pc.index]
 var office=pc.captain_freight.office
 var phase:String=pc.items[0].phase
 if pilot!=pc.ship.profile or account!=pc.captain_freight.account_id or row.item=="refresh":
  clear_focus()
  pilot=pc.ship.profile;account=pc.captain_freight.account_id
 var stops:=PORTS.map(func(site):return "port-"+str(site))
 groups.clear()
 for keys in [Office.JOBS.keys(),Line.PLANS.keys(),stops]:
  var group:Array[int]=[]
  for key in keys:group.append(pc.items.find_custom(func(r):return r.item==key))
  groups.append(group)
 if last_phase!=phase:last_stage=-1
 last_phase=phase
 stage=1 if phase=="ballot" else (0 if phase=="works" or row.item=="refresh" else 2)
 if row.item=="overview" and last_stage>=0 and groups[last_stage].any(func(idx):return idx>=0):stage=last_stage
 if row.item=="cancel":stage=0
 for i in groups.size():
  if pc.index in groups[i]:stage=i
 ids.assign(groups[stage])
 var used:=0
 for i in groups.size():
  if groups[i].any(func(idx):return idx>=0):used+=1
  else:remembered.erase(i)
 var slot:=0
 for i in groups.size():
  if not groups[i].any(func(idx):return idx>=0):continue
  var area:=P.tab_area(P.GRID,P.CATALOGUE.size.x,used,slot)
  tabs[i].accessibility_name=Plans.t("Timetables") if i==1 else Services.t(STAGES[i])
  tabs[i].position=area.position;tabs[i].size=area.size;tabs[i].show()
  slot+=1
 overview.visible=used>0
 overview.accessibility_name=Services.t("Overview")
 cancel.accessibility_name=Services.t("Review release")
 cancel.visible=stage==0 and row.item!="cancel" and pc.items.any(func(r):return r.item=="cancel") and row.item==office.mine()
 for i in ids.size():
  var b:=nodes[i]
  if ids[i]<0:continue
  b.show();b.accessibility_name=job_title(pc.items[ids[i]])
  match stage:
   0:
    b.position=Vector2(99+i%2*300,256+(i/2)*87);b.size=Vector2(287,77)
   1:
    b.position=Vector2(99,256 if phase=="" else 256+i*116);b.size=Vector2(587,106)
    b.accessibility_name+="  "+pc.items[ids[i]].measure
   2:
    b.position=CENTRES[i]-Vector2(66,31);b.size=Vector2(132,90)
 if stage==0 and row.item in Builders.CARDS:
  pc.action.text=Builders.action(pc.action.text)
 pc.atlas_count.text=pc.wallet.caption()

func _draw():
 if not visible or pc.instrument!=self or pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 var hints:Array=[]
 if overview.visible and row.item!="cancel":hints.append(["vertical" if stage==1 else "grid","Select"])
 if tabs.filter(func(b):return b.visible).size()>1:hints.append(["tab_pair","Sections"])
 if overview.visible and pc.index!=0:hints.append(["pick_item","Review release" if cancel.visible else "Overview"])
 paper("Linden interchange","ticket","Lantern Biostation  ·  Meridian Rift",hints,overview.get_rect() if overview.visible else Rect2())
 if overview.visible:
  P.row(self,overview.get_rect(),pc.index==0)
  S.Icons.draw(self,"list",Vector2(540,157),21,P.HEAD)
  centered(613,164,Services.t("Overview"),123,18,P.HEAD)
  for i in tabs.size():
   var b:=tabs[i]
   if not b.visible:continue
   var ink:=P.tab_pill(self,b.get_rect(),stage==i,b.is_hovered())
   centered(b.get_rect().get_center().x,b.get_rect().get_center().y+7,b.accessibility_name,b.size.x-16,19,ink)
  match stage:
   0:construction()
   1:plans()
   2:network()
 else:
  S.Icons.draw(self,"radio",Vector2(392,351),90,P.SEA)
  centered(392,460,port_sign("Council dispatch"),521,25,P.HEAD)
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
  P.row(self,r,chosen,false,false,19)
  var c:=r.position+Vector2(38,39)
  draw_circle(c,25,P.SOFT if complete else (P.SUN if busy else P.BLUE),true,-1,true)
  S.Icons.draw(self,"assigned" if complete else item.symbol,c,28,P.HEAD if complete else (HONEY if busy else OCEAN))
  P.print_at(self,r.position+Vector2(76,34),job_title(item),197,20,INK)
  P.print_at(self,r.position+Vector2(76,59),port_sign(label),197,17,P.HEAD if complete or chosen else P.MUTED)

func plans():
 for i in ids.size():
  if ids[i]<0:continue
  var row:Dictionary=pc.items[ids[i]]
  var plan:Dictionary=Line.PLANS[row.item]
  var r:=nodes[i].get_rect()
  var chosen:bool=ids[i]==pc.index
  P.row(self,r,chosen,false,false,21)
  P.print_at(self,r.position+Vector2(24,37),row.name,348,24,INK)
  P.pill(self,Rect2(r.position+Vector2(387,13),Vector2(178,35)),P.CREAM)
  centered(r.end.x-111,r.position.y+37,row.badge,159,18,P.HEAD)
  var n:int=plan.cargo
  var captions:=[port_sign("%d s flight")%plan.time,port_sign("%s seats")%plan.seats,
   port_sign("1 crate") if n==1 else port_sign("%d crates")%n]
  for j in 3:
   var at:=r.position+Vector2(38+j*190,75)
   S.Icons.draw(self,["clock","friends","cargo"][j],at,25,COLOURS[j])
   P.print_at(self,at+Vector2(25,7),captions[j],134,19,INK)

func network():
 box(Rect2(99,256,587,338),P.FERN,P.RULE,20)
 dots(Rect2(112,263,557,315),P.HEAD,16)
 for i in Line.ROUTES.size():
  var edge:Array=Line.ROUTES[i]
  # Alder continues outside this five-stop inset.
  if edge[0] not in PORTS or edge[1] not in PORTS:continue
  var a:Vector2=CENTRES[PORTS.find(edge[0])]
  var b:Vector2=CENTRES[PORTS.find(edge[1])]
  draw_line(a,b,COLOURS[i],8,true)
  var at:Vector2=(a+b)*.5+[Vector2(0,-28),Vector2(0,-24),Vector2(14,-40),Vector2(0,-32)][i]
  P.pill(self,Rect2(at-Vector2(45,15),Vector2(90,30)),COLOURS[i])
  centered(at.x,at.y+6,Line.NAMES[i],78,17,P.CREAM)
 for i in ids.size():
  if ids[i]<0:continue
  var selected:bool=ids[i]==pc.index
  var c:Vector2=CENTRES[i]
  if selected:draw_circle(c,32,P.HONEY,true,-1,true)
  draw_circle(c,27,P.SEA if selected else P.CREAM,true,-1,true)
  S.Icons.draw(self,pc.items[ids[i]].symbol,c,29,P.CREAM if selected else INK)
  P.pill(self,Rect2(c.x-64,c.y+30,128,31),P.SEA if selected else P.CREAM)
  centered(c.x,c.y+52,pc.TransitDesk.SHORT[PORTS[i]],119,18,P.CREAM if selected else INK)
 var service:String=pc.ship.flight.avionics.world.corridor
 var origin:=port_sign("Pier 05") if pc.items[0].phase=="open" else Plans.t("Saved aboard")
 if service in Line.PLANS:centered(392,565,origin+"  ·  "+Plans.t(Line.PLANS[service].title),518,20,P.HEAD)

# Keep the worker, the ferry's own cargo and a separate order legible
# even when they concern identical parts. No new focus targets.
func activity(groups:Array,top:int,bottom:int):
 var rows:=0
 for group:Array in groups:rows+=group[1].size()
 if rows==0:return
 var stride:=minf(32.,float(bottom-top-5*(groups.size()-1))/rows)
 var size:=clampi(floori(stride*.8),16,21)
 var y:=float(top)
 for group:Array in groups:
  if y>top:
   draw_dashed_line(Vector2(815,y+2),Vector2(1181,y+2),P.RULE,1.5,6.)
   y+=5.
  var ink:=OCEAN if group[0]=="ship" else HONEY if group[0]=="cargo" else P.HEAD
  S.Icons.draw(self,group[0],Vector2(793,y+stride*.5),23,ink)
  for i in group[1].size():
   P.print_at(self,Vector2(815,y+stride*.5+size*.335),group[1][i],366,size,ink if i==0 else INK,0,900 if i==0 else 800)
   y+=stride

func details(row:Dictionary):
 var data:Dictionary=pc.captain_freight.office.state
 var caption:=job_title(row)
 var measure:String=pc.figures.text
 var body:String=pc.description.text
 if stage==0 and row.item in Builders.CARDS:
  measure=Builders.t(measure)
  body=Builders.details(row.item,pc.ship.flight.Regions.CONTACTS,data.get("done",{}))
 elif row.item=="cancel":
  measure=Builders.t(measure.get_slice("   ·   ",0))+"  ·  "+port_sign("Your crew")
  body=Builders.t(body)
 heading(caption,row.symbol,P.BLUE,OCEAN)
 P.print_at(self,Vector2(780,218),measure,401,20,P.HEAD)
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
 elif row.item not in Line.PLANS and pc.items[0].phase!="" and stage==0:
  var completed:int=data.get("done",{}).size()
  for i in Office.JOBS.size():
   P.pill(self,Rect2(780+51*i,236,44,9),P.SEA if i<completed else P.RULE)
  y=264
 else:divider(235)
 var bottom:=469 if cancel.visible or row.item=="cancel" or message!="" or row.has("hint") else 522 if pc.action.visible else 591
 if row.has("traffic"):activity(pc.previews.get_child(0).activity,y,bottom)
 else:P.lines(self,Rect2(780,y,401,bottom-y),body,20,INK)
 if cancel.visible:
  P.row(self,cancel.get_rect(),false,false,true)
  centered(980,507,Services.t("Review release"),352,18,RUST)
 elif row.item=="cancel":
  P.row(self,cancel.get_rect(),true,false,true)
  centered(980,507,Services.t("Release reservation"),352,18,RUST)
 else:note(row.get("hint",""))
