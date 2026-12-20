# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Physical controller actions through the normal pilot input path. No
## teleport is allowed between a confirmed final and the four contacts.
var f
var a
var hud
var pad
var station:=Vector3.ZERO

func approach(offset:Vector3)->void:
 if h.dock.visible:h._dock_action("back")
 h._reset_helm_input()
 f.reset(0);f.mode=f.Mode.FLYING
 a.select(f.Regions.BERTH_CONTACT[0]);a.fuel=0.
 f.location=station+offset;f.attitude=f.dock_basis(0)
 f.sync_view()
 await frames(4)
 check(f.mode==f.Mode.FLYING and a.permit<0 and hud.page=="","Approach from free flight")

func choose(method:int)->void:
 tap(JOY_BUTTON_B)
 check(a.permit==a.target and f.mode==f.Mode.FLYING and hud.page=="","Clearance leaves the helm with the captain")
 tap(JOY_BUTTON_B)
 check(f.mode==f.Mode.FLYING and hud.page=="Landing" and hud.cursor==int(f.assisted),"The live assist setting only suggests a method")
 for i in 3:
  if hud.cursor==method:break
  tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B)
 check(f.mode==f.Mode.LANDING and hud.page=="" and pad.method==pad.METHODS[method],"Explicit "+pad.METHODS[method]+" approach")

func landed()->void:
 var prior:Vector3=f.location
 var seen_contact:=false
 var maximum:=0.
 for i in 1150:
  if f.mode!=f.Mode.LANDING:break
  await physics_frame
  maximum=maxf(maximum,prior.distance_to(f.location))
  if pad.stage==pad.CAPTURE:seen_contact=true
  prior=f.location
 check(seen_contact and f.mode==f.Mode.BERTH and f.berth==0,"Four contacts before the dock transaction")
 check(maximum<.55,"Continuous position through final capture")
 check(f.location.distance_to(station)<.01 and f.attitude.is_equal_approx(f.dock_basis(0)),"Level lock on the assigned pad")
 check(h.dock.visible and w.seated,"Services open only once the ship is secured")

func occupy()->void:
 f.traffic.tracks["visitor"]={"from":station,"end":station,"duration":0.,"name":"Shuttle","kind":"ship","role":"Courier","status":"Holding","port":0,"rotation":null}

func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.disconnect_host()
 h.store.directory="user://test-landing-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 f=h.flight;a=f.avionics;w=h.walker;hud=h.instruments;pad=f.landing
 station=f.landing_point(0)
 w.sit()
 await approach(Vector3(0,7.,.4))
 occupy();tap(JOY_BUTTON_B)
 check(a.permit<0 and pad.waiting==0 and not a.reply.is_empty(),"Busy traffic cannot issue a false promise")
 f.traffic.tracks.erase("visitor");await frames(3)
 check(a.permit<0 and pad.waiting<0 and a.reply==pad.t("Pad free. Call for clearance."),"The dispatcher reports release without taking control")
 tap(JOY_BUTTON_B);tap(JOY_BUTTON_B);tap(JOY_BUTTON_A)
 check(f.mode==f.Mode.FLYING and a.permit==0 and hud.page=="","Backing out keeps clearance")
 check(f.request_landing("auto"),"Direct automatic command after clearance")
 await frames(17)
 var stop:Vector3=f.location
 var speed:Vector3=f.velocity
 tap(JOY_BUTTON_B)
 check(f.mode==f.Mode.FLYING and f.location==stop and f.velocity==speed and a.target==0,"Abort has neither impulse nor course reset")
 check(f.request_landing("auto"),"Retry the same pad")
 Input.action_press("fly_right");await frames(2);Input.action_release("fly_right")
 check(f.mode==f.Mode.FLYING and a.target==0,"Manual controls interrupt automatic flight")
 await approach(Vector3(7.,8.,-6.))
 f.assisted=true;choose(1)
 Input.action_press("fly_left");await frames(16);Input.action_release("fly_left")
 check(f.mode==f.Mode.LANDING and f.velocity.x<-.1,"Assistance accepts an actual pilot correction")
 await landed()
 for simple in [true,false]:
  f.guidance.simple=simple;f.assisted=false
  await approach(Vector3(.92,2.4,0.))
  choose(0)
  var base:Vector3=f.location
  await frames(32)
  check(f.location==base and f.mode==f.Mode.LANDING,"No magnetic drag in free manual descent")
  Input.action_press("fly_down");await frames(124);Input.action_release("fly_down")
  check(f.mode==f.Mode.LANDING and not pad.hold.is_empty() and not h.dock.visible,"Out-of-tolerance contact holds above the pad")
  Input.action_press("fly_left")
  for tick in 75:
   if f.location.x-station.x<.27:break
   await physics_frame
  Input.action_release("fly_left")
  Input.action_press("pilot_brake");await frames(14);Input.action_release("pilot_brake")
  check(absf(f.location.x-station.x)<.5,"Pilot centred the mounts")
  Input.action_press("fly_down")
  await landed()
  Input.action_release("fly_down")
 f.assisted=true
 f.set_model(f.Fleet.INDUSTRIAL);h.show_hull(f.Fleet.INDUSTRIAL)
 await approach(Vector3(22.,28.,-12.))
 choose(2)
 check(absf(pad.supports[0].x)>4.,"Bison uses its actual wider mounts")
 await frames(34)
 occupy()
 f.tick(.01,Vector2.ZERO,0,0,Vector2.ZERO,false)
 f.traffic.tracks.erase("visitor")
 check(f.mode==f.Mode.FLYING and a.permit==-1 and pad.waiting==0,"A newly occupied pad breaks capture")
 await frames(3)
 choose(2);await landed()
 h.queue_free();await process_frame
 print("LANDING CONTROL: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
