# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:
  failures.append(why)
  push_error(why)

func press(code:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new()
  e.button_index=code;e.pressed=down
  root.push_input(e,true)

func capture(name:String) -> void:
 var dest:=OS.get_environment("WAYPOINT_SHOTS")
 if dest.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(dest.path_join(name+".png"))==OK,"Screenshot")

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://waypoint-"+str(Time.get_ticks_usec())
 home._load_profile("navigator");home._pause(false)
 var f=home.flight;var a=f.avionics;var r=f.Regions;var ap=f.autopilot
 var h=home.instruments;var chart=h.chart;var shared=home.computer.captain_freight.transit
 home.walker.sit();f.mode=f.Mode.FLYING;f.location=Vector3(0,350,400)
 f.sync_view()
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_B)
 check(h.page=="Local","Local atlas opens from the helm")
 for i in 60:await physics_frame
 var world:=Vector3(5100,350,-6100)
 # A generated berth can occupy yesterday's empty patch. Choose open glass.
 var projected:Vector2=chart.project(chart.point(world))
 for i in 72:
  var free:=Rect2(90,100,720,443).has_point(projected)
  for pin:Vector2 in chart.pins.values():
   if pin.distance_to(projected)<32:free=false
  if free:break
  if i in [23,47]:world=Vector3(world.x*1.75,world.y,world.z*1.75)
  world=world.rotated(Vector3.UP,TAU/24)
  projected=chart.project(chart.point(world))
 chart.tap(projected)
 check(chart.editing and chart.draft.distance_to(world)<2,"Ray projection round trip")
 var before:Vector3=chart.draft
 press(JOY_BUTTON_DPAD_RIGHT)
 check(chart.draft.y==before.y+25 and ap.mark_sector<0,"Height changes in preview only")
 press(JOY_BUTTON_A)
 check(not chart.editing and h.page=="Local" and ap.mark_sector<0,"Back discards draft")
 var e:=InputEventJoypadMotion.new()
 e.axis=JOY_AXIS_LEFT_X;e.axis_value=.85
 Input.parse_input_event(e);Input.flush_buffered_events()
 for i in 14:await physics_frame
 e.axis_value=0;Input.parse_input_event(e);Input.flush_buffered_events()
 check(chart.editing and chart.draft.distance_to(f.location)>25,"Move a 3D cursor with the left stick")
 chart.tap(projected);press(JOY_BUTTON_DPAD_RIGHT)
 var goal:Vector3=chart.draft
 press(JOY_BUTTON_DPAD_DOWN)
 await capture("waypoint-atlas")
 press(JOY_BUTTON_B)
 check(h.page=="" and ap.guiding and ap.mark==goal,"Confirm autopilot from atlas")
 if not ap.guiding:quit(1);return
 # Cruise height includes the tallest generated structures, so wait for cruise.
 for i in 1200:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if a.cruise:break
 check(a.cruise,"Climb then enter cruise")
 if not a.cruise:quit(1);return
 if not OS.get_environment("WAYPOINT_SHOTS").is_empty():
  for i in 22:await physics_frame
  await capture("waypoint-cruise")
  h.open("Drive")
  for i in 78:await physics_frame
  await capture("waypoint-drive")
  h.open("Ship")
  for i in 24:await physics_frame
  await capture("waypoint-systems")
  h.open("Contacts")
  for i in 60:await physics_frame
  await capture("waypoint-contacts")
  h.open("")
  for i in 55:await physics_frame
 check(not shared.sample(f,false).has("waypoint"),"Do not send unknown keys to older servers")
 shared.waypoints=true
 var frame:Dictionary=shared.sample(f,false)
 check(frame.has("waypoint") and frame.cruise_to is Array and not frame.pilot,"Separate fix and segment")
 check(absf(frame.position[1]-frame.cruise_to[1])<2 and is_zero_approx(f.velocity.y),"Climb does not overshoot the shared cruise plane")
 a.select(1)
 f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(ap.guiding,"Radio contact selection does not cancel a fix")
 f.tick(.05,Vector2(.55,0),0,0,Vector2.ZERO,false)
 check(not ap.active() and ap.mark==goal and not a.cruise,"Manual helm retains the fix")
 var manual:Dictionary=shared.sample(f,false)
 shared.restore_frame(f,{"target":0},manual)
 check(not ap.active() and ap.mark==goal,"Restore manual control with the same fix")
 shared.restore_frame(f,{"target":0},frame)
 check(ap.guiding and ap.mark==goal and ap.phase=="Cruising","Reclaim underway course")
 for i in 2000:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if not ap.active():break
 check(f.location.distance_to(goal)<1.1 and f.velocity.is_zero_approx() and f.mode==f.Mode.FLYING,"Hold at point without docking")
 check(f.clearance().contains("waypoint"),"A coordinate is not a request to land at a previous contact")
 check(not ap.set_mark(f,0,Vector3(40000,0,0)) and ap.mark==goal,"Reject outside fix atomically")
 check(not ap.set_mark(f,0,Vector3(NAN,0,0)),"Reject non-finite mark")
 a.clear_course()
 check(ap.mark_sector<0,"Clear the point explicitly")
 check(ap.engage(f,1),"Pilot to a named landing site")
 a.select(0)
 check(f.destination==a.CATALOG[1].site and a.course_vector().is_equal_approx(a.position_of(1)-f.location),"Inspecting another site leaves berth guidance intact")
 ap.manual(f)
 a.fuel=100
 var destination:=Vector3(600,500,-2000)
 check(ap.set_mark(f,3,destination,false,true) and a.route==1,"Three-hop waypoint uses neighbouring corridors")
 for i in 3500:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if not ap.active():break
 check(a.sector==3 and f.location.distance_to(r.ORIGINS[3]+destination)<1.1 and a.route<0,"Arrive at local coordinates, not the gateway")
 f.reset(r.SOUNDING_BERTH);f.mode=f.Mode.FLYING
 # A pilot does not compete for a cargo crane. The port advisory reports service capacity only.
 var traffic=f.traffic
 var ports:={"port-33":{"capacity":2,"occupied":2,"waiting":3,"interrupted":false,"short":["water"]}}
 var remote:={"id":"sweep","name":"Survey tender","class":"hauler","from":"port-34","to":"port-34","docked":true,"progress":1,"remaining_ms":0,"assigned":true}
 traffic.apply(r.NAMES[3],[],{"ships":[remote],"ports":ports})
 check(traffic.port_summary(33).contains("3 waiting") and traffic.bulletin().contains("water"),"Current port shortage and service queue")
 check(h.radio.linked("npc/sweep") and not traffic.models.has("npc/sweep"),"Track distant assignment without spawning hull")
 h.traffic_id="npc/sweep";h.scan()
 check(h.scope_label.text.contains("Survey tender"),"Distant contact and scope use the same track")
 traffic.apply(r.NAMES[3],[],{"ships":[],"ports":{}})
 check(traffic.port_summary(33)=="" and traffic.bulletin()=="" and not h.radio.linked("npc/sweep"),"Resolved reports and absent contacts clear")
 h.scan()
 check(not h.scope_label.text.contains("Survey tender"),"Stale assignment disappears from scope")
 if not OS.get_environment("WAYPOINT_SHOTS").is_empty():
  f.location=f.landing_point(f.berth)+Vector3(8,18,28)
  a.select(33);a.hail();f.assisted=false
  check(a.permit==33,"Request the approach over the radio")
  f.attitude=Basis.looking_at(Vector3(-8,-18,-28));f.sync_view()
  for i in 22:await physics_frame
  await capture("waypoint-pad")
  f.assisted=true
 f.location=f.landing_point(f.berth)+Vector3.UP*70;a.fuel=100
 var survey=a.world.survey
 check(survey.take(34,33) and survey.plot_entry(f),"Plot a generated survey entry")
 check(ap.mark_sector==3 and ap.survey_entry and ap.resume(f),"Survey entry can start from drive controls")
 check(home._leave_pilot(),"Captain leaves the helm while en route")
 await preload("helm_wait.gd").settle(home.walker)
 for i in 5000:
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if not ap.active():break
 check(f.location.distance_to(ap.endpoint(f))<1.1 and survey.mask==0 and not ap.guiding,"Arrive at Raincatch without collecting free coverage")
 check((-f.attitude.z).dot(Vector3.RIGHT)>.99,"Align with first survey strip")
 home.walker.sit()
 f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(survey.guiding_cell(f)==0 and a.course_vector().x>0,"Sweep cue leads to the next uncovered cell")
 for i in 160:
  f.tick(.05,Vector2.ZERO,0,1.0,Vector2.ZERO,false)
  if survey.mask!=0:break
 check(survey.mask>0 and survey.guiding_cell(f)>0,"Normal thrust moves the cue to the next unsurveyed cell")
 if not OS.get_environment("WAYPOINT_SHOTS").is_empty():
  for i in 25:await physics_frame
  await capture("waypoint-survey")
 # Exercise re-entry with a saved first row. Alternating ends avoid a deadhead return.
 survey.mask=(1<<survey.SIDE)-1
 check(survey.next_cell()==9 and survey.plot_entry(f),"Next strip starts at the eastern end")
 check(survey.entry_heading(3,ap.mark)==Vector3.LEFT,"Face west for the second strip")
 # After four full strips there is enough coverage to return to the office.
 var total:=0
 for id:int in survey.BRIEFS:
  survey.active=id
  for strip in survey.SIDE:
   survey.mask=(1<<(strip*survey.SIDE))-1
   if survey.ready():
    check(not survey.plot_entry(f),"No new entry after sufficient coverage")
    continue
   check(survey.plot_entry(f) and ap.mark_sector==r.CONTACTS[id].sector,"Survey entry %d / %d"%[id,strip])
   total+=1
 print("Survey entry checks: ",total)
 print("WAYPOINT: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
