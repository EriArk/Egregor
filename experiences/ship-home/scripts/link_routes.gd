# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Pocket chart. Only berths already visible to the ship's chart can become
## destinations. The message contains a name, never an executable command.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const R=preload("egregore_regions.gd")
const MINT=Deck.AQUA
const GOLD=Deck.GOLD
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

func setup(owner_desk):
 desk=owner_desk
 position=Vector2(62,101);size=Vector2(858,346);hide()
 desk._button(entry,desk.face,414,46,125,"Routes","chart",toggle)
 for i in 3:
  var b:=Button.new();tabs.append(b)
  desk._button(b,self,i*130,0,123,["Nearby","Ports","Shared"][i],["pin","station","chat"][i],filter.bind(i))
 desk._pos(scroll,self,0,51,384,293)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true;scroll.add_child(list)
 list.size_flags_horizontal=SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",4)
 desk._button(plot,self,417,300,438,"Plot route","course",commit)
 Deck.button(plot,"chart",GOLD)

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
 selected=id if id>=0 else current
 filter(2 if id in shared else (1 if current in R.BERTH_CONTACT and R.CONTACTS[current].sector!=a.sector else 0),selected)

func dismiss():
 hide();Deck.selection(entry,false);desk.face.routes=false
 selected=-1;pinned=-1;shared.clear();desk._empty(list)
 desk.face.queue_redraw()

func back():
 var prior=previous
 dismiss();desk._update()
 if is_instance_valid(prior) and prior.is_visible_in_tree() and prior.focus_mode!=FOCUS_NONE:prior.grab_focus()
 else:entry.grab_focus()

func sync():
 if not visible:return
 desk.face.routes=true;desk.face.empty_text="";desk.face.queue_redraw()
 Deck.selection(entry,true)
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
    tabs[2].grab_focus()
    desk.info.text="That stop was removed from the chat. Review a new stop first."
    return
 tentative()

func filter(i:int,wanted:=-1):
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
 for j in tabs.size():Deck.selection(tabs[j],i==j,MINT)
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
  Deck.button(b,Deck.Icons.contact(row.kind),R.TINTS[row.sector],10)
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
  tabs[i].grab_focus();plot.disabled=true;plot.text="No destination"
  desk.info.text="Share a stop in a chat to meet there." if i==2 else "No known ports in this area."
 queue_redraw()

func distance_label(b:Button,id:int):
 var a=desk.ship.flight.avionics
 var region:int=R.CONTACTS[id].sector
 var hops:=R.passage(a.sector,region).size()
 var label:=str(hops)+(" jump" if hops==1 else " jumps")
 if region==a.sector:label=R.range_text(desk.ship.flight.location.distance_to(a.position_of(id)))
 b.draw_string(ThemeDB.fallback_font,Vector2(b.size.x-97,32),label,HORIZONTAL_ALIGNMENT_RIGHT,85,15,Deck.MUTED)

func review(id:int):
 choose(id)
 if not plot.disabled:plot.grab_focus()

func choose(id:int):
 selected=id
 for b in list.get_children():
  var current:bool=b.get_meta("berth")==id
  Deck.selection(b,current,MINT)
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
 plot.text="Course set" if pinned==selected else "Plot route"
 if locked:desk.info.text="Plot a course from your own ship." if desk.ship.crew.bridge.guest else "Wait until the current manoeuvre ends."
 elif pinned==selected:desk.info.text="Course set   ·   "+R.CONTACTS[selected].name+"   /   Engage autopilot at the helm."
 elif a.fuel<hops*a.JUMP_COST:desk.info.text="Route needs a fuel stop. Check fuel before departure."
 else:desk.info.text="Plotting sends the destination to your helm. You stay in control."

func commit():
 if selected<0 or plot.disabled or (category==2 and selected not in shared):return
 if desk._navigate(selected):
  pinned=selected;tentative()
  for b in list.get_children():
   if b.get_meta("berth")==selected:b.grab_focus();break
  queue_redraw()

func label(at:Vector2,value:String,width:int,px:int,color:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 draw_string(ThemeDB.fallback_font,at,value,align,width,px,color)

func _draw():
 if not visible:return
 if selected<0:
  Deck.Icons.draw(self,"pin",Vector2(631,135),57,MINT)
  label(Vector2(416,204),"No shared stops in this chat" if category==2 else "No known stops",439,21,Deck.INK,HORIZONTAL_ALIGNMENT_CENTER)
  return
 var a=desk.ship.flight.avionics
 var dest:Dictionary=R.CONTACTS[selected]
 var region:int=dest.sector
 var trip:=R.passage(a.sector,region)
 var tint:Color=R.TINTS[region]
 var cost:=int(trip.size()*a.JUMP_COST)
 draw_style_box(Deck.frame(Color("0a1d2a"),Deck.LINE,0,0,17),Rect2(405,0,452,289))
 Deck.Icons.draw(self,Deck.Icons.contact(dest.kind),Vector2(445,35),34,tint)
 label(Vector2(476,30),dest.name,364,23,Deck.INK)
 label(Vector2(476,53),R.NAMES[region]+"    ·    "+dest.kind.capitalize(),363,16,tint)
 for i in 27:
  for j in 7:draw_circle(Vector2(425+i*16,79+j*16),1,Color("37515b"))
 var route:Array=[a.sector]+trip
 if route.size()==1:route.append(region)
 var points:=PackedVector2Array()
 for i in route.size():
  var level:float=R.CENTRES[route[i]].z-R.CENTRES[a.sector].z
  var p:=Vector2(453+349.*i/(route.size()-1),125-clampf(level*.8,-32,32))
  points.append(p)
  if i:
   var prev:Vector2=points[i-1]
   draw_line(prev,p,Color(tint,.17),10,true)
   draw_line(prev,p,tint,2.2,true)
   var c:=prev.lerp(p,.5)
   var f:=prev.direction_to(p)
   draw_colored_polygon(PackedVector2Array([c+f*7,c-f*5+f.orthogonal()*5,c-f*5-f.orthogonal()*5]),GOLD)
 for i in points.size():
  var p:=points[i]
  var end:=i==points.size()-1
  var ink:Color=GOLD if i==0 else R.TINTS[route[i]]
  var r:=19 if i==0 or end else 8
  draw_circle(p,r+6,Color(ink,.13),true,-1,true)
  draw_circle(p,r,Deck.BG,true,-1,true);draw_arc(p,r,0,TAU,36,ink,2,true)
  if i==0 or end:Deck.Icons.draw(self,"ship" if not i else "pin",p,23,ink)
  else:
   draw_circle(p,4,ink)
   if points.size()<=4:
    var tag:=Vector2(clampf(p.x-59,416,727),p.y+29 if p.y<=125 else p.y-19)
    label(tag,R.NAMES[route[i]],118,14,ink,HORIZONTAL_ALIGNMENT_CENTER)
 label(Vector2(423,204),R.NAMES[a.sector],197,16,Deck.MUTED)
 label(Vector2(627,204),R.NAMES[region] if trip else "Local flight",209,16,tint,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_line(Vector2(425,219),Vector2(837,219),Deck.LINE)
 var stats:=["Jumps","Jump fuel","In tank"]
 var values:=[str(trip.size()),str(cost),str(int(a.fuel))]
 if not trip:stats[0]="Distance";values[0]=R.range_text(desk.ship.flight.location.distance_to(a.position_of(selected)))
 for i in 3:
  var x:=425+i*141
  label(Vector2(x,242),stats[i],130,15,Deck.MUTED)
  label(Vector2(x,273),values[i],130,22,Deck.ROSE if i==2 and cost>a.fuel else Deck.INK)
