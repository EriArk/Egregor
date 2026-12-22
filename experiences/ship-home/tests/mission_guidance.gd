# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"

func edge(button:int,down:bool):
 var event:=InputEventJoypadButton.new()
 event.button_index=button;event.pressed=down
 root.push_input(event,true)

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://pin-test-"+str(Time.get_ticks_usec())
 ship._load_profile("traveller");await frames(10);ship._pause(false);ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var w=ship.walker
 var gps=ship.beacons
 var ring=ship.contact_ring
 f.reset(0);pc.open_departures();await frame("passengers");pc.close()
 pc.open_terminal();pc.open_service("jobs")
 check(not pc.items.any(func(r):return r.get("operation")=="release" or r.id=="orbit-release"),"No loose cancellation tickets")
 await frame("board");pc.close()
 pc.open_terminal();pc.open_service("stock")
 var parcel:int=pc.items.find_custom(func(r):return r.has("shipment") and r.shipment.source==0)
 if parcel>=0:pc.select(parcel);await frame("freight")
 pc.close()
 check(ship.beacons.freight_available(0),"Clerk has a live consignment")
 var target:int=a.target
 ship.store.survey_started=true;ship.store.tracked_job="fish/neri"
 await frames(8)
 check(gps.marker==ship._station_target("pilot") and a.target==target,"Shipboard pin guides to helm without plotting")
 ship.training.helm_seen=true;ship.training.dismiss_intro();w.sit();f.mode=f.Mode.FLYING;f.location+=Vector3(0,150,-380);f.sync_view();await frames(4)
 check(gps.marker.is_equal_approx(f.to_global(a.position_of(1))),"Flight target from the journal")
 var original_course:int=a.route
 var next_leg:Vector3=gps.objective({"goal":11,"key":"chart/11"})
 check(next_leg.is_finite() and gps.caption.begins_with("Jump") and a.route==original_course,"Cross-sector pin gives the first hop without a course change")
 var next:=4 # Veil signal, to port. The bow is still pointing at the orchard.
 var view:Basis=w.pilot_pivot.basis
 w.pilot_pivot.look_at(f.to_global(a.position_of(next)))
 press(JOY_BUTTON_X);check(a.target==next,"Tap selects the contact under free look")
 press(JOY_BUTTON_X);check(a.target==next,"Repeating a tap keeps the contact")
 w.pilot_pivot.rotation=Vector3(.4,0,0)
 press(JOY_BUTTON_X)
 check(a.target==next and a.reply=="No contact in sight","Empty sky leaves the selection alone")
 w.pilot_pivot.basis=view
 a.select(0);target=a.target
 edge(JOY_BUTTON_X,true);await frames(23)
 check(ring.visible and ring.subject==target and a.target==target,"Hold does not advance")
 Input.action_press("look_up");await frames(4)
 check(ring.selected==0 and ship.helm_sample(.016,false).axes==Vector2.ZERO,"Stick selects without steering")
 await frame("flight-wheel")
 Input.action_release("look_up");await frames(3)
 edge(JOY_BUTTON_X,false)
 check(not ring.visible and not a.cruise and a.target==target,"Re-centre cancels without changing the selected contact")
 edge(JOY_BUTTON_X,true);await frames(23)
 Input.action_press("look_up");await frames(3);edge(JOY_BUTTON_X,false)
 check(a.cruise and ship.helm_sample(.016,false).axes==Vector2.ZERO,"Release confirms cruise and suppresses held stick")
 Input.action_release("look_up");await frames(3)
 check(not ring.wait_stick,"Centred stick restores helm")
 if a.cruise:a.toggle_cruise()
 edge(JOY_BUTTON_X,true);await frames(22);a.select(next if next!=target else 1);await frames(3)
 check(not ring.visible and ring.elapsed<0,"Changed contact invalidates pending action")
 edge(JOY_BUTTON_X,false)
 a.select(0)
 edge(JOY_BUTTON_X,true);await frames(21)
 Input.action_press("pilot_up");await frames(3)
 check(ring.selected==0,"Left thumb also controls actions")
 edge(JOY_BUTTON_X,false)
 check(ship.helm_sample(.016,false).translate.is_zero_approx(),"Ignore held strafe on release")
 Input.action_release("pilot_up");await frames(3)
 if a.cruise:a.toggle_cruise()
 # Daily 59: directly above the edge of Echo Orchard's pad. Its
 # navigation point is behind the eye, but the deck is in sight.
 f.reset(1);f.mode=f.Mode.FLYING
 f.location=Vector3(.798835,-2.242825,-600.190735)
 f.attitude=Basis(Quaternion(.04964963,.950309,.212714836,-.221810877).normalized())
 f.sync_view()
 a.fuel=25.97899
 check(a.navigate_to(19) and not f.autopilot.resume(f),"Meridian Rift lies beyond remaining fuel")
 press(JOY_BUTTON_X)
 check(a.target==1 and f.destination==1 and a.route<0 and f.landing.offer(f),"Tap the visible apron to dock instead of following the unreachable route")
 f.reset(2);f.mode=f.Mode.FLYING;f.location=a.position_of(a.WARDEN)+Vector3.BACK*200.;f.sync_view()
 a.deployed=true
 press(JOY_BUTTON_X)
 check(a.target==a.WARDEN and a.lock_id==a.WARDEN and a.tracking(),"Tap a hostile in the sight to acquire a real weapons lock")
 a.seeker=.6
 press(JOY_BUTTON_X)
 w.pilot_pivot.rotation=Vector3(.4,0,0)
 press(JOY_BUTTON_X)
 check(a.lock_id==a.WARDEN and a.seeker==.6 and a.reply=="No contact in sight","Retapping or missing preserves seeker progress")
 w.pilot_pivot.basis=view
 f.reset(1);ship._leave_pilot();await preload("helm_wait.gd").settle(w);await frames(6)
 check(gps.marker.y<1. and gps.marker.distance_to(ship._station_target("lift"))<.2,"Follow the lift first")
 w.position=Vector3(0,ship.Art.LOWER_Y+.08,0)
 await frames(3)
 check(gps.marker.is_equal_approx(ship._station_target("dock_lift")),"Lower deck leads to airlock")
 ship._outside(true)
 w.position=ship._station_target("fish")+Vector3(1,.2,7)
 ship.message_time=0
 if shots!="":ship.foot.toggle_view()
 ship.training.dismiss_intro()
 await frames(12)
 check(gps.marker.is_equal_approx(ship._station_target("fish")),"Pin reaches the actual fishing pier")
 check(gps.providers.any(func(mark):return mark.ink==gps.GOLD),"Available story on shore")
 ship.kit.select_slot(1)
 edge(JOY_BUTTON_Y,true);await frames(4);Input.action_press("look_right");await frames(4)
 check(ship.foot.wheel and not gps.visible,"No pins over gear")
 await frame("tools")
 Input.action_release("look_right");await frames(3);edge(JOY_BUTTON_Y,false)
 await frames(4)
 check(ship.kit.slot==1 and ship.kit.badge.visible and ship.kit.badge.icon==ship.kit.ICONS[1],"Corner shows equipped gear")
 var touch:=InputEventScreenTouch.new()
 touch.position=ship.kit.badge.get_global_rect().get_center();touch.pressed=true
 root.push_input(touch,true);await frames(2)
 check(ship.foot.wheel and ship.foot.owner_key==-1,"Corner opens the touch selector")
 touch.position=root.get_visible_rect().size*.5+Vector2(0,-140);touch.pressed=false
 root.push_input(touch,true);await frames(3)
 check(ship.kit.slot==0 and not ship.foot.wheel,"Release over Hands on touch")
 ship.status.hide()
 await frame("pier")
 var sella=ship.orchard.objects.met
 if shots!="":
  if w.sight.active:ship.foot.toggle_view()
  var camera:=Camera3D.new();ship.add_child(camera)
  camera.global_position=sella.global_position+Vector3(-1.7,1.68,3.4)
  camera.look_at(sella.global_position+Vector3.UP*.91);camera.make_current()
  w.position=sella.global_position+Vector3(2.8,.2,-3.)
  await frames(5);await frame("story");camera.free();w.camera.make_current()
 var memory=ship.orchard.T.journey(a.world)
 memory.met=true
 gps.age=0.;await frames(3)
 check(not gps.providers.any(func(mark):return mark.point.distance_to(sella.global_position)<1.8),"No duplicate invitation once met")
 memory.erase("met")
 ship.store.survey_started=false;ship.store.tracked_job=""
 ship._outside(false);f.reset(f.lab.SITE);ship._outside(true)
 w.position=f.lab.keeper.global_position+Vector3(0,.1,3)
 await frames(10)
 check(not gps.marker.is_finite() and gps.providers.any(func(mark):return mark.ink==gps.LILAC),"Neri offers and clearing pin")
 ship.store.hare_started=true;ship.store.hare_note="seen";gps.age=0.;await frames(3)
 check(gps.providers.any(func(mark):return mark.ink==gps.LILAC and mark.deliver),"Hand-in replaces the invitation")
 ship.store.hare_note="filed";ship.store.survey_started=true;gps.age=0.;await frames(3)
 check(not gps.providers.any(func(mark):return mark.ink==gps.LILAC),"Active and finished research are not new offers")
 ship._pause(true)
 check(not gps.is_visible_in_tree() and not ship.job_tracker.is_visible_in_tree(),"Free-play guidance pauses with game")
 ship._pause(false)
 ship.queue_free();await process_frame;await process_frame
 print("MISSION GUIDANCE: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
