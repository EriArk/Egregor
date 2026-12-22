# SPDX-License-Identifier: GPL-3.0-or-later
extends "flight_modes.gd"
## Real cockpit, private captain, optional 3D captures on a graphical runner.
var output:=OS.get_environment("SHIP_SCENERY_SHOTS")

func capture(name:String)->void:
 if output=="" or DisplayServer.get_name()=="headless":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(output.path_join(name+".jpg"),.96)==OK,name)

func frame(id:int,relative:Vector3)->void:
 var f=home.flight
 var a=f.avionics
 a.select(id)
 f.location=a.position_of(id)+relative
 f.attitude=Basis.looking_at(-relative.normalized(),Vector3.UP)*Basis(Vector3.RIGHT,-.06)
 f.velocity=Vector3.ZERO;f.throttle=0.
 a.update_traffic(0.);f.sync_view()
 home.instruments.tick(.1,true)

func run()->void:
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 var user:="first-light-"+str(Time.get_ticks_usec())
 home.store.directory="user://"+user
 home._load_profile(user)
 home._pause(false)
 var f=home.flight
 var a=f.avionics
 var helm=home.instruments
 var guide=f.guidance
 var beacon:int=f.Regions.BEACON
 var fragment:int=f.Regions.Optical.FRAGMENT
 var before:Dictionary=a.world.snapshot()
 before.erase("lumi")
 check(a.Director.valid_save(before),"Allow existing captains")
 check(beacon not in a.chart_contacts(1),"No clue on remote chart")
 home.walker.sit()
 await frames(14)
 f.reset(2);f.mode=f.Mode.FLYING
 home.walker.pilot_camera.make_current()
 home.prompts.gamepad=true;home.prompts.family="nintendo"
 home.training.dismiss_intro()
 frame(beacon,Vector3(0.,0.,510.))
 guide.simple=false
 check(guide.action(f)=="" and "420" in helm.next_action(),"Offer a range before an action")
 guide.simple=true
 check(guide.action(f)=="Approach beacon","Offer an assisted rendezvous")
 guide.operate(f)
 check(f.autopilot.active(),"Helm begins approach")
 var freight=home.computer.captain_freight
 var shared=freight.transit
 shared.waypoints=true
 var pose:Dictionary=shared.sample(f,false)
 check(not pose.pilot and pose.has("waypoint") and freight.course()!=beacon,"No beacon id in commercial traffic")
 shared.restore_frame(f,{"target":2},pose)
 check(f.autopilot.destination==beacon,"Resume approach after helm handover")
 for j in 1300:
  if not f.autopilot.active():break
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(not f.autopilot.active() and absf(a.range_to(beacon)-38.)<1.2 and guide.action(f)=="Flash lights back","Hold clear of the lens and offer a reply")
 check(beacon+1 not in a.contacts() and not a.bodies[beacon+1].visible,"No visitor before contact")
 frame(beacon,Vector3(4.,2.,32.))
 a.cruise=true
 check(guide.action(f)=="" and "cruise" in helm.next_action(),"No flash in cruise")
 a.cruise=false
 a.route=0
 check(guide.contact_intent(f)=="","Do not hijack a jump")
 a.route=-1;a.deployed=true
 check(guide.contact_intent(f)=="","Keep fire controls")
 a.deployed=false
 a.enabled[3]=false
 check(guide.action(f)=="Flash lights back","Optics work without radio")
 a.enabled[3]=true
 var save:Callable=a.save_campaign
 a.save_campaign=func():return false
 guide.operate(f)
 check(not a.world.lumi and a.optical.time<0 and guide.action(f)=="Flash lights back","Roll back a failed write")
 a.save_campaign=save
 a.reply_time=0.;a.optical.announced=true
 home.set_physics_process(false)
 a.orbit_time=4.8*5.+.09
 frame(beacon,Vector3(24.,2.,29.))
 await capture("prompt")
 check(helm.shortcut("land") in helm.next_action(),"Use the actual helm binding")
 home.prompts.gamepad=false;f.guidance.simple=false
 helm.tick(.1,true)
 check("Flash lights back" in helm.next_action(),"Simulator keyboard gets a hint")
 await capture("keyboard")
 a.save_campaign=func():return false
 a.reply=""
 var keypress:=InputEventKey.new()
 var keycode:int=home.desktop_input.slots[1][15] if home.desktop_input else KEY_ENTER
 keypress.physical_keycode=keycode;keypress.keycode=keycode;keypress.pressed=true
 root.push_input(keypress,true)
 keypress.pressed=false;root.push_input(keypress,true)
 check(a.reply.contains("not saved"),"The indicated keyboard key triggers the reply")
 if output!="" and DisplayServer.get_name()!="headless":
  a.reply=""
  var touch:=InputEventScreenTouch.new()
  touch.pressed=true
  touch.position=helm.faces.centre+helm.faces.button.get_center()*helm.faces.units
  root.push_input(touch,true)
  touch.pressed=false
  root.push_input(touch,true)
  check(a.reply.contains("not saved"),"Touch the actual simulator cue")
 a.save_campaign=save
 f.guidance.simple=true;home.prompts.gamepad=true
 tap(JOY_BUTTON_B)
 check(a.world.lumi and a.optical.time>=0.,"One controller press sends a reply")
 a.update_traffic(.12);home.exterior.answer_lights(a.optical.reply)
 check(a.optical.reply>.9 and home.exterior.reply_lamps.visible,"Ship lights on")
 check(guide.action(f)=="" and beacon+1 not in a.contacts(),"Wait for optical reply")
 a.update_traffic(1.4);home.exterior.answer_lights(a.optical.reply)
 check(not home.exterior.reply_lamps.visible and guide.action(f)=="View chart fragment","Answer received")
 var saved:Dictionary=home.store.region_state.duplicate(true)
 check(saved.get("lumi",false) and a.Director.valid_save(saved),"Real layout save includes the fragment")
 for i in 3:
  var id:=beacon+1+i
  check(id in a.contacts() and a.bodies[id].visible,"Visitor revealed")
  check(a.position_of(id).distance_to(a.position_of(id,a.orbit_time+1.))>1.,"Visitor moves")
  var offset:Vector3=a.bodies[id].basis*Vector3(11,5,-15)
  a.reply_time=0.
  frame(id,offset)
  await capture("vessel%d"%i)
 frame(beacon,Vector3(4.,2.,32.))
 tap(JOY_BUTTON_B)
 var chart=helm.chart
 check(helm.page=="Chart" and chart.remote==fragment and not chart.scene.catalog.ports.has(fragment),"Open a real region without inventing a corridor")
 if helm.page=="Chart":
  check(chart.scene.catalog.positions[fragment].x>610 and chart.scene.catalog.zones[fragment]<0,"Far wild rim")
  for i in 65:chart.update_view(.02)
  await capture("fragment")
  chart.show_places(true)
  check(chart.directory.chosen=="fragment","Find again under Places")
  await capture("places")
  chart.directory.reveal(chart)
  check(chart.remote==fragment and a.route<0,"Browsing leaves the course alone")
  helm.open("")
 var next=a.Director.new()
 next.restore(saved)
 check(next.lumi,"Keep fragment across reload")
 next.restore(before)
 check(not next.lumi,"Do not transfer to a different captain")
 saved.lumi="yes"
 check(not a.Director.valid_save(saved),"Reject malformed discovery data")
 frame(a.Regions.VEIL_RAY,Vector3(0,3,80))
 check(guide.action(f)=="Scan lifeform","Offer wildlife scan")
 guide.operate(f)
 check(guide.action(f)=="Listen to call","Suggest the next distinct action")
 f.reset(0);f.mode=f.Mode.FLYING
 frame(a.Rescue.POD,Vector3(0,0,38))
 check(guide.action(f)=="Hail escape pod","Prompt to contact survivors")
 guide.operate(f)
 check(guide.action(f)=="Rescue options","Let pilot decide")
 guide.operate(f)
 check(helm.page=="Contact" and a.world.rescue_story=="answered","No automatic boarding")
 helm.open("")
 f.reset(4);f.mode=f.Mode.FLYING
 frame(a.Cat.CACHE,Vector3(0,0,39))
 check(guide.action(f)=="Scan freight case","Offer inspection")
 guide.operate(f)
 check(guide.action(f)=="Cargo options" and a.world.cat_story=="found","No automatic pickup")
 home.queue_free()
 await process_frame
 print("OPTICAL CONTACT: ","PASS" if failures.is_empty() else str(failures))
 quit(0 if failures.is_empty() else 1)
