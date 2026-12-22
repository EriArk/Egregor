# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
var h
var w:ShipWalker
var r
var out:=OS.get_environment("SHIP_ECHO_SHOTS")
func check(ok:bool,label:String) -> void:
 if not ok:errors.append(label);push_error(label)
func frames(n:int) -> void:
 for i in n:await physics_frame
func key(code:int,press:bool) -> void:
 var e:=InputEventJoypadButton.new();e.button_index=code;e.pressed=press
 Input.parse_input_event(e);Input.flush_buffered_events()
func tap(code:int) -> void:key(code,true);key(code,false)
func trigger(axis:int,value:float) -> void:
 var e:=InputEventJoypadMotion.new();e.axis=axis;e.axis_value=value
 Input.parse_input_event(e);Input.flush_buffered_events()
func shot(label:String) -> void:
 if out=="" or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out+"/"+label+".png")
func face(at:Vector3) -> void:
 var v:Vector3=at-w.pivot.global_position
 w.yaw=atan2(-v.x,-v.z)
 w.pitch=atan2(v.y,v.length())-.03
func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-echo-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 w=h.walker;r=h.echoes
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(8)
 var f=h.flight
 var count:=0
 for site in f.BERTHS.size():
  if not f.Regions.ISLANDS.has(f.Regions.BERTH_CONTACT[site]):continue
  f.reset(site);h._outside(true);w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.06))
  await frames(3)
  if site==r.Bloom.SITE:check(r.on_crown() and not r.gate,"Crown has a permanent encounter")
  else:check(r.gate!=null,"Gate on island %d"%site)
  count+=1
 check(count>0,"Island registry populated")
 print("ISLANDS ",count)
 f.reset(1);h._outside(true);await frames(3)
 if not r.gate:quit(1);return
 var credits:int=f.avionics.world.captain_credits
 var origin:Vector3=r.global_position
 w.global_position=origin+Vector3(.1,.27,2.25);w.velocity=Vector3.ZERO;w.yaw=0;w.pitch=-.12
 await frames(22)
 tap(JOY_BUTTON_LEFT_STICK)
 await shot("gate")
 tap(JOY_BUTTON_X);await frames(5)
 check(r.foes.size()==2 and h.kit.slot==3,"Use opens first wave and equips Pulse")
 if r.foes.size()<2:quit(1);return
 var foe=r.foes[0]
 face(foe.visual.global_position);await frames(12)
 await shot("duel")
 tap(JOY_BUTTON_Y);await frames(15)
 check(h.kit.slot==4,"Prism swap")
 var v=foe.visual.global_position-w.camera.global_position
 w.yaw=atan2(-v.x,-v.z);w.pitch=asin(v.normalized().y)
 await frames(6)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
 check(foe.state.marked>0 and w.vitals.energy<100,"Prism marks")
 await shot("prism")
 await frames(19)
 key(JOY_BUTTON_RIGHT_SHOULDER,true);await frames(3)
 await shot("powers")
 key(JOY_BUTTON_Y,true);key(JOY_BUTTON_Y,false);key(JOY_BUTTON_RIGHT_SHOULDER,false)
 await frames(2)
 check(foe.pools.health==0 and roundi(w.vitals.mana)==32 and h.kit.slot==4,"Arc consumes mark and does not swap")
 await shot("arc")
 if not r.foes.is_empty():face(r.foes[0].visual.global_position)
 await frames(39)
 await shot("danger")
 key(JOY_BUTTON_RIGHT_SHOULDER,true);tap(JOY_BUTTON_B);key(JOY_BUTTON_RIGHT_SHOULDER,false)
 await frames(4)
 check(r.foes.size()>0 and r.foes[0].state.frozen>0,"Frost stops the remaining echo")
 await shot("frost")
 # A second cast must be refused, even if the player has mana left.
 var before:float=w.vitals.mana
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(w.vitals.mana==before,"Frost cooldown or insufficient mana refuses cast")
 await frames(28)
 if r.foes.is_empty():quit(1);return
 # Bring the frozen opponent into the attack sector to exercise the full combo.
 foe=r.foes[0]
 w.pitch=-.13
 foe.visual.global_position=w.global_position+Vector3.UP-w.camera.global_basis.z*1.3
 tap(JOY_BUTTON_B);await frames(2)
 check(foe.pools.health<48 and r.moves.chain==1,"First crescent hits")
 await frames(17);tap(JOY_BUTTON_B);await frames(19);tap(JOY_BUTTON_B);await frames(4)
 check(r.moves.chain==3 and r.intermission>0,"Finisher precedes second wave")
 await shot("crescent")
 await frames(81)
 check(r.wave==2 and r.foes.size()==3,"Second wave spawns after the combo")
 if r.wave!=2:quit(1);return
 await shot("elder")
 await frames(30)
 foe=r.foes[0]
 check(foe.elder and foe.pools.shield==32,"Second wave contains shielded guardian")
 # Deterministic warning, cancellation and recovery under the actual camera.
 foe.delay=.01;await frames(6)
 check(foe.warning.visible and foe.warning_left>0,"Ground warning before hit")
 await shot("warning")
 var shield:float=w.vitals.shield
 h._pause(true)
 var remaining:float=foe.warning_left
 await frames(8)
 check(foe.warning_left==remaining and shield==w.vitals.shield,"Pause freezes enemies")
 h._pause(false)
 await frames(92)
 check(w.vitals.shield<shield,"Standing in a warning costs shield")
 var old_hp:float=w.vitals.health
 var old_shield:float=w.vitals.shield
 r.moves.evade=.24
 foe.warning.global_position=w.global_position
 r.detonate(foe)
 check(w.vitals.health==old_hp and w.vitals.shield==old_shield,"Roll negates detonation")
 # Extra jump only once. Aim in the descent to glide, then plunge.
 w.vitals.restore(&"energy",100)
 key(JOY_BUTTON_A,true);await frames(3);key(JOY_BUTTON_A,false);await frames(4)
 key(JOY_BUTTON_A,true);await frames(3);key(JOY_BUTTON_A,false)
 check(w.motor.air_step_used and is_equal_approx(w.vitals.energy,100.) and w.has_node("AirSeal"),"Double jump leaves a seal, free of charge")
 key(JOY_BUTTON_A,true);await frames(2);key(JOY_BUTTON_A,false)
 check(w.motor.started_mobility!=&"air_step" and is_equal_approx(w.vitals.energy,100.),"No third jump")
 w.vitals.energy=0.;w.energy_delay=1.
 trigger(JOY_AXIS_TRIGGER_LEFT,1.)
 for i in 30:
  await physics_frame
  if w.motor.gliding:break
 check(w.motor.gliding and w.vitals.energy==0.,"Aim slows descent at zero energy")
 w.vitals.restore(&"energy",100)
 trigger(JOY_AXIS_TRIGGER_LEFT,0.)
 tap(JOY_BUTTON_B);check(w.diving,"Air strike starts plunge")
 await frames(14)
 check(not w.diving and w.is_on_floor(),"Comet ends on ground")
 # Resolve a clustered wave with repeated heavy strikes and verify the exit.
 for enemy in r.foes:
  enemy.visual.global_position=w.global_position+Vector3.UP-w.camera.global_basis.z*1.4
  enemy.state.frozen=6.
 await frames(38)
 for repeat in 5:
  if not r.started:break
  tap(JOY_BUTTON_RIGHT_STICK);await frames(40)
 check(not r.started and r.foes.is_empty() and r.rest>0 and w.vitals.shield==50,"Wave cleared and suit restored")
 check(f.avionics.world.captain_credits==credits+f.avionics.world.RIFT_FEE,"Credit the completed encounter once")
 r.rest=0
 if r.close_to_gate():tap(JOY_BUTTON_X)
 check(r.started,"Rift can be repeated")
 w.damage(600)
 check(not r.started and r.foes.is_empty() and w.vitals.health==100,"Defeat returns to safety")
 check(f.avionics.world.captain_credits==credits+f.avionics.world.RIFT_FEE,"Defeat earns nothing")
 h._outside(false)
 check(not r.gate and r.site<0 and not w.diving,"No combat state onboard")
 print("RIFT ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
