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
 h.training.dismiss_intro()
 var r=a.raid
 var prev=a.target
 a.sector=1
 check(r.risk(a)==0.,"Prism is protected")
 a.sector=2
 var drift=r.risk(a)
 a.sector=0
 check(r.risk(a)>0 and r.risk(a)<drift and drift<.5,"Even the high risk leg is usually clear")
 f.attitude=Basis.IDENTITY;f.location=Vector3(0,1300,4200)
 a.cruise=true;f.throttle=1.;f.velocity=Vector3.FORWARD*150.
 r.rng.seed=457
 var threats:=0
 for i in 200:
  r.leg=-1;r.monitor(a,.02)
  if is_finite(r.trigger):
   check(r.trigger>=1700.,"Short hops are clear")
   threats+=1
 check(threats>0 and threats<40,"Draw once per route, not once per tick")
 r.trigger=INF
 for i in 300:r.monitor(a,.2)
 check(not r.pulling,"Long quiet journey stays quiet")
 r.trigger=2000.;r.distance=1999.
 f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(r.pulling and not r.active(a),"Cruise enters warning, no attacker yet")
 check(not ap.engage(f,1),"Autopilot cannot skip interception")
 for i in 155:
  f.attitude=Basis.looking_at(r.vector(),Vector3.UP)
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if not r.pulling:break
 check(not r.pulling and a.cruise and a.hostile_id<0 and r.grace>0.,"Tracking breaks the tether")
 r.begin(a)
 for i in 12:f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,true)
 check(r.pulling,"Brake requires a hold")
 f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,true)
 check(r.active(a) and not a.cruise and r.cooldown==3. and a.target==a.hostile_id,"Controlled drop selects real contact")
 check(a.blocker("cruise")!="" and a.blocker("jump")!="" and a.blocker("boost")=="","Drive cooling preserves normal flight")
 var data=JSON.parse_string(JSON.stringify(r.packet(a)))
 check(r.valid(data) and a.sky.valid_cabin(a.sky.cabin(),a.sector),"Live contact fits the captain's telemetry")
 var bad=data.duplicate();bad[3]=4.
 check(not r.valid(bad) and not r.valid([NAN]),"Reject malformed trajectory")
 var replica=a.Snare.new();replica.restore(a,data)
 check(replica.point(.7).distance_to(r.point(.7))<.1,"Same lead after handover")
 a.hardpoints();a.acquire();a.group=a.Group.PULSE
 a.fire()
 for i in 19:a.advance(.05)
 check(a.npc_shield<100 and r.hull==100.,"Pulse meets moving shield")
 a.group=a.Group.LASER;f.attitude=Basis.looking_at(f.location.direction_to(r.point()),Vector3.UP)
 a.fire()
 check(a.npc_shield<50 and r.hull==100.,"Beam tuned to shield")
 a.hit_hostile(48.)
 check(a.npc_shield<=0. and a.disabled_time<=0.,"Shield break is not a kill")
 a.hit_hostile(25.);check(r.hull<75.,"Pulse against exposed hull")
 a.hit_hostile(48.);a.hit_hostile(25.)
 check(a.disabled_time>0. and a.debris.has(a.sector) and a.target==prev,"Wreck and restore prior course")
 for i in 64:a.advance(.5)
 check(a.hostile_id<0 and not r.active(a),"Clear transient contact")
 r.begin(a)
 for i in 260:
  f.attitude=Basis(Vector3.UP,PI)*r.course
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if not r.pulling:break
 check(not a.cruise and r.cooldown>11. and r.active(a),"Losing control forces long cooldown")
 var btn:=InputEventJoypadButton.new();btn.pressed=true
 h.prompts.gamepad=true
 for family in ["xbox","playstation","nintendo"]:
  h.prompts.family=family
  check(h.instruments.shortcut("arms")==h.prompts.button_name(JOY_BUTTON_Y),"Deploy icon "+family)
  check(h.instruments.shortcut("group").ends_with(h.prompts.glyph("kite_group")),"Fighter and helm groups "+family)
 a.incoming=3.
 btn.button_index=JOY_BUTTON_LEFT_SHOULDER;h._input(btn)
 btn.button_index=JOY_BUTTON_B;h._input(btn)
 check(a.incoming==0 and a.flare_time>0,"Shown defence shortcut reaches the resolver")
 btn.button_index=JOY_BUTTON_Y;k.input(btn)
 check(k.lance and h.crew._valid([3,0,0,0,0,0,0,0,0,0,0,0,-1]),"Kite alternate group also fits remote seat")
 if not k.camera:k.build()
 k.position=f.location+f.attitude*k.START;k.contact=a.hostile_id
 k.basis=Basis.looking_at(k.position.direction_to(r.point()),Vector3.UP)
 a.npc_shield=100.;k.pulse()
 check(a.npc_shield<86. and k.cooldown==.5,"Kite lance and charge interval")
 h.queue_free();await process_frame
 print("INTERDICTION: ","PASS" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
