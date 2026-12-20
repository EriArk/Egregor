# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Use an isolated user directory with no SDK endpoint. Advance the live world
## clock between stops, but board, pay and alight through the actual counter.
const Crossing=preload("res://scripts/atlas_ferry.gd")
const Journey=Crossing.Journey
const Line=Journey.Line
const ROUTE:=[0,15,19,14,19,15,0]
const EXPECTED:={"local":[700,405],"research":[980,605],"mail":[700,430]}
var failed:=false
var h
var f
var w
var pc

func check(ok:bool,what:String)->bool:
 if not ok:failed=true;push_error(what)
 return ok

func _initialize()->void:run.call_deferred()

func invitation()->void:
 var radio=preload("res://addons/avatar/comms/field_radio.gd").new()
 var now:=Time.get_ticks_msec()
 radio.update([],now)
 var link:={"online":true,"state":"linked","account":"guest","address_book":{"friend":{}},"radio":radio}
 var offer:={"sent":false,"peer":"friend","kind":"crew"}
 var directory:={"player":"pilot","subject":"guest","snapshot_at":now,"busy":"","due":now+35000,"tickets":[offer]}
 var guest:={"comms":{"link":link,"invitations":{"directory":directory}},"crew":{"group":""},"avatar_client":{"dispatch_player":"pilot"}}
 check(Crossing.crew_invited(guest),"Current incoming crew invite")
 offer.sent=true;check(not Crossing.crew_invited(guest),"Do not show outbound invitations")
 offer.sent=false;offer.kind="party";check(not Crossing.crew_invited(guest),"Party is not a ride")
 offer.kind="crew";directory.player="other";check(not Crossing.crew_invited(guest),"Pilot changed")
 directory.player="pilot";link.online=false;check(not Crossing.crew_invited(guest),"Disconnected")
 link.online=true;directory.due=now;check(not Crossing.crew_invited(guest),"No stale offer")

func publish(plan:String)->void:
 var feed=pc.captain_freight
 feed.office.receive(feed,{"player_id":feed.account_id,"project":feed.office.PROJECT,"phase":"open",
  "options":[],"active":{},"done":{},"choice":"","left":0,"winner":plan,"reason":""},"")

func confirm(plan:String)->void:
 for down in [true,false]:
  match plan:
   "local":
    var key:=InputEventKey.new()
    key.pressed=down;key.keycode=KEY_ENTER;key.physical_keycode=KEY_ENTER
    root.push_input(key,true)
   "research":
    var pad:=InputEventJoypadButton.new()
    pad.pressed=down;pad.button_index=JOY_BUTTON_B
    root.push_input(pad,true)
   "mail":
    var touch:=InputEventScreenTouch.new()
    touch.pressed=down;touch.position=root.get_final_transform()*pc.action.get_global_rect().get_center()
    Input.parse_input_event(touch);Input.flush_buffered_events()

func timetable()->void:
 for plan:String in Line.PLANS:
  var quote:=Journey.quote(0,14,0,plan)
  check(quote.stops==[0,15,19,14] and quote.fare==24,"Lantern to Glass Atoll")
  check([quote.duration,quote.waiting]==EXPECTED[plan],"Elapsed and waiting "+plan)
  check(quote.legs[1].free==1 and quote.legs[1].seats==Line.PLANS[plan].seats,"Only seat 01 left on Linden")
  for now in [0,44,45,139,140,184,185,280,344,345,1801]:
   var trip:=Journey.quote(0,14,now,plan)
   var at:int=now
   for leg in trip.legs:
    var start:=at
    var run:=Line.service(at,leg.line,plan)
    while not run.docked or run.origin!=leg.origin:
     at+=1
     run=Line.service(at,leg.line,plan)
    check(at==leg.board and run.number==leg.run and leg.arrive==run.arrive,"Earliest connection "+plan)
    check(leg.free>0 and leg.free<=leg.seats and leg.wait+leg.flight==run.arrive-start,"Seat and duration")
    at=run.arrive
   check(at==trip.arrival and at-now==trip.duration,"Actual clock at the final pier")
 for plan in ["","unknown"]:
  check(Journey.quote(0,14,123,plan).is_empty(),"No crossing when Linden is unavailable")
  check(Journey.quote(0,15,123,plan).fare==8,"Local service unaffected")
 check(Journey.quote(0,0,0,"local").is_empty() and Journey.quote(0,7,0,"local").is_empty(),"No fictitious terminals")

func atlas()->void:
 h.walker.sit()
 var helm=h.instruments
 var chart=helm.chart
 var d=chart.directory
 var a=f.avionics
 var old:=[a.target,a.fuel,a.itinerary.snapshot(),w.captain_credits]
 helm.open("Chart");chart.browse(a,1);chart.show_places(true)
 for i in d.rows.size():
  if d.rows[i].contact==14:d.select(i);break
 check(d.has_ferry(chart) and d.chosen=="p14","Shuttles available on the destination card")
 var stroke:=InputEventJoypadButton.new()
 stroke.button_index=JOY_BUTTON_LEFT_STICK;stroke.pressed=true;helm.event(stroke)
 check(d.comparing and not chart.ticket.active,"Preview on the controller")
 helm.back()
 check(chart.places and not d.comparing and d.chosen=="p14","Back keeps Glass Atoll selected")
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=chart.ui_offset()+Crossing.TIMES.get_center()*chart.ui_scale()
  event.pressed=pressed;chart.pointer(event)
 check(d.comparing,"Preview by touch")
 helm.back()
 check([a.target,a.fuel,a.itinerary.snapshot(),w.captain_credits]==old and w.passage.is_empty(),"No purchase or course change from the chart")
 helm.open("");h.walker.stand(Vector3.ZERO)

func visit(plan:String)->void:
 h._load_profile("rider-"+plan);h._pause(false)
 w=f.avionics.world
 preload("cargo_fixture.gd").fit(h)
 var fuel:float=f.avionics.fuel
 var cargo:=""
 for key:String in w.jobs:
  if w.jobs[key].source==0 and w.load_freight(key,0):cargo=key;break
 if not check(cargo!="","Private freight aboard"):return
 if plan=="local":atlas()
 h.studio.set_exit_height(f.GROUND_Y);h.step_onto_pier()
 h.ferry_menu()
 check(not pc.items.any(func(row):return row.id=="to-14"),"No closed-network sale")
 pc.close()
 w.corridor=plan;h.sync_corridor()
 h.ferry_menu("to-14")
 check(pc.action.disabled and pc.items[pc.index].fare==24,"Actual fare and empty wallet")
 pc.close()
 w.pay_local(0,24)
 h.ferry_menu("to-14")
 if plan=="local":
  w.corridor="research";pc.activate()
  check(w.passage.is_empty() and w.captain_credits==24 and pc.items[pc.index].quote.duration==980,"Changed timetable needs fresh confirmation")
  publish(plan)
  check(pc.waybill.review=="to-14" and pc.items[pc.index].quote.duration==700,"Council refresh requests review")
  pc.activate()
  check(pc.waybill.review=="" and w.passage.is_empty() and w.captain_credits==24,"Review cannot pay")
  h.store.writable=false;pc.activate()
  check(w.passage.is_empty() and w.captain_credits==24,"Disk unavailable before purchase")
  h.store.writable=true
  pc.close();h.ferry_menu("to-14");pc.activate()
  publish("research")
  check(w.corridor=="local" and w.passage.get("plan")=="local","Published change cannot alter a paid ticket")
  pc.select(1);pc.activate()
  check(w.passage.is_empty() and w.captain_credits==24,"Full refund before boarding")
  pc.close();h.ferry_menu("to-14")
 var quote:Dictionary=pc.items[pc.index].quote
 confirm(plan)
 if not check(not w.passage.is_empty() and Line.itinerary(w.passage)==ROUTE and w.captain_credits==0 and Line.escrow(w.passage)==24,"One return ticket"):return
 pc.close()
 var start_leg:=0
 for i in 6:
  var site:int=ROUTE[i]
  var line:=Line.route(w.passage)
  if i in [1,2,4,5]:
   check(is_instance_valid(h.transfer_guide) and not h.at_ferry_gate(),"Guide between real piers")
   h.ferry_menu()
   check(pc.action.disabled and pc.action.text.contains(Line.PIERS[line]),"Correct pier shown at transfer")
   pc.close()
   h.walker.global_position=h.ferry.gate_world(site)+Vector3.UP*.08
  if i==1 and plan=="mail":
   w.advance(quote.legs[i].leave-w.now,0)
   check(Line.wait_at(site,w.now,line,plan)>0,"Missed connection waits for the next crossing")
   quote=Journey.quote(site,14,w.now,plan)
   start_leg=i
   check(Line.escrow(w.passage)==20 and w.captain_credits==0,"Missed service keeps paid ticket")
  if i==3:
   quote=Journey.quote(14,0,w.now,plan)
   start_leg=i
  var leg:Dictionary=quote.legs[i-start_leg]
  h.ferry_menu()
  if w.now<leg.board:confirm(plan)
  if not check(w.now==leg.board and pc.items[pc.index].op=="board" and not pc.action.disabled,"Boarding at predicted time on "+Line.NAMES[line]):return
  confirm(plan)
  if not check(Line.travelling(w.passage) and Line.arrival(w.passage)==leg.arrive,"Correct ship and arrival"):return
  check(Line.escrow(w.passage)==20-i*4 and w.captain_credits==0,"Fare settled once")
  if i==1 and plan=="local":
   w.advance(leg.leave+1-w.now,0);h.ferry.tick(true)
   check(h.store.save(h.rows),"Save aboard Linden")
   h._load_profile("rider-"+plan);h._pause(false);w=f.avionics.world
   check(Line.travelling(w.passage) and Line.route(w.passage)==Line.LINK and w.passage.leg==leg.run and h.visit_berth()==-1,"Reopen same cabin")
  w.advance(leg.arrive-w.now,0);h.ferry.tick(true)
  h.ferry_menu()
  if i==0 and plan=="local":
   h.store.writable=false;pc.activate()
   check(Line.travelling(w.passage) and pc.visible,"Failed landing leaves ticket aboard")
   h.store.writable=true
  confirm(plan)
  print([plan,i,Line.NAMES[line],Line.PIERS[line],leg.board,leg.leave,leg.arrive,w.now,h.passage_site(),Line.escrow(w.passage)])
  if not check(h.passage_site()==ROUTE[i+1] and w.now==leg.arrive,"Arrived at scheduled pier"):return
  check(f.berth==0 and w.manifest()==cargo and f.avionics.fuel==fuel,"No private cargo or fuel moved")
  if i==1 and plan=="research":
   h._load_profile("rider-"+plan);h._pause(false);w=f.avionics.world
   check(w.passage.get("phase")=="transfer" and h.passage_site()==19,"Transfer survives reopening")
 check(w.passage.is_empty() and w.captain_credits==0 and h.visit_berth()==0 and w.valid_save(w.snapshot()),"Back at the private ship")

func run()->void:
 if OS.has_environment("TRAINEROS_SDK_ENDPOINT"):
  push_error("Use an isolated test profile.");quit(1);return
 timetable();invitation()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host();h.avatar_client.set_process(false)
 h.store.directory="user://connections-"+str(Time.get_ticks_usec())
 f=h.flight;pc=h.computer
 for plan:String in Line.PLANS:
  visit(plan)
  if failed:break
 if not failed:print("PASS: through fares, missed transfer, six piers on three schedules, reload and refund.")
 quit(1 if failed else 0)
