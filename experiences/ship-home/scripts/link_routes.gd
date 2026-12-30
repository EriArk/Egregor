# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Pocket chart. Only berths already visible to the ship's chart can become
## destinations. The message contains a name, never an executable command.
const Paper=preload("res://scripts/world_paper.gd")
const R=preload("egregore_regions.gd")
const MINT=Paper.AQUA
const GOLD=Paper.GOLD
const FONT_SIZE=17
var desk
var entry:=Button.new()
var plot:=Button.new()
var list:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var tabs:Array[Button]=[]
var category:=0
var shared:Array[int]=[]
var selected:=-1
var previous:Control
var pinned:=-1
var by_tab:Array[int]=[-1,-1,-1]

func setup(owner_desk):
 desk=owner_desk
 position=Vector2(62,99);size=Vector2(858,346);hide()
 desk._button(entry,desk.face,405,21,136,"Routes","chart",toggle)
 for i in 3:
  var b:=Button.new();tabs.append(b)
  var rect:=Paper.tab_area(Vector2.ZERO,384.,3,i)
  desk._button(b,self,roundi(rect.position.x),0,roundi(rect.size.x),["Nearby","Ports","Shared"][i],"",filter.bind(i))
  b.size=rect.size
 desk._pos(scroll,self,0,51,384,293)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true;scroll.add_child(list)
 list.size_flags_horizontal=SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",4)
 desk._button(plot,self,417,300,438,"Plot route","course",commit)
 Paper.button(plot,"chart",GOLD)

func toggle():
 if visible:back()
 else:open()

func open(id:=-1):
 if visible:return
 category=0
 previous=get_viewport().gui_get_focus_owner()
 desk.keys.hide();desk.message_scroll.show()
 if desk.invitations.visible:desk.invitations.toggle()
 desk.audio_panel.dismiss();desk.people.dismiss();desk.confirming=""
 show();desk._update()
 var a=desk.ship.flight.avionics
 var current:int=a.arrival_target if a.arrival_target>=0 else a.target
 var preview:=id if id>=0 else current
 filter(2 if id in shared else (1 if current in R.BERTH_CONTACT and R.CONTACTS[current].sector!=a.sector else 0),preview)

func dismiss():
 hide();Paper.selection(entry,false);desk.face.routes=false
 previous=null;selected=-1;pinned=-1;shared.clear();by_tab.fill(-1);desk._empty(list)
 desk.face.queue_redraw()

func back():
 var prior=previous
 dismiss();desk._update()
 if desk._available(prior):desk._go(prior)
 else:entry.grab_focus()

func sync():
 if not visible:return
 desk.face.routes=true;desk.face.empty_text="";desk.face.queue_redraw()
 Paper.selection(entry,true)
 desk.thread.hide()
 for item in [desk.station,desk.enter,desk.banner,desk.browser,desk.invitations.entry,desk.radio_button,desk.audio_panel.entry]:item.hide()
 desk.account.visible=true
 var incoming:Array[int]=[]
 for i in range(desk.link.history.size()-1,-1,-1):
  var row:Dictionary=desk.link.history[i]
  var id:int=desk.destination(row.text)
  if id>=0 and id not in incoming:incoming.append(id)
 if shared!=incoming:
  shared=incoming
  if category==2:
   var lost:=selected>=0 and selected not in shared
   filter(2,selected)
   if lost:
    selected=-1;by_tab[2]=-1;plot.disabled=true;plot.text=desk.t("No destination")
    for b in list.get_children():Paper.selection(b,false)
    tabs[2].grab_focus();queue_redraw()
    desk.info.text=desk.t("That stop was removed from the chat. Review a new stop first.")
    return
 tentative()

func filter(i:int,wanted:=-1):
 if selected>=0:by_tab[category]=selected
 if wanted<0:wanted=by_tab[i]
 category=i
 var a=desk.ship.flight.avionics
 var stops:Array=[]
 var allowed:={}
 for id:int in (shared if i==2 else R.BERTH_CONTACT):
  var row:Dictionary=R.CONTACTS[id]
  if i==0 and row.sector!=a.sector:continue
  if not allowed.has(row.sector):allowed[row.sector]=a.chart_contacts(row.sector)
  if id in allowed[row.sector]:stops.append(id)
 if i==1:stops.sort_custom(func(x,y):return R.CONTACTS[x].name.naturalnocasecmp_to(R.CONTACTS[y].name)<0)
 for j in tabs.size():
  Paper.tab_button(tabs[j],i==j)
  desk._fit(tabs[j])
 desk._empty(list);scroll.scroll_vertical=0
 selected=-1
 var initial:Button
 for id:int in stops:
  var row:Dictionary=R.CONTACTS[id]
  var b:=Button.new();list.add_child(b);b.set_meta("berth",id)
  b.custom_minimum_size=Vector2(0,53);b.clip_text=true
  b.alignment=HORIZONTAL_ALIGNMENT_LEFT
  b.text=row.name;b.tooltip_text=row.name+"  ·  "+R.NAMES[row.sector]
  b.add_theme_font_size_override("font_size",FONT_SIZE)
  Paper.button(b,Paper.Icons.contact(row.kind),Paper.HEAD,8)
  for s in ["normal","hover","pressed","hover_pressed","disabled"]:
   b.get_theme_stylebox(s).content_margin_right=99
  b.draw.connect(distance_label.bind(b,id))
  b.focus_entered.connect(choose.bind(id))
  b.pressed.connect(review.bind(id))
  b.focus_neighbor_right=b.get_path_to(plot)
  b.focus_neighbor_top=b.get_path_to(tabs[i]) if list.get_child_count()==1 else b.get_path_to(list.get_child(-2))
  if wanted==id or not initial:initial=b
 if initial:
  initial.grab_focus()
 else:
  for tab in tabs:tab.focus_neighbor_bottom=NodePath("")
  tabs[i].grab_focus();plot.disabled=true;plot.text=desk.t("No destination")
  desk.info.text=desk.t("Pick a meeting spot and share it in chat." if i==2 else "No known ports in this area.")
 queue_redraw()

func distance_label(b:Button,id:int):
 var a=desk.ship.flight.avionics
 var region:int=R.CONTACTS[id].sector
 var hops:=R.passage(a.sector,region).size()
 var label:String=desk.t("Jumps")+" "+str(hops)
 if region==a.sector:label=R.range_text(desk.ship.flight.location.distance_to(a.position_of(id)))
 Paper.print_at(b,Vector2(b.size.x-97,32),label,85,15,Paper.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)

func review(id:int):
 choose(id)
 if not plot.disabled:plot.grab_focus()

func choose(id:int):
 selected=id
 for b in list.get_children():
  var current:bool=b.get_meta("berth")==id
  Paper.selection(b,current,MINT)
  if current:
   plot.focus_neighbor_left=plot.get_path_to(b)
   for tab in tabs:tab.focus_neighbor_bottom=tab.get_path_to(b)
 tentative();queue_redraw()

func tentative():
 if selected<0:return
 var a=desk.ship.flight.avionics
 var hops:=R.passage(a.sector,R.CONTACTS[selected].sector).size()
 var locked:bool=desk.ship.crew.bridge.guest or a.charge>0 or a.transit>0 or desk.ship.flight.mode==desk.ship.flight.Mode.LANDING
 plot.disabled=locked or pinned==selected
 plot.text=desk.t("Course set" if pinned==selected else "Plot route")
 if locked:desk.info.text=desk.t("Plot a course from your own ship." if desk.ship.crew.bridge.guest else "Wait until the current manoeuvre ends.")
 elif pinned==selected:desk.info.text=desk.t("Course set · %s · Engage autopilot at the helm.")%R.CONTACTS[selected].name
 elif a.fuel<hops*a.JUMP_COST:desk.info.text=desk.t("Route needs a fuel stop. Check fuel before departure.")
 else:desk.info.text=desk.t("You’ll see the destination at the helm. Autopilot is up to you.")

func commit():
 if selected<0 or plot.disabled or (category==2 and selected not in shared):return
 if desk._navigate(selected):
  pinned=selected;tentative()
  for b in list.get_children():
   if b.get_meta("berth")==selected:b.grab_focus();break
  queue_redraw()

func _draw():
 if not visible:return
 var area:=Rect2(405,0,452,289)
 Paper.card(self,area,Paper.PAPER,21,false)
 if selected<0:
  Paper.Icons.draw(self,"pin",Vector2(631,114),57,Paper.SEA)
  var notice:String=desk.t("No shared stops in this chat" if category==2 else "No known stops")
  Paper.lines(self,Rect2(424,167,414,100),notice,21,Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
  return
 var a=desk.ship.flight.avionics
 var dest:Dictionary=R.CONTACTS[selected]
 var region:int=dest.sector
 var trip:=R.passage(a.sector,region)
 var cost:=int(trip.size()*a.JUMP_COST)
 draw_circle(Vector2(445,35),24,Paper.SUN,true,-1,true)
 Paper.Icons.draw(self,Paper.Icons.contact(dest.kind),Vector2(445,35),31,Paper.HEAD)
 Paper.print_at(self,Vector2(479,30),dest.name,349,22,Paper.DARK)
 Paper.print_at(self,Vector2(479,53),R.NAMES[region]+"  ·  "+desk.t(dest.kind.capitalize()),349,17,Paper.HEAD)
 Paper.card(self,Rect2(416,68,431,148),Paper.CREAM,16,false)
 var path:Array=[a.sector]+trip
 if path.size()==1:path.append(region)
 var prev:=Vector2.ZERO
 for i in path.size():
  var level:float=R.CENTRES[path[i]].z-R.CENTRES[a.sector].z
  var p:=Vector2(453+349.*i/(path.size()-1),124-clampf(level*.8,-28,28))
  if i:
   var f:=prev.direction_to(p)
   var c:=prev.lerp(p,.5)
   draw_line(prev+f*7,p-f*7,Paper.SEA,3,true)
   draw_colored_polygon(PackedVector2Array([c+f*7,c-f*5+f.orthogonal()*6,c-f*5-f.orthogonal()*6]),Paper.HEAD)
  prev=p
  var end:=i==0 or i==path.size()-1
  var radius:=19 if end else 7
  draw_circle(p,radius+2,Paper.HEAD,true,-1,true)
  draw_circle(p,radius,Paper.SUN if not i else R.TINTS[path[i]],true,-1,true)
  if end:Paper.Icons.draw(self,"ship" if not i else "pin",p,23,Paper.DARK)
  elif path.size()<=4:
   var tag:=Vector2(clampf(p.x-59,419,727),p.y+28 if p.y<=124 else p.y-17)
   Paper.print_at(self,tag,R.NAMES[path[i]],118,15,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.print_at(self,Vector2(428,204),R.NAMES[a.sector],196,16,Paper.HEAD)
 Paper.print_at(self,Vector2(630,204),R.NAMES[region] if trip else desk.t("Local flight"),205,16,Paper.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
 var stats:=["Jumps","Jump fuel","In tank"]
 var values:=[str(trip.size()),str(cost),str(int(a.fuel))]
 if not trip:
  stats[0]="Distance";values[0]=R.range_text(desk.ship.flight.location.distance_to(a.position_of(selected)))
 for i in 3:
  var x:=425+i*141
  Paper.print_at(self,Vector2(x,241),desk.t(stats[i]),132,16,Paper.MUTED)
  Paper.print_at(self,Vector2(x,271),values[i],132,22,Paper.ROSE if i==2 and cost>a.fuel else Paper.DARK)
