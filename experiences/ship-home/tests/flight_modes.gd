# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise the actual pilot input path in a new, isolated profile.
var failures:Array[String]=[]
var home

func check(ok:bool,why:String) -> void:
 if not ok:
  failures.append(why)
  push_error(why)

func key(code:int,down:bool) -> void:
 var event:=InputEventJoypadButton.new()
 event.button_index=code
 event.pressed=down
 root.push_input(event,true)

func tap(code:int) -> void:
 key(code,true)
 key(code,false)

func right_stick(value:float) -> void:
 # An actual controller bypasses the action map in StickTravel.read().
 var pads:=Input.get_connected_joypads()
 var motion:=InputEventJoypadMotion.new()
 motion.device=0 if pads.is_empty() else pads[0]
 motion.axis=JOY_AXIS_RIGHT_X
 motion.axis_value=value
 Input.parse_input_event(motion)
 Input.flush_buffered_events()

func frames(n:int) -> void:
 for i in n:await physics_frame

func advance(seconds:float) -> void:
 var f=home.flight
 for i in ceili(seconds*20):
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 var user:="helm-"+str(Time.get_ticks_usec())
 home.store.directory="user://"+user
 home._load_profile(user)
 home._pause(false)
 var f=home.flight
 var a=f.avionics
 var h=home.instruments
 var settings=home.preferences
 var guide=f.guidance
 check(guide.simple and settings.display(home,"Flight mode")=="Assisted","Casual first launch")
 home.walker.sit()
 await frames(12)
 tap(JOY_BUTTON_B)
 await frames(100)
 check(f.mode==f.Mode.FLYING,"Context launches")
 print("Pilot input devices ",Input.get_connected_joypads().size())
 right_stick(.75)
 await frames(20)
 check(f.turn_rate.y<-.2 and absf(f.turn_rate.z)<.01,"Default RS steers without bank")
 key(JOY_BUTTON_LEFT_SHOULDER,true)
 await frames(30)
 check(f.turn_rate.z<-.2 and absf(f.turn_rate.y)<.01,"Assisted modifier gives roll")
 right_stick(0)
 key(JOY_BUTTON_LEFT_SHOULDER,false)
 await frames(100)
 check(f.attitude.y.dot(Vector3.UP)>.99,"Bank recovers automatically")
 f.attitude=Basis.IDENTITY
 f.location=Vector3(0,120,0)
 a.navigate_to(1)
 check(guide.action(f)=="Autopilot","The island offers autopilot")
 tap(JOY_BUTTON_B)
 await frames(4)
 check(f.autopilot.active() and a.pips==[2,4,0],"Autopilot and automatic engine power")
 check(a.snapshot().pips==[2,2,2],"Automatic settings never overwrite the manual preset")
 Input.action_press("pilot_brake");await frames(3);Input.action_release("pilot_brake")
 check(not f.autopilot.active(),"Brake reclaims the helm")
 tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B)
 check(a.power_override and a.pips[0]==4,"Manual adjustment takes priority")
 h.cursor=3;tap(JOY_BUTTON_B)
 check(a.auto_power(),"Resume automatic allocation")
 tap(JOY_BUTTON_A)
 tap(JOY_BUTTON_DPAD_RIGHT)
 h.cursor=h.rows().map(func(row):return row[2]).find("mode")
 check(h.cursor>=0,"Mode available under Ship")
 if h.cursor>=0:tap(JOY_BUTTON_B)
 tap(JOY_BUTTON_A)
 check(not guide.simple and f.assisted,"Simulation and auto-land are independent")
 await frames(3)
 right_stick(.75);await frames(24)
 check(f.turn_rate.z<-.2 and absf(f.turn_rate.y)<.01,"Simulation RS gives roll")
 key(JOY_BUTTON_LEFT_SHOULDER,true);await frames(32)
 check(f.turn_rate.y<-.2 and absf(f.turn_rate.z)<.01,"Simulation modifier gives yaw")
 right_stick(0);key(JOY_BUTTON_LEFT_SHOULDER,false)
 settings.load_for(home)
 check(not guide.simple and a.pips==[4,1,1],"Mode persists and restores pilot's last deliberate allocation")
 home._load_profile(user+"-other")
 check(guide.simple,"Second profile starts in Assisted")
 home._load_profile(user)
 check(not guide.simple,"First profile retains Simulation")
 check(settings.change(home,"Flight mode",1)==OK and guide.simple,"Switch in game settings")
 home.walker.sit()
 f.mode=f.Mode.FLYING;f.location=Vector3(0,170,130);f.attitude=Basis.IDENTITY
 a.plot()
 var fuel:float=a.fuel
 check(guide.action(f)=="Jump","Aligned route offers single-button jump")
 tap(JOY_BUTTON_B)
 check(a.charge>0 and guide.action(f)=="Cancel jump","Charging can be cancelled")
 tap(JOY_BUTTON_B)
 check(a.charge==0 and a.fuel==fuel,"Cancellation costs no fuel")
 tap(JOY_BUTTON_B);advance(3.2+a.SHIFT_TIME)
 check(a.sector==1 and a.fuel==fuel-a.JUMP_COST,"Arrive and debit exactly one jump")
 check(guide.action(f)=="Request pad","Station asks for permission")
 tap(JOY_BUTTON_B)
 check(a.permit==2 and guide.action(f)=="Autopilot","Request pad before closing")
 tap(JOY_BUTTON_B)
 check(f.autopilot.active(),"Context flies the cleared approach")
 for i in 3000:
  if not f.autopilot.active():break
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(guide.action(f)=="Auto-land","Park above the destination")
 tap(JOY_BUTTON_B);check(home.instruments.page=="Landing" and home.instruments.cursor==1,"Offer assistance without auto-confirming")
 tap(JOY_BUTTON_B);advance(.3)
 check(f.mode==f.Mode.LANDING and guide.action(f)=="Cancel landing","Context cancels the approach")
 tap(JOY_BUTTON_B)
 check(f.mode==f.Mode.FLYING,"Cancel returns control")
 tap(JOY_BUTTON_B);tap(JOY_BUTTON_B);advance(11)
 check(f.berth==2 and f.mode==f.Mode.BERTH,"Land at Prism Anchorage")
 f.reset(0);f.mode=f.Mode.FLYING;f.attitude=Basis.IDENTITY;f.location=Vector3(0,6,0)
 a.navigate_to(1);a.toggle_cruise();f.throttle=1
 for i in 900:
  if not a.cruise:break
  f.tick(1.0/60,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(not a.cruise and f.in_approach(1) and f.velocity.length()<24 and absf(f.location.y-6)<.01,"Cruise eases out without lifting off course")
 check(guide.action(f)=="Auto-land","Island needs no clearance")
 f.assisted=false
 check(guide.action(f)=="Landing options" and f.clearance()!="","Manual touchdown requires a precise approach and other choices remain available")
 f.location=f.landing_point(1)+Vector3.UP*3;f.velocity=Vector3.ZERO
 check(guide.action(f)=="Touch down","Manual landing still available")
 home.queue_free()
 await process_frame
 print("FLIGHT MODES: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
