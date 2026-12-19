# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Y=preload("res://scripts/yard_catalog.gd")
const R=preload("res://scripts/egregore_regions.gd")
const G=preload("res://scripts/drift_generator.gd")

func resources():
 for seed_value in range(25):
  var fields:Array=R.fields if seed_value==0 else G.build(R.settled,R.NAMES,str(seed_value))
  var inventory:={}
  for row in fields:
   if not inventory.has(row.sector):inventory[row.sector]={}
   for node in row.plan.nodes:
    inventory[row.sector][node.sku]=true
    check(Y.NAMES.has(node.sku) and Y.COLORS.has(node.sku),"Every node has a cargo icon")
   check(row.plan.resources.size()==2,"Two secondary deposits per field")
  for id in inventory:
   check(inventory[id].has_all(Y.VEINS+Y.SALVAGE),"Regional coverage of all six additional materials")
 for sku in Y.NAMES:check(not Y.uses(sku).is_empty(),"Every cargo type has a use at a yard")

func button(code:int):
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=code;event.pressed=down
  root.push_input(event,true)

func run():
 resources()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://yard-"+str(Time.get_ticks_usec());h._load_profile("trial");h._pause(false)
 preload("cargo_fixture.gd").fit(h)
 await frames(5)
 var pc=h.computer
 var a=h.flight.avionics
 var hold=h.store.drift
 var world=a.world
 h.flight.reset(0)
 for sku in Y.VEINS+Y.SALVAGE:
  var found:=false
  for field in R.fields:
   for site in field.plan.nodes:
    if site.sku!=sku:continue
    check(hold.collect(h,site)=="" and hold.stock.get(sku)==1,"Harvest "+sku)
    check(hold.collect(h,site)!="" and hold.stock[sku]==1,"No second harvest on cooldown")
    found=true;break
   if found:break
  check(found,"Harvestable "+sku)
 var at:Dictionary=world.ports["0"]
 var cash:int=at.credits
 var supply:int=at.stock[2]
 pc.open(1,0)
 var copper:int=pc.items.find_custom(func(row):return row.get("salvage")=="copper")
 pc.select(copper);pc.activate()
 check(pc.page==2 and Y.FITTINGS[pc.items[pc.index].id].parts.has("copper"),"Cargo links to a matching upgrade")
 pc.leave_page();check(pc.page==1 and pc.items[pc.index].get("salvage")=="copper","Back to the item")
 var bid:=Y.bid(pc,"copper")
 check(bid>0 and pc.parts_button.visible,"Actual demand at Lantern")
 button(JOY_BUTTON_BACK)
 check(pc.action.text=="Confirm sale" and at.stock[2]==supply and hold.stock.copper==1,"Review a single sale")
 at.stock[2]=0
 check(Y.bid(pc,"copper")!=bid,"Quote changed during review")
 button(JOY_BUTTON_B)
 check(hold.stock.copper==1 and world.captain_credits==0 and at.credits==cash,"No sale at a changed price")
 at.stock[2]=supply;pc.draw_selection();button(JOY_BUTTON_BACK)
 at.stock[2]=10;pc.draw_selection()
 check(pc.confirmation.is_empty() and not pc.parts_button.visible,"Sold-out yard withdraws the offer")
 at.stock[2]=supply;pc.draw_selection();button(JOY_BUTTON_BACK)
 button(JOY_BUTTON_A)
 check(at.stock[2]==supply and hold.stock.copper==1,"Cancel keeps ore")
 h.store.writable=false
 check("failed" in Y.sell(pc,"copper",0,bid) and at.credits==cash and world.captain_credits==0 and hold.stock.copper==1 and at.stock[2]==supply,"Full rollback of a failed sale")
 h.store.writable=true
 button(JOY_BUTTON_BACK);button(JOY_BUTTON_B)
 check(at.credits==cash-bid and world.captain_credits==bid and at.stock[2]==supply+1 and hold.stock.copper==0,"Sale funds player and supplies production")
 check(world.valid_save(world.snapshot()),"Port budgets remain conserved")
 var after:=int(at.stock[2]);at.stock[2]=10
 check(Y.bid(pc,"relay")==0,"No purchases beyond reserve target")
 at.stock[2]=after
 var prior=world.jobs.get("0")
 world.jobs["0"]={"good":2,"units":3,"fee":0,"goods_value":0}
 check(Y.bid(pc,"relay")==0,"Inbound freight has priority")
 world.jobs["0"]={"good":0,"units":1,"fee":at.credits,"goods_value":0}
 check(Y.bid(pc,"relay")==0,"Promised freight money stays reserved")
 if prior==null:world.jobs.erase("0")
 else:world.jobs["0"]=prior
 var rad:float=a.radiators()
 hold.stock.copper=2;hold.stock.ice=2
 pc.open(2,pc.KITS.find("radiator"))
 check(pc.action.disabled and not pc.parts_button.disabled,"Can fit with no money")
 button(JOY_BUTTON_BACK);button(JOY_BUTTON_A)
 check(hold.stock.ice==2 and a.fittings.is_empty(),"Cancel keeps parts")
 h.store.writable=false
 button(JOY_BUTTON_BACK);button(JOY_BUTTON_B)
 check("failed" in pc.notice.text and hold.stock.coolant==1 and a.fittings.is_empty(),"Failed fitting restores parts")
 h.store.writable=true
 button(JOY_BUTTON_BACK);button(JOY_BUTTON_B)
 check(hold.stock.coolant==0 and hold.stock.copper==0 and hold.stock.ice==0 and a.fittings==["radiator"],"Fit from cargo")
 check(is_equal_approx(a.radiators(),rad*1.25) and world.captain_credits==bid,"Cooling benefit without credit debit")
 check(Y.fit(pc,"radiator")=="Already fitted.","No duplicate installation")
 pc.close();h.flight.reset(1)
 check(not Y.eligible(pc) and Y.bid(pc,"relay")==0,"Island cannot buy for a yard")
 h.flight.reset(0)
 world.pay_local(0,500)
 pc.open(2,pc.KITS.find("inductor"));pc.activate();pc.activate()
 check(world.captain_credits==bid+310 and "inductor" in a.installed,"Credit option applies to new equipment")
 hold.stock.titanium=2;hold.stock.quartz=2
 check("fitted" in Y.fit(pc,"regulator"),"Second parts order")
 var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(h.store.path()))
 check(world.valid_save(saved.region_state),"Complete regional save after mixed transactions")
 a.fresh(saved.flight,saved.region_state)
 check(a.fittings==["radiator","inductor","regulator"] and a.installed==a.fittings,"Fittings survive reload")
 check(saved.drift.stock.coolant==0 and saved.drift.stock.weave==1,"Saved hold matches delivery")
 a.shield_delay=1.;a.shield=0.;a.advance(.1)
 check(a.shield==0,"Regulator respects recovery delay")
 a.shield_delay=0.;a.engine=0.;a.advance(.1)
 var output:=Vector2(a.engine,a.shield)
 a.installed.erase("regulator");a.installed.erase("inductor")
 a.engine=0.;a.shield=0.;a.advance(.1)
 check(a.engine>0 and a.shield>0 and output.is_equal_approx(Vector2(a.engine,a.shield)*1.25),"Drive and shield recover 25% faster")
 if errors.is_empty():print("PASS: 25 charts, materials, price changes, reserved freight, fitting, payments, save rollback and recovery rates")
 quit(int(not errors.is_empty()))
