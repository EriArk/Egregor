# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)
func press() -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=JOY_BUTTON_B;event.pressed=down;root.push_input(event,true)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://hunt-"+str(Time.get_ticks_usec());home._load_profile("tracker")
 home._pause(false);home.flight.reset(1);home._outside(true)
 var hare=home.hare
 var walker=home.walker
 walker.global_position=hare.to_global(Vector3(-5,0.04,6))
 for frame in 8:await physics_frame
 for i in hare.TRAIL.size():
  var destination:Vector3=hare.target()
  var direction:Vector3=destination-walker.global_position
  walker.yaw=atan2(-direction.x,-direction.z)
  Input.action_press("walk_forward")
  for frame in 200:
   if walker.global_position.distance_to(destination)<1.1:break
   await physics_frame
  Input.action_release("walk_forward")
  for frame in 8:await physics_frame
  check(walker.is_on_floor() and home._station()=="hare_tracks","reachable track "+str(i))
  press()
 check(hare.animal.visible,"Trail reveals animal")
 walker.global_position=hare.target();walker.velocity=Vector3.RIGHT*3
 hare.tick(0.1);check(hare.prompt()=="","Moving quickly startles animal")
 walker.velocity=Vector3.ZERO;hare.tick(3.0);walker.global_position=hare.target()
 check(home._station()=="hare_observe","Quiet approach")
 press();check(home.store.hare_note=="seen" and home.store.hunts.is_empty(),"Nonlethal journal entry")
 press()
 var today:int=home.garden.today()
 check(home.store.hunts.get("reedhare",{}).get("days",[])==[today],"Durable pending meat and hide")
 home.store.load_home("tracker");hare.set_site(1)
 check(hare.prompt()=="" and not hare.trail.visible,"Daily limit after reload")
 home.flight.reset(home.flight.lab.SITE);home._outside(true);home.survey.open();home.survey.activate()
 check(home.store.hare_note=="filed","Submit sighting to biologist")
 home.survey.close();home._outside(false)
 home.computer.open();home.computer.select_page(home.computer.JOURNAL)
 check(home.computer.items.any(func(row):return row.id=="hare-note" and "Report filed" in row.measure),"Filed report in atlas")
 var player:="12345678-1111-4222-9333-123456789012"
 client.supported=true;client.profile_id="tracker";client.inventory_profile="tracker"
 client.inventory={"player_id":player,"hunting":true}
 home.sync_samples()
 check(client.pending.get(str(client.serial),{}).get("sample",[])==["tracker","reedhare",today,player],"Bound inventory delivery")
 home.sample_sent(["tracker","reedhare",today,player],player,"")
 check(home.store.hunts.reedhare.days.is_empty(),"Receipt drains queue")
 print("PASS: tracks, spook, observation, hunt, journal and transfer" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
