# SPDX-License-Identifier: GPL-3.0-or-later
extends "fishing.gd"

func run() -> void:
 await prepare_angler()
 var f=home.flight;var w=home.walker;var game=home.fishing
 var site:int=f.fishery_berth
 check(site==9,"Reedwater berth")
 f.reset(site);home.store.berth=site;home._outside(true)
 var bay=f.fishery
 w.global_position=bay.parent.to_global(bay.EXPORT+Vector3(0,-.784,-.98))
 await frames(5)
 check(bay.active and bay.crew.size()>=4 and bay.boats.size()>=4,"Active shift and fleet")
 check(home._station()=="catch_exchange","Ice house counter")
 home._interact()
 check(home.computer.page in [home.computer.WAREHOUSE,home.computer.SHARED_FREIGHT],"Wholesaler opens local warehouse")
 home.computer.close()
 var world=f.avionics.world
 var old:int=world.ports["18"].stock[0]
 world.ports["18"].stock[0]=0;bay.clock_sample=-1;bay.tick(world,18,true)
 check("0 AVAILABLE" in bay.catch_count.text and not bay.bins[0].visible,"Empty stock removes the export crates")
 world.ports["18"].stock[0]=old
 for reach:float in [4.,11.,16.]:
  var fish:=Catch.specimen(site,reach)
  check(Catch.valid_stock([fish]) and fish.species==("glassfin" if reach<9.5 else ("ribbon" if reach>=14. else "loach")),"Delta reach and stock validation")
 if await walk_and_land(site):
  check(game.specimen.species=="loach","Middle cast catches a loach")
  await shot("delta-catch")
  press(JOY_BUTTON_B);press(JOY_BUTTON_A)
  check(home.store.fish.size()==1,"Keep the delta catch")
  home._outside(false);check(not bay.active,"Suspend shore staff after departure")
  home._load_profile("angler")
  check(home.store.fish.size()==1 and home.store.fish[0].site==site,"Delta livewell survives reload")
 print("REEDWATER: ","PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
