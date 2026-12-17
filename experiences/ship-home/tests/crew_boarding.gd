# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func run():
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-boarding-"+str(Time.get_ticks_usec())
 h._load_profile("guest");h._pause(false);await frames(6)
 var c=h.crew
 var b=c.bridge
 var n=c.net
 var roster=[]
 for i in 4:roster.append({"kind":"crew","captain":i==0,"me":i==1,"group_id":"room","name":"Pilot "+str(i)})
 var p=h.comms
 p.open(false);p.link.account="2";p.link.state="linked";p.link.online=true;p.link.roster([],[])
 var inv=p.invitations
 inv.directory.apply({"roster":roster,"tickets":[]})
 inv.toggle();inv.page(1)
 n.host="host";n.visit="guest";n.admitted=true;n.linked=true
 n.last_snapshot=Time.get_ticks_msec()+60000;n.generation="crew"
 n.members={"host":"Captain","guest":"Me","second":"Engineer","third":"Wing"}
 h.flight.avionics.navigate_to(15)
 var original=h.rows.duplicate(true)
 var personal=h.flight.location
 var plan=[[2,.8,0,1,0,0,1,0]]
 var heartbeat=JSON.parse_string(JSON.stringify(c._snapshot()))
 heartbeat.roles=["host","","second",""]
 heartbeat.vessel=[1,1,0,0,-600,0,1,0,0]
 var invalid=heartbeat.duplicate(true);invalid.vessel[2]=900
 check(not c._restore(invalid) and c._restore(heartbeat),"Validate dock location")
 b._receive_detail("second",{"actor":"host","epoch":"crew","detail":{"recipe":{},"layout":plan}})
 check(b.details.is_empty(),"Only host supplies furniture")
 b._receive_detail("host",{"actor":"host","epoch":"crew","detail":{"recipe":{},"layout":plan}})
 var sample=[1,1.3,0,-2.8,0,PI,0,3,1]
 n.poses={"second":c.NONE+[sample]}
 check(c._valid(c.NONE+[sample]) and not c._valid(c.NONE+[sample.slice(0,8)]),"Validate body packet")
 for row in inv.rows.get_children():
  if row is Button and row.text.begins_with("Board"):row.grab_focus();break
 tap(JOY_BUTTON_B);await frames(58)
 check(b.guest and not h.paused and h.flight.berth==1 and h.store.berth==0,"Board via controller")
 check(c._valid(c._pose()) and b.visitors.actors.has("second"),"Render crew")
 check(h.store.save(h.rows) and h.store.systems.navigation.target==15 and not h.store.systems.navigation.has("region"),"Guest saves retain the personal course at home")
 n.poses.second=c.NONE+[[1,1.3,0,-2.8,1,-1.5,2,0,1]]
 await frames(3)
 check(is_equal_approx(b.visitors.actors.second.root.rotation.y,-1.5),"Heading independent of jump")
 check(not h.furnishings.visible and b.plan_ready and b.current_plan==plan and h.rows==original,"Replicate decor separately")
 check(not h.flight.launch_blocker().is_empty(),"Guest cannot launch")
 h._open_quick();check(h.quick.visible and h.quick.destinations.computer.visible and not h.quick.destinations.decorate.visible,"Guest station list")
 h.quick.visit("computer")
 check(c.seat==1 and h.leisure!=null,"Take nav seat")
 tap(JOY_BUTTON_A);check(not c.seat,"Leave station")
 check(h.approach_station("dock_lift"),"Find landing lift")
 h._interact()
 check(not h.riding and b.pending_exit and b.sample()[0]==b.REQUEST,"Wait for clearance")
 c.telemetry.ashore=["guest"];await frames(115)
 check(h.outside and h.visit_berth()==1 and b.sample()[0]==b.SHORE,"Step onto captain's island")
 check(not h.can_recall() and h.passage_action("book",0,1).begins_with("Return"),"Guest cannot move personal ship or take ferry")
 h._interact();await frames(115)
 check(not h.outside and not h.riding,"Come back aboard")
 n.admitted=false;await frames(3)
 check(not b.guest and h.flight.location==personal and h.flight.berth==0 and h.furnishings.visible and h.rows==original,"Lost host restores personal ship")
 check(b.visitors.actors.is_empty(),"No ghost crew")
 h.queue_free();await process_frame
 print("BOARDING: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
