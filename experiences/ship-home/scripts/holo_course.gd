# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Runs under pause. The course owns the viewport, pilot, collisions and suit.
const Deck=preload("res://addons/avatar/deck_ui.gd")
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
var heading:=Label.new()
var message:=Label.new()
var stats:=Label.new()
var leave:=Label.new()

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
 for node in [heading,message,stats,leave]:
  add_child(node)
  node.add_theme_stylebox_override("normal",Deck.frame(Color("081924ed"),Deck.LINE,14,8))
  node.add_theme_color_override("font_color",Deck.INK if node==message else Deck.AQUA)
  node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 resized.connect(fit);fit()
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 load_drill()

func fit() -> void:
 if size.x<=0 or size.y<=0:return
 view.size=Vector2i(size*minf(1.,1600./size.x))
 var k:=minf(size.x/1152.,size.y/630.)
 for node in [heading,message,stats,leave]:
  node.scale=Vector2.ONE*k
  node.add_theme_font_size_override("font_size",21 if node==message else 17)
 heading.position=Vector2(22,20)*k;heading.size=Vector2(390,44)
 stats.position=Vector2(size.x-333*k,20*k);stats.size=Vector2(310,44)
 message.position=Vector2((size.x-1000*k)*.5,size.y-123*k);message.size=Vector2(1000,50)
 leave.position=Vector2((size.x-636*k)*.5,size.y-63*k);leave.size=Vector2(636,40)

func load_drill() -> void:
 if track:track.free()
 drill=RUN[index] if choice=="trial" else choice
 track=Track.new();view.add_child(track);track.build(drill)
 restart()

func restart() -> void:
 phase=0;first_side=0.;delay=0.
 pilot.walking=false;pilot.load_suit({})
 pilot.velocity=Vector3.ZERO;pilot.position=Vector3(-.9 if drill=="cross" else 0.,.04,0.)
 pilot.yaw=0.;pilot.pitch=-.23;pilot.visual.rotation.y=PI
 pilot.pad_crouch_time=-1;pilot.pad_crouch_moving=false;pilot.field_sprinting=false
 pilot.require_neutral=true;pilot.walking=true
 refresh()

func input(e:InputEvent) -> void:
 if e.is_action_pressed("pause_ship") or (e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE):
  menu.close_course();return
 if e is InputEventMouseMotion:
  if e.relative.length()>1:joy=false
  if not complete:pilot.mouse_look(e.relative)
 if e is InputEventKey and e.pressed and not e.echo:joy=false
 if e is InputEventJoypadButton:joy=true
 if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_BACKSPACE or e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_DPAD_UP:
  if complete:
   index=0;time=0.;running=false;complete=false;load_drill()
  else:restart()
  return
 if e is InputEventJoypadButton and not complete:
  var mapping=menu.ship.desktop_input
  Foot.movement(pilot,mapping.logical(2,e.button_index) if mapping else e.button_index,e.pressed)

func _notification(what:int) -> void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(pilot):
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
 var ui=menu.ship.prompts
 var bindings=menu.ship.desktop_input
 var jump:String=ui.button_name(bindings.physical(2,JOY_BUTTON_A) if bindings else JOY_BUTTON_A) if joy else ("Space" if not bindings else bindings.caption(0,5))
 var low:String=ui.button_name(JOY_BUTTON_LEFT_SHOULDER) if joy else ("Ctrl" if not bindings else bindings.caption(0,7))
 var run:String=ui.button_name(bindings.physical(2,JOY_BUTTON_LEFT_STICK) if bindings else JOY_BUTTON_LEFT_STICK) if joy else ("Shift" if not bindings else bindings.caption(0,4))
 var forward:String="LS" if joy else ("W" if not bindings else bindings.caption(0,0))
 var chord:=low+" + "+jump
 heading.text=("TRIAL   %d / 6    "%[index+1] if choice=="trial" else "SIM    /    ")+DRILLS[drill][0]
 stats.text=("Best  %.2f s   ·   "%menu.ship.training.record if complete and choice=="trial" else "Energy  %d    ·    "%ceili(pilot.vitals.energy))+("%.2f s"%time if choice=="trial" else "Practice suit")
 leave.text=("↑   Retry        Start   Leave" if joy else "Backspace   Retry        Esc   Leave")+"     ·     No real costs"
 if complete or delay>0:
  message.text="Checkpoint clear" if not complete else "Course complete   ·   Retry or return to Training"
  message.add_theme_color_override("font_color",Deck.GOLD);return
 message.add_theme_color_override("font_color",Deck.INK)
 match drill:
  "stride":message.text=forward+"  +  "+run+"     Sprint down the lane" if not phase else low+"     Keep moving and hold crouch to slide"
  "dash":message.text=[forward+"  +  "+chord+"     Launch forward",run+"     Press sprint in midair to dash",low+"     Hold crouch and keep moving as you land"][phase]
  "rail":message.text=forward+"  +  "+jump+"     Tap jump within one step of the rail"
  "grip","spring":
   message.text=forward+"  +  "+jump+"     Hold jump as you approach the gold ledge"
   if phase:message.text=jump+"     Release and press jump again to climb" if drill=="grip" else chord+"     Release jump, then press both to spring back"
  "cross":message.text=[forward+"  +  "+jump+"     Keep close to the wall and hold jump",jump+"     Release and immediately hold jump again",forward+"  +  "+jump+"     Hold forward and jump to catch the far wall"][phase]
  "sandbox":message.text=jump+"   Jump     ·     "+low+"   Slide     ·     "+chord+"   Bullet jump     ·     "+run+"   Sprint / air dash"
