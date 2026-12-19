# SPDX-License-Identifier: GPL-3.0-or-later
extends "workbench_panels.gd"
## Real dock orders and cabin controls. Only workshop inventory is a local fixture.
func frame(label:String):
 for i in 3:await process_frame
 await capture(label)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://tickets-"+str(Time.get_ticks_usec())
 ship._load_profile("operator");await frames(7);ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var pc=ship.computer
 var fab=ship.fabricator
 pc.open_terminal();pc.open_service("jobs")
 await frame("board")
 var board=pc.desk
 check(board.visible and pc.items[0].id=="freight-15","Funded first trip on the board")
 press(JOY_BUTTON_DPAD_DOWN);check(pc.index==3,"Step by a row with the pad")
 press(JOY_BUTTON_DPAD_UP);check(pc.index==0,"Return to the first row")
 var before:Dictionary=pc.freight.manifest()
 click_item(board.cards[1])
 check(pc.index==1 and pc.freight.manifest()==before,"Preview a ticket without booking it")
 if board.next.visible:
  click_item(board.next);check(pc.index==6,"Next offers")
  await frame("next")
  click_item(board.prev);check(pc.index==0,"Previous offers")
 click_item(board.filters[1]);await frame("operations")
 check(board.selected==1 and pc.index==0,"Filter offers by office")
 click_item(board.filters[0]);pc.activate();pc.close()
 var pallet:Dictionary=pc.freight.manifest()
 check(pallet.get("stage")==2,"Board loads the requested pallet")
 ship.store.botany={"sunbell":{"days":[1,2],"last":2},"starbloom":{"days":[2],"last":2}}
 ship.store.ore={"magnetite":{"days":[2],"last":2},"bauxite":{"days":[1,2],"last":2}}
 for key in ship.store.drift.GOODS.keys().slice(0,4):ship.store.drift.stock[key]=2
 ship.store.bloom_pack[0]=7
 for i in [4,16]:ship.keep_fish(ship.Catch.specimen(1,i))
 pc.open(1,0);await frame("manifest")
 check(pc.items[0].get("pallet")==pallet,"Sealed freight in hold")
 click_item(pc.action)
 var journal=ship.menu.journal
 check(ship.paused and journal.pages[journal.index].get("lot")==pallet.get("id"),"Manifest points to the same contract")
 ship.menu.back();check(pc.page==1 and pc.visible,"Back to cargo")
 pc.select(pc.items.find_custom(func(row):return row.id=="starbloom"))
 await frame("cargo")
 if pc.collection.recipe_hit:
  click_item(pc.collection.recipe_hit)
  check(fab.processor and fab.sample_sku()=="starbloom","Open the pictured recipe")
  fab.back()
  check(pc.visible and pc.items[pc.index].id=="starbloom","Return to selected sample")
 else:check(false,"Missing sample shortcut")
 pc.close()
 fab.open()
 client.profile_id=ship.profile;client.inventory_profile=ship.profile;client.timed_prints=true
 var data={"player_id":"73987842-2263-4ccc-a980-41f4b6ecfaaa","stock":[],"revision":"1","prints":{},"recipes":{},"print_hours":{},"refining_hours":2,"extraction_hours":1,"case_hours":1}
 client.inventory=data;client.stock_received_ms=Time.get_ticks_msec()
 client.stock={"blueprint/empty":1,"material/Cotton":15,"material/Plastic":3,"material/Steel":1,"material/Aluminium":3,"ore/bauxite":4,"ore/magnetite":2,"botanical/starbloom":3,"material/Empty":1}
 for style in fab.Garment.STYLES:
  client.stock["blueprint/"+style]=1
  data.recipes[style]={};data.print_hours[style]={}
  for i in 4:
   var slot:String=fab.Garment.SLOTS[i].to_lower()
   data.recipes[style][slot]=fab.REQUIREMENTS[style][i]
   data.print_hours[style][slot]=6
 data.sets={"traveller":{"hours":6,"costs":{"Cotton":12,"Aluminium":2,"Plastic":3,"Steel":1}}}
 fab.select_entry(0);fab.select_part(fab.SET_PART);await frame("printer")
 check(fab.surface.levels==[1.,1.,1.,1.] and not fab.print_button.disabled,"Complete set costs match the available cartridges")
 fab.select_entry(3);fab.select_part(0);await frame("steel")
 check(fab.surface.ore_buttons[1].visible and not fab.surface.ore_buttons[0].visible,"Only missing metal is clickable")
 click_item(fab.surface.ore_buttons[1])
 check(fab.processor and fab.sample_sku()=="magnetite" and not fab.surface.casing.visible,"Open the exact ore without a second input")
 data.prints["material.Steel"]={"id":"running","quantity":1,"remaining_seconds":2500}
 fab.refresh();await frame("refinery")
 check(fab.surface.casing.visible,"Extra batch has two inputs")
 client.stock["material/Empty"]=0;fab.refresh()
 check(fab.print_button.disabled,"Cannot add a batch without a casing")
 fab.back()
 check(not fab.processor and fab.blueprint==3 and fab.part==0 and not fab.surface.casing.visible,"Return to bridge coat")
 fab.open(true);fab.select_page(1);fab.select_entry(2);await frame("pigment")
 check(fab.sample_sku()=="starbloom" and not fab.surface.casing.visible and client.stock["ore/magnetite"]==2,"Inspect without spending")
 fab.open();fab.select_page(1);fab.select_entry(1);await frame("plastic")
 var use_cards:Array=fab.surface.plan_buttons
 click_item(use_cards[fab.Garment.STYLES.size()])
 check(fab.case_recipe() and fab.recipe_costs=={"Plastic":1} and fab.print_quote.is_empty(),"Plastic opens empty cartridge")
 fab.select_page(1);click_item(use_cards[3])
 check(fab.material_filter=="Plastic" and fab.blueprint==3 and fab.part==2 and fab.print_quote.is_empty(),"Show only a compatible part of the chosen set")
 client.stock["blueprint/captain"]=0;fab.select_page(1)
 check(not use_cards[3].visible and client.stock["material/Plastic"]==3,"Unavailable plan is read-only and preview spends nothing")
 data.stock=[{"kind":"material","sku":"Plastic","units":3},{"kind":"material","sku":"Cotton","units":15}]
 ship.store.locker.held={"material/Plastic":3,"material/Cotton":15,"meal/greens":1,"bloom/0":2,"bloom/1":3}
 fab.close();pc.open(1,0)
 check(pc.items.size()>12,"Multiple rows of cargo")
 pc.select(pc.items.size()-1)
 var start:int=pc.collection.first
 check(start>0 and pc.index-start<12,"Last slot stays in view")
 pc.select(start);check(pc.collection.first==start,"Selecting top row keeps the scrolled grid still")
 pc.collection.change_group("Cartridges")
 click_item(pc.action)
 check(fab.visible and not fab.processor and fab.material_filter=="Plastic","Direct route from a non-metal cartridge")
 print("TERMINAL CARDS: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
