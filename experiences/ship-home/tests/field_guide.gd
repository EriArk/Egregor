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
 await frames(6)
 var pc=ship.computer
 var view=pc.collection
 var nav=ship.flight.avionics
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
 pc.select(pc.items.find_custom(func(r):return r.id=="field-atlas"))
 check(pc.action.text=="Open field work","Action matches the destination")
 await capture("atlas-entry")
 press(JOY_BUTTON_B)
 check(pc.page==pc.JOURNAL and view.visible,"Open on two research requests")
 press(JOY_BUTTON_A)
 check(pc.page==pc.REPORTS and pc.items[pc.index].id=="field-atlas","Back to the atlas card")
 var port:int=ship.flight.Regions.BERTH_CONTACT[1]
 var original:int=nav.target
 ship.store.field_scans={"pearpuff":0,"sunbell":0,"tideflower":1,"magnetite":2,"duskbrush":0,"goldwing":0,"herd-trail":0,"microscope":0}
 ship.store.scan_ports={"sunbell":"orchard","tideflower":"orchard"}
 ship.store.last_scan="sunbell"
 pc.open(pc.JOURNAL,0)
 check(pc.items[pc.index].id=="scan-sunbell" and pc.action.text=="Track Echo Orchard","Latest scan links back to the right island")
 check(nav.target==original and view.cells.size()==6,"Reading keeps the existing course")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].id=="scan-tideflower" and not pc.action.visible,"Wrong-sector pin never reveals a destination")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].id=="scan-magnetite" and not pc.action.visible,"Old sector-only log never plots a guessed destination")
 press(JOY_BUTTON_B)
 check(nav.target==original,"No survey action borrowed for a scan")
 press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_DPAD_LEFT);press(JOY_BUTTON_B)
 check(nav.target==port,"Confirm explicitly tracks the recorded island")
 var work:int=view.groups.find("Requests")
 pointer(view.get_global_transform()*view.chips[work].get_center())
 pc.select(1)
 check(pc.atlas_group=="Requests" and view.hero is TextureRect and pc.items[1].id=="hare-note","Clickable category opens an SDK portrait for the requested sighting")
 for key in pc.Catalogue.Species.KINDS.keys()+pc.Catalogue.Species.LABELS.values()+["reedhare"]:
  check(view.plates.has(key),"Baked plate: "+key)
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
