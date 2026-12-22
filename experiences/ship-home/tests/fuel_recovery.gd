# SPDX-License-Identifier: GPL-3.0-or-later
extends "pilot_training.gd"

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://recovery-"+str(Time.get_ticks_usec())
 ship._load_profile("empty");ship._pause(false);ship.set_physics_process(false)
 coach=ship.training
 coach.dismiss_intro()
 var pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 a.fuel=0.
 check(ship.store.save(ship.rows),"Empty tank checkpoint")
 ship._load_profile("empty");ship._pause(false)
 check(a.fuel==0 and pc.wallet.total()==0 and not a.world.devices.online(),"Empty start")
 ship._open_quick();ship._visit("pilot")
 a.navigate_to(15)
 if ship.dock.visible:ship.dock.choose("back")
 ship._pilot_interact();advance(2.)
 var pilot=f.autopilot
 check(not pilot.engage(f,2) and not pilot.engage(f,1),"No free jumps or island cruise")
 check(pilot.nearest_service(f)==0 and pilot.engage(f,15),"Select a local station")
 check(pilot.thrusters_only,"No cruise on an empty tank")
 pilot.manual(f)
 a.enabled[4]=false;a.fuel=40.
 check(not pilot.engage(f,2) and pilot.engage(f,15) and pilot.thrusters_only,"Shift breaker off restricts return to local stations")
 a.fuel=0.
 advance(3.)
 check(pilot.thrusters_only and not a.cruise and a.fuel==0,"Recovery does not fake fuel")
 pilot.manual(f)
 check(not pilot.active() and not pilot.thrusters_only and pilot.resume(f),"Take over and resume")
 arrive()
 check(f.in_approach(6) and a.fuel==0 and not a.cruise,"Above the station")
 ship._pilot_interact();tick();ship._pilot_interact()
 check(ship.instruments.page=="Landing" and f.mode==f.Mode.FLYING,"Clearance opens approach selection")
 ship.instruments.activate()
 check(f.mode==f.Mode.LANDING,"Confirm assisted approach on thrusters")
 advance(12.)
 check(f.mode==f.Mode.BERTH and f.berth==6,"Dock with clearance")
 check(not a.enabled[4],"No silent breaker change")
 a.module_switch(4)
 if not failures.is_empty():quit(2);return
 pc.open_terminal();pc.open_service("repair")
 pc.select(1);pc.activate()
 check(pc.wallet.shift_step==0,"Start shift")
 pc.select(3);pc.activate()
 check(pc.wallet.shift_step==0 and pc.wallet.total()==0,"Ignore wrong instrument")
 pc.select(2);pc.activate();pc.leave_page()
 check(pc.wallet.shift_step==-1 and pc.wallet.total()==0,"Back cancels unpaid")
 pc.open_terminal();pc.open_service("repair")
 for i in [1,2,3,1]:pc.select(i);pc.activate()
 check(pc.wallet.total()==6 and a.fuel==0,"One wage, no automatic purchase")
 pc.close();ship._load_profile("empty");ship._pause(false)
 check(pc.wallet.total()==6,"Wage persisted")
 pc.open_terminal();pc.open_service("repair");pc.select(1);pc.activate()
 check(pc.wallet.total()==0 and a.fuel==24 and not pc.wallet.needs_shift(),"Buy enough for a jump")
 check(not a.world.devices.online(),"Cargo remains untouched")
 var dock:=str(pc.freight_port())
 var other:="0" if dock!="0" else "15"
 var bank:int=a.world.ports[dock].credits
 a.world.ports[other].credits+=bank; a.world.ports[dock].credits=0;a.fuel=0;pc.refresh()
 for i in [1,2,3,1]:pc.select(i);pc.activate()
 check(pc.wallet.total()==0 and a.fuel==24 and a.world.ports[dock].credits==0,"No escrow spent")
 a.world.ports[other].credits-=bank; a.world.ports[dock].credits=bank
 print("FUEL RECOVERY: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
