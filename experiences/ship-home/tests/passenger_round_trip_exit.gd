# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
func _initialize() -> void:run.call_deferred()
func fail(reason:String) -> void:
 push_error(reason);quit(1)
func run() -> void:
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://return-test";ship._load_profile("pilot");ship._pause(false)
 var f=ship.flight
 ship.walker.sit()
 for dest:int in [15,0]:
  f.interact()
  for tick in 30:ship._physics_process(0.1)
  if not f.autopilot.engage(f,dest):fail("Cannot engage passage");return
  for tick in 8000:
   ship._physics_process(0.1)
   if tick%120==0:await process_frame
   if f.autopilot.destination<0:break
  if f.autopilot.destination>=0:fail("Approach timeout");return
  f.interact()
  if f.mode!=f.Mode.LANDING:f.interact()
  for tick in 115:
   ship._physics_process(0.1)
   if f.mode==f.Mode.BERTH:break
  if f.mode!=f.Mode.BERTH or f.Regions.BERTH_CONTACT[f.berth]!=dest:fail("Wrong arrival at "+str(dest));return
  for frame in 4:await process_frame
  print("LANDED ",dest)
 print("PASS: round trip by cruise and docking, requesting Save and exit.")
 ship.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
