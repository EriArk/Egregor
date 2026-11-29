# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Director:=preload("res://scripts/region_director.gd")
var failures:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://bunker-"+str(Time.get_ticks_usec());home._load_profile("hauler");home._pause(false)
 var w:RefCounted=home.flight.avionics.world
 var id:int=w.R.HAULER
 var ship:Dictionary=w.ships[str(id)]
 var site:int=ship.site
 var depot:Dictionary=w.ports[str(site)]
 var key:=str(site)
 var job:Dictionary=w.jobs[key]
 for other in w.jobs.keys():
  if other!=key:w.jobs.erase(other)
 var approach:=Director.leg_fuel(site,job.source)
 var laden:=Director.leg_fuel(job.source,job.dest)
 var burn:=approach+laden
 var cost:=burn*Director.PUMP_PRICE
 ship.fuel=0
 w.assign_job(id,ship)
 check(ship.job=="" and job.phase=="open","Unfunded carrier leaves offer open")
 ship.credits=cost;depot.credits-=cost;depot.fuel=burn-1
 w.assign_job(id,ship)
 check(ship.job=="" and ship.credits==cost and depot.fuel==burn-1,"Empty pump cannot reserve the freight or take cash")
 depot.fuel=burn
 var fee:int=job.fee;job.fee=cost
 w.assign_job(id,ship)
 check(ship.job=="" and ship.plan.is_empty(),"Decline a run that only covers consumed fuel")
 job.fee=fee
 var balance:int=depot.credits
 w.assign_job(id,ship)
 check(ship.phase=="flight" and ship.job==key and ship.fuel==laden,"Route funded before departure, empty leg already burned")
 check(ship.credits==0 and depot.credits==balance+cost and depot.fuel==0,"Exact fuel moves against exact payment")
 w.assign_job(id,ship)
 check(depot.credits==balance+cost and ship.fuel==laden,"Active flight cannot purchase twice")
 home.flight.reset(w.R.CONTACTS[site].site)
 home.computer.open_deck_station("local-credits")
 check(home.computer.description.text.contains("Freighter depot: 0 fuel"),"Ship computer shows the exhausted depot")
 check(home.store.save(home.rows),"Save during the empty leg")
 home._load_profile("hauler");home._pause(false);w=home.flight.avionics.world;ship=w.ships[str(id)]
 check(ship.fuel==laden and w.ports[key].fuel==0 and w.ports[key].credits==balance+cost,"Restored fuel purchase and current leg")
 var checkpoint:Dictionary=w.snapshot()
 checkpoint.ships[str(id)].fuel=laden-1
 check(not Director.valid_save(checkpoint),"Reject insufficient carried fuel for remaining leg")
 checkpoint=w.snapshot();checkpoint.schema=5
 for port in checkpoint.ports.values():port.erase("fuel")
 for carrier in checkpoint.ships.values():carrier.erase("fuel")
 var migrated:=Director.upgrade_save(JSON.parse_string(JSON.stringify(checkpoint)))
 check(Director.valid_save(migrated) and migrated.ships[str(id)].phase=="flight" and migrated.ports[key].credits==balance+cost,"Prior campaign resumes mid-flight with original money and job")
 w.advance(60,0)
 check(w.ports[key].fuel==1,"Empty depot replenishes during regional operation")
 for tick in 1200:
  if ship.runs>0:break
  w.advance(1,0)
 check(ship.runs==1 and ship.fuel==0 and ship.credits==fee,"Loaded leg consumed once and carrier received its fee")
 var market:=Director.new()
 var preferred:String=""
 for k:String in market.jobs:
  var offer:Dictionary=market.jobs[k]
  if market.R.CONTACTS[offer.dest].sector==market.R.CONTACTS[id].sector:
   offer.fee=Director.leg_fuel(site,offer.source)+Director.leg_fuel(offer.source,offer.dest)+1
   if offer.dest!=site:preferred=k
 market.jobs[preferred].fee=2000
 market.assign_job(id,market.ships[str(id)])
 check(market.ships[str(id)].job==preferred,"Carrier chooses stronger net return among profitable offers")
 if failures.is_empty():print("PASS: NPC net route choice, finite fuel, payment at berth, per-leg burn, depot display, reload and migration.")
 quit(0 if failures.is_empty() else 1)
