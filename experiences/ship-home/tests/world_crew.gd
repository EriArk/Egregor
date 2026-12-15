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
 print("ABOARD")
 if i:
  c.take(i)
 while "" in c.roles:await process_frame
 print("STAFFED")
 if i==1:c.send(c.COURSE,1)
 if i==2:c.send(c.POWER,0)
 if i==3:c.send(c.LAUNCH)
 while true:
  await process_frame
  var state=c.telemetry if i else c._snapshot()
  if state and state.target==1 and state.pips[0]==3 and state.kite:break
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
 if i==2:
  if not h.approach_station("dock_lift"):quit(4);return
  h._interact()
  while not h.outside:await process_frame
  print("ASHORE")
  h.walker.position+=Vector3(.24,0,0)
  while not b.visitors.actors.size():await process_frame
  h._interact()
  while h.outside:await process_frame
 elif not i:
  while not b.ashore:await process_frame
  h.flight.interact()
  if h.flight.mode!=h.flight.Mode.BERTH:quit(5);return
  if not h.approach_station("dock_lift"):quit(6);return
  h._interact()
  while not h.outside:await process_frame
  while not b.visitors.actors.size():await process_frame
  print("ASHORE")
  while b.ashore:await process_frame
  h._interact()
  while h.outside:await process_frame
  if h.flight.launch_blocker():quit(7);return
 print("RETURNED")
 while not FileAccess.file_exists(OS.get_environment("WORLD_STOP")):await process_frame
 b.return_home()
 if i and (h.flight.berth!=0 or h.store.berth!=0 or not h.furnishings.visible):quit(8);return
 c.leave();await c.net.shutdown()
 h.queue_free();await process_frame
 print("SOLO");quit()
