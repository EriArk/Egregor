# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)
# Bazaar's 1 m rig at pedestrian size 0.46, relative to the rendered SDK
# captain. A tall hat must never shorten the wearer's skeleton.
const BAZAAR_MODELS:=["Casual_Female","Kimono_Female","OldClassy_Male"]
func check_scale(actor:Node3D,model:String) -> void:
 var visual=actor.get_node("Chubrik")
 var expected:float=1.50*(.46/.48)*(ShipWalker.AVATAR_EYE_HEIGHT/.799)/1.8
 var rig:Skeleton3D=visual.rig
 var skull:=rig.get_bone_global_rest(rig.find_bone("Head")).origin
 var sole:=rig.get_bone_global_rest(rig.find_bone("Foot.L")).origin
 var distance:float=rig.to_global(skull).y-rig.to_global(sole).y
 check(is_equal_approx(distance,.565*expected),model+" skeleton relative to captain")
 check(visual.global_basis.get_scale().is_equal_approx(Vector3.ONE*expected),model+" relative to captain")

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://passage-"+str(Time.get_ticks_usec());home._load_profile("captain");home._pause(false)
 var f=home.flight;var a=f.avionics;var crew=home.passengers;var ap=f.autopilot
 check(crew.guests.is_empty(),"No decorative passengers")
 for model:String in BAZAAR_MODELS:
  var actor:=Node3D.new();root.add_child(actor)
  crew.Resident.dress(actor,model,Color.WHITE,crew.Resident.PASSENGER_HEIGHT)
  check_scale(actor,model);actor.queue_free()
 home.walker.sit();f.mode=f.Mode.FLYING
 a.select(a.Rescue.POD);f.location=a.position_of(a.target)+Vector3.RIGHT*18
 check(a.story_action("hail") and a.story_action("board"),"Board mission crew at capsule")
 check(crew.guests.size()==2 and crew.guests.has("lark/0"),"Manifest creates two original residents")
 for frame in 3:await physics_frame
 var helm=home.instruments
 helm.open("Chart");helm.open("Local");helm.chart.region=2;helm.chart.focus=17
 check(helm.chart.controls().has("Fly on autopilot"),"Atlas offers automatic passage to distant station")
 helm.chart.act(1)
 check(ap.destination==17 and home._leave_pilot(),"Engage passage and leave helm")
 await preload("helm_wait.gd").settle(home.walker)
 check_scale(crew.guests["lark/0"].node,"Casual_Female")
 var previous:Vector3=f.location
 home._physics_process(0.1)
 check(ap.destination==17 and (f.location!=previous or (ap.phase=="Aligning" and a.charge>0)),"Standing preserves autopilot movement or a stationary jump charge")
 var been:Dictionary={};var talk_seen:=false;var transit_seen:=false
 var initial_fuel:float=a.fuel
 for step in 7000:
  if step%4==0:
   crew.tick(0.4,true)
   for guest:Dictionary in crew.guests.values():
    if guest.state=="walking" and not been.has("walking"):check_scale(guest.node,"Casual_Female" if guest.label=="Lark engineer" else "OldClassy_Male")
    been[guest.state]=true
    if guest.speech>0:talk_seen=true
  f.tick(0.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if a.transit>0:transit_seen=true
  if ap.destination<0:break
 check(transit_seen and a.sector==2 and f.in_approach(a.CATALOG[17].site) and a.fuel<initial_fuel-2*a.JUMP_COST,"Adjacent jumps and cruise reach final pad: "+a.reply)
 check(f.mode==f.Mode.FLYING and f.velocity.is_zero_approx(),"Hold above pad for captain")
 # Allow both guests to use every shared facility, including the return walk.
 for i in 4800:
  crew.tick(0.1,true)
  for g:Dictionary in crew.guests.values():been[g.state]=true
  if a.world.eaten.size()==2 and crew.traveller=="":break
 check(talk_seen and been.has("walking") and been.has("aquarium") and been.has("water") and been.has("meal"),"Conversations and all three cabin visits: "+str(been))
 check(a.world.eaten.size()==2,"Each guest ate their own ration once")
 var engineer:Dictionary=crew.guests["lark/0"]
 home.walker.position=home.studio.mission_deck.saloon.to_global(Vector3(-1.19,0.04,-0.80))
 check(home._station()=="passenger","Guest is interactive from aisle")
 home._interact()
 check(crew.talking_to==engineer.label and engineer.bubble.visible,"Captain speaks to mission passenger")
 check(home.message.contains("Survivor") and engineer.bubble.text.contains("Lantern Biostation"),"First conversation explains the rescue destination")
 home._load_profile("captain");home._pause(false)
 check(a.world.eaten.size()==2 and crew.guests.size()==2,"Private rations and roster survive reload")
 f.reset(a.CATALOG[a.Rescue.INFIRMARY].site)
 check(a.story_action("land") and crew.guests.is_empty(),"Clinic receives both rendered passengers")
 check(a.world.valid_save(a.world.snapshot()),"Departed party leaves a valid manifest")
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*160
 check(ap.engage(f,1),"Engage local course")
 f.tick(0.1,Vector2.RIGHT,0,0,Vector2.ZERO,false)
 check(ap.destination<0,"Manual input takes helm")
 a.fuel=4
 check(not ap.engage(f,17) and ap.destination<0,"Fuel interlock before departure")
 a.fuel=a.TANK
 check(ap.engage(f,1),"Re-engage")
 a.enabled[0]=false;f.tick(0.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(ap.destination<0 and f.velocity.is_zero_approx(),"Disabled drive returns control at rest")
 home._load_profile("second");check(crew.guests.is_empty() and a.world.eaten.is_empty(),"Separate profile")
 if errors.is_empty():print("PASS: manifest residents, seat conversations, galley water and private meals, tank visits, two shift jumps unseated, approach hold, manual takeover.")
 quit(0 if errors.is_empty() else 1)
