# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Voyage=preload("res://scripts/voyage_checkpoint.gd")

func choose(panel,id:int,action:String):
 tap(JOY_BUTTON_DPAD_LEFT)
 check(panel.page=="Contacts","D-pad opens contacts")
 var list:Array=panel.rows()
 for i in list.size():
  if list[i][2] is int and list[i][2]==id:
   check(list[i][1].begins_with(action),"Nearest action: "+action)
   if action!=panel.Orders.L.t("Plot route","atlas"):check(i==0,"Pad under us is first")
   for step in i:tap(JOY_BUTTON_DPAD_DOWN)
   tap(JOY_BUTTON_B)
   return
 check(false,"Missing contact %d"%id)

func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://retarget-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 var f=h.flight
 var a=f.avionics
 var hud=h.instruments
 w=h.walker;w.sit()
 f.reset(1);f.mode=f.Mode.FLYING
 # Echo Orchard, below the nominal ship origin but directly over the pad.
 f.location=f.landing_point(1)+Vector3(.798835,-2.242825,-.190735)
 f.attitude=Basis(Quaternion(.04964963,.950309,.212714836,-.221810877).normalized())
 f.sync_view()
 a.fuel=25.97899
 check(a.navigate_to(19) and not f.autopilot.resume(f),"Meridian Rift requires more fuel than the jump alone")
 choose(hud,1,hud.Orders.t("Select pad"))
 var nav:=Voyage.capture(f,-1)
 print("ODIN course=",a.route," arrival=",a.arrival_target," saved=",nav.target," landing=",f.landing.offer(f)," fuel=",a.fuel)
 check(a.route<0 and a.arrival_target<0 and a.target==1 and f.destination==1 and nav.target==1,"Real change from Prism to Orchard")
 check(f.landing.offer(f),"A close pad is available below nominal hover height")
 if f.landing.offer(f):
  check(hud.page=="" and f.mode==f.Mode.FLYING and f.guidance.action(f) in ["Auto-land","Touch down","Landing options"],"Only centre button offers landing")
  tap(JOY_BUTTON_B)
  check(hud.page=="Landing","Open landing immediately, no climb or charge")
  var fuel:float=a.fuel
  for step in 3:
   if hud.cursor==2:break
   tap(JOY_BUTTON_DPAD_DOWN)
  tap(JOY_BUTTON_B)
  check(f.mode==f.Mode.LANDING and f.landing.method=="auto","Choose automatic approach")
  for i in 900:
   if f.mode!=f.Mode.LANDING:break
   await physics_frame
  check(f.mode==f.Mode.BERTH and f.berth==1 and a.fuel==fuel,"Secure without fuel use")
  if h.dock.visible:h._dock_action("back")
 f.reset(0);f.mode=f.Mode.FLYING
 f.location=f.landing_point(0)+Vector3.UP*2.
 a.fuel=0.
 check(f.autopilot.set_mark(f,0,Vector3(18,180,15)),"Free waypoint set")
 choose(hud,0,hud.Orders.t("Request docking"))
 check(f.autopilot.mark_sector<0 and not Voyage.capture(f,-1).has("fix"),"Remove stale waypoint")
 check(hud.page=="" and f.mode==f.Mode.FLYING,"Request clearance and return to the helm")
 tap(JOY_BUTTON_B)
 check(hud.page=="Landing","Centre button opens the cleared station approach")
 check(a.permit==0 and f.landing.offer(f),"Station still needs and grants clearance")
 hud.open("")
 choose(hud,15,hud.Orders.L.t("Plot route","atlas"))
 check(hud.page=="" and a.target==15 and f.destination==6 and not f.autopilot.active() and a.fuel==0.,"Plot a distant port from Contacts with no fuel")
 var feed=h.computer.captain_freight
 feed.site=-1
 check(feed.course()==15 and Voyage.capture(f,-1).target==15,"Save and dispatcher agree on the chosen destination")
 a.fuel=90.
 check(f.autopilot.engage(f,19) and a.route==1,"Engage the distant flight")
 choose(hud,1,hud.Orders.L.t("Plot route","atlas"))
 check(not f.autopilot.active() and a.route<0 and a.target==1 and f.destination==1 and feed.course()==1,"Override the running pilot")
 check(a.navigate_to(19),"Set the remote course again")
 a.charge=.4
 check(a.focus_contact(1) and a.charge==0. and a.fuel==90. and a.route<0,"Retarget before the jump without spending fuel")
 f.reset(1);f.mode=f.Mode.FLYING;f.location+=Vector3.UP*2.
 a.fuel=1.
 h.store.survey_started=true
 var jobs=preload("res://scripts/journal_entries.gd")
 check(a.world.survey.take(19,16) and jobs.plot(h,jobs.find(h,"chart/19"))=="","Take and plot the survey over Echo Orchard")
 check(jobs.release(h,"chart/19","survey")=="" and f.landing.offer(f) and a.target==1,"Abandoning the survey restores the actual pad")
 h.free()
 print("FLIGHT RETARGET: ","PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
