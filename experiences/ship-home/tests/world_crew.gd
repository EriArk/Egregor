# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Driven by services/backend/tests/world_peer_rehearsal.py, with four isolated accounts.
func _initialize():run.call_deferred()

func run():
 var h=load("res://main.tscn").instantiate()
 root.add_child(h)
 var client=h.avatar_client
 client.unavailable.disconnect(h._identity_lost);client.disconnect_host()
 h._load_profile("crew-rehearsal");h._pause(false)
 var i=int(OS.get_environment("WORLD_SEAT"))
 client.dispatch_player=OS.get_environment("WORLD_PLAYER")
 client.endpoint_override=OS.get_environment("WORLD_ENDPOINT")
 if not i:h.flight.reset(1)
 var avatars=OS.get_environment("WORLD_AVATARS_DIR")
 h.fitting.live_descriptor={"recipe":{"schema":1,"packRevision":"a".repeat(64),"appearance":{"hair":str(i)}}}
 if avatars:h.fitting.live_descriptor=JSON.parse_string(FileAccess.get_file_as_string(avatars+"/p"+str(i)+".json"))
 var c=h.crew
 var b=c.bridge
 var d=h.comms.invitations.directory
 d.bind(str(920000+i),client.dispatch_player,client.endpoint_override)
 while c.roster.size()!=4:await process_frame
 print("JOINED")
 while not c.net.linked or c.net.members.size()!=4:await process_frame
 if i:
  while not c.net.last_snapshot or c.seats[0].position.y<0:await process_frame
  if b.request_board():quit(2);return
  while not b.guest or not b.plan_ready:await process_frame
  if h.flight.berth!=1 or h.store.berth!=0:quit(3);return
 while b.visitors.actors.size()!=3:await process_frame
 var hair={}
 while hair.size()!=3:
  await process_frame
  for key in b.visitors.actors:
   var recipe=b.details.get(key,{}).get("recipe",{})
   if recipe:hair[recipe.appearance.hair]=true
 if hair.has(h.fitting.live_descriptor.recipe.appearance.hair):quit(11);return
 print("ABOARD")
 if i:
  c.take(i)
 while "" in c.roles:await process_frame
 print("STAFFED")
 if i==1:
  h.fitting.live_descriptor=h.fitting.live_descriptor.duplicate(true)
  h.fitting.live_descriptor.recipe.appearance.shirtColor="#f0d58d"
 else:
  while b.details.get(c.roles[1],{}).get("recipe",{}).get("appearance",{}).get("shirtColor")!="#f0d58d":await process_frame
  while c.net.poses.get(c.roles[1],[]).size()!=14 or c.net.poses[c.roles[1]][13][9][3]!=19:await process_frame
 print("UNIFORM")
 if not i:h.flight.avionics.plant.health["port-drive"]=36.
 while true:
  await process_frame
  var status=c.telemetry if i else c._snapshot()
  if status.has("alert") and status.alert[3]==1:break
 if i==2:c.send(c.BYPASS)
 while true:
  await process_frame
  var status=c.telemetry if i else c._snapshot()
  if status.alert[5]>0 and status.alert[4]==36:break
 print("BYPASS")
 if i==1:c.send(c.COURSE,1)
 if i==2:c.send(c.POWER,0)
 if i==3:c.send(c.LAUNCH)
 while true:
  await process_frame
  var state=c.telemetry if i else c._snapshot()
  if state and state.target==1 and state.pips[0]==3 and state.kite:break
 # Watch the actual launch from all four seats before releasing the operator.
 var guided:=false
 while true:
  var state=c.telemetry if i else c._snapshot()
  if state.get("loader",[]):
   if h.bay.active and h.bay.clock>.35:
    guided=true
    if i==3 and (not c.panel.camera_view or not h.bay.view.current):quit(34);return
  elif guided:
   if not state.kite:quit(35);return
   break
  await process_frame
 print("CONTROL")
 while not FileAccess.file_exists(OS.get_environment("WORLD_LAND")):await process_frame
 if i==2 or i==3:c.leave()
 while c.roles[2] or c.roles[3] or c.duties(c.roles)[2]!=c.roles[1]:await process_frame
 if i==1:c.send(c.POWER,1)
 while true:
  await process_frame
  var state=c.telemetry if i else c._snapshot()
  if state.pips[1]>1 and not state.kite and state.pips[0]<3:break
 print("HANDOVER")
 if i in [2,3]:
  if i==3:await wait_for_lift("first-out")
  if not h.approach_station("dock_lift"):quit(16);return
  h._interact()
  while not h.outside or h.riding or not b.field.active():await process_frame
  if i==2:
   step_off(h)
   signal_clear("first-out")
  await excursion(h,i)
  if i==3:
   h._interact()
   while h.outside or h.riding:await process_frame
   step_off(h)
   signal_clear("third-back")
 if i==2:
  b.field.record(b.field.SCAN)
  while not b.field.complete:await process_frame
  if not b.field.found&b.field.PLANT:quit(12);return
  print("ASHORE")
  await wait_for_lift("capt")
  h.walker.position=h.studio.exit_lift.global_position+Vector3.UP*.04
  while not b.visitors.actors.size():await process_frame
  h._interact()
  while h.outside or h.riding:await process_frame
  step_off(h)
  signal_clear("second-back")
 elif not i:
  while not FileAccess.file_exists(OS.get_environment("WORLD_LAND")+"2rift"):await process_frame
  await wait_for_lift("third-back")
  h.flight.interact()
  if h.flight.mode!=h.flight.Mode.BERTH:quit(5);return
  if not h.approach_station("dock_lift"):quit(6);return
  h._interact()
  while not h.outside or h.riding:await process_frame
  step_off(h)
  while not b.visitors.actors.size():await process_frame
  b.field.record(b.field.PLANT)
  FileAccess.open(OS.get_environment("WORLD_LAND")+"capt",FileAccess.WRITE).close()
  while not b.field.complete:await process_frame
  print("ASHORE")
  while b.ashore:await process_frame
  await wait_for_lift("second-back")
  h.walker.position=h.studio.exit_lift.global_position+Vector3.UP*.04
  await physics_frame
  h._interact()
  while h.outside or h.riding:await process_frame
  step_off(h)
  if h.flight.launch_blocker():quit(7);return
 if not i:
  h.flight.reset(12)
  while not b.ashore:await process_frame
  print("CROWN HOST")
  while h.region_session.garden.actions.is_empty():await process_frame
  while b.ashore:await process_frame
 elif i==2:
  while h.flight.berth!=12:await process_frame
  if not h.approach_station("dock_lift"):quit(13);return
  h._interact()
  while not h.outside or h.riding:await process_frame
  var g=h.region_session.garden
  var landing=h.walker.position
  h.walker.global_position=h.echoes.to_global(g.floor_point(Vector2(-42,-16)))+Vector3.UP*.1
  while g.entities.is_empty():await process_frame
  var target=g.entities.keys()[0]
  g.intend(target,{"move":&"surge"})
  while g.pending or not g.actions.has(c.net.visit):await process_frame
  if g.entities.has(target) and g.entities[target].hp>=g.health(g.entities[target].kind):quit(14);return
  print("CROWN HIT")
  h.walker.position=landing;h.walker.stop_maneuvers()
  await physics_frame
  h._interact()
  while h.outside:await process_frame
 print("RETURNED")
 while not FileAccess.file_exists(OS.get_environment("WORLD_STOP")):await process_frame
 b.return_home()
 if i and (h.flight.berth!=0 or h.store.berth!=0 or not h.furnishings.visible):quit(8);return
 c.leave();await c.net.shutdown()
 h.queue_free();await process_frame
 print("SOLO");quit()

func barrier(i:int,tag:String):
 var file=OS.get_environment("WORLD_LAND")
 FileAccess.open(file+str(i)+tag,FileAccess.WRITE).close()
 while not FileAccess.file_exists(file+str(5-i)+tag):await process_frame

# Two visitors, neither of them captain. The owner stays on the ship throughout.
func excursion(h,i:int):
 var s=h.region_session.shore
 var r=h.echoes
 var start=h.walker.position
 print("MEADOW")
 while s.actors.size()!=2 or not s.grid_lead or not h.wildlife.group:await process_frame
 if s.me!=s.grid_lead:
  while not h.wildlife.targets:await process_frame
 while not h.hare.tracks:await process_frame
 print("WILD ",s.me==s.lead)
 await barrier(i,"wild")
 if s.me!=s.lead:
  h.store.hare_note="seen"
  while h.hare.state==h.hare.State.FLEE:await physics_frame
  h.walker.global_position=h.hare.animal.global_position+Vector3(.8,.08,0)
  h.walker.stop_maneuvers()
  await physics_frame
  h.hare.interact()
 while not s.work.blocked(3):await process_frame
 if h.hare.animal.visible or (s.me==s.lead)!=h.store.hunts.is_empty():quit(30);return
 print("HUNT")
 await barrier(i,"hunt")
 h.walker.global_position=h.garden.global_position+Vector3(.9,.16,.22)
 h.walker.stop_maneuvers()
 for frame in 8:await physics_frame
 if i==2:h.garden.open()
 while not s.work.reserved.has(1):await process_frame
 if i==2:
  while not h.garden.active:await process_frame
 else:
  h.garden.open()
  if h.garden.active:quit(25);return
 print("RESERVED")
 await barrier(i,"blocked")
 if i==2:h.garden.close()
 while s.work.reserved.has(1):await process_frame
 if i==3:
  h.garden.open()
  while not h.garden.active:await process_frame
  var event=InputEventAction.new();event.action="interact";event.pressed=true
  for n in 2:
   h.garden.selected=h.garden.ripe[n]
   h.garden.control(event)
  if h.garden.active or not h.garden.harvested():quit(26);return
 while not s.work.blocked(1):await process_frame
 if i==2 and h.garden.harvested():quit(27);return
 print("FORAGE")
 await barrier(i,"picked")
 while not r.gate:await process_frame
 h.walker.global_position=r.to_global(Vector3(.6 if i==3 else -.6,.1,2.0))
 h.walker.stop_maneuvers()
 for frame in 8:await physics_frame
 await barrier(i,"ready")
 if s.lead!=s.me:r.open()
 while r.foes.size()!=2:await process_frame
 print("RIFT OPEN")
 if s.lead!=s.me:r.apply(r.foes[0],{"move":&"pulse"})
 while r.foes[0].pools.health>=48:await process_frame
 if r.foes[0].pools.health!=30:quit(28);return
 print("RIFT HIT")
 await barrier(i,"hit")
 var before=s.lead
 if s.me==before:h._pause(true)
 while s.lead==before or not s.lead:await process_frame
 if s.me==before:h._pause(false)
 await barrier(i,"change")
 for frame in 10:await physics_frame
 if r.foes.size()!=2 or r.foes[0].pools.health!=30:quit(31);return
 print("TRANSFER")
 h.walker.position=start;h.walker.stop_maneuvers()
 await physics_frame
 await barrier(i,"rift")

# The single-person lift refuses to travel with a second body inside the shaft.
func step_off(h):
 h.walker.position=h.studio.exit_lift.global_position+Vector3(1.46,.06,.32)
 h.walker.stop_maneuvers()

func wait_for_lift(tag:String):
 while not FileAccess.file_exists(OS.get_environment("WORLD_LAND")+tag):await process_frame
 for frame in 30:await physics_frame

func signal_clear(tag:String):
 FileAccess.open(OS.get_environment("WORLD_LAND")+tag,FileAccess.WRITE).close()
