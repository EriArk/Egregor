# SPDX-License-Identifier: GPL-3.0-or-later
extends "flight_modes.gd"
## Real cockpit, private captain, optional 3D captures on a graphical runner.
var output:=OS.get_environment("SHIP_SCENERY_SHOTS")

func capture(name:String)->void:
 if output=="" or DisplayServer.get_name()=="headless":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(output.path_join(name+".jpg"),.96)==OK,name)

func run()->void:
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 var user:="first-light-"+str(Time.get_ticks_usec())
 home.store.directory="user://"+user
 home._load_profile(user)
 preload("cargo_fixture.gd").fit(home)
 home._pause(false)
 var f=home.flight
 var a=f.avionics
 var helm=home.instruments
 var guide=f.guidance
 var beacon:int=f.Regions.BEACON
 var fragment:int=f.Regions.Optical.FRAGMENT
 var h=home.harbour
 var w=home.walker
 var chart=helm.chart
 var filepath:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if filepath!="":
  check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(filepath))),"Install local test pilot")
 w.sit();await frames(14)
 f.reset(2);f.mode=f.Mode.FLYING
 home.training.dismiss_intro()
 f.location=a.position_of(beacon)+Vector3(0.,0.,40.)
 a.select(beacon)
 check(not h.begin(home),"No visit until the optical reply")
 check(a.optical.answer(a),"Get a fragment")
 check(not h.begin(home),"Wait for the reply")
 a.update_traffic(1.6)
 var berth:Vector3=f.location
 var fuel:float=a.fuel
 var eye=w.camera.environment
 var mask:int=w.camera.cull_mask
 helm.show_fragment()
 check(chart.is_fragment(fragment) and chart.controls()[0]=="Ride lightstream","Chart links the hidden harbour")
 await capture("chart")
 # Use the real button hit area and ordinary input routing.
 if output!="" and DisplayServer.get_name()!="headless":
  var touch:=InputEventScreenTouch.new()
  touch.position=chart.ui_offset()+chart.row(0).get_center()*chart.ui_scale()
  touch.pressed=true;root.push_input(touch,true)
  touch.pressed=false;root.push_input(touch,true)
 else:chart.act(0)
 check(h.active,"Enter the current: "+a.reply)
 if not h.active:quit(1);return
 await frames(62)
 await capture("passage")
 await frames(232)
 await capture("arrival")
 await frames(122)
 await capture("landing")
 await frames(79)
 check(h.visiting and not w.seated and w.is_on_floor(),"Walk off at the pier")
 check(h.port.citizens.size()==3 and h.port.boats.size()==6,"Three keepers and three convoys")
 await capture("quay")
 var park:=func(at:Vector3,yaw:float):
  w.global_position=h.ORIGIN+at+Vector3.UP*.04;w.velocity=Vector3.ZERO
  w.yaw=yaw;w.pitch=-.125;w.reset_physics_interpolation()
  await frames(12)
 await park.call(Vector3(0,0,2.),0.)
 check(h.cue()=="lumi/talk/0","Approach Miri")
 tap(home.prompts.USE_BUTTON)
 await frames(3)
 check(h.conversation==0 and a.world.lumi_market.is_empty(),"Talk without committing")
 await capture("miri")
 tap(home.prompts.USE_BUTTON)
 await frames(3)
 var to:=int(a.world.lumi_market.get("to",0))
 check(to in [1,2],"Accept the free spool")
 if not to:quit(1);return
 var saved:Dictionary=JSON.parse_string(JSON.stringify(home.store.region_state))
 check(h.Trade.valid(saved.lumi_market,int(saved.now)),"Spool ledger validates")
 check(a.Director.valid_save(saved),"Spool survives JSON")
 var reloaded=home.store.get_script().new()
 reloaded.directory=home.store.directory
 reloaded.load_home(user)
 check(reloaded.region_state.get("lumi_market",{}).get("to",0)==to,"Reload delivery from disk")
 var bad:=saved.duplicate(true)
 bad.lumi_market.to=3
 check(not a.Director.valid_save(bad),"Reject damaged delivery")
 var stamp:int=a.world.lumi_market.parcel
 await park.call(Vector3(-8.4,0,-5.47),1.00)
 check(w.is_on_floor(),"Left bridge is walkable")
 await capture("gardens")
 await park.call(Vector3(8.4,0,-5.47),-1.00)
 check(w.is_on_floor(),"Right bridge is walkable")
 await capture("sails")
 await park.call(Vector3(19.4,0,-12.77),-.96)
 await capture("taro")
 await park.call(Vector3(-19.4,0,-12.77),.96)
 await capture("seli")
 h.use("lumi/trade/"+str(to))
 check(a.world.lumi_market.has("to"),"A stale cue cannot deliver at a distance")
 await park.call(h.Port.TRADERS[to]+Vector3(0,0,1.46),0.)
 h.use(h.cue());h.use(h.cue())
 check(not a.world.lumi_market.has("to") and home.store.drift.stock.get("quartz")==1,"Spool consumed for actual hold cargo")
 var cost:String=h.Trade.COST[to]
 var gain:String=h.Trade.GOODS[to]
 h.use(h.cue());h.use(h.cue())
 check(not home.store.drift.stock.has(gain),"No free trades")
 home.store.drift.stock[cost]=2
 var directory:String=home.store.directory
 home.store.directory=home.store.path()
 h.use(h.cue());h.use(h.cue())
 check(not home.store.drift.stock.has(gain) and home.store.drift.stock[cost]==2 and not h.Trade.served(a.world,to),"Failed save preserves both holds")
 home.store.directory=directory
 for i in 2:h.use(h.cue());h.use(h.cue())
 check(home.store.drift.stock.get(gain)==1 and home.store.drift.stock.get(cost)==1,"Each consignment only once")
 await frames(2)
 check(not h.port.bales[to].visible,"Empty stall after trade")
 a.world.advance(h.Trade.PERIOD-h.Trade.phase(a.world.now,to),a.sector)
 h.step(.01)
 check(h.port.bales[to].visible and h.port.boats[2*to].position.distance_to(h.Port.MOORS[to])<.34,"Restock when boat moors")
 check(h.Trade.batch(a.world.now,0)>=stamp,"Monotone clock")
 await park.call(Vector3(0,0,-4.4),PI)
 await capture("pier")
 w.global_position=h.ORIGIN+Vector3.DOWN*4.
 await frames(4)
 check(h.local().distance_to(h.Port.SPAWN)<.25,"Safety catch below decks")
 await park.call(h.Port.LIFT,PI)
 await capture("return")
 tap(home.prompts.USE_BUTTON)
 check(not h.active and w.seated and w.pilot_camera.current and w.camera.environment==eye and w.camera.cull_mask==mask,"Restore helm and camera")
 check(f.location.distance_to(berth)<.1 and is_equal_approx(fuel,a.fuel),"Return to original rendezvous for free")
 await frames(5)
 check(h.begin(home),"Can revisit")
 if h.active:
  tap(home.prompts.USE_BUTTON)
  check(h.visiting,"Skip approach")
  await frames(5)
  for site in [1,2]:
   var path:Vector3=h.Port.DISKS[site].normalized()
   await park.call(path*7.,atan2(-path.x,-path.z))
   Input.action_press("walk_forward");Input.action_press("walk_key_forward")
   await frames(226)
   Input.action_release("walk_forward");Input.action_release("walk_key_forward")
   check(h.local().dot(path)>18. and w.is_on_floor(),"Walk across bridge "+str(site))
   tap(JOY_BUTTON_BACK)
   check(h.local().distance_to(h.Port.SPAWN)<.25,"Return to the pier with Select")
  home._pause(true)
  check(home.menu.visible,"Pause at harbour")
  home._pause(false);h.finish()
 f.reset(0)
 check(a.sector!=1 and beacon in a.chart_contacts(1) and beacon not in a.contacts(),"Only the fixed beacon enters remote charts")
 helm.show_fragment()
 check(chart.controls()[0]=="Plot to beacon","Plot first while parked")
 chart.act(0)
 check(a.arrival_target==beacon and a.route>=0,"Plot a normal approach")
 a.clear_course()
 f.mode=f.Mode.FLYING
 f.location+=Vector3.UP*300.
 helm.show_fragment()
 check(chart.controls()[0]=="Fly to beacon","Remote guidance from Places")
 chart.act(0)
 check(f.autopilot.active() and f.autopilot.destination==beacon,"Keep the beacon as the final contact")
 for i in 6800:
  if not f.autopilot.active():break
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(a.sector==1 and a.target==beacon and a.optical.in_range(a) and a.optical.departure_issue(a)=="","Pilot returns ready to travel: "+a.reply)
 home.queue_free()
 await process_frame
 print("LUMI HARBOUR: ","PASS" if failures.is_empty() else str(failures))
 quit(0 if failures.is_empty() else 1)
