# SPDX-License-Identifier: GPL-3.0-or-later
extends "pilot_training.gd"
## Real campaign and systems. Clock advanced explicitly, never a live profile.
const Plan=preload("res://scripts/passage_plan.gd")
const R=Plan.R

func no_interdiction(a):
 a.raid.grace=3600.

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://passage-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");ship._pause(false);ship.set_physics_process(false)
 coach=ship.training;coach.dismiss_intro()
 var f=ship.flight
 var a=f.avionics
 var trip=a.itinerary
 var pc=ship.computer
 var split:int=R.PORT_CONTACT.filter(func(k):return R.CONTACTS[k].name=="Split Choir")[0]
 no_interdiction(a)
 var original=a.snapshot()
 var values={8:[0,18,14],2:[22,24,24],14:[22,39,36],11:[44,46,46],20:[44,60,57],split:[66,83,80]}
 for id in values:
  var offer:=Plan.leg(f,-1,id)
  a.installed.append("economiser")
  var efficient:=Plan.leg(f,-1,id)
  a.installed.erase("economiser")
  var got:=[offer.shift,offer.need,efficient.need]
  print("FUEL ",R.CONTACTS[id].name," ",got)
  check(got==values[id],"Stock, direct, economiser "+str(id))
 check(a.snapshot()==original,"A preview cannot change the ship")
 a.fuel=60.
 var legs:=Plan.options(f,split)
 for run_ in legs:print("OPTION ",run_.stops," fuel ",run_.legs.map(func(l):return l.need)," price ",run_.total)
 check(legs.size()>=2 and legs[1].stops==[11,split],"Prefer a stop at Cinder")
 var via:=Plan.forecast(f,[11,split])
 check(via.legs[0].need==46 and via.legs[1].need==39 and via.total==6,"Reserve follows the captain")
 check(not Plan.options(f,split,[11]).any(func(x):return 11 in x.stops),"Skip an unavailable stop")
 a.plant.health[a.plant.PORT]=0.;a.plant.health[a.plant.STARBOARD]=0.
 var damaged:=Plan.forecast(f,[11,split])
 print("DAMAGED ",Plan.leg(f,-1,split).need," legs ",damaged.legs.map(func(l):return l.need))
 check(damaged.legs[0].need==48 and damaged.legs[1].need==85 and Plan.leg(f,-1,split).need==129,"Severely damaged drive differs from unpowered")
 check(not Plan.blocker(f,Plan.forecast(f,[split])).is_empty() and Plan.blocker(f,damaged)=="","Cannot suggest a single full tank")
 a.enabled[0]=false
 check(Plan.blocker(f,damaged)==Plan.t("Switch on thrusters"),"Breaker specifically")
 a.load_systems(original);a.fuel=60.
 var slots=a.world.devices
 var saved=slots.fitted["port-drive"];slots.fitted["port-drive"]=""
 check(Plan.blocker(f,via)==Plan.t("Fit missing boards before launch"),"Socket specifically")
 slots.fitted["port-drive"]=saved
 ship.store.writable=false
 check(not trip.select_route(f,[11,split]).is_empty() and not trip.active(),"Read-only state")
 ship.store.writable=true
 ship.rows.append({})
 check(not trip.select_route(f,[11,split]).is_empty() and not trip.active() and a.route==-1,"Failed checkpoint preserves the course")
 ship.rows.pop_back()
 check(trip.select_route(f,[11,split])=="" and a.arrival_target==11 and trip.goal()==split,"Plot without takeover")
 check(not f.autopilot.active() and a.fuel==60. and pc.wallet.total()==0,"Plot without autopilot or charge")
 ship._load_profile("other");ship._pause(false)
 check(not trip.active(),"No route copied across profiles")
 ship._load_profile("pilot");ship._pause(false);no_interdiction(a)
 check(trip.pending==[11,split] and a.fuel==60. and a.arrival_target==11,"Reload at original berth")
 var snapshot:Dictionary=a.snapshot()
 var bad:Dictionary=snapshot.itinerary.duplicate(true)
 bad.pending[0].place="not-a-place"
 trip.restore(bad);check(not trip.active(),"No partial invalid route")
 bad.pending[0].place=bad.pending[1].place
 trip.restore(bad);check(not trip.active(),"Reject a repeated adjacent stop")
 trip.restore(snapshot.itinerary)
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*100.
 a.fuel=82.
 check(not f.autopilot.engage(f,split),"Direct route at 82")
 a.fuel=83.
 check(f.autopilot.engage(f,split),"Direct route at 83")
 f.autopilot.manual(f)
 check(trip.goal()==split,"Manual takeover preserves the refuelling plan")
 a.clear_course();check(not trip.active(),"Explicit course cancellation")
 print("PASSAGE PLAN: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
