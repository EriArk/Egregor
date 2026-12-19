# SPDX-License-Identifier: GPL-3.0-or-later
extends "field_atlas.gd"
## The viewing and tracking paths must not change the hold or spend a sample.
func pointer(at:Vector2,button:=MOUSE_BUTTON_LEFT):
 for down in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=at;event.button_index=button;event.pressed=down
  root.push_input(event,true)

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://folio-"+str(Time.get_ticks_usec())
 ship._load_profile("collector");ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 await frames(6)
 var pc=ship.computer
 var view=pc.collection
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc.open(1,0)
 check(not pc.action.visible and view.cells.is_empty() and pc.items[pc.index].body.contains("Move to cargo"),"Empty hold explains the inventory action")
 await capture("empty-hold")
 press(JOY_BUTTON_B)
 check(pc.page==1,"Empty cargo cannot start research")
 pc.open(pc.REPORTS,0)
 pc.select(pc.items.find_custom(func(r):return r.id=="local-credits"))
 check(pc.items[pc.index].body.contains("Station budget") and pc.items[pc.index].measure=="%d cr"%pc.wallet.total(),"Station cash is separate from pilot funds")
 await capture("wallet")
 check(not pc.items.any(func(row):return row.id=="field-atlas"),"Discoveries belong to the library")
 for key in pc.Catalogue.Species.KINDS.keys()+pc.Catalogue.Species.LABELS.values()+["reedhare"]:
  check(view.PORTRAITS.get_meta("plates").has(key),"Baked plate: "+key)
 ship.store.botany={"sunbell":{"days":[1],"last":1}}
 ship.store.ore={"magnetite":{"days":[2],"last":2}}
 for key in ship.store.drift.GOODS:ship.store.drift.stock[key]=1
 pc.open(1,0)
 check(view.cells.size()==12 and pc.entries.columns==6,"Hold only builds two visible rows")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 check(pc.index==12 and view.first==6,"Vertical navigation reveals the next cargo row")
 pointer(view.get_global_transform()*view.cells[1].get_center())
 check(pc.index==7,"Click in a scrolled hold selects the visible SKU")
 pointer(view.get_global_transform()*view.cells[1].get_center(),MOUSE_BUTTON_WHEEL_UP)
 check(pc.index==6,"Wheel follows the active instrument")
 view.change_group("Samples")
 check(pc.items.size()==2 and pc.description.text.contains("Saffron"),"Gathered flowers explain their real colour")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].id=="magnetite" and pc.description.text.contains("Steel"),"Ore shows the correct material")
 press(JOY_BUTTON_B)
 check(ship.fabricator.visible and ship.fabricator.sample_sku()=="magnetite","Open the selected ore's recipe")
 ship.fabricator.close();press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_B)
 check(ship.fabricator.visible and ship.fabricator.sample_sku()=="sunbell","Return and open the selected plant")
 ship.fabricator.close()
 check(ship.store.botany.sunbell.days==[1] and ship.store.ore.magnetite.days==[2],"Browsing is not consumption")
 pc.select_page(3)
 check(pc.boutique.visible and pc.boutique.plans.shell and pc.boutique.visible_rows.size()==6,"The showroom starts with the utility shell")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.boutique.plans.pieces.size()==4 and pc.boutique.plans.pieces[0].label=="Trail cloak","Choose an exploded garment blueprint")
 check(pc.boutique.plans.pieces[0].costs==ship.fabricator.REQUIREMENTS.traveller[0],"Offline previews use the printer's recipe")
 pc.cycle_category(1)
 check(pc.boutique.visible_rows.size()==5 and pc.action.disabled,"Offline clothing prices never enable a purchase")
 pc.select_page(0)
 check(pc.bridge.visible and not pc.scroll.visible and not view.visible and pc.action.position==Vector2(879,608),"Ship page restored")
 print("FIELD GUIDE: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
