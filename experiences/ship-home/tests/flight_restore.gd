# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 var flight=home.flight
 var avionics=flight.avionics
 var shared=home.computer.captain_freight.transit
 var rotation:=Quaternion(Vector3.UP,0.75)
 var pose:={"sector":"Prism Shoal","position":[110,400,200],"velocity":[0,0,-74],
  "rotation":[rotation.x,rotation.y,rotation.z,rotation.w],"throttle":0.72,"cruise":true,
  "pilot":false,"cruise_to":null}
 var berth:={"departed":1,"target":2}
 var manifest:={"frame":pose,"control":"mine","sequence":7,"contacts":[]}
 shared.apply_manifest(home,berth,manifest,true)
 var restored:Dictionary=shared.sample(flight,false)
 var correct_position:bool=avionics.visible_sector==1 and flight.location==avionics.ORIGINS[1]+Vector3(110,400,200)
 var correct_motion:bool=flight.velocity==Vector3(0,0,-74) and flight.attitude.is_equal_approx(Basis(rotation))
 if not correct_position or not correct_motion or not is_equal_approx(restored.throttle,0.72) or not restored.cruise:
  push_error("Manual helm did not recover its sector, pose and drive settings");quit(1);return
 manifest.control="remote"
 shared.apply_manifest(home,berth,manifest,false)
 var previous:Vector3=flight.location
 flight.tick(0.5,Vector2.ONE,1.0,1.0,Vector2.ONE,false)
 if not shared.following or not flight.remote_helm or flight.location!=previous:
  push_error("Superseded helm still drives the ship");quit(1);return
 home._pilot_interact()
 if shared.following:
  push_error("Cockpit did not request control");quit(1);return
 manifest.control="mine"
 pose.pilot=true
 pose.cruise_to=[0,400,0]
 shared.apply_manifest(home,berth,manifest,false)
 if flight.remote_helm or flight.autopilot.destination!=2 or flight.autopilot.phase!="Cruising":
  push_error("Reclaimed helm did not resume the plotted leg");quit(1);return
 avionics.fuel=0.
 berth.target=14
 shared.apply_manifest(home,berth,manifest,true)
 if flight.autopilot.active() or not flight.velocity.is_zero_approx() or flight.throttle!=0 or avionics.cruise:
  push_error("Unaffordable resumed autopilot inherited thrust");quit(1);return
 if avionics.target!=14 or not avionics.reply.contains("fuel"):
  push_error("Missing destination or fuel warning after handover");quit(1);return
 print("PASS: manual cross-region pose, displaced helm, takeover and safe fuel refusal")
 home.queue_free()
 await process_frame
 quit()
