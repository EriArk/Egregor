# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## One real local offer, viewed in several languages. The controller goes
## through arrival, services, the job counter and acceptance in that order.
const L=preload("res://scripts/game_language.gd")
var pc
var accept:=JOY_BUTTON_B

func enter_board(code:String)->bool:
 if pc.visible:pc.close()
 L._code=code;L._catalogs.clear()
 h._show_dock()
 await frames(2)
 if not h.dock.visible:return false
 tap(accept);await frames(4)
 if not pc.portal.visible or pc.page!=pc.SERVICES:return false
 var desk=pc.portal
 check(desk.keys[desk.cursor]=="jobs" and desk.keys.has("yard"),"Actual port directory · "+code)
 if h.desktop_input and code!="en":
  check(desk.headline==L.t("Shipyard production","dock"),"Shipyard title · "+code)
  check(desk._directory("Mission board")==L.t("Mission board","payday"),"Consistent board name · "+code)
  check(not desk.detail.contains("Relief") and not desk.detail.contains("Ready for"),"Live staff report · "+code)
 await shot("station-directory-"+code)
 tap(accept);await frames(4)
 return pc.visible and pc.page==pc.BOARD and pc.desk.visible and not pc.items.is_empty()

func run()->void:
 var display=root.get_node("GameDisplay")
 if not display.bindings and ResourceLoader.exists("res://title/bindings.gd"):
  display.bindings=load("res://title/bindings.gd").new()
 if display.south_accept(0):accept=JOY_BUTTON_A
 var saved:=L.current()
 var chosen:=OS.get_environment("SHIP_STATION_LANG")
 if not chosen in L.LANGS:chosen=saved
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.disconnect_host()
 h.store.directory="user://station-order-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 pc=h.computer;w=h.walker
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if avatar!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(avatar))),"Pilot")
 h.flight.reset(0);w.sit()
 await frames(6)
 var world=h.flight.avionics.world
 if not world.devices.online():
  check(await enter_board(chosen),"Unfitted ship reaches the board")
  # With an offline hold the recommendation is a recorder mission.
  # Inspect an actual local shipment before checking its disabled action.
  var preview:int=pc.index
  var cargo:int=pc.items.find_custom(func(row):return row.has("shipment") and row.operation=="load")
  check(cargo>=0,"Freight remains visible with the hold offline")
  if cargo>=0:
   pc.select(cargo)
   check(pc.action.disabled and pc.action.text==h.training.trip.payday.t("Cargo offline") and pc.freight.manifest().is_empty(),"No automatic loading into an offline hold")
   await shot("station-offline-"+chosen)
   pc.select(preview)
  pc.close()
 preload("cargo_fixture.gd").fit(h)
 var cash:int=world.captain_credits
 var languages:Array=L.LANGS.duplicate() if h.desktop_input else [chosen]
 languages.erase(chosen);languages.append(chosen)
 var lot:Dictionary={}
 var payroll=h.training.trip.payday
 for language in languages:
  if not await enter_board(language):
   check(false,"Controller route · "+language)
   break
  var offer:Dictionary=pc.items[pc.index].get("shipment",{})
  if offer.is_empty():
   check(false,"Missing quoted freight · "+language)
   break
  if lot.is_empty():lot=offer.duplicate(true)
  check(lot==offer and lot.source==0 and lot.dest==15 and lot.stage==0,"Stable shipment at the biostation · "+language)
  check(payroll.name_for(lot.source)==payroll.t("Mina"),"Dispatch clerk · "+language)
  check(pc.freight.manifest().is_empty() and h.store.tracked_job=="","Reading the offer changes no assignment")
  check(not pc.action.disabled and pc.action.text==payroll.t("Accept"),"Active local confirmation · "+language)
  await shot("station-offer-"+language)
  var first:int=pc.index
  for i in pc.items.size():
   if not pc.items[i].has("plan"):continue
   pc.select(i)
   if h.desktop_input and language!="en":
    check(not pc.notice.text.contains("Return to ") and pc.action.text!="Accept","Neighbouring offer terms · "+language)
   if i==1:await shot("station-plan-"+language)
  pc.select(first)
 if errors.is_empty():
  tap(accept);await frames(5)
  var held:Dictionary=pc.freight.manifest()
  check(held.get("id")==lot.id and held.stage==2 and held.fee==lot.fee and held.units==lot.units,"Load the selected shipment once")
  check(h.store.tracked_job=="cargo/"+lot.id and not payroll.facts.has("delivery") and world.captain_credits==cash,"Track the crate without paying before delivery")
  check(pc.action.text==payroll.t("Open journal"),"Current load replaces acceptance")
  print("Loaded ",lot.id," · ",lot.units," × ",lot.cargo," · ",lot.fee," cr on delivery")
  await shot("station-loaded-"+chosen)
 L._code=saved;L._catalogs.clear()
 h.queue_free();await process_frame
 print("STATION ORDER: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
