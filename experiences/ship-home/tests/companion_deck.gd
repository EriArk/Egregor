# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## Actual cabin sockets, cockpit optics and instrumentation. When requested
## save two unobstructed player views and several close views for art review.

func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://companion-cabin-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Installed SDK pilot")
 await frames(6)
 home.flight.reset(0);home.message_time=0.
 link.set_process(false);step(.85)
 var p:Vector3=link.pad.position
 out=shots if DisplayServer.get_name()!="headless" else ""
 await shot("fox-shoulder",true,Vector3(.26,1.48,1.38),p+Vector3.UP*.21)
 await shot("fox-niche",true,p+Vector3(-.186,.295,.873),p+Vector3.UP*.14)
 home.show_hull("bison");await frames(4)
 step(.68)
 await shot("fox-bison",true,Vector3(2.77,1.35,-.834),p+Vector3.UP*.17)
 check(home.cabin.find_children("Navigator","Node3D",true,false).size()==1,"Only one navigator")
 visit();mapped("ui_accept")
 step(.34)
 check(link.fox.rig.greeting>.72 and link.fox.rig.gestures[0]>.72,"A free hand returns the greeting")
 step(1.105)
 check(link.keepsake.pressed and link.keepsake.cap.position.y<link.keepsake.BUTTON.y,"Depress the catch at the nest")
 step(1.67)
 check(link.keepsake.held and link.fox.rig.gestures[1]>.99,"Use both hands while visiting")
 for i in 2:
  var contact:Vector3=link.fox.to_global(link.fox.rig.tips[i])
  var end:Vector3=Vector3.RIGHT*link.keepsake.Gyro.GRIP*(-1. if i==0 else 1.)
  check(contact.distance_to(link.keepsake.gyro.to_global(end))<.001,"Grip follows the real stand")
 mapped("ui_cancel")
 step(1.4)
 check(not link.keepsake.held and link.keepsake.gyro.position.is_equal_approx(link.keepsake.SOCKET),"Gyro stays on the desk on departure")
 check(not link.at_nest and not ui.visible and not w.seated,"Personal introduction")
 await shot("fox-rise",true,link.fox.position+Vector3(1.11,.156,.64),link.fox.position+Vector3.UP*.19)
 await walk()
 await fly()
 print("COMPANION_DECK: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)

func walk():
 set_foot(Vector3(.0,.032,.86))
 await frames(6)
 step(3.87)
 print("FOOTING ",link.fox.position," feet ",link.travel.drop," walker ",w.position)
 check(link.fox.rig.on_deck and absf(link.fox.position.y)<.01,"A measured descent to a free section of deck")
 check(not link.travel.landing_clear(link.Travel.HATCH+Vector3.UP*link.Travel.ABOVE),"No feet over an open lift")
 var at:Vector3=link.fox.position
 var away:Vector3=w.position-at
 away.y=.0
 var count:int=link.fox.rig.presses
 set_foot(w.position+away.normalized()*.583)
 step(.95)
 print("STEPS ",link.fox.position," feet ",link.travel.drop," contacts ",link.fox.rig.presses-count)
 check(link.fox.rig.presses>count and link.fox.position.distance_to(at)>.117,"Stepping at the pilot's pace")
 var eye:Vector3=link.fox.position+Vector3(-.64,.413,.887)
 await shot("fox-foot",true,eye,link.fox.position+Vector3.UP*.196)
 var here:Vector3=link.fox.position
 check(link.memory.save({"order":"wait"}),"Stay command")
 set_foot(Vector3(-2.292,.0,2.024));step(2.)
 check(link.fox.position.distance_to(here)<.05,"No chasing when asked to stay")
 check(link.memory.save({"order":"follow"}),"Follow again")
 step(3.)
 check(link.fox.position.distance_to(here)>1.52,"Catch up by air when the pilot runs")
 # A quick move does not call the lift. The deck must occlude the old fox.
 set_foot(Vector3(.27,home.Art.LOWER_Y+.02,.06))
 await frames(12)
 var original:Transform3D=w.camera.global_transform
 var position_before:Vector3=w.position
 step(4.76)
 print("RECOVERY ",link.fox.position," missed lift ",link.travel.out_of_reach)
 check(link.fox.position.y< -.20,"Meet on the other deck after a shortcut")
 check(original.is_equal_approx(w.camera.global_transform) and position_before==w.position,"Catch-up leaves the player and camera alone")
 check(link.memory.save({"order":"nest"}),"Request the charging base")
 set_foot(Vector3(0.,.02,.86))
 await frames(12)
 step(6.)
 check(link.at_nest,"Return through the shaft or out of sight")
 # A captain at the desk can also see the entire action without a menu.
 set_foot(Vector3(1.588,.024,-.566))
 step(5.83)
 check(link.keepsake.held and link.at_nest and not ui.visible and w.walking,"Idle play while the captain works nearby")
 step(3.25)
 check(link.keepsake.cooldown>0. and not link.keepsake.held and link.fox.rest>.95,"Settle between visits")
 set_foot(Vector3(0.,.02,.86))
 check(link.memory.save({"order":"follow"}),"Resume after rest")

func fly():
 var f=home.flight
 w.sit()
 f.mode=f.Mode.FLYING
 f.location=a.ORIGINS[a.sector]+Vector3(0,98,2350);f.local_air=0.
 f.sync_view()
 await frames(10)
 home.training.dismiss_intro()
 for simple in [true,false]:
  f.guidance.simple=simple
  a.reset_allocation();a.balance_power();a.reply_time=0.;home.message_time=0.
  home.instruments.tick(.12,true)
  step(1.6)
  var eye:Camera3D=w.pilot_camera
  var screen:=root.get_visible_rect().size
  var centre:=eye.unproject_position(link.Travel.PANEL+Vector3.UP*.168)/screen
  print("BRIDGE ",simple," ",eye.global_position," ",centre," ",link.at_helm," ",home.dock.visible)
  check(eye==root.get_camera_3d(),"Seat retains control of the camera")
  if centre.x>=.667 and centre.x<=.892 and centre.y>=.379 and centre.y<=.588:
   check(link.at_helm and link.rail.visible,"Navigator at the right edge")
  else:check(not link.at_helm and not link.rail.visible,"No half-hidden heads")
  await take("fox-"+("assisted" if simple else "simulation"))
 if link.at_helm:await shot("fox-bridge",true,Vector3(-.12,1.45,-3.62),link.fox.position+Vector3.UP*.071)
 a.incoming=1.
 step(.21)
 check(not link.at_helm and link.at_nest,"Out of the way during an attack")
 a.incoming=0.
 f.mode=f.Mode.LANDING;step(.16)
 check(link.at_nest and not link.rail.visible,"Hide the perch until the approach is over")
 f.reset(1);w.stand(Vector3(.0,.02,.31))
 step(.35)
 check(not link.at_helm and not w.seated,"Safe departure")
