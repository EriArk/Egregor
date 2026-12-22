# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"
## The actual chamber on the lower deck. No profile, account or stock from
## a real player. Includes cashless use without cargo and stale mixed lots.
const L=preload("res://scripts/game_language.gd")
const Load=preload("res://scripts/splitter_load.gd")
const Catch=preload("res://scripts/shore_catch.gd")
var panel
var folder:=OS.get_environment("DECK_DEVICE_SHOTS")

func capture(id:String):
 if folder=="" or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(folder.path_join("splitter-"+id+".png"))==OK,id)

func point(rect:Rect2,touch:=false):
 for down in [true,false]:
  var where:Vector2=panel.get_global_transform_with_canvas()*rect.get_center()
  if touch:
   var e:=InputEventScreenTouch.new();e.index=0;e.position=where;e.pressed=down
   root.push_input(e,true)
  else:
   var e:=InputEventMouseButton.new();e.position=where;e.global_position=where
   e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
   root.push_input(e,true)
 await tick()

func find(kind:String,sku:String="",token:String="")->int:
 return panel.entries.find_custom(func(row):return row.kind==kind and (sku=="" or row.sku==sku) and (token=="" or row.token==token))

func load_home():
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 await tick()

func chamber():
 if home.computer.visible:home.computer.close()
 check(home.approach_station("splitter") and home._station()=="splitter","Reach the lower deck")
 press(JOY_BUTTON_X);await tick()
 check(home.computer.visible and panel.visible,"Open on foot")

func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 var s=home.store
 s.directory="user://split-batch-"+str(Time.get_ticks_usec())
 await load_home()
 var a=home.flight.avionics
 var pc=home.computer
 panel=pc.splitter
 var slots=a.world.devices
 a.fuel=0.;s.drift.stock.ice=2
 await chamber()
 check(panel.entries.is_empty() and not slots.online() and pc.wallet.total()==0,"No credit or usable supplies")
 press(JOY_BUTTON_RIGHT_STICK);await tick()
 check(panel.guide,"Open comparison without loading an item")
 await capture("guide")
 press(JOY_BUTTON_B);await tick()
 check(panel.armed and a.fuel==0 and not s.splitter_trial_used,"Preview sample only")
 press(JOY_BUTTON_A);await tick()
 check(not panel.demo and not panel.armed and a.fuel==0.,"Leave without consuming one-off sample")
 await point(panel.GUIDE,true);await point(panel.GUIDE_ITEM,true)
 check(panel.armed,"Real touch in viewport")
 home.rows.append({});panel.apply();home.rows.pop_back()
 check(a.fuel==0. and s.splitter_trial_used==false,"Failed demo write grants nothing")
 panel.apply();panel.apply();panel.apply();panel._process(2.)
 check(a.fuel==2. and s.splitter_trial_used and s.drift.stock.ice==2,"Demo processed once")
 pc.close();await load_home()
 check(a.fuel==2 and s.splitter_trial_used,"Demonstration persisted for this profile")
 await chamber();panel.show_guide();panel.try_sample()
 check(not panel.armed and panel.guide,"No repeat demonstration even without supplies")
 panel.cancel();panel.cancel()
 var before:Dictionary=s.personal_modules.duplicate()
 check(slots.exchange(home,"cargo",slots.FACTORY.cargo)!="" and before==s.personal_modules,"A stale device must not eat a controller")
 slots=a.world.devices
 check(slots.exchange(home,"cargo",slots.FACTORY.cargo)=="","Refit cargo")
 a.fuel=6.;s.drift.stock.hull_scrap=2;s.drift.stock.relay=3
 a.navigate_to(2)
 await chamber()
 check(not panel.entries.is_empty(),"Online stock")
 if panel.entries.is_empty():quit(1);return
 var ice:=find("salvage","ice")
 var scrap:=find("salvage","hull_scrap")
 panel.pick(ice)
 press(JOY_BUTTON_LEFT_SHOULDER);await tick()
 check(panel.quote.after==22. and panel.units==2 and panel.route_need()>22,"A jump alone does not pay for the approach")
 await capture("jump")
 panel.suggest("route")
 check(panel.quote.after>=panel.route_need() and panel.basket.size()==2,"Automatic mixed proposal")
 check(not panel.basket.has(find("salvage","relay")) and a.fuel==6,"Keep valuable items and wait")
 panel.focus_item(scrap)
 await point(panel.ADD)
 check(panel.quote.after==26. and panel.quote.lines.size()==2 and s.drift.stock.hull_scrap==2,"Manually top up to 26")
 await capture("load")
 await point(panel.APPLY)
 check(panel.armed and not panel.art.visible and panel.quote.lines.size()==2,"Explicit review")
 await capture("review")
 s.drift.stock.ice=1
 panel.apply()
 check(not panel.armed and a.fuel==6. and s.drift.stock.hull_scrap==2,"All-or-nothing stale stack")
 s.drift.stock.ice=2;panel.load_stock("ice")
 panel.fill_to(22)
 panel.change(2);panel.focus_item(scrap);panel.change(2)
 panel.apply()
 home.rows.append({});panel.apply();home.rows.pop_back()
 check(s.drift.stock.ice==2 and s.drift.stock.hull_scrap==2 and a.fuel==6,"Two-stack rollback on save failure")
 panel.apply();panel.apply();panel.apply()
 if DisplayServer.get_name()!="headless":
  check(panel.view!=null,"A real view into the lower deck")
  for frame in 9:await process_frame
  await capture("pulse")
 panel._process(2.)
 check(a.fuel==26. and s.drift.stock.ice==0 and s.drift.stock.hull_scrap==0,"One button cannot consume the same lot twice")
 pc.close();await load_home()
 check(a.fuel==26. and s.drift.stock.ice==0 and s.drift.stock.hull_scrap==0,"Both stacks and tank persist")
 var fish:=Catch.specimen(1,6.)
 var tank:=Catch.specimen(1,4.);tank.place="tank"
 var transfer:=Catch.specimen(1,7.);transfer.destination="another-place"
 s.fish.assign([fish,tank,transfer])
 s.botany.sunbell={"last":4,"days":[1,2,3,4],"targets":{"2":"remote"}}
 s.shelf_id="sunbell/1";s.locker.held["material/paint"]=3
 home.galley.life.pantry.milk=3
 await chamber()
 check(find("fish","",tank.id)==-1 and find("fish","",transfer.id)==-1,"Protect tank and network duplicates")
 check(find("herb","sunbell","1")==-1 and find("herb","sunbell","2")==-1,"Protect shelf and bound samples")
 var herb:=find("herb","sunbell","4")
 var catch_idx:=find("fish","",fish.id)
 var meal:=find("pantry","milk")
 check(catch_idx>=0 and herb>=0 and meal>=0 and find("material")==-1,"Use real local sources only")
 if catch_idx<0 or herb<0 or meal<0:quit(1);return
 var items:Dictionary=Load.suggest(home,panel.entries,90.)
 check(not items.has(herb) and not items.has(catch_idx) and items.get(meal,0)==2,"No rare items, keep the last ingredient")
 panel.pick(herb);panel.change(1);panel.focus_item(catch_idx);panel.change(1);panel.focus_item(meal);panel.change(2)
 panel.apply();home.rows.append({});panel.apply();home.rows.pop_back()
 check(s.fish.size()==3 and s.botany.sunbell.days.size()==4 and home.galley.life.pantry.milk==3 and a.fuel==26,"Rollback identity, harvest and pantry")
 panel.apply();panel.apply();panel._process(2.)
 check(s.fish.size()==2 and s.shelf_id=="sunbell/1" and s.botany.sunbell.days==[1,2,3] and s.botany.sunbell.last==4 and home.galley.life.pantry.milk==1 and a.fuel==31,"Spend only the selected specimens")
 pc.close();await load_home()
 check(a.fuel==31 and s.fish.size()==2 and s.botany.sunbell.days.size()==3 and s.field_memory.has("sample/glassfin"),"Field record survives conversion")
 a.fuel=99.5;s.drift.stock.ice=10000;s.drift.stock.hull_scrap=3
 await chamber()
 var fill:=Load.suggest(home,panel.entries,100.)
 check(fill.size()==1 and fill.get(find("salvage","hull_scrap"))==1,"Avoid unnecessary loss near tank cap")
 for item in panel.entries:check(item.rate>0 and item.rate<=8 and (item.rate==8)==(item.sku=="ice"),"Ice is most efficient")
 panel.suggest("port")
 check(panel.note=="Dock to refuel" and a.fuel==99.5,"At pump with no transfer")
 pc.close()
 print("SPLITTER LOAD: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
