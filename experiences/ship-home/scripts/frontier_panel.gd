# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## A small horizon plaque and a single directional cue share the visor.
## No target replaces the journal pin or a network waypoint.
const Log=preload("frontier_log.gd")
const Receipt=preload("fares/receipt.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Sheet=preload("fares/choice_sheet.gd")
# The landing finder, crane, gauges and inspection plates still own their
# instrument colours. Do not recolour their shared brushes from the menu.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const BASE:=Vector2(1280,720)
const IVORY:=Color("fff6dc")
const ICE:=Color("8aefd8")
const GOLD:=Color("ffd28b")
const NIGHT:=Color("0c2333ee")
var visit
var slab:=Deck.frame(NIGHT,Color("44616b"),0,0,12,1)
var slot:=Deck.frame(Color("1e3d4b"),Color("3a5362"),0,0,9,1)
var picked:=Deck.frame(Color("ffd28b"),Color("fff0d3"),0,0,9,2)
var sheet:=Sheet.new()
var hover:=-1
var _hover_cursor:=-1
var _press_menu:Array=[]
var _press_item:Array=[]
var _press_box:=Rect2()
var _press_profile:=""
var _press_confirm:=false
var _press_cursor:=-1
var _preview_only:=false
var held:=-1
var pointer_id:=-1
var pointer_device:=0
var prop_press:=false
var font:Font

# The radio and the dock share one workbench. Only the active overlay
# receives the press and release, including a pad-driven pointer.
const Bench=preload("port_pay/workbench.gd")
var radio:Bench

func working()->bool:return radio!=null and radio.visible

func _fit_radio()->void:
 radio.scale=Vector2.ONE*factor()
 radio.position=offset()

func _radio_closed(note:String)->void:
 visit.close_menu()
 if note!="":visit.notify(note)

func call_loader(order:Dictionary)->void:
 if not radio:
  radio=Bench.new()
  add_child(radio);radio.setup(visit.ship.computer)
  radio.size=BASE;_fit_radio()
  resized.connect(_fit_radio)
  radio.radio_closed.connect(_radio_closed)
 reset()
 if radio.begin(order,true):
  visit.conversation.dismiss()
 else:
  _radio_closed(Bench.Job.t("The work order changed. Check the board again."))

func _notification(what:int)->void:
 if not visit or not visit.active:return
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED,NOTIFICATION_RESIZED] or (what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
  visit.abort_contacts()

func reset()->void:
 held=-1;pointer_id=-1;prop_press=false;hover=-1
 _preview_only=false
 _press_menu=[];_press_item=[];_press_profile="";_press_box=Rect2();_press_cursor=-1
 if not visit or visit.menu.is_empty():sheet.clear()
 queue_redraw()

func factor()->float:return minf(size.x/BASE.x,size.y/BASE.y)
func offset()->Vector2:return (size-factor()*BASE)*.5

# Public input gate for the menu pad. Never claim the right stick while
# walking, choosing a landing site, playing a film or operating a machine.
func menu_visible()->bool:
 if not visit or not visit.active or visit.menu.is_empty() or not is_visible_in_tree():return false
 if not visit.ship or visit.ship.paused or visit.ship.suspended_for_focus:return false
 if visit.film or visit.ride or visit.garden.touring or visit.under.lens or visit.commission.busy():return false
 return not (visit.waterfront.busy() or visit.descent.aiming or visit.recording.watching)

# Shared boundary for conversation.paint(), its pointer and the reply list.
# A quoted confirmation keeps the agreed terms, even when Back is focused.
func dialogue_visible()->bool:
 return visit.conversation.active() and not visit.guild.goods and Receipt.focused(visit).is_empty()

func arrange()->void:
 if _hover_cursor!=visit.cursor:hover=-1
 var counter:bool=visit.contact in ["desk","exchange","town"] and not visit.conversation.active()
 if not counter and not visit.menu.is_empty():
  counter=not Receipt.focused(visit).is_empty() or not Receipt.passage(visit).is_empty()
 var speaking:=dialogue_visible()
 visit.conversation.reviewing=speaking and visit.confirm and visit.menu.size()==2
 sheet.arrange(visit.menu,visit.cursor,speaking,visit.confirm,visit.guild.goods,counter)

func reply_count()->int:
 if visit.menu.size()==1 and visit.menu[0][0]=="close":return 0
 return visit.menu.size()

func _bubble()->Rect2:
 var talk=visit.conversation
 var n:=reply_count() if talk.last() else 0
 return talk.frame(n,n>0)

func header()->float:
 arrange()
 if dialogue_visible():return _bubble().position.y
 return sheet.bounds.position.y

func _area(i:int)->Rect2:
 if dialogue_visible():
  if not visit.conversation.ready(reply_count()):return Rect2()
  return visit.conversation.answer(i,reply_count(),visit.cursor)
 return sheet.area(i)

func area(i:int)->Rect2:
 arrange()
 return _area(i)

func _same_press(row:int,prop:bool)->bool:
 if held!=row or prop_press!=prop or not is_same(_press_menu,visit.menu):return false
 if _press_profile!=visit.ship.profile or _press_confirm!=visit.confirm or _press_cursor!=visit.cursor:return false
 if row<0:return true
 return row<visit.menu.size() and is_same(_press_item,visit.menu[row]) and _press_box==_area(row)

func _focus(row:int)->void:
 # Hover is visible on the positive button, but it cannot arm Enter / pad.
 # The user's deliberate directional selection still belongs to the visit.
 hover=row
 if row>=0 and not visit.confirm:visit.cursor=row
 _hover_cursor=visit.cursor
 queue_redraw()

func _scroll(direction:int)->void:
 if dialogue_visible():
  var talk=visit.conversation
  if not talk.ready(reply_count()):return
  var next:int=talk.set_start(visit.cursor)+direction*talk.PER_SET
  if next>=0 and next<reply_count():
   visit.cursor=next;hover=-1;queue_redraw()
  return
 if sheet.limit()<=0:return
 if (direction<0 and sheet.first==0) or (direction>0 and sheet.first==sheet.limit()):return
 hover=-1
 visit.cursor=sheet.scroll(direction)
 queue_redraw()

func pointer(event:InputEvent)->void:
 var finger:=event is InputEventScreenTouch or event is InputEventScreenDrag
 var mouse:=event is InputEventMouseButton or event is InputEventMouseMotion
 if not finger and not mouse:return
 if event.device==InputEvent.DEVICE_ID_EMULATION or (finger and event.index<0):return
 if not menu_visible():
  reset();return
 var k:=factor()
 if k<=0. or not event.position.is_finite():
  reset();return
 var id:int=event.index if finger else -2
 if pointer_id!=-1 and (pointer_id!=id or pointer_device!=event.device):return
 arrange()
 var value:=Vector2(event.position-offset())/k
 var speaking:=dialogue_visible()
 if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
  if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and visit.get("ward") and visit.ward.back(visit):
   reset();return
  if speaking and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
   reset()
   if not visit.tidal.cancel(visit):visit.close_menu()
   return
  if event.pressed and held==-1 and (_bubble() if speaking else sheet.bounds).has_point(value):
   if event.button_index==MOUSE_BUTTON_WHEEL_UP:_scroll(-1)
   elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:_scroll(1)
  return
 var row:=-1 if speaking else sheet.hit(value)
 var talk=visit.conversation
 if speaking:
  var n:=reply_count()
  row=talk.hit(value,n,visit.cursor,n>0)
  if row==-1 and talk.ready(n):
   if talk.edge(false,n,visit.cursor).has_point(value):row=Sheet.UP
   elif talk.edge(true,n,visit.cursor).has_point(value):row=Sheet.DOWN
  if row==-1 and finger and not _bubble().has_point(value) and not talk.prompt_margin(value,n,n>0):row=talk.BACK
 elif row==-1 and visit.hydro:row=visit.hydro.button(visit,value)
 # A projected control and its menu row invoke the same action. A press
 # on one and release on the other must still count as a cancelled drag.
 var prop:=false
 if not speaking and row==-1 and visit.supper and visit.supper.inside():
  row=visit.supper.Speech.button(visit,visit.supper,self,value)
  prop=row>=0
 if not speaking and row==-1 and visit.harbour and visit.harbour.inside():
  row=visit.harbour.Desk.Plate.button(visit,visit.harbour,value)
  prop=row>=0
 if event is InputEventScreenDrag or event is InputEventMouseMotion:
  if pointer_id==id:
   if not _same_press(row,prop):reset()
  elif mouse:_focus(row)
  return
 if event.pressed:
  if held!=-1 or row==-1 or event.canceled:return
  if (speaking and row>=0 or visit.confirm and row>0) and (event.double_tap if finger else event.double_click):return
  # A touch on a different job first shows its cargo and destination.
  _preview_only=row>=0 and row!=visit.cursor and not visit.confirm and visit.menu[row][0]=="consign"
  _focus(row)
  pointer_id=id;pointer_device=event.device;held=row;prop_press=prop
  _press_menu=visit.menu;_press_profile=visit.ship.profile;_press_confirm=visit.confirm;_press_cursor=visit.cursor
  if row>=0:
   _press_item=visit.menu[row];_press_box=_area(row)
 elif pointer_id==id:
  var valid:bool=not _preview_only and not event.canceled and _same_press(row,prop)
  reset()
  if not valid:return
  if row==Sheet.UP or row==Sheet.DOWN:_scroll(-1 if row==Sheet.UP else 1)
  elif row==talk.TAP:
   if not talk.consume(visit.ship.preferences.values) and visit.menu.size()==1 and visit.menu[0][0]=="close":
    visit.close_menu()
  elif row==talk.BACK:
   if not visit.tidal.cancel(visit):visit.close_menu()
  elif row>=0:
   if dialogue_visible() and talk.consume(visit.ship.preferences.values):return
   visit.choose(row)
  elif row<talk.TAP and visit.hydro:visit.hydro.point(visit,row)

func label(s:String,where:Vector2,px:int,ink:Color,width:=350.,center:=false,shadow:=false):
 while px>13 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
 var align:=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
 if center:where.x-=width*.5
 if shadow:draw_string_outline(font,where,s,align,width,px,6,NIGHT)
 draw_string(font,where,s,align,width,px,ink)

func _draw():
 if working():return
 if not visit or not visit.active or visit.film or visit.garden.touring or visit.under.lens or visit.commission.busy() or size.x<1 or size.y<1:return
 font=Log.L.font_for(Log.L.current())
 var k:=factor()
 draw_set_transform(offset(),0,Vector2.ONE*k)
 if visit.waterfront.busy():visit.waterfront.paint(visit,self);return
 if visit.descent.aiming:visit.Finder.draw(self);return
 if visit.recording.watching:visit.Observation.draw(self);return
 if visit.ride:
  ticket()
  return
 var book=visit.ship.store.frontier
 var island:bool=visit.entry.kind=="island"
 var where:=Log.t("Outlying station")
 if visit.entry.kind=="station":where=visit.Lines.name_of(visit.entry)
 if island:where=Log.t(visit.shore.climate.recipe.name)
 elif visit.shore.relic:where=visit.shore.relic.title()
 var id:int=visit.id
 var text:=Log.t("Approach")
 if visit.descent.rising:text=visit.Descent.t("Back to the harbour" if visit.descent.returning else "Takeoff")
 if visit.visiting:
  if visit.contact==visit.tidal.SPOT:text=visit.tidal.t("Tide pool")
  elif visit.harbour.inside():text=visit.harbour.t("Shipyard")
  elif visit.guild.inside():
   text=visit.guild.t("Trades hall")
   where=visit.guild.label(visit.goal())
  elif visit.supper.inside():text=visit.supper.label(visit.supper.goal(visit))
  elif visit.hydro.inside():
   text=visit.hydro.caption()
   where=visit.hydro.L.title(visit.hydro.network)
  elif visit.waterfront.on_deck():text=visit.waterfront.t("Floating market")
  elif visit.under.room:
   text=visit.under.t("Water and stone")
   where=visit.under.t("Underground spring")
  elif visit.garden.room:text=visit.garden.t("Departure garden")
  elif visit.shop:
   text=visit.Shops.t("Workshop")
   where=visit.shop.worker_name
  elif island:text=book.status(id) if not visit.entry.has("district") else Log.t("Trade post")
  elif visit.shore.relic:text=visit.shore.relic.status()
  else:text=Log.t("Freight exchange" if visit.room else "Flight office")
 # The open page owns its address, feedback and confirmation. World labels
 # and transient notices must never hide a face or a confirmation button.
 if not visit.menu.is_empty():
  if menu_visible():options(book,where)
  return
 if not visit.visiting:
  # Keep the technical approach display and landing buttons together.
  draw_style_box(slab,Rect2(25,22,341,77))
  draw_rect(Rect2(26,37,4,45),ICE)
  label(Log.address(id)+"    /    "+text,Vector2(44,51),19,ICE,309.)
  label(where,Vector2(44,81),25,IVORY,309.)
  visit.Finder.draw(self)
 else:
  var box:=Rect2(25.,20.,398.,82.)
  Paper.card(self,box)
  Paper.pill(self,Rect2(38.,36.,50.,50.),Paper.SOFT)
  Paper.Icons.draw(self,Paper.Icons.contact(visit.entry.kind),Vector2(63.,61.),30.,Paper.HEAD)
  Paper.print_at(self,Vector2(101.,53.),Log.address(id)+"   ·   "+text,302.,18,Paper.HEAD)
  Paper.print_at(self,Vector2(101.,84.),where,302.,24,Paper.DARK)
  bearing()
  visit.touch.paint(self)
 if visit.decay>0. and visit.message!=visit.action_for(visit.nearby()):
  if visit.visiting:
   var width:=clampf(Paper.face().get_string_size(visit.message,0,-1,20).x+54.,220.,850.)
   var note:=Rect2(640.-width*.5,114.,width,54.)
   Paper.card(self,note,Paper.CREAM,22)
   Sheet.words(self,note.grow_individual(-18.,-1.,-18.,-1.),visit.message,20,Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
  else:
   var width:=minf(850.,maxf(220.,font.get_string_size(visit.message,0,-1,20).x+46.))
   draw_style_box(slab,Rect2(640-width*.5,117,width,48))
   label(visit.message,Vector2(640,148),20,GOLD,width-34.,true)
 if visit.lift_time>0.:
  var extra:=offset()/factor()
  var gap:=(BASE.x*.5+extra.x)*(1.-smoothstep(0.,.38,visit.lift_time))
  for side:float in [-1.,1.]:
   var x:=640.+gap*side
   draw_rect(Rect2(Vector2(x if side>0. else -extra.x,-extra.y),Vector2(640.+extra.x-gap,720.+2.*extra.y)),Color("142a38"))
   draw_rect(Rect2(x-2.,-extra.y,4.,720.+extra.y*2.),ICE)

func ticket():
 var trip=visit.ship.flight.expedition
 var slot:int=visit.stop
 var end:=Log.site(trip.region,slot)
 var mix:=clampf(visit.ride.elapsed/visit.ride.duration,0.,1.)
 var ticket_line:=Log.Passengers.caption(visit.ship.store.frontier,end) if visit.ride.guest==end else Log.t("Orbital tram")
 Paper.card(self,Rect2(25.,22.,397.,126.))
 Paper.Icons.draw(self,"ticket",Vector2(58.,52.),26.,Paper.HEAD)
 Paper.print_at(self,Vector2(82.,58.),ticket_line,318.,19,Paper.HEAD)
 Paper.print_at(self,Vector2(46.,90.),visit.Lines.name_of(trip.plan.echoes[slot]),350.,24,Paper.DARK)
 Paper.print_at(self,Vector2(46.,126.),Log.address(visit.id),106.,18,Paper.DARK)
 Paper.print_at(self,Vector2(291.,126.),Log.address(end),108.,18,Paper.HEAD, HORIZONTAL_ALIGNMENT_RIGHT)
 var from:=Vector2(160.,120.)
 var to:=Vector2(284.,120.)
 var at:=from.lerp(to,mix)
 draw_line(from,to,Paper.RULE,4.,true)
 draw_line(from,at,Paper.SEA,4.,true)
 draw_circle(from,6.,Paper.SEA)
 draw_circle(to,6.,Paper.HONEY)
 draw_circle(at,9.,Paper.HEAD)
 draw_circle(at,5.,Paper.CREAM)

func show_bearing(target:String,dist:float)->bool:
 # A turn within two metres of the lift is still the first leg of a
 # longer walk. Only dismiss it once the actual destination is usable.
 if visit.nearby()==target:return false
 if visit.harbour.inside() or visit.supper.inside() or visit.guild.inside() or visit.hydro.inside() or visit.waterfront.on_deck() or visit.garden.room or visit.under.room:return dist>.04
 if not visit.shop and visit.shore.away and visit.descent.path.ready():return dist>.04
 return dist>=.68 and (visit.guide!="" or dist>=Traits.trail_range(Traits.current(visit.ship),target,2.15))

func trail_sign(camera:Camera3D,xy:Vector2,text:String,bend:int,back:bool,edge:float)->void:
 # Draw at the next turn, even if it is only a metre from the lift.
 # Keep the small plaque above the pilot on the shoulder camera.
 var width:=clampf(ceilf(Paper.face().get_string_size(text,0,-1,19).x)+58.,142.,348.)
 var center:=xy
 if edge!=0.:
  center=Vector2(640.+edge*(580.-width*.5),337.)
 else:
  var eye:Vector3=visit.ship.walker.global_position+Vector3.UP*1.61
  if not camera.is_position_behind(eye):
   var head:Vector2=(camera.unproject_position(eye)-offset())/factor()
   if absf(head.x-xy.x)<width*.5+57.:center.y=minf(xy.y,head.y-50.)
  center.x=clampf(center.x,18.+width*.5,1262.-width*.5)
  center.y=clampf(center.y-27.,200. if visit.decay>0. else 145.,520.)
 center=center.round()
 var box:=Rect2(center-Vector2(width*.5,22.),Vector2(width,44.))
 var ink:=Paper.DARK if back or edge!=0. else Paper.HEAD
 Paper.card(self,box,Paper.CREAM,20)
 Paper.pill(self,Rect2(box.position+Vector2(6.,6.),Vector2(32.,32.)),Paper.SUN if back or edge!=0. else Paper.SOFT)
 Sheet.words(self,box.grow_individual(-43.,-1.,-12.,-1.),text,19,Paper.DARK,900,HORIZONTAL_ALIGNMENT_CENTER)
 if edge!=0.:
  var tip:=Vector2(640.+edge*605.,center.y)
  draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-16.*edge,-10.),tip+Vector2(-16.*edge,10.)]),Paper.SUN)
 else:
  var tip:=Vector2(center.x,box.end.y+7.)
  draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-7.,-8.),tip+Vector2(7.,-8.)]),Paper.CREAM)
 # Folded route arrow, mirrored at a left turn. Offscreen signs always
 # point toward the first leg, never toward a subsequent change of course.
 var a:=box.position+Vector2(22,22)
 var side:=int(edge) if edge!=0. else bend
 var d:=Vector2.UP if side==0 else Vector2(side,0.)
 var end:=a+d*9.
 if side!=0.:
  end.y-=3.
  draw_polyline(PackedVector2Array([a+Vector2(-5*side,8),a+Vector2(-5*side,-3),end]),ink,2.5,true)
 else:draw_line(a+Vector2.DOWN*8.,end,ink,2.5,true)
 draw_polyline(PackedVector2Array([end-d*6.+d.orthogonal()*6.,end,end-d*6.-d.orthogonal()*6.]),ink,2.5,true)

func bearing():
 var target:String=visit.goal()
 var at:Vector3=visit.local()
 var shore=visit.shore
 var dest:Vector3=visit.location(target)
 var dist:=at.distance_to(dest)
 if not show_bearing(target,dist):return
 if visit.entry.kind=="relic" and not target.begins_with("water_"):dist=maxf(dist,shore.relic.remaining)
 var title:String=visit.action_for(target)
 if visit.guide=="ward_walk" and visit.ward.walk and not visit.ward.walk.done() and target in ["desk","town"]:
  title=visit.ward.resident(visit.id)+" · %d/2"%visit.ward.walk.passed
 var walk=visit.descent.path
 var remote:bool=shore.away and not visit.supper.inside() and not visit.guild.inside() and not visit.shop and not visit.under.room and not visit.waterfront.on_deck()
 if target in [visit.tidal.SPOT,visit.tidal.HOME]:dist=visit.tidal.metres(visit,target)
 elif target.begins_with("water_") or target.begins_with("sky_") or visit.supper.inside() or visit.guild.inside():pass
 elif remote and walk.ready():
  dist=walk.metres
  if walk.rejoin:title=visit.Descent.t("Rejoin trail")
 elif remote and dist>15.:
  title=visit.Descent.t("%s  ·  Direct")%title
 elif target==visit.supper.PORCH or (target=="ship" and visit.supper.walking_back(visit)):
  dist=visit.supper.distance(visit,at,dest,target==visit.supper.PORCH)
 elif visit.garden.room:
  var garden=visit.garden.room
  var finish:Vector3=garden.gate if target=="lift" else garden.approach
  dist+=dest.distance_to(garden.position+finish)
 elif visit.under.room:dist=visit.under.remaining(target,at,dest)
 elif visit.under.on_bank(visit,target,at):dist=visit.under.apron.metres
 elif target=="hollow":dist=visit.Lines.remaining(shore.portal,at,true,dest,shore.portal.spot)
 elif target=="watch":dist=visit.Lines.remaining(shore.overlook,at,true,dest,shore.overlook.destination)
 elif target=="workshop":
  dist=visit.Lines.remaining(shore.town,at,true,dest,shore.town.threshold.origin,false,true)
 elif not visit.waterfront.on_deck() and not visit.shop and visit.guide!="" and shore.town and not (target=="ship" and shore.away):
  var finish:Vector3=shore.gate if target=="ship" else (shore.town.desk if target=="town" else shore.desk)
  dist=visit.Lines.remaining(shore.town,at,target=="town",dest,finish,target=="ship")
 var camera:Camera3D=visit.ship.walker.camera
 var height:=(1.16 if target=="street" else .56) if visit.shop else 2.48
 if visit.harbour.inside() or visit.supper.inside() or visit.guild.inside() or visit.hydro.inside() or visit.garden.room or visit.under.room:height=1.58
 if remote and walk.ready():height=lerpf(1.38,2.48,smoothstep(1.,6.,at.distance_to(dest)))
 var book:=Traits.current(visit.ship)
 if book and book.has("chart","height_error"):
  var rise:float=dest.y-at.y
  if absf(rise)>=book.adjust("chart","height_error",height):
   title=("↑ " if rise>0. else "↓ ")+title
 var p:Vector3=shore.global_position+dest+Vector3.UP*height
 var offscreen:=camera.is_position_behind(p)
 var xy:Vector2
 var sideways:float=camera.to_local(p).x
 if not offscreen:
  xy=(camera.unproject_position(p)-offset())/factor()
  offscreen=not Rect2(123,155,1034,398).has_point(xy)
 var edge:=0.
 if offscreen:edge=1. if sideways>=0. else -1.
 if remote and walk.ready():
  trail_sign(camera,xy,title+"  ·  %d m"%maxi(1,roundi(dist)),walk.bend,walk.rejoin,edge)
  return
 if not offscreen:
  draw_circle(xy,8.,Paper.HEAD)
  draw_circle(xy,5.,Paper.CREAM,false,2.5,true)
 trail_sign(camera,xy,title+"  ·  %d m"%roundi(dist),0,false,edge)

func hint(book,where:String,index:=-1)->String:
 # Keep the contents and endpoints visible even when Back is focused
 # by default on a confirmation.
 var row:Array=visit.menu.back() if visit.confirm else visit.menu[index if index>=0 else visit.cursor]
 if row[0]=="loader_call":return row[2].body
 var launch_hint:String=Log.LaunchDesk.help(book,row)
 if launch_hint!="":return launch_hint
 if row[0].begins_with("ward_"):return visit.ward.tip(row)
 if row[0] in ["garden_request","garden_withdraw","garden_directions"]:return visit.platform.Desk.hint(visit,row)
 if row[0].begins_with("garden_"):return visit.garden.hint(visit,row)
 if row[0].begins_with("sky_"):return visit.harbour.Desk.hint(visit,visit.harbour,row)
 if row[0].begins_with("shift_"):return visit.guild.Desk.hint(visit,visit.guild,row)
 if row[0].begins_with("meal_"):return visit.supper.Speech.hint(visit,visit.supper,row)
 if row[0].begins_with("tide_"):return visit.tidal.hint(visit,row)
 if row[0].begins_with("water_"):return visit.hydro.Story.hint(visit,visit.hydro,row)
 if row[0].begins_with("quay_"):return visit.waterfront.Story.hint(visit,row)
 if row[0].begins_with("guest_"):return visit.platform.hint(visit,row)
 if row[0].begins_with("kit_") or row[0]=="workshop_trade":return visit.Shops.hint(visit,row)
 match row[0]:
  "consign","collect","unload","decline","return_case":return book.freight.details(visit,row)
  "ride","tram":return Log.t("The tram is free. Your ship comes along too.")
  "enter_lift":return Log.t("Take the lift to the exchange to barter supplies or pick up freight orders.")
  "exit_sign":return Log.t("Lift to the pad")
  "village":return Log.t("Walking to the village? I’ll show you the way to the office.")
  "quay":return Log.t("See the lights? Follow them back to the freight quay.")
  "explore":return Log.t("Return to orbit and target %s")%Log.address(Log.site(visit.ship.flight.expedition.region,row[2]))
  "survey":return Log.t("I can mark the nearest uninhabited island in your atlas.")
  "load":return Log.t("Jump to %s paid for by the expedition")%Log.address(book.order)
  "request":return Log.t("Pick any station. The crew will meet you there.")
  "charter":
   if visit.ship.flight.avionics.world.captain_credits<Log.cost(visit.id):return Log.t("Short on credits? You can escort the launch for free.")
   return Log.t("A charter takes the settlers straight to camp. No escort needed.")
  "trade":
   var good:String=Log.goods_for(visit.entry)[0]
   var count:int=visit.ship.store.drift.stock.get(good,0)
   var product:=Log.t(Log.Hold.GOODS[good][0])
   return Log.t("In the hold  ·  %d × %s")%[count,product] if count else Log.t("Bring 1 %s in the hold")%product
  "land":return Log.t("Meet the settlers")
  "connect":return Log.t("Open the freight line and we can start trading here.")
  "recover":return visit.Descent.t("Return to your landing site.") if visit.shore.away else Log.t("Go back to the pad. You’ll keep your progress.")
  "choose_site":return visit.Descent.t("Choose level ground away from the pier.")
  "guide_ship":return visit.Descent.t("Follow the marker back to your lift.")
  "return_pad":return visit.Descent.t("A short flight on this island. No fuel needed.")
  "guide_hollow","seek_exit","surface":return visit.under.t("Entrance to the cavern")
  "seek_vein":return visit.under.t("Sound the mineral vein")
  "seek_spring":return visit.under.t("Touch the spring")
  "guide_workshop":return visit.Shops.t("Entrance on the mill porch")
  "guide_watch":return visit.Observation.title(visit)+"   ·   "+visit.Observation.t("Field recordings")
  "next":return Log.t("Return to orbit and switch to the next signal.")
  "cancel":return Log.address(book.order)
 return where

# Keep the speaker at the village counter while a specific commission
# is open. The selected stop is only the title of the original hub.
func option_title()->String:
 var context:=Log.t("Landing options")
 if visit.menu[0][0].begins_with("ward_"):return visit.ward.t("Village escorts")
 if visit.contact in ["desk","town","exchange","worker","garden"]:context=visit.action_for(visit.contact)
 if visit.menu[0][0]=="ride":context=Log.t("Choose a stop")
 elif visit.contact==visit.tidal.SPOT:context=visit.tidal.t("The tide answers")
 elif visit.harbour.inside():context=visit.harbour.label(visit.contact)
 elif visit.guild.inside():context=visit.guild.label(visit.contact)
 elif visit.supper.inside():context=visit.supper.label(visit.contact)
 elif visit.hydro.inside():context=visit.hydro.label(visit.contact) if visit.contact!="" else visit.hydro.caption()
 elif visit.waterfront.on_deck():context=visit.waterfront.t("Cargo winch" if visit.contact=="winch" else "Floating market")
 elif visit.contact=="town" and visit.menu[-1 if visit.confirm else 0][0] in ["quay_join","quay_sail","quay_open","quay_decline"]:
  context=visit.waterfront.t("Floating market")
 elif visit.platform.talking>=0:context=Log.t("Village office" if visit.platform.stops.is_empty() else "Tram stop")
 return context

func _blocked(row:Array,book)->bool:
 if row.size()>2 and row[2] is Dictionary and not row[2].get("funded",true):return true
 if row[0]=="consign" and Log.Freight.needs_fuel(visit,row[2]):return true
 if row[0] in ["consign","collect","unload"]:
  return not visit.ship.flight.avionics.world.devices.online()
 if row[0]=="kit_pay":return visit.ship.flight.avionics.world.captain_credits<book.cost(row[2])
 return false

func _heading(where:String,op:String)->void:
 var top:=sheet.bounds.position.y
 var context:=option_title()
 var address:=Log.address(visit.id)
 var money:bool=visit.contact in ["desk","exchange","worker","town"]
 var x:=sheet.bounds.position.x+Sheet.INSET
 var w:=sheet.bounds.size.x-2.*Sheet.INSET
 if money:
  var wallet:int=visit.ship.flight.avionics.world.captain_credits
  var value:=Log.t("%d cr")%wallet
  var span:=clampf(Paper.face().get_string_size(value,0,-1,18).x+29.,100.,194.)
  var tag:=Rect2(x+w-span,top+13.,span,38.)
  Paper.pill(self,tag,Paper.HEAD)
  Sheet.words(self,tag.grow_individual(-8.,0.,-8.,0.),value,18,Paper.CREAM,900,HORIZONTAL_ALIGNMENT_CENTER)
  w-=span+10.
 var title:=context
 var sub:=address+"   ·   "+where if where!=context else address
 if visit.confirm:
  title=Log.t("Confirm the exchange" if op in ["trade","workshop_trade","guest_trade","quay_trade"] else "Confirm your choice")
  sub=address+"   ·   "+context
 Paper.print_at(self,Vector2(x+6.,top+28.),title,w-6.,23,Paper.HEAD)
 Paper.print_at(self,Vector2(x+6.,top+50.),sub,w-6.,17,Paper.DARK, HORIZONTAL_ALIGNMENT_LEFT,800)

func _counter(book,where:String)->void:
 var reviewing:bool=visit.confirm
 var row:Array=visit.menu[sheet.preview]
 var cancel:int=0 if reviewing else visit.menu.size()-1
 var has_back:bool=visit.menu[cancel][0]=="close"
 var op:String=row[0]
 var bill:=Receipt.focused(visit,sheet.preview)
 var order:=Receipt.passage(visit,sheet.preview)
 var key=visit.ship.prompts
 var title:=option_title()
 var address:=Log.address(visit.id)
 if where!=title:address+="   ·   "+where
 var wallet:String=Log.t("%d cr")%visit.ship.flight.avionics.world.captain_credits
 var aim:=preload("menu_pointer.gd").steering()
 # A gamepad pointer clicks its target. With normal focus the same
 # mouse hover is only a preview and must not arm a transaction.
 var focus:int=hover if aim and reviewing and hover in [0,1] else visit.cursor
 if not order.is_empty() or (not bill.is_empty() and op!="charter"):wallet=""
 Paper.spread(self,address,wallet,Log.t("Back"),focus==cancel and has_back,hover==cancel)
 var heading:=Log.t("Confirm the exchange" if op=="trade" else "Confirm your choice") if reviewing else title
 Paper.page_heading(self,Paper.CATALOGUE,"ticket" if not reviewing else "assigned",heading)
 var help:=hint(book,where,sheet.preview)
 if not bill.is_empty():
  Receipt.paint(self,book,bill,op)
  help=book.freight.counter_hint(visit,bill) if not bill.has("shares") and bill.get("funded",true) and _blocked(row,book) else ""
 elif not order.is_empty():
  Receipt.paint_pass(self,book,order,op)
  help=""
 elif op.begins_with("ward_"):
  preload("ward_council/inspector.gd").paint(self,visit,row)
 else:
  # A mixed counter keeps its list and inspector in place on all rows.
  # The illustration and action both come from this row, never the last fare.
  var area:=Paper.INSPECTOR
  var middle:=Vector2(area.get_center().x,239.)
  draw_circle(middle,67.,Paper.FERN,true,-1,true)
  Paper.Icons.draw(self,Sheet.symbol(op),middle,72.,Paper.HEAD)
  Sheet.words(self,Rect2(area.position.x,325.,area.size.x,97.),Receipt.heading(row),27,Paper.HEAD,950,HORIZONTAL_ALIGNMENT_CENTER)
  Sheet.words(self,Rect2(area.position.x,430.,area.size.x,121.),help,21,Paper.INK,800,HORIZONTAL_ALIGNMENT_CENTER)
  help=""
 if reviewing:
  _listing(row,Paper.list_area(0),false,false,false,false)
  var decision:=sheet.area(1)
  var warning:bool=op in ["cancel","return_case","decline"] or (op=="ward_apply" and row[2].cancel)
  Paper.command(self,decision,true,focus==1,hover==1,held==1,warning)
  Paper.Icons.draw(self,"next",decision.position+Vector2(30,28),24,Paper.CREAM)
  Sheet.words(self,decision.grow_individual(-55.,0.,-55.,0.),Receipt.commit_label(row),23,Paper.CREAM,950,HORIZONTAL_ALIGNMENT_CENTER)
 else:
  for i in range(sheet.first,sheet.first+sheet.capacity):
   var offer:Array=visit.menu[i]
   _listing(offer,sheet.area(i),visit.cursor==i,_blocked(offer,book),hover==i,held==i)
  sheet.paint_scroll(self,hover)
 if help!="":
  var blocked:=_blocked(row,book)
  var place:=sheet.note
  var ink:=Paper.ROSE if blocked else Paper.HEAD
  draw_style_box(Paper.frame(Paper.PEACH if blocked else Paper.FERN,Color.TRANSPARENT,0,0,21,0),place)
  Paper.Icons.draw(self,"sos" if blocked else "pin",place.position+Vector2(33.,place.size.y*.5),25.,ink)
  Sheet.words(self,place.grow_individual(-63.,-6.,-20.,-6.),help,21,ink,850)
 if reviewing:
  Paper.legend(self,Paper.decision_hints(key,focus==1,"vertical",aim))
 else:
  var pad:bool=key.legend_pad()
  var confirm:=Receipt.copy("Accept the freight") if op=="consign" and focus!=cancel and not _blocked(row,book) else Receipt.copy("Choose")
  var hints:=[[key.menu_key(true) if pad else "Enter",Log.L.t("Click","notebook") if aim else confirm,pad]]
  if sheet.limit()>0:hints.append(["R3 ↕" if aim else key.glyph("vertical"),Log.L.t("Scroll","notebook"),false])
  hints.append([key.menu_key(false) if pad else "Esc",Log.t("Back"),pad])
  Paper.legend(self,hints)

func _listing(row:Array,area:Rect2,current:bool,blocked:bool,hot:bool,pressed:bool)->void:
 var op:String=row[0]
 var text:=Receipt.heading(row)
 var sub:=Receipt.subtitle(row)
 var tone:=Paper.HEAD
 var tint:=Paper.SOFT
 if op in ["charter","cancel","decline","return_case"]:
  tone=Paper.ROSE;tint=Paper.PEACH
 elif op in ["request","load","land"]:
  tone=Color("295f7b");tint=Paper.BLUE
 var graphic:="ship" if op=="charter" else "friends" if op=="request" else "course" if op=="escort" else Sheet.symbol(op)
 if op.begins_with("ward_"):
  graphic="friends" if op=="ward_open" else "clock" if op=="ward_group" else "ticket" if op=="ward_tram" else "work"
  if op=="ward_cancel" or (op=="ward_apply" and row[2].cancel):
   tone=Paper.ROSE;tint=Paper.PEACH;graphic="clear"
 var tile:=Paper.FOG if blocked else Paper.SOFT if current else Paper.PAPER
 if pressed:tile=Paper.SELECTED
 var line:=Paper.SEA if current and not blocked else Paper.ROSE if current else Paper.HONEY if hot else Paper.LINE
 draw_style_box(Paper.frame(tile,line,0,0,22,3 if current or hot else 1),area)
 var middle:=Vector2(area.position.x+46.,area.get_center().y)
 draw_circle(middle,30.,tint,true,-1,true)
 Paper.Icons.draw(self,graphic,middle,34.,tone)
 var title:=area.grow_individual(-92.,-5.,-38.,-5.)
 if not sub.is_empty():
  var meta:=title
  meta.position.y+=39.;meta.size.y-=41.;title.size.y=43.
  Sheet.words(self,meta,sub,20,tone,850)
 Sheet.words(self,title,text,24,Paper.MUTED if blocked else Paper.INK,950)
 if blocked or current:Paper.Icons.draw(self,"sos" if blocked else "next",area.get_center()+Vector2(area.size.x*.5-26.,0.),22.,Paper.ROSE if blocked else Paper.HEAD)

const CAUTION:=["cancel","decline","return_case","kit_decline","guest_cancel","garden_withdraw","garden_decline","sky_release","quay_decline"]

func _replies(book,where:String)->void:
 var talk=visit.conversation
 var n:=reply_count()
 var ready:bool=talk.ready(n)
 var detail:=""
 var warning:=false
 if ready:
  var option:Array=visit.menu.back() if visit.confirm else visit.menu[visit.cursor]
  if option[0] not in ["close","water_back"]:
   detail=hint(book,where)
   if detail in [where,talk.note,talk.body,option[1]]:detail=""
   warning=_blocked(option,book) or option[0] in CAUTION
 talk.paint(self,not ready,hover,n if talk.last() else 0,n>0 and talk.last(),detail,warning)
 if not ready:return
 var aim:=preload("menu_pointer.gd").steering()
 var focus:int=hover if aim and hover>=0 and hover<n else visit.cursor
 for i in n:
  var r:=_area(i)
  if not r.has_area():continue
  var row:Array=visit.menu[i]
  var label:String=row[1]
  if row[0] in ["close","water_back"]:label=talk.t("Not now") if visit.confirm else talk.t("See you!")
  talk.reply(self,r,label,i==focus,i==hover,_blocked(row,book),row[0] in CAUTION,i==1)
 if talk.reviewing:talk.review_strip(self,visit.ship.prompts,focus==1,aim)
 talk.reply_edges(self,n,visit.cursor,hover==Sheet.UP,hover==Sheet.DOWN)

func options(book,where:String)->void:
 if visit.guild.goods:
  visit.guild.Desk.show_piece(visit,visit.guild,self)
  return
 arrange()
 var item:Array=visit.menu.back() if visit.confirm else visit.menu[visit.cursor]
 var op:String=item[0]
 if sheet.spread:
  _counter(book,where);return
 if dialogue_visible():
  _replies(book,where);return
 elif visit.harbour.inside():visit.harbour.Desk.Plate.paint(visit,visit.harbour,self)
 elif visit.guild.inside():visit.guild.Desk.paint(visit,visit.guild,self)
 elif visit.supper.inside():visit.supper.Speech.paint(visit,visit.supper,self)
 elif visit.hydro.inside():visit.hydro.paint(self)
 elif visit.contact==visit.tidal.SPOT:visit.tidal.paint(visit,self)
 Paper.card(self,sheet.bounds)
 _heading(where,op)
 for i in visit.menu.size():
  var r:=sheet.area(i)
  if not r.has_area():continue
  var row:Array=visit.menu[i]
  var danger:bool=row[0] in CAUTION
  Sheet.choice(self,row,r,i==visit.cursor,_blocked(row,book),danger,i==hover,i==held,visit.ship.prompts)
 sheet.paint_scroll(self,hover)
 var help:=hint(book,where)
 var blocked:=_blocked(item,book)
 var note:=sheet.note
 Paper.pill(self,note,Paper.PEACH if blocked else Paper.FERN)
 Sheet.words(self,note.grow_individual(-18.,-2.,-18.,-2.),help,19,Paper.DARK if blocked else Paper.HEAD,800,HORIZONTAL_ALIGNMENT_CENTER)
