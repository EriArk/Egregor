# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Two live flights with a planned fuel stop. Use the actual autopilot,
## interlocks, port, docking, saved systems and wallet. No teleports.
const Plan=preload("res://scripts/passage_plan.gd")
var ship
var f
var a
var chart
var split:int
var wallet
var elapsed:=0.

func trace(label:String):
 print("%s  t=%.1f  %s  (%s)  fuel=%.2f  credits=%d  plan=%s  phase=%s"%[
  label,elapsed,a.SECTORS[a.sector],str(f.location-a.ORIGINS[a.sector]),a.fuel,wallet.total(),
  str(a.itinerary.pending),f.autopilot.phase])

func helm():
 if not ship.walker.seated:
  ship._open_quick();ship._visit("pilot")
 if ship.dock.visible:ship.dock.choose("back")
 ship.instruments.clear()
 check(ship.walker.seated,"Pilot in seat")
 a.raid.grace=3600.

func reload_home():
 ship._load_profile("test");ship._pause(false);ship.training.dismiss_intro()
 ship.set_physics_process(false)
 helm()

func advance(count:int):
 for i in count:
  f.tick(.05,Vector2.ZERO,0.,0.,Vector2.ZERO,false)
  elapsed+=.05

func travel(id:int,leg:int):
 helm()
 trace("DEPART")
 var previous:int=a.sector
 var handover:=false
 var sequence:=[]
 f.interact()
 advance(44)
 check(f.mode==f.Mode.FLYING and f.autopilot.resume(f),"Engage only after launch")
 check(f.autopilot.destination==id,"Correct next contact "+str(id))
 if not f.autopilot.active():trace("REFUSED "+a.reply);return
 var first_charge:bool=leg==1
 var left:=false
 for i in 5800:
  var paid:bool=a.transit>0.
  if first_charge and a.charge>0.:
   f.autopilot.manual(f)
   check(a.fuel==60. and a.charge==0. and a.itinerary.goal()==split,"Cancel charge without losing plan or fuel")
   check(f.autopilot.resume(f),"Resume after manual intervention")
   first_charge=false
  if leg==2 and not left and a.transit==0. and a.charge==0. and a.route<0 and a.cruise:
   left=true
   check(ship._leave_pilot(true),"Leave the seat in local cruise")
   var start:Vector3=f.location
   for j in 60:ship._physics_process(.05);elapsed+=.05
   check(not ship.walker.seated and f.location.distance_to(start)>100. and f.autopilot.active(),"Keep flying while walking on deck")
   trace("AWAY")
   helm()
  advance(1)
  if previous!=a.sector:
   previous=a.sector;sequence.append(previous);trace("TRANSIT")
  if not f.autopilot.active():break
  if a.transit>0 or paid:
   if not handover and leg==1 and a.route==1:
    handover=true
    check(ship.store.save(ship.rows),"Commit the paid jump with the rest of the systems")
   await process_frame
  elif i%100==99:await process_frame
 trace("HOLD "+str(a.reply))
 check(sequence==([1,2] if leg==1 else [3]),"Transit only, no hidden docking or bypasses")
 check(f.in_approach(a.CATALOG[id].site) and a.itinerary.next()==id,"Above the pad is not a completed stop")
 if leg==2:check(left,"Pilot was free to leave")
 if not f.in_approach(a.CATALOG[id].site):return
 var automated:bool=a.itinerary.wants_landing(id)
 if automated:
  check(f.mode==f.Mode.LANDING and a.permit==id and f.landing.method=="auto","Opt-in uses the real radio and landing")
  if leg==1:
   advance(5)
   f.interact()
   check(f.mode==f.Mode.FLYING and a.itinerary.next()==id,"Cancel a planned automatic landing")
   check(f.request_landing("auto"),"Continue using the same clearance")
 elif a.CATALOG[id].kind=="station":
  check(a.permit<0 and not f.request_landing("auto"),"No automatic permission")
  f.interact()
  check(a.permit==id,"Radio permission")
  check(f.request_landing("auto"),"Explicit first landing")
  advance(5)
  f.interact()
  check(f.mode==f.Mode.FLYING and a.itinerary.next()==id,"Cancel landing without losing the stop")
 if not automated:check(f.request_landing("auto"),"Start selected landing")
 for j in 1100:
  if f.mode!=f.Mode.LANDING:break
  ship._physics_process(.05);elapsed+=.05
 trace("BERTH "+str(a.reply))
 check(f.mode==f.Mode.BERTH and f.berth==a.CATALOG[id].site and ship.store.berth==f.berth,"Physical touchdown before next leg")

func run()->void:
 ship=await staged_ship()
 if not ship:return
 f=ship.flight;a=f.avionics;chart=ship.instruments.chart;wallet=ship.computer.wallet
 split=Plan.R.PORT_CONTACT.filter(func(id):return Plan.R.CONTACTS[id].name=="Split Choir")[0]
 ship.training.dismiss_intro()
 a.fuel=60.;a.world.pay_local(0,20)
 helm()
 check(not a.world.devices.online(),"Unfitted cargo")
 var ordered:Array=Plan.rows_for([11,split])
 ordered[0].land=OS.get_environment("AUTO_STOPS")=="1"
 check(a.itinerary.select_route(f,[11,split],ordered)=="","Accept a stop, not a ticket")
 await travel(11,1)
 if not failures.is_empty():finish();return
 check(a.itinerary.pending==[split] and a.arrival_target==split and wallet.total()==20,"Next leg plotted; landing did not buy anything")
 var tank:float=a.fuel
 reload_home()
 check(is_equal_approx(a.fuel,tank) and a.itinerary.pending==[split] and a.arrival_target==split,"Reopen at the real stop")
 trace("RELOAD")
 var due:=Plan.Wallet.fuel_price(a.fuel,Plan.leg(f,-1,split).need)
 ship.instruments.open("Chart")
 chart.act(chart.controls().find("Resume trip"))
 var card=chart.ticket
 check(card.active and card.bill(chart).get("cost")==due,"Actual arrival amount in the quote")
 var readback:float=a.fuel
 card.act(chart,"fuel");card.back(chart)
 check(wallet.total()==20 and a.fuel==readback,"Cancel top-up safely")
 card.act(chart,"fuel");card.act(chart,"fuel")
 check(wallet.total()==20-due and a.fuel==readback+due*4,"Pay actual rounded top-up only")
 trace("PAID")
 card.act(chart,"plot")
 reload_home()
 check(wallet.total()==20-due and a.itinerary.pending==[split] and a.world.record.maintenance.size()==1,"No duplicate after restart")
 await travel(split,2)
 check(not a.itinerary.active() and a.fuel>=1. and wallet.total()==20-due,"Arrival with reserve and cleared trip")
 print("PASSAGE STOP: ","PASS" if failures.is_empty() else str(failures))
 finish()
