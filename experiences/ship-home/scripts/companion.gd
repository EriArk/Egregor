# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A private companion, never a physical crew seat or a mission objective.
## The flight deck and the pilot both keep their original input priority.
const Memory=preload("companion_memory.gd")
const Facts=preload("companion_facts.gd")
const Model=preload("companion_model.gd")
const Cradle=preload("companion_cradle.gd")
const Travel=preload("companion_flight.gd")
const Voice=preload("companion_voice.gd")
const Talk=preload("conversations/helper.gd")
const Port="fox-cradle"
var ship
var memory:=Memory.new()
var facts:=Facts.new()
var voice:=Voice.new()
var travel:=Travel.new()
var attention:=preload("companion_attention.gd").new()
var shore:=preload("companion_shore.gd").new()
var pad:=Cradle.new()
var keepsake:=preload("companion_play.gd").new()
var rail:=Node3D.new()
var fox:Model
var motor:Node3D
var panel:=preload("companion_card.gd").new()
var guide:=""
var last_place:=""
var goal_state:=""
var asked:=""
var heading_home:=false
var approach:=false
var at_helm:=false
var departed:=false
var remaining:=0.
var intro_phase:=-1.
var still:=0.
var warm:=0.
var purr:=0.
var greeting:=0.
var cue:=0.
var interval:=0.
var update_in:=0.
var held_notice:=""
var speaker_in_use:=false
var companion_camera:Camera3D
var previous_camera:Camera3D
var previous_player:=true
var old_mouse:int
var guest:=false
var offstage:=false
var at_nest:=true
var remote_show:=false
var started:=false
var _welcome_tried:=false

func setup(home):
 ship=home;name="DeckCompanion"
 add_child(pad);pad.build()
 pad.add_child(keepsake);keepsake.build(Model.UNIT)
 add_child(rail);rail.position=Travel.PANEL
 Cradle.catch_rail(rail);rail.hide()
 ship.game_hud.add_child(panel);panel.bind(self)
 voice.voices_changed.connect(panel.rebuild)
 reset()

func forget():
 if held_notice!="":quiet()
 _welcome_tried=false
 keepsake.reset()
 if panel.visible:close(false)
 if shore.site!=shore.NONE:shore.leave(self)
 if motor:motor.mute(true)
 voice.close()
 memory.owner="";facts.reset();guide="";asked="";held_notice=""
 speaker_in_use=false
 if fox:
  fox.rig.greeting=0.
  fox.hide()
 pad.link_active(false,false)
 rail.hide();started=false

func reset():
 forget()
 memory.bind(ship);facts.bind(ship,memory)
 voice.prepare(self)
 if fox:travel.reset()
 approached(false);at_helm=false;departed=false
 greeting=0.;intro_phase=-1.;still=0.;warm=0.;purr=0.;remaining=0.;cue=0.
 interval=0.;update_in=0.;offstage=false;guest=false;remote_show=false
 started=memory.allowed()
 at_nest=true
 pad.intensity(false,0.)
 pad.link_active(memory.headset(),memory.option_for("light"))
 if not started:return
 if fox:update_effects()
 if memory.option_for("presence") in [0,2]:voice.resume(memory.option_for("voice"))
 if memory.option_for("hush") and ship.flight.mode!=ship.flight.Mode.BERTH:departed=true

func approached(begin:bool):
 attention.clear()
 approach=begin
 heading_home=false
 last_place="";goal_state="";guide="";asked=""
 if travel:travel.settle=0.

func build():
 if fox:return
 fox=Model.new();fox.name="Navigator"
 add_child(fox)
 fox.scale=Vector3.ONE*Model.UNIT
 fox.build()
 motor=preload("companion_sound.gd").new()
 fox.add_child(motor)
 motor.bind(ship)
 travel.setup(ship,fox,pad)
 update_effects()

func update_effects():
 pad.link_active(memory.headset(),memory.option_for("light"))
 if not fox:return
 var gestures:bool=memory.option_for("presence")==1
 var silent:bool=not memory.option_for("effects") or not memory.visible() or memory.option_for("hush")
 if motor.muted!=silent:motor.mute(silent)
 fox.lit=memory.option_for("light")
 fox.pulse=memory.option_for("pulse")
 if gestures or not memory.visible() or memory.option_for("voice")=="":
  voice.hush();speaker_in_use=false

func apply_presence():
 keepsake.reset()
 if not memory.visible():
  quiet()
  if fox:travel.reset()
  if fox:fox.hide()
  pad.intensity(false,0.)
  approached(false);at_nest=true;intro_phase=-1.
  if memory.option_for("presence")==3:voice.close()
 else:
  build();fox.show()
  fox.rest=0.;fox.animate(.033);pad.intensity(memory.option_for("light"),.62)
  if panel.visible and panel.screen=="preferences":voice.probe()
 update_effects()
 if companion_camera:align_camera()

func _exit_tree():
 voice.close()

func can_talk()->bool:
 return started and (facts.private_deck() or (shore.site>=0 and shore.assigned and not shore.hands_busy())) and not ship.walker.seated and not ship.walker.stationary and not ship.walker.helm_transfer.active and not ship.editing and not ship.riding and not ship.lift_passage.active

# Optional local wayfinding only. No ship control, job or automatic trip.
func pier_goal()->bool:
 if not started or not memory.allowed() or not memory.option_for("met") or memory.option_for("presence")==3:return false
 if not ship.outside or panel.visible or ship.fishing.phase!=ship.fishing.Phase.AWAY or not shore.available(ship):return false
 var port:int=memory.option_for("pier")
 if port<0 or ship.visit_berth()!=port or not ship.flight.fishing_spots.has(port):return false
 if ship.walker.field_aiming or ship.kit.held or ship.walker.motor.crouched or ship.walker.diving:return false
 var spot:Vector3=ship.flight.to_global(ship.flight.fishing_spots[port])
 # Sella can still have the prompt at the outer edge of the pier.
 # Retire the pin only when the captain can actually equip the rod.
 return ship.walker.global_position.distance_squared_to(spot)>2.6*2.6 or ship._station()!="fish"

func nearby()->bool:
 if not can_talk():return false
 var p:Vector3=ship.walker.position
 # A physical control at the pad remains reachable with all modes off.
 if not ship.outside and p.z>pad.position.z+.09 and p.distance_squared_to(pad.position-Vector3.UP*.804)<1.43:return true
 if not fox or not fox.visible or at_nest or at_helm or not memory.visible():return false
 var delta:Vector3=fox.position-p
 if delta.y< -.4 or delta.y>1.578 or ship.walker.is_moving:return false
 var forward:Vector3=-ship.walker.camera.global_basis.z
 # Following at the captain's elbow must not keep a prompt on screen.
 var across:=Vector2(delta.x,delta.z)
 if across.length_squared()>1.534 or Vector2(forward.x,forward.z).normalized().dot(across.normalized())<.72:return false
 var eye:=p+Vector3.UP*1.145
 var tip:Vector3=fox.position+Vector3.UP*.201
 if ship.outside:return shore.clear_between(eye,tip)
 return travel.free_space(eye-Vector3.UP*.218,tip-Vector3.UP*.218)

func focus_at()->Vector3:
 var at:=pad.global_position+Vector3.UP*.158
 var from:Vector3=ship.walker.global_position+Vector3.UP*1.15
 if fox and fox.visible and (at.distance_to(from)>1.36 or fox.global_position.distance_to(from)<1.26):
  at=fox.global_position+Vector3.UP*.187
 return at

func caption()->String:
 if memory.option_for("presence")==3:return Memory.t("Companion settings")
 if memory.option_for("met"):return Memory.t("Talk to %s")%memory.name_for()
 return Memory.t("Say hello")

func announce(source:String,voluntary:=false):
 if ship.speech.visible:return
 if not memory.allowed() or memory.option_for("presence")==3:return
 if not voluntary and (not facts.advisory_safe() or memory.option_for("hush") or memory.option_for("frequency")==0):return
 var msg:String=memory.name_for()+"  ·  "+Memory.t(source)
 if not panel.visible:
  if ship.message_time>0. and held_notice!=ship.message:return
  ship.notify(msg);held_notice=msg
 speak(source,voluntary)
 cue=1.5
 if fox and memory.visible() and not motor.muted:motor.play_cue("chirp")

func speak(source:String,voluntary:=true,values:=[]):
 if not memory.allowed() or memory.option_for("presence") not in [0,2] or memory.option_for("hush") or ship.paused or ship.suspended_for_focus:return
 var code:String=memory.option_for("spoken")
 var id:String=memory.option_for("voice")
 if id!="" and code!="":
  var line:=Talk.words(facts,source,code)
  if voluntary:voice.hush();speaker_in_use=false
  if line!="" and not values.is_empty():line=line%values
  if line!="":speaker_in_use=voice.say(code,id,line,1 if voluntary else 0)

func quiet():
 voice.hush();speaker_in_use=false
 if held_notice!="":
  if ship.message==held_notice:ship.message_time=0.;ship.message=""
  var a=ship.flight.avionics
  if a.reply==held_notice:a.reply_time=0.;a.reply=""
  held_notice=""

func align_camera():
 var aim:=pad.global_position+Vector3.UP*.161
 var yaw:=pad.rotation.y
 if fox and memory.visible() and not remote_show:
  aim=fox.global_position+Vector3.UP*(fox.head.position.y*Model.UNIT+.024)
  yaw=fox.rotation.y
 var dir:=Vector3.BACK.rotated(Vector3.UP,yaw-.237)
 var side:=Vector3.RIGHT.rotated(Vector3.UP,yaw-.237)
 var pos:=aim+dir*.876+Vector3.UP*.133
 companion_camera.global_position=pos
 companion_camera.look_at(aim+side*.255)
 companion_camera.fov=39.

func open():
 if panel.visible or ship.speech.visible or not can_talk() or not nearby():return
 if not ship.outside and ship.training.trip.story.preview>0.:ship.training.trip.story.silence()
 quiet()
 ship.prompts.clear_world()
 ship.walker.walking=false;ship.walker.attend(null)
 ship.walker.require_neutral=true
 old_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 previous_player=ship.walker.visible;previous_camera=get_viewport().get_camera_3d()
 companion_camera=Camera3D.new();companion_camera.near=.025
 add_child(companion_camera)
 ship.Exterior.configure_camera(companion_camera,not ship.outside)
 ship.walker.hide()
 if memory.visible():
  build()
  fox.show()
  if fox.position.distance_to(ship.walker.position)>2.17:
   # Leave her where she was. A remote call uses the charging port.
   remote_show=true
  if not remote_show:
   fox.awake=1.;fox.rest=0.;fox.focus=Vector2.ZERO
   fox.animate(.033)
  motor.play_cue("wake")
 align_camera()
 companion_camera.make_current()
 panel.open_card()

func close(resume:=true):
 if not panel.visible:return
 panel.finish()
 ship.walker.visible=previous_player
 if is_instance_valid(previous_camera):previous_camera.make_current()
 elif ship.walker.camera.is_inside_tree():ship.walker.camera.make_current()
 if is_instance_valid(companion_camera):
  companion_camera.clear_current(false);companion_camera.queue_free()
 companion_camera=null;previous_camera=null;remote_show=false;purr=0.
 if fox:fox.happy=0.
 ship.walker.require_neutral=true;ship.walker.walking=not ship.paused
 if ship.desktop_input:ship.desktop_input.mouse_delta=Vector2.ZERO
 if resume and not ship.paused:
  if ship.get_window().has_focus():Input.mouse_mode=old_mouse
  ship._capture_gameplay()
 if memory.option_for("voice")=="":voice.close()
 else:voice.hush()
 update_effects()
 if intro_phase>=0.:intro_phase=-1.

func do_action(action:String):
 if not panel.visible or ship.speech.visible or not memory.allowed():return
 var changes:Dictionary={"intro":true,"met":true}
 var line:=""
 match action:
  "hello":pass
  "pat":line=facts.personal(Facts.PET)
  "hush":
   changes.hush=not memory.option_for("hush")
   if changes.hush:changes.quiet_port=maxi(ship.flight.berth,0)
   line="I’ll keep quiet till we dock." if changes.hush else "Back on watch."
  "follow","nest","wait":changes.order=action
  _:
   if not action.begins_with("find/"):return
   var key:=action.get_slice("/",1)
   if key not in facts.hints_for_player() and not facts.damaged(key):return
   changes.order="follow"
 if not memory.save(changes):
  panel.message("Could not save. Try again.");return
 update_effects()
 if action=="hello":
  greeting=.891
  panel.page("main");panel.reply("Hello, Captain. Can you hear me?" if memory.headset() else facts.personal(Facts.BACK))
  if fox and memory.visible():motor.play_cue("chirp")
  return
 if action=="hush":
  if changes.hush:quiet()
  panel.message(line);return
 if action=="pat":
  purr=1.826;panel.reply(line)
  if fox:motor.play_cue("purr")
  return
 # Calling from the lower deck must never send her through the ceiling.
 approached(action=="follow" and at_nest and not ship.outside)
 if action=="nest":heading_home=true
 if action.begins_with("find/"):
  guide=action.get_slice("/",1);asked=facts.actual(guide);remaining=110.
  goal_state=facts.goal(guide)
  line=facts.guidance(guide)
  if panel.reply(line,true):return
 close()
 if fox and action!="wait":motor.play_cue("takeoff")

# The first walk across the owner's upper deck need not be a stop at the
# cradle. Use the same hull and passenger checks as the yard inspection.
func _welcome_ready()->bool:
 if _welcome_tried or panel.visible or not memory.allowed() or not is_visible_in_tree():return false
 if memory.option_for("presence")==3 or memory.option_for("hush") or memory.option_for("frequency")==0:return false
 if memory.option_for("order")!="follow" or ship.training.trip.story.preview>0.:return false
 if not ship._free_look() or ship.quick.visible or ship.comms.visible or ship.foot.wheel:return false
 if ship.crew.panel.camera_view or ship.flight.autopilot.active() or is_instance_valid(ship.leisure):return false
 var w=ship.walker
 if w.avatar_owner not in ["",memory.owner]:return false
 var deck=ship.day.deck
 if w.seated:
  if not w.position.is_equal_approx(w.PILOT_ORIGIN) or not w.pilot_camera.current:return false
  if ship.flight.avionics.reply_time>0. or ship.instruments.stowing_landing or not deck._aboard():return false
 elif absf(w.position.y)>.19 or ship.message_time>0. or not deck._walking():return false
 return deck._at_yard() and deck._owner()==ship.day.pilot and ship.day.can_board()

func _welcome():
 # A visible hand has actually waved, or the selected headset is replying
 # through its usual caption. Neither a timer nor boarding alone is contact.
 if not memory.headset():
  if not fox.is_visible_in_tree() or fox.rig.greeting<=0. or fox.rig.gestures[0]<=0.:return
  motor.play_cue("wake")
 var source:="There you are, Captain! I’m flying with you!"
 if memory.option_for("character")!=0:source=facts.personal(Facts.HELLO)
 var msg:=memory.name_for()+"  ·  "+Memory.t(source)
 ship.notify(msg)
 if ship.walker.seated:
  var a=ship.flight.avionics
  if a.reply!=msg or a.reply_time<=0.:return
  a.reply_time=3.5
 else:
  if ship.message!=msg or ship.message_time<=0.:return
  ship.message_time=3.5
 held_notice=msg
 if ship.sound.enabled and not ship.sound.silent:speak(source,false)
 # A failed save rolls back both flags. Leave Say hello available now,
 # and allow a fresh welcome next boarding instead of writing every tick.
 _welcome_tried=true
 if not memory.save({"intro":true,"met":true}):
  held_notice=memory.name_for()+"  ·  "+Memory.t("Could not save. Try again.")
  ship.notify(held_notice)

func _process(delta:float):
 if not started or not ship.cabin_ready:return
 if ship.speech.visible and not panel.visible and speaker_in_use:quiet()
 if panel.visible and (ship.paused or ship.suspended_for_focus):
  panel.cancel_contact();quiet();return
 var aboard:=facts.private_deck()
 # The helper is aboard the yard's hull until the pilot meets it there.
 # Returning owners still retain their own Follow/Wait preference.
 var site:=shore.NONE
 var waiting_on_deck:bool=ship.day.in_school() and not memory.option_for("met")
 if not aboard and not waiting_on_deck and memory.visible():
  var order:String=memory.option_for("order")
  var here:=shore.location(ship)
  if order=="follow" or (order=="wait" and shore.assigned and shore.site==here):site=here
 if panel.visible and (not memory.allowed() or ship.transit_locked or shore.site!=site or (not aboard and site==shore.NONE)):close(false)
 if shore.site!=shore.NONE and shore.site!=site:shore.leave(self)
 if not aboard:
  if ship.outside:_welcome_tried=false
  if not offstage:
   greeting=0.
   if fox:fox.rig.greeting=0.
   keepsake.reset()
   quiet();pad.intensity(false,0.);pad.link_active(false,false);rail.hide()
   if fox:fox.hide()
   if not memory.allowed():voice.close();guest=true
   offstage=true
  if site!=shore.NONE and not ship.paused and not ship.suspended_for_focus and not ship.transit_locked:
   if shore.site==shore.NONE:
    build();shore.enter(ship,self,site)
   interval+=delta
   if interval>.025 or panel.visible:
    var elapsed:=minf(interval,.115)
    interval=0.
    if panel.visible:panel.tick(elapsed);_pet(elapsed)
    else:shore.tick(elapsed,self)
  return
 if offstage:
  if guest and memory.option_for("presence") in [0,2]:voice.resume(memory.option_for("voice"))
  guest=false;offstage=false
  at_nest=true;at_helm=false
  if fox:
   travel.reset()
   if memory.visible() and memory.option_for("met") and memory.option_for("order")=="follow" and ship.walker.position.y< -1.:
    # Cabin and exterior are different visibility layers. Re-enter at
    # the same level as the lift before exposing the cabin model.
    at_nest=not travel.board()
    if not at_nest:approached(false)
 if ship.paused or ship.suspended_for_focus or ship.transit_locked:
  quiet();return
 interval+=delta
 var d2:float=ship.walker.position.distance_squared_to(fox.position if fox else pad.position)
 var rate:=.017 if panel.visible or d2<5. or ship.walker.seated else (.041 if d2<18. else .091)
 if interval<rate-.002:return
 # A low-frequency rest tick may be pending when the car starts.
 # Don't count that stationary time as an extra step onto the platform.
 var dt:=minf(.116,interval)
 if ship.lift_passage.active:dt=minf(dt,maxf(rate,delta))
 interval=0.
 var a=ship.flight.avionics
 var parked:bool=ship.flight.mode==ship.flight.Mode.BERTH
 if not parked:
  departed=true;_welcome_tried=false
 elif departed:
  departed=false
  if memory.option_for("radio_note")==1 or memory.option_for("fuel_note")==1:facts.reset()
  memory.remember_arrival(ship.flight.berth);update_effects()
 if not panel.visible and (ship.training.trip.story.preview>0. or not parked or speaker_in_use and (ship.computer.visible or ship.quick.visible)):
  quiet()
 if panel.visible:panel.tick(dt)
 var dangerous:bool=a.incoming>0. or a.raid.active(a) or a.disabled_time>0. or a.charge>0. or a.transit>0.
 var welcome:=waiting_on_deck and parked and not dangerous and _welcome_ready()
 if not memory.visible():
  if fox:fox.hide()
  var ear:=memory.headset()
  pad.link_active(ear,memory.option_for("light"))
  pad.intensity(ear and panel.visible and memory.option_for("light"),.93 if ear and memory.option_for("pulse") and voice.busy() else 0.)
  if ear and welcome:_welcome()
  elif not panel.visible and ear:_listen(dt)
  return
 # Wait until the ship has finished presenting its first playable frame.
 if not fox:
  warm+=dt
  if warm<.493 and not welcome:return
  build()
 if not fox.visible:fox.show()
 keepsake.advance(dt,fox.lit and at_nest and not at_helm)
 if welcome:greeting=.78
 greeting=maxf(.0,greeting-dt)
 fox.rig.greeting=smoothstep(.0,.268,greeting)*(1.-smoothstep(.634,.891,greeting))
 cue=maxf(.0,cue-dt)
 if panel.visible:_pet(dt);return
 fox.happy=0.
 if ship.walker.seated or ship.walker.helm_transfer.active:
  var boarding:=parked and (welcome or (_welcome_tried and at_helm))
  _helm(dt,dangerous or (not boarding and ship.flight.mode!=ship.flight.Mode.FLYING),boarding)
  if welcome:_welcome()
  return
 if at_helm:travel.perch(false);at_nest=true;at_helm=false;rail.hide()
 if dangerous or ship.editing:quiet()
 _deck(dt,dangerous,welcome or (_welcome_tried and greeting>0.))
 if welcome:_welcome()
 else:_listen(dt)

func _pet(dt:float):
 purr=maxf(.0,purr-dt)
 fox.focus=Vector2(-.18,.28);fox.tilt=-.126;fox.awake=.786
 fox.happy=smoothstep(.0,.25,purr)*(1.-smoothstep(1.49,1.826,purr))
 if not remote_show:fox.rest=0.
 if at_nest and not remote_show and not ship.outside and purr<=0.:
  if keepsake.use(dt,fox,.8):motor.play_cue("step")
 else:keepsake.release()
 fox.animate(dt)

func _listen(dt:float):
 if ship.speech.visible:return
 update_in-=dt
 if update_in<=0.:
  var hint:=facts.poll(.241);update_in=.241
  if hint!="":announce(hint)
 if held_notice!="" and (ship.message_time<=0. or ship.message!=held_notice):
  var a=ship.flight.avionics
  if a.reply_time<=0. or a.reply!=held_notice:held_notice=""

func _wave():
 var toward:Vector3=fox.to_local(ship.walker.global_position+Vector3.UP*1.25).normalized()
 fox.focus=Vector2(toward.x,toward.y)
 fox.tilt=-.16*fox.rig.greeting
 fox.rest=(.37 if at_helm else 1.)*(1.-fox.rig.greeting)
 fox.awake=fox.rig.greeting

func _helm(dt:float,unsafe:bool,boarding:=false):
 keepsake.release()
 if memory.option_for("order")=="wait" and not at_helm:
  fox.rest=move_toward(fox.rest,.78,dt*.408);fox.animate(dt);return
 var present:bool=not unsafe and (memory.option_for("met") or boarding) and memory.option_for("order")=="follow" and not ship.walker.helm_transfer.active and not ship.dock.visible
 if present:
  var lens:Camera3D=ship.walker.pilot_camera
  if get_viewport().get_camera_3d()!=lens:present=false
  var size:=get_viewport().get_visible_rect().size
  var p:=lens.unproject_position(Travel.PANEL+Vector3.UP*.168)
  # Never leave a sliced face on the rim of a narrow field of view.
  var ratio:=p/size
  if ratio.x>.892 or ratio.x<.667 or ratio.y>.588 or ratio.y<.379 or lens.is_position_behind(Travel.PANEL):present=false
 if present!=at_helm or not travel.on_pad:
  attention.clear();travel.perch(present)
  at_helm=present;at_nest=not present;rail.visible=present
  pad.intensity(not present and memory.option_for("light"),0.)
 if at_helm:
  attention.bridge(dt,ship.flight,fox)
 else:fox.rest=1.
 if boarding and greeting>0.:_wave()
 fox.animate(dt)

func _deck(dt:float,danger:bool,waving:=false):
 var ordered:String=memory.option_for("order")
 var manual:bool=ordered=="nest" or danger or ship.editing
 if manual:guide="";approach=false;intro_phase=-1.
 var p:Vector3=ship.walker.position
 var calm:bool=not manual and facts.advisory_safe() and absf(p.y)<.48
 if at_nest and not memory.option_for("met") and not memory.option_for("intro") and not ship.day.in_school():
  if calm and p.distance_to(pad.position)<3.18:still+=dt
  else:still=0.
  # Let the emergency recording have the first quiet interval. Existing
  # voyages without an eligible recording get the same meeting later.
  if still>=2.4 and intro_phase<0. and (not ship.training.trip.story.record.is_empty() or still>15.):
   intro_phase=0.;motor.play_cue("wake")
 if intro_phase>=0.:
  intro_phase+=dt
  if intro_phase>1.1 and at_nest:
   ship.store.companion.v=1;ship.store.companion.intro=true
   approach=true
  if intro_phase>6.34:
   intro_phase=-1.;approach=false;heading_home=true
 var deployed:bool=memory.option_for("met") and ordered=="follow" and not manual
 if at_nest and (approach or (deployed and calm and p.distance_to(pad.position)<2.75) or guide!=""):
  at_nest=false;travel.on_pad=false;travel.time_to_turn=0.
  motor.play_cue("takeoff")
 var presses:int=fox.rig.presses
 if not at_nest:travel.begin_stride()
 if not at_nest and (manual or heading_home) and not ship.lift_passage.active:
  _return(dt)
 elif at_nest:
  fox.rest=1.-smoothstep(.0,.91,intro_phase)
  fox.focus=Vector2.ZERO;fox.tilt=0.
  fox.awake=1.-fox.rest
  fox.lift=0.;fox.reach=0.
  if waving:_wave()
 else:
  _accompany(dt,deployed,p)
 if not at_nest:
  travel.end_stride(dt,not (manual or heading_home or approach or ship.lift_passage.active or guide!="" or intro_phase>=.0),ordered=="wait")
 if at_nest and not danger and not ship.editing and intro_phase<0. and not waving and memory.option_for("met") and p.distance_to(pad.position)<2.57 and not ship.walker.is_moving:
  if keepsake.use(dt,fox,3.51):motor.play_cue("step")
 else:keepsake.release()
 pad.intensity(at_nest and memory.option_for("light"),1.-fox.rest if at_nest else .0)
 fox.animate(dt)
 if travel.drop>.0 and fox.rig.on_deck and fox.rig.presses!=presses:motor.play_cue("step")

func _return(dt:float):
 if travel.recover(dt,true) and travel.on_pad:
  at_nest=true;heading_home=false;return
 var goal:=Travel.EXIT
 travel.point(dt,false)
 if fox.position.y<.0:
  # Wait on the correct side of the deck until the lift is clear.
  goal=Travel.HATCH+Travel.RAIL+Vector3.UP*Travel.Art.LOWER_Y
  if fox.position.distance_to(goal)<.25 or travel.wants_lift:
   travel.wants_lift=true
   if travel.free_space(fox.position,Travel.HATCH+Travel.RAIL):goal=Travel.HATCH+Travel.RAIL
 elif fox.position.distance_to(goal)<.131 or fox.position.distance_to(pad.position)<.554:
  goal=pad.position
 var on_final:=goal==pad.position
 travel.move(dt,goal,on_final)
 fox.lift=lerpf(fox.lift,1. if not on_final else minf(1.,fox.position.distance_to(goal)*3.51),1.-exp(-dt*6.))
 fox.rotation.y=lerp_angle(fox.rotation.y,pad.rotation.y,1.-exp(-dt*4.2))
 if on_final and fox.position.distance_to(goal)<.014:
  travel.perch(false);at_nest=true;heading_home=false;motor.play_cue("perch")

func _accompany(dt:float,following:bool,p:Vector3):
 if approach and fox.position.distance_to(Travel.EXIT)<.165:
  if intro_phase<0.:approach=false
 if not approach and (following or guide!=""):travel.recover(dt,false)
 var want:=Travel.EXIT
 if not approach:want=travel.find_target(facts,guide,following)
 var lift_ride:bool=ship.lift_passage.active and ship.lift_passage.gate==ship.studio.deck_gate and ship.lift_passage.occupied
 if lift_ride and (following or guide!="") and fox.position.distance_to(travel.at_lift())<.837:
  fox.position=fox.position.move_toward(travel.at_lift(),dt*3.835)
  travel.nav=fox.position;travel.speed=Vector3.ZERO
 else:travel.move(dt,want,approach and fox.position.distance_to(pad.position)<.734)
 var point:=false
 if guide!="" and not lift_ride:
  remaining-=dt
  var id:=facts.goal(guide)
  if goal_state!=id:
   goal_state=id;announce(facts.guidance(guide),true)
  var changed:=facts.actual(guide)!=asked or (guide not in facts.GUIDES and not facts.damaged(guide))
  if remaining<=0. or changed or (id!="lift" and ship._station()==id and not ship.lift_passage.active):
   guide="";asked=""
  else:
   point=travel.settle>.134 and not travel.blocked
   if point and last_place!=id:
    last_place=id;motor.play_cue("chirp")
 if travel.blocked and travel.speed.is_zero_approx() and guide!="" and last_place!="blocked":
  last_place="blocked"
  announce("I can’t squeeze through here. Not even sideways.",true)
 var watch:Vector3=attention.watch(dt,ship,self)
 if point:watch=travel.watch
 elif cue>0. and held_notice!="" and facts.chosen in [Facts.LOST,Facts.READY,Facts.SAVE] and guide=="" and p.y>-.48:
  # The light and eyes turn to the actual receiver only while the
  # unchanged warning is on screen. An alert never reveals the sender.
  watch=facts.subject("radio-scanner")
 travel.face(dt,watch,.764)
 travel.point(dt,point and not travel.wants_lift)
 fox.lift=move_toward(fox.lift,1.,dt*1.84)
 fox.rest=move_toward(fox.rest,.92 if attention.tired else 0.,dt*(.41 if attention.tired else 2.21))
 fox.awake=maxf(cue*.6,1. if point else (.65 if attention.activity!="" else .18))
 fox.tilt=sin(fox.clock*1.77)*.069 if not point else -.106
