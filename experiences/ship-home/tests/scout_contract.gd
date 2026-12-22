# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var issues:Array[String]=[]
func check(ok:bool,label:String) -> void:
 if not ok:issues.append(label);push_error(label)
func press(key:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=key;e.pressed=down;root.push_input(e,true)
func _initialize() -> void:run.call_deferred()
func fly_strip(id:int,row:int,reverse:bool=false,height:float=60.0) -> void:
 var f=home.flight;var s=f.avionics.world.survey
 var cell:float=s.cell_size(id)
 var center:Vector3=f.Regions.contact_position(id,0)+f.ISLAND_CENTER
 var dir:float=-1 if reverse else 1
 f.mode=f.Mode.FLYING;f.attitude=Basis.looking_at(Vector3.RIGHT*dir)
 f.location=center+Vector3(-dir*cell*2.55,height,row*cell)
 f.throttle=1;f.velocity=Vector3.RIGHT*dir*22
 for i in ceili(cell*5.1/1.1):f.tick(0.05,Vector2.ZERO,0,0,Vector2.ZERO,false)

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://scout-"+str(Time.get_ticks_usec())
 home._load_profile("scout");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;var a=f.avionics;var r=f.Regions;var pc=home.computer
 var generated:Dictionary=r.Generator.build(r.Generator.CLUSTERS,3,33,16)
 check(generated==r.frontier,"Stable seed reproduces full generated catalogue")
 check(r.CONTACTS[34].p==Vector3(-16579,105,-13569) and r.CONTACTS[36].p==Vector3(-47,-66,24614),"Published island bearings stay fixed")
 for id:int in generated.markers:
  var key:String=generated.markers[id].key
  var found:=root.get_tree().get_nodes_in_group(&"field_scan_targets").any(func(marker):return marker.key==key)
  check(found and not preload("res://scripts/field_catalogue.gd").entry(key).is_empty(),"Landing instrument linked to scanner and journal")
 check(r.passage(0,3)==[1,2,3] and r.passage(3,0)==[2,1,0],"New cluster reached through the existing corridor")
 for id:int in generated.terrain:
  check(f.chart_islands.has(id) and r.BERTH_CONTACT[r.CONTACTS[id].site]==id,"Real island, terrain and landing berth")
  check(f.location.distance_to(r.contact_position(id,0))>50000,"Generated region has its own flight space")
  for other:int in generated.terrain:
   if id!=other:check(r.CONTACTS[id].p.distance_to(r.CONTACTS[other].p)>r.CRUISE_SPEED*120,"Island crossings take minutes")
 # Upgrade a live v1-format world with one cargo lot already aboard.
 var cargo_key:String=a.world.jobs.keys()[0]
 a.world.load_freight(cargo_key,a.world.jobs[cargo_key].source)
 var old:Dictionary=a.world.snapshot();old.schema=1;old.erase("survey")
 for group in ["jobs","ports","ships","tenders"]:
  for key:String in old[group].keys():
   if int(key)>=33:old[group].erase(key)
 var migrated:Dictionary=a.Director.upgrade_save(JSON.parse_string(JSON.stringify(old)))
 check(a.Director.valid_save(migrated) and migrated.jobs[cargo_key].owner==a.Director.CAPTAIN,"Legacy snapshot retains the captain's cargo")
 var broken:Dictionary=old.duplicate(true);broken.ports.erase("0")
 check(not a.Director.valid_save(a.Director.upgrade_save(broken)),"Damaged original port stays invalid")
 f.reset(4);f.mode=f.Mode.FLYING;f.location=f.BERTHS[4]+Vector3.UP*2000;f.sync_view()
 a.plot(33);f.attitude=Basis.looking_at(a.jump_axis());a.jump()
 for i in ceili((4.25+a.SHIFT_TIME)*20):f.tick(0.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(a.sector==3 and a.target==33 and a.fuel==78,"Cross from Cinder to Sounding House on one shift charge")
 f.location=f.BERTHS[16]+Vector3(0,12,10);f.sync_view()
 f.interact();f.interact()
 for i in 220:
  if f.mode==f.Mode.BERTH:break
  f.tick(0.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.berth==16 and f.mode==f.Mode.BERTH,"Request real clearance and land at the hydrography station")
 check(f.sector_nodes[3].visible and not f.sector_nodes[0].can_process(),"Only local cluster geometry is active")
 home._outside(true);var room=f.station_rooms[16]
 home.walker.global_position=room.to_global(Vector3(0,0.1,23.1))
 check(home._station()=="survey_desk","Reach the survey counter in Sounding House")
 press(JOY_BUTTON_X)
 check(pc.visible and pc.action.text=="Accept","Survey counter opens the local commissions")
 var before:int=a.target
 press(JOY_BUTTON_B)
 var s=a.world.survey;var id:int=s.active
 check(id==34 and a.target==before and home.store.tracked_job=="chart/"+str(id),"Pin the survey and wait for a route")
 pc.activate()
 check(home.paused and home.menu.page=="journal","Active survey opens in journal")
 home.menu.journal.trigger(1);home.menu.journal.trigger(0);home.menu.back()
 check(a.target==34,"Plot the survey entry explicitly")
 if id<0:quit(1);return
 press(JOY_BUTTON_A);home._outside(false)
 fly_strip(id,0,false,150);check(s.mask==0,"Insufficient scanner resolution above ceiling")
 fly_strip(id,0,false,14);check(s.mask==0,"Low transit does not count")
 a.enabled[2]=false;fly_strip(id,0);a.enabled[2]=true;check(s.mask==0,"Unpowered sensor cannot map terrain")
 fly_strip(id,0);var first:int=s.mask
 check(first!=0 and not s.ready(),"First swath covers a limited area")
 fly_strip(id,0,true);check(first==s.mask,"Reversing over the same strip gives no additional cells")
 for i in 30:s.update_pass(f,f.location,f.location)
 check(first==s.mask,"Hovering gives no coverage")
 check(home.store.save(home.rows),"Save partial coverage")
 home._load_profile("visitor");check(a.world.survey.active==-1,"Commission belongs to its captain")
 home._load_profile("scout");home._pause(false);f.reset(16);s=a.world.survey
 check(s.active==id and s.mask==first,"Return to saved footprint")
 for row in [-2,2,-1,1]:fly_strip(id,row)
 check(s.ready() and not s.file(15),"Complete map only files with its commissioning base")
 home.walker.sit();a.select(id);home.instruments.open("Local")
 home.instruments.chart.focus=id
 for i in 3:await process_frame
 check(home.instruments.chart.visible and home.instruments.chart.is_detail(),"Survey footprint accessible in the flight atlas")
 home.instruments.clear()
 f.reset(16);pc.open_survey_desk();check(pc.action.text=="File chart","Return to the same survey office")
 var pay_before:int=a.world.captain_credits
 var office_before:int=a.world.ports["33"].credits
 home.store.writable=false;pc.activate()
 check(s.ready() and a.world.captain_credits==pay_before and a.world.ports["33"].credits==office_before,"Save failure rolls back chart and fee")
 home.store.writable=true
 pc.activate();check(s.active==-1 and s.reports.has(str(id)),"Filed once")
 check(a.world.captain_credits==pay_before+a.world.CHART_FEE and a.world.ports["33"].credits==office_before-a.world.CHART_FEE,"Chart funded by the issuing office")
 pc.close()
 var book=preload("res://scripts/seeker_index.gd").new()
 book.compile(home)
 check(book.facts["chart/34"].text.contains("reservoir"),"Library retains geographic finding")
 home._pause(true);home.menu.open_wiki();home.menu.wiki.illustrated()
 var lib=home.menu.wiki.library
 lib.pick(4);lib.cursor=lib.rows.find(lib.book.facts["chart/34"]);lib.refresh()
 check(lib.practice.visible and lib.practice.text.begins_with("Track "),"Filed chart offers an explicit route")
 lib.train()
 check(a.target==34 or a.arrival_target==34,"Navigate back to surveyed island")
 home._pause(false)
 home._load_profile("scout");check(a.world.survey.reports.has("34") and not a.world.survey.take(34,33),"Filed reports survive relaunch")
 check(a.world.captain_credits==pay_before+a.world.CHART_FEE,"Chart payment survives reload")
 if issues.is_empty():print("PASS: generated cluster, legacy cargo, gamepad survey desk, flight swaths, report delivery and atlas.")
 quit(0 if issues.is_empty() else 1)
