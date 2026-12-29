# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Runs under pause. The course owns the viewport, pilot, collisions and suit.
const Card=preload("res://scripts/conversations/lesson_card.gd")
const Paper=Card.Paper
const Foot=preload("foot_controls.gd")
const Track=preload("holo_track.gd")
const DRILLS={
 "stride":["Sprint & slide","boost","Build speed, then slide without letting go of the direction."],
 "dash":["Bullet jump & air dash","launch","Launch from a crouch. Dash in the air, then slide on landing."],
 "rail":["Vault a rail","jump","Run towards the low rail and jump just before you reach it."],
 "grip":["Catch & climb","extend","Catch the gold lip. Release jump and press it again to climb."],
 "spring":["Leap from a ledge","charge","Hang from the lip and launch back out with a bullet jump."],
 "cross":["Wall transfer","course","Run along the near wall, kick off and catch the opposite wall."],
 "sandbox":["Free practice","manual","Try any move. The rail is on the left, the ledge on the right."],
 "trial":["Time trial","clock","Link all six drills. A fall restarts the current drill. The clock keeps running."]}
const RUN=["stride","dash","rail","grip","spring","cross"]
var menu
var pilot:ShipWalker
var view:=SubViewport.new()
var track:Node3D
var choice:=""
var drill:=""
var phase:=0
var index:=0
var time:=0.
var running:=false
var complete:=false
var delay:=0.
var joy:=false
var first_side:=0.
var score:=0.
var focus_lost:=false
var owner_id:=""
var card:=Card.new()
var _last:Array=[]

func start(host,id:String) -> void:
 menu=host;choice=id
 var ship=menu.ship
 owner_id=ship.profile;joy=ship.prompts.gamepad
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 view.world_3d=World3D.new();view.handle_input_locally=false
 view.gui_disable_input=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(view)
 var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 add_child(image);image.set_anchors_and_offsets_preset(PRESET_FULL_RECT);image.texture=view.get_texture()
 pilot=ShipWalker.new();view.add_child(pilot);pilot.field_controls=true
 pilot.sticks.left=ship.walker.sticks.left;pilot.sticks.right=ship.walker.sticks.right
 pilot.look_sensitivity=ship.walker.look_sensitivity;pilot.look_y_sign=ship.walker.look_y_sign
 pilot.update_camera_distance(3.15)
 if not ship.fitting.live_descriptor.is_empty():pilot.install_avatar(ship.fitting.live_descriptor)
 add_child(card);card.watch_speech(menu.ship.speech);card.draw.connect(_draw_lesson)
 resized.connect(fit);fit()
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 load_drill()

func fit() -> void:
 if size.x<=0 or size.y<=0:return
 view.size=Vector2i(size*minf(1.,1600./size.x))
 card.fit(size,false)

func load_drill() -> void:
 if track:track.free()
 drill=RUN[index] if choice=="trial" else choice
 track=Track.new();view.add_child(track);track.build(drill)
 restart()

func restart() -> void:
 card.abort_contacts()
 phase=0;first_side=0.;delay=0.
 pilot.walking=false;pilot.load_suit({})
 pilot.velocity=Vector3.ZERO;pilot.position=Vector3(-.9 if drill=="cross" else 0.,.04,0.)
 pilot.yaw=0.;pilot.pitch=-.23;pilot.visual.rotation.y=PI
 pilot.pad_crouch_time=-1;pilot.pad_crouch_moving=false;pilot.field_sprinting=false
 pilot.require_neutral=true;pilot.walking=true
 refresh()

func retry()->void:
 if complete:
  index=0;time=0.;running=false;complete=false;load_drill()
 else:restart()

func input(e:InputEvent) -> void:
 if focus_lost:return
 if e is InputEventScreenTouch or e is InputEventScreenDrag:
  var action:=card.tap(e,false)
  if action=="leave":menu.close_course()
  elif action=="retry":retry()
  return
 if e is InputEventJoypadMotion and absf(e.axis_value)>.4:joy=true
 if e.is_action_pressed("pause_ship") or (e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE):
  menu.close_course();return
 if e is InputEventMouseMotion:
  if e.relative.length()>1:joy=false
  if not complete:pilot.mouse_look(e.relative)
 if e is InputEventKey and e.pressed and not e.echo:joy=false
 if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_BACKSPACE:retry();return
 if e is InputEventJoypadButton:
  joy=true
  var mapping=menu.ship.desktop_input
  var logical:int=mapping.logical(2,e.button_index) if mapping else e.button_index
  if logical==JOY_BUTTON_DPAD_UP and e.pressed:retry();return
  if not complete:Foot.movement(pilot,logical,e.pressed)

func _notification(what:int) -> void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(pilot):
  card.abort_contacts()
  focus_lost=true;pilot.process_mode=Node.PROCESS_MODE_DISABLED
  pilot.pad_crouch_time=-1;pilot.field_sprinting=false;pilot.require_neutral=true
 elif what==NOTIFICATION_APPLICATION_FOCUS_IN and is_instance_valid(pilot) and focus_lost:
  focus_lost=false;pilot.process_mode=Node.PROCESS_MODE_INHERIT
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _physics_process(dt:float) -> void:
 if not pilot or focus_lost or menu.ship.suspended_for_focus:return
 if owner_id!=menu.ship.profile:menu.close_course();return
 if complete:
  if pilot.position.y< -1.5:restart()
  refresh();return
 if delay>0:
  delay-=dt
  if delay<=0:index+=1;load_drill()
  return
 var p:=pilot.position
 if pilot.is_moving or p.y>.1:running=true
 if running:time+=dt
 if p.y< -1.5 or p.z< -29. or p.z>17. or pilot.vitals.health<=0:
  restart();return
 var gait:String=pilot.motor.gait
 match drill:
  "stride":
   if gait=="sprint":phase=1
   if phase==1 and gait=="slide":finish()
  "dash":
   if gait=="bullet_jump":phase=1
   if phase==1 and gait=="air_dash":phase=2
   if phase==2 and gait=="slide" and pilot.motor.landed:finish()
   elif pilot.is_on_floor():phase=0
  "rail":
   if gait=="vault":phase=1
   if phase==1 and pilot.is_on_floor() and p.z< -3.38:finish()
  "grip","spring":
   if gait=="hang":phase=1
   if phase==1 and drill=="spring" and pilot.motor.started_mobility==&"bullet_jump":finish()
   if phase==1 and drill=="grip" and gait=="mantle":phase=2
   if pilot.is_on_floor():
    if phase==2 and p.y>1.4:finish()
    else:phase=0
  "cross":
   if gait=="wall_run":
    if phase==2 and pilot.parkour.side*first_side<0:finish()
    else:first_side=pilot.parkour.side;phase=1
   if phase==1 and gait=="wall_kick":phase=2
   if pilot.is_on_floor():phase=0
 refresh()

func finish() -> void:
 if choice=="trial" and index+1<RUN.size():
  delay=.65;return
 complete=true;score=time
 menu.ship.training.certify(choice,score if choice=="trial" else 0.)

func refresh() -> void:
 var state:=[drill,index,phase,delay>0.,complete,joy,ceili(pilot.vitals.energy),time if choice=="trial" else 0.,menu.ship.prompts.family]
 if state==_last:return
 _last=state;card.queue_redraw()

func control(index:int,logical:int,fallback:String)->String:
 var mapping=menu.ship.desktop_input
 if joy:return Card.button(menu.ship.prompts,mapping,2,logical)
 return mapping.caption(0,index) if mapping else fallback

func instruction()->Array:
 if complete:return [["",Card.t("Course complete   ·   Retry or return to Training")]]
 if delay>0.:return [["",Card.t("Checkpoint clear")]]
 var jump:=control(5,JOY_BUTTON_A,"Space")
 var low:=control(7,JOY_BUTTON_LEFT_SHOULDER,"Ctrl")
 var run:=control(4,JOY_BUTTON_LEFT_STICK,"Shift")
 var forward:="LS" if joy else ("W" if not menu.ship.desktop_input else str(menu.ship.desktop_input.caption(0,0)))
 var chord:=low+" + "+jump
 var launch:=forward+" + "+jump
 match drill:
  "stride":
   if phase:return [[low,Card.t("Keep moving and hold crouch to slide")]]
   return [[forward+" + "+run,Card.t("Sprint down the lane")]]
  "dash":
   if phase==0:return [[forward+" + "+chord,Card.t("Launch forward")]]
   if phase==1:return [[run,Card.t("Press sprint in midair to dash")]]
   return [[low,Card.t("Hold crouch and keep moving as you land")]]
  "rail":return [[launch,Card.t("Tap jump within one step of the rail")]]
  "grip","spring":
   if phase==0:return [[launch,Card.t("Hold jump as you approach the gold ledge")]]
   if drill=="grip":return [[jump,Card.t("Release and press jump again to climb")]]
   return [[chord,Card.t("Release jump, then press both to spring back")]]
  "cross":
   if phase==0:return [[launch,Card.t("Keep close to the wall and hold jump")]]
   if phase==1:return [[jump,Card.t("Release and immediately hold jump again")]]
   return [[launch,Card.t("Hold forward and jump to catch the far wall")]]
  "sandbox":
   return [[jump,Card.L.t("Jump","controls")],[low,Card.t("Slide")],
    [chord,Card.t("Bullet jump")],[run,Card.t("Sprint / air dash")]]
 return []

func _draw_lesson()->void:
 if drill=="" or menu.ship.speech.visible:return
 var trial:=choice=="trial"
 var success:=complete or delay>0.
 var head:=Rect2(22,20,390,44)
 Paper.card(card,head,Paper.CREAM,20)
 Card.emblem(card,Vector2(46,42),DRILLS[drill][1],Paper.SUN if trial else Paper.SOFT)
 var tag:=("%d / %d"%[index+1,RUN.size()]) if trial else Card.t("Practice")
 var span:=minf(110.,Card.width(tag,16)+22.)
 var tab:=Rect2(69,28,span,28)
 Paper.pill(card,tab,Paper.SUN if trial else Paper.SELECTED)
 Card.line(card,tab,tag,16,Paper.HEAD,true)
 Card.line(card,Rect2(tab.end.x+10,20,head.end.x-tab.end.x-22,44),Card.title(DRILLS[drill][0]),19)
 var stats:=Rect2(card.size.x-333,20,310,44)
 Paper.card(card,stats,Paper.CREAM,20)
 var record:=complete and trial
 var score_text:=Card.L.t("Best %.2f s","pointer-options")%menu.ship.training.record if record else Card.t("Energy %d")%ceili(pilot.vitals.energy)
 var clock:=Card.t("%.2f s")%time if trial else Card.t("Practice suit")
 Card.emblem(card,stats.position+Vector2(23,22),"cup" if record else "charge",Paper.SUN if record else Paper.SOFT,15.)
 Card.line(card,Rect2(stats.position+Vector2(45,0),Vector2(123,44)),score_text,17,Paper.HEAD)
 var tag_time:=Rect2(stats.end.x-137,26,130,32)
 Paper.pill(card,tag_time,Paper.SUN if record else Paper.PAPER)
 Card.line(card,tag_time,clock,17,Paper.DARK,true)
 var bar:=Rect2((card.size.x-1000.)*.5,card.size.y-123.,1000,50)
 Paper.card(card,bar,Paper.SELECTED if success else Paper.CREAM,22)
 var prompts:=instruction()
 var x:=bar.position.x+13.
 if success:
  Card.emblem(card,Vector2(x+15,bar.get_center().y),"assigned",Paper.SUN)
  x+=39.
 var span_per_key:=(bar.end.x-13.-x)/maxi(1,prompts.size())
 for item in prompts:
  var start:=Card.keycap(card,Vector2(x,bar.get_center().y),item[0],joy,span_per_key*.46 if prompts.size()>1 else 330.)
  if item[0]!="":start+=9.
  Card.line(card,Rect2(start,bar.position.y,x+span_per_key-start-8.,50),item[1],17 if prompts.size()>1 else 22,Paper.HEAD if success else Paper.DARK,true)
  x+=span_per_key
 var again:=Card.button(menu.ship.prompts,menu.ship.desktop_input,2,JOY_BUTTON_DPAD_UP) if joy else "Backspace"
 card.footer(again,Card.pause_key(menu.ship.prompts,true) if joy else "Esc",joy)
