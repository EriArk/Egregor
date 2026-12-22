# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,reason:String):
 if not ok:errors.append(reason);push_error(reason)
func _initialize():run.call_deferred()
func run():
 var h=load("res://main.tscn").instantiate()
 root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://helm-qa-"+str(Time.get_ticks_usec())
 h._load_profile("controls");h._pause(false)
 var f=h.flight
 var a=f.avionics
 var ap=f.autopilot
 var k=h.fighter
 f.reset(0);f.mode=f.Mode.FLYING;f.location=Vector3(0,350,400);f.sync_view()
 h.walker.sit()
 f.velocity=Vector3.RIGHT*8.
 h.motes.update_view(h,.1)
 check(h.motes.visible and is_equal_approx(h.motes.travel.x,.8),"Lateral motion follows velocity")
 f.velocity=Vector3.ZERO
 h.motes.update_view(h,.1)
 check(not h.motes.visible,"No drift while stationary")
 h.walker.stand(Vector3.ZERO)
 for simple in [true,false]:
  f.guidance.simple=simple
  for modifier in [true,false]:
   if modifier:Input.action_press("previous_item")
   else:Input.action_release("previous_item")
   Input.action_press("pilot_thrust",.8);Input.action_press("look_right",.8);Input.action_press("pilot_up",.65)
   var pad:Dictionary=h.helm_sample(.1,modifier)
   k.throttle=0.
   var axes:Array=k.controls(.3)
   check(is_equal_approx(axes[2],pad.axes.x) and is_equal_approx(axes[4],pad.roll) and is_equal_approx(axes[1],pad.translate.y),"Kite and helm stick mapping")
   check(is_equal_approx(axes[5],pad.drive) and sign(axes[5])==(-1 if modifier else 1),"Trigger direction and reverse scale")
   for action in ["pilot_thrust","look_right","pilot_up","previous_item"]:Input.action_release(action)
 var target:=Vector3(850,350,400)
 check(ap.set_mark(f,0,target,false,true),"Short unobstructed course")
 f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.location.x>0 and is_equal_approx(f.location.y,350.) and ap.progress(f).contains("Waypoint"),"Immediate progress toward a clear fix")
 ap.manual(f)
 check(ap.set_mark(f,3,Vector3(600,500,-2000),false,true),"Long course")
 for i in 45:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if a.charge>0:break
 check(a.charge>0 and ap.progress(f).contains("1/3"),"Charge from clear space without climbing")
 f.reset(1);f.mode=f.Mode.FLYING;f.location+=Vector3.UP*7;f.sync_view()
 check(ap.engage(f,2),"Jump from an island")
 for i in 400:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if a.charge>0 or not ap.active():break
 check(a.charge>0 and not a.mass_locked(),"Clear local air and charge the drive")
 h.queue_free();await process_frame
 print("HELM PARITY: ","PASS" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
