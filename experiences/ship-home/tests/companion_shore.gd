# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## Escort is strictly visual. Leave by the same lift, walk the landing,
## equip the scanner, use a real rod, return to the cabin.

func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://companion-shore-"+str(Time.get_ticks_usec())
 home._load_profile("solo");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Installed SDK pilot")
 var f=home.flight
 f.reset(1);home.message_time=0.
 await frames(7)
 link.set_process(false);step(.72)
 visit();mapped("ui_accept");mapped("ui_cancel")
 step(.81)
 var wallet:int=a.world.captain_credits
 home._open_quick();home._visit("dock_lift")
 check(home.riding,"Reach the boarding lift from the station menu")
 for i in 21:
  home._physics_process(.1);link._process(.1)
 await frames(6);step(1.)
 var gate:Vector3=w.position
 check(home.outside and link.shore.site==1 and home._station()=="dock_lift","Lift first, even with companion")
 var ground:Vector3=Vector3.UP*(f.GROUND_Y+.041)
 var dest:Vector3=home.garden.global_position
 var route:=Vector3(dest.x,0.,dest.z).normalized()
 set_foot(ground+route*8.1)
 w.yaw=atan2(-route.x,-route.z);w.pitch=-.26
 await frames(7)
 step(1.8)
 var pickups:Dictionary=home.store.field_scans.duplicate(true)
 var herbs:Dictionary=home.store.botany.duplicate(true)
 var n:int=0
 Input.action_press("walk_forward")
 for tick in 160:
  if dest.distance_to(w.position)<1.84:break
  await physics_frame
  link._process(.017)
  if link.fox.visible and link.fox.position.distance_to(w.position)<2.24:n+=1
 Input.action_release("walk_forward");await frames(7);step(2.55)
 print("SHORE ",w.position," / ",link.fox.position," ",link.fox.visible," follow ",n," station ",home._station())
 check(link.fox.visible and n>0 and link.shore.assigned and link.fox.position.distance_to(w.position)<2.36,"Stay alongside on a clear trail")
 check(home._station()=="garden","Botany wins at the patch")
 check(link.fox.find_children("*","CollisionObject3D",true,false).is_empty(),"No moving collider or trigger")
 check(home.store.field_scans==pickups and home.store.botany==herbs,"No items or scans from following")
 out=shots if DisplayServer.get_name()!="headless" else ""
 var across:=Vector3.UP.cross(route)
 await take("fox-path")
 var aim:Vector3=link.fox.global_position+Vector3.UP*.21
 await shot("fox-shore",false,aim-route*1.111+across*.838+Vector3.UP*.253,aim)
 if w.skeleton:
  home.kit.select_slot(1);w.field_aiming=true
  await frames(8);step(2.)
  check(not link.nearby() and home.kit.slot==1,"No companion intercept when aiming the scanner")
  await take("fox-scan")
  home.kit.stow()
 var spot:Vector3=f.to_global(f.fishing_spots[1])
 set_foot(spot+Vector3.UP*.045);await frames(8);step(2.)
 check(home._station()=="fish","The pier keeps the interaction")
 home._interact();step(1.37)
 check(home.fishing.phase==home.fishing.Phase.READY and not link.nearby(),"Never intercept a cast")
 await take("fox-pier")
 home.fishing.close();step(.33)
 check(home.store.field_scans==pickups and home.store.botany==herbs and a.world.captain_credits==wallet,"No rewards, costs or discoveries from following")
 set_foot(gate+Vector3.UP*.042);await frames(6);home._interact()
 for i in 21:
  home._physics_process(.1);link._process(.1)
 step(1.)
 print("BOARD ",w.position," / ",link.fox.position," ",link.at_nest)
 check(not home.outside and link.shore.site<0 and not link.at_nest and link.fox.visible,"One companion returns with the pilot")
 check(link.fox.position.y<0. and link.fox.position.distance_to(w.position)<1.82 and link.travel.drop<.01,"Catch the returning lift, never plant on its hatch")
 check(home._station()=="dock_lift","A return trip is still accessible")
 for part in link.fox.find_children("*","GeometryInstance3D",true,false):
  check(part.layers==home.Exterior.CABIN_LAYER,"Do not leak a cabin part into the world")
 print("COMPANION_SHORE: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
