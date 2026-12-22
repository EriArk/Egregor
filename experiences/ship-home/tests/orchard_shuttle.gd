# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_record.gd"
## Real regional timetables, seat assignments, JSON saves and trip receipts.
const L=T.Line

func passage(plan:String):
 var w=World.new()
 w.corridor=plan
 var offered:=T.quote(w)
 check(not offered.is_empty() and offered.stops==[1,15,19,14],"A real through connection: "+plan)
 if offered.is_empty():return
 check(T.choose(w,"met",1,true),"Talk at Reed pier")
 check(T.choose(w,"later",1,true),"Choose another time")
 w=roundtrip(w)
 check(w.record.memories.has("later") and w.passengers()==0,"No reservation when postponed")
 check(w.embark_party("full","Visitors",w.seat_limit),"Cabin full")
 check(T.choose(w,"shuttle",1,false),"A through ticket without a ship")
 check(not T.choose(w,"boarded",1,true) and not T.choose(w,"arranged",1,true),"Cannot pay twice or dispatch another passenger")
 var m:Dictionary=w.record.memories
 check(not m.has("later") and T.route(m)==plan and T.arrival(m)==offered.arrival,"Boarding clears deferral")
 for leg:Dictionary in offered.legs:
  w.advance(maxi(1,leg.board-w.now),0)
  var run:=L.service(w.now,leg.line,plan)
  check(T.held(w.record.memories,leg.line,run),"Sella has an ordinary seat on "+L.NAMES[leg.line])
  check(w.transit.riders(leg.line,run,plan).size()<run.riders and run.riders<leg.seats,"One named rider and the pilot's reserved seat")
  check(not w.record.memories.has("arrived") and w.record.count("referral")==0,"No premature arrival")
  w=roundtrip(w)
  w.advance(run.arrive-w.now-1,0)
  check(not w.record.memories.has("arrived"),"Wait for the last second of the crossing")
 w.advance(1,0)
 check(World.valid_save(w.snapshot()),"Live arrival before JSON conversion")
 check(w.courier_notice and w.record.memories.get("arrived")==offered.arrival,"Delivery only at the final pier")
 w=roundtrip(w)
 w.advance(90,0)
 check(not w.courier_notice and w.passengers()==w.seat_limit and w.captain_credits==0,"No duplicate greeting, cabin seat or pay")
 check(w.record.count("referral")==1 and w.record.count("passengers")==0,"One documented introduction")

func _initialize():
 var w=World.new()
 check(T.choose(w,"met",1,true) and not T.choose(w,"shuttle",1,true),"No imaginary link")
 for plan:String in L.PLANS:passage(plan)
 # The fourth run of Reed has one regular seat. A legitimate commuting
 # contract already occupies it. Do not move the worker or take seat 01.
 w=World.new();w.corridor="local";w.advance(L.LEG*4,0)
 var run:=L.service(w.now,1,w.corridor)
 if w.transit.riders(1,run,w.corridor).is_empty():
  w.transit.workers=[{"home":1,"site":1,"dest":14,"ready":w.now,"leg":run.number,"paid":0,"until":0}]
 w=roundtrip(w)
 check(run.riders==1 and w.transit.riders(1,run,w.corridor).size()==1,"Current crew manifest")
 check(T.choose(w,"met",1,true),"Real encounter before refusing")
 var snapshot:Dictionary=w.snapshot()
 check(T.quote(w).is_empty() and not T.choose(w,"shuttle",1,true) and snapshot==w.snapshot(),"No double booking or eviction")
 check(T.possible(w,"arranged",1,true) and T.possible(w,"later",1,true),"Courier and postponement stay available")
 w.advance(L.DWELL,0)
 check(T.choose(w,"shuttle",1,true),"Next feasible run after the full departure")
 w=roundtrip(w)
 print("ORCHARD SHUTTLE: ","PASS" if errors==0 else str(errors))
 quit(int(errors!=0))
