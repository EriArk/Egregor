# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"

func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 var c=h.avatar_client
 c.appearance_changed.disconnect(h._appearance)
 c.unavailable.disconnect(h._identity_lost);c.disconnect_host()
 h.store.directory="user://locker-"+str(Time.get_ticks_usec())
 h._load_profile("locker-test");h._pause(false);h.training.dismiss_intro()
 preload("cargo_fixture.gd").fit(h)
 for j in 12:await physics_frame
 var m=h.menu
 var bag=m.pockets
 var locker=h.store.locker
 h.galley.life.meals={"greens":4}
 h.walker.vitals.energy=10
 h.store.bloom_pack=[3,0,0]
 c.inventory={"player_id":"test","stock":[{"kind":"material","sku":"Plastic","units":5},{"kind":"garment","sku":"captain.hat","units":1}]}
 c.profile_id=h.profile;c.inventory_profile=h.profile
 var ok:=JOY_BUTTON_A if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_B
 hit(JOY_BUTTON_START);hit(JOY_BUTTON_RIGHT_SHOULDER)
 bag.filter("Meals")
 check(bag.choices==["eat","stow","discard"],"Meal actions "+str(bag.choices))
 await shot("pocket-meals")
 hit(ok)
 check(h.galley.life.meals.greens==3 and h.walker.vitals.energy>10,"Eat directly from bag")
 hit(JOY_BUTTON_X)
 check(h.galley.life.meals.greens==2 and locker.count("meal","greens")==1,"Stow exactly one portion")
 hit(JOY_BUTTON_Y)
 check(bag.actions[1].get_rect().end.y<553,"Double click cannot discard")
 hit(ok)
 check(h.galley.life.meals.greens==2 and bag.confirming.is_empty(),"Default Keep")
 hit(JOY_BUTTON_Y);hit(JOY_BUTTON_DPAD_RIGHT);hit(ok)
 check(h.galley.life.meals.greens==1,"Confirm disposal of one")
 bag.filter("Materials")
 check(bag.shown[0].id=="crown-0","Picked nectar in bag")
 hit(ok)
 check(h.store.bloom_pack[0]==2 and locker.count("bloom","0")==1,"Reserves stay out of auto-use")
 bag.choose(1);hit(ok)
 check(bag.shown[bag.index].units==4 and locker.count("material","Plastic")==1,"One placement, one balance")
 check("discard" not in bag.choices,"No destruction of server stock")
 await shot("pocket-cargo")
 var copy=h.Store.new();copy.directory=h.store.directory;copy.load_home(h.profile)
 check(copy.locker.held==locker.held,"Locker survives reload")
 copy.load_home("another");check(copy.locker.held.is_empty(),"Another profile never inherits storage")
 hit(JOY_BUTTON_START)
 var pc=h.computer
 pc.open(1,0)
 for key in [["meal","greens"],["material","Plastic"],["bloom","0"]]:
  var i:int=pc.items.find_custom(func(row):return row.get("locker")==key)
  check(i>=0,"Cargo row "+key[1])
  if i<0:continue
  pc.select(i)
  if pc.parts_button.visible:pc.review_parts()
  else:pc.activate()
 check(locker.held.is_empty() and h.galley.life.meals.greens==2 and h.store.bloom_pack[0]==3,"Take items back")
 pc.close()
 var previous=locker.held.duplicate()
 var path:String=h.store.directory
 h.store.directory=h.store.path()
 var problem:String=locker.move(h,"meal","greens",1)
 h.store.directory=path
 check(problem!="" and previous==locker.held and h.galley.life.meals.greens==2,"Failed write rolls back both containers")
 print("POCKET ACTIONS: ","PASS" if errors.is_empty() else str(errors))
 quit(errors.size())
