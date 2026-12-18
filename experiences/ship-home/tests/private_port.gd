# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## A staged build, a missing endpoint, then the same dictionaries a clan
## status response delivers. No live accounts, deposits or world traffic.
func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 client.endpoint_override="user://missing-test-endpoint.json"
 ship.store.directory="user://clan-"+str(Time.get_ticks_usec())
 ship._load_profile("captain");await frames(7);ship._pause(false)
 ship.training.dismiss_intro()
 var fixture:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 var look:Dictionary={}
 if not fixture.is_empty():
  look=JSON.parse_string(FileAccess.get_file_as_string(fixture))
  check(ship.walker.install_avatar(look),"Load pilot model")
 var original_visual=ship.walker.visual
 var pc=ship.computer
 var video=root.get_node("GameDisplay")
 var original:int=ship.flight.berth
 var target:int=ship.flight.avionics.target
 var pos:Vector3=ship.walker.global_position
 pc.open(pc.CLAN)
 pc.select(pc.items.find_custom(func(r):return r.id=="clan-course"))
 for kind in ["station","island"]:
  pc.activate()
  check(ship.clan_course>0,"Engage crossing")
  ship.tick_clan_course(5.)
  await frames(4)
  var gate=ship.clan_visit
  check(gate!=null,"Private destination running")
  if not gate:quit(1);return
  var space=gate.space
  check(space.page=="retry" and space.embedded and space.ship,"Retry or return without relaunching")
  check(not ship.can_process() and space.can_process() and ship.avatar_client.can_process(),"Ship is parked, SDK remains live")
  check(space.get_world_3d()!=ship.get_world_3d(),"Separate physics and lighting")
  space.receive("status",{"clan":null})
  check(space.page=="welcome","Create or join in the game")
  if kind=="station":await frame("clan-welcome")
  space.receive("status",{"clan":{"id":"trial","name":"Wayfarers","terrain":kind,"revision":1,"layout":[["shop",6,4,0,0],["lab",-6,4,0,0]],"sites":[1,0,0,0],
   "projects":1,"capacity":20,"industry":{"shop":1330,"lab":850,"per_unit":240,"cap":4800},
   "supplies":{"bauxite":7,"magnetite":3,"sunbell":2,"tideflower":0,"starbloom":5,"frame":2,"biogel":1}},
   "role":"owner" if kind=="station" else "builder","player_id":"captain","members":[
   {"name":"Pilot","player_id":"captain","role":"owner" if kind=="station" else "builder"},
   {"name":"Alba","player_id":"navigator","role":"builder" if kind=="station" else "owner"},
   {"name":"Mori","player_id":"surveyor","role":"member"}]})
  await frames(6)
  check(space.page=="menu" and space.walker!=null,"Enter clan "+kind)
  if not space.walker:quit(1);return
  check(space.visit.clan_key=="clan.trial" and space.walker.client.endpoint_override==client.endpoint_override,"Private key and inherited SDK")
  if not look.is_empty():
   # Simulate the local appearance response after the failed connection.
   space.walker.client.appearance_changed.emit(look)
   check(is_instance_valid(space.walker.visual) and space.walker.appearance_hash==ship.walker.visual_key and not space.walker.fallback.visible,"SDK uses the same avatar on both sides")
  video.values["Controller layout"]="Xbox" if kind=="station" else "Switch"
  press(JOY_BUTTON_A if kind=="station" else JOY_BUTTON_B)
  await frames(2)
  check(space.page=="walk" and pc.visible,"Accept follows the selected pad")
  await frame("clan-"+kind)
  press(JOY_BUTTON_START);await frames(2)
  check(space.page=="menu" and not ship.paused,"Start opens only the clan menu · "+space.page+" paused "+str(ship.paused)+" locked "+str(space.locked))
  check(space.workers.residents.size()==2,"Workers appear at both workstations")
  await frame(kind+"-hub")
  check(space.panel.size.y<=gate.viewport.size_2d_override.y,"Clan menu fits")
  space.roster()
  await frame(kind+"-members")
  var crew=space.stack.find_children("*","Button",true,false)
  check(crew.size()>=4,"Three members and back")
  crew[1].pressed.emit()
  check(space.page==("manage" if kind=="station" else "member"),"Member actions respect role")
  if kind=="station":
   await frame("access")
   space.confirm_change("transfer","navigator","Alba")
   await frames(2)
   check(space.page=="confirm" and space.client.action=="","Inspect access without writing")
  space.menu()
  space.settlement.districts()
  await frame(kind+"-territory")
  check(space.panel.size.y<=gate.viewport.size_2d_override.y,"Territory map fits")
  space.menu()
  space.build()
  await frame(kind+"-build")
  check(space.page=="build" and space.editor!=null,"Edit the current territory")
  press(JOY_BUTTON_B if kind=="station" else JOY_BUTTON_A)
  await frames(3)
  check(space.page=="menu" and space.editor==null,"Back from builder using the selected layout")
  space.settlement.industry()
  if kind=="station":await frame("clan-industry")
  space.storage.research()
  if kind=="station":await frame("clan-projects")
  space.storage.stores()
  if kind=="island":await frame("clan-stock")
  space.storage.amount("process","bauxite")
  space.storage.adjust(2)
  if kind=="island":await frame("clan-recipe")
  space.storage.back();space.storage.back()
  space.depart()
  for i in 150:
   if not ship.clan_visit:break
   await process_frame
  await frames(3)
  check(not ship.clan_visit and ship.can_process() and pc.visible,"Return in the same game")
  check(ship.walker.global_position.distance_to(pos)<.05 and ship.flight.berth==original and ship.flight.avionics.target==target,"Preserve ship and route")
  check(ship.walker.visual==original_visual,"Keep the pilot model on return")
  check(pc.items[pc.index].id=="clan-course","Restore computer focus")
 print("PRIVATE PORT: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
