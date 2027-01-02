# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Runs while the real scene is paused. Only qualification is written back.
const Course=preload("academy_flight.gd")
const Card=preload("res://scripts/conversations/lesson_card.gd")
const Paper=Card.Paper
const Glass=preload("flight_glass.gd")

# Keep the range's own instrument drawing, scale, telemetry and sight. Its
# original _draw also prints the lesson, which now lives on a separate layer.
class RangeGlass extends Glass:
 func _draw():
  var c=get_parent()
  var m=c.model
  if not m:return
  var k:=minf(size.x/1152.,size.y/648.)
  if k<=0:return
  draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
  var extent:=size/k;var mid:=extent*.5
  var x:=extent.x-350
  box(x,24,324,78)
  label(x+18,52,"SHIELD   %d%%"%m.shell,TEAL,15)
  label(x+174,52,"HULL   %d%%"%m.integrity,GOLD,15)
  label(x+18,83,"%.0f m/s"%m.velocity.length(),PALE,21)
  label(x+174,83,"Fuel   %d"%m.fuel if m.drill=="route_sim" else "%.0f m"%m.distance(),PALE,21)
  if m.panel!="":
   draw_rect(Rect2(Vector2.ZERO,extent),Color("03142070"))
   if m.panel=="chart":chart(m,mid)
   else:selector(m,mid)
  else:reticle(m,c,extent)


const KEYS={"act":15,"cruise":16,"jump":17,"deploy":23,"contacts":24,"chart":26,"power":27,"lock":28}
const FALLBACK={KEY_F:"act",KEY_V:"cruise",KEY_J:"jump",KEY_T:"deploy",KEY_1:"contacts",KEY_3:"chart",KEY_4:"power",KEY_L:"lock"}
const BUTTONS={JOY_BUTTON_B:"act",JOY_BUTTON_BACK:"cruise",JOY_BUTTON_Y:"deploy",JOY_BUTTON_DPAD_LEFT:"contacts",JOY_BUTTON_DPAD_UP:"chart",JOY_BUTTON_DPAD_DOWN:"power"}
const DIRECTION={JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right"}
var menu
var mapping
var choice:String
var owner_id:String
var index:=0
var credited:=false
var delay:=0.
var modifier:=false
var neutral:=true
var held:=0.
var joy:=false
var focus_lost:=false
var model:Course
var view:=preload("academy_range.gd").new()
var glass:=RangeGlass.new()
var card:=Card.new()
var _last:Array=[]

func start(host,id:String):
 menu=host;owner_id=menu.ship.profile;choice=id;mapping=menu.ship.desktop_input
 joy=menu.ship.prompts.gamepad
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 add_child(view)
 var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 add_child(image);image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 image.texture=view.get_texture()
 add_child(glass);glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 add_child(card);card.watch_speech(menu.ship.speech);card.draw.connect(_draw_lesson)
 resized.connect(fit);fit()
 restart()

func fit():
 card.fit(size,true)
 if size.x>0 and size.y>0:view.size=Vector2i(size*minf(1.,1440./size.x))

func clear_controls():
 neutral=true;modifier=false;held=0.
 card.abort_contacts()
 if mapping:mapping.mouse_delta=Vector2.ZERO

func restart():
 if credited:index=0
 delay=0.;credited=false;clear_controls()
 model=Course.new(Course.RUN[index] if choice=="sortie_sim" else choice,menu.ship.flight.guidance.simple)
 _mouse_mode()
 view.build(model);glass.queue_redraw();_refresh_lesson()

func _exit_tree():
 clear_controls()

func _notification(what:int):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  focus_lost=true;clear_controls()
 elif what==NOTIFICATION_APPLICATION_FOCUS_IN and focus_lost:
  focus_lost=false;_mouse_mode()

func _mouse_mode()->void:
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if model and model.panel!="" else Input.MOUSE_MODE_CAPTURED

func _command(action:String)->void:
 var previous:=model.panel
 model.command(action)
 if previous!=model.panel:
  if model.panel=="":clear_controls()
  _mouse_mode()
  _refresh_lesson()
  glass.queue_redraw()

func menu_surface()->String:
 # MenuPad may borrow both sticks only while the simulator is in a selector.
 return model.panel if model and not focus_lost else ""

func input(e:InputEvent):
 if focus_lost:return
 var nav=menu.ship.menu_nav
 if e is InputEventScreenTouch or e is InputEventScreenDrag or (e is InputEventMouse and (model.panel!="" or nav.pointer.in_pointer_call)):
  if e is InputEventMouse and e.device!=InputEvent.DEVICE_ID_EMULATION:joy=nav.pointer.in_pointer_call
  var action:=card.tap(e,nav.pointer.in_pointer_call)
  if action=="leave":menu.close_course()
  elif action=="retry":restart()
  elif action!="" and model.panel!="":_command(action)
  return
 if e.is_action_pressed("pause_ship"):
  menu.close_course();return
 if e is InputEventMouseMotion:
  if e.relative.length()>1:joy=false
  if mapping and model.panel=="" and not model.frozen():mapping.mouse_delta+=e.screen_relative
  return
 if e is InputEventJoypadMotion:
  if absf(e.axis_value)>.4:joy=true
  return
 if e is InputEventJoypadButton:
  joy=true
  var logical:int=mapping.logical(3,e.button_index) if mapping else e.button_index
  if logical==JOY_BUTTON_LEFT_SHOULDER and (model.panel=="" or not e.pressed):
   modifier=e.pressed;return
 elif e is InputEventKey or e is InputEventMouseButton:joy=false
 else:return
 if not e.is_pressed() or e.is_echo():return
 var code:int=e.keycode if e is InputEventKey else -1
 var raw:int=e.button_index if joy else -1
 if code==KEY_ESCAPE:
  if model.panel!="":_command("back")
  else:menu.close_course()
  return
 if model.panel!="":
  var pick:String=DIRECTION.get(raw,"")
  if raw in [JOY_BUTTON_A,JOY_BUTTON_B]:
   # A routed event is already logical. A course on an older MenuPad
   # receives physical events, like the live flight controls.
   var p=menu.ship.prompts
   var accept:bool=raw==JOY_BUTTON_B if nav.dispatching else p.button_name(raw)==p.menu_key(true)
   pick="ok" if accept else "back"
  if not joy:
   pick={KEY_ENTER:"ok",KEY_KP_ENTER:"ok",KEY_DOWN:"down",KEY_UP:"up",KEY_LEFT:"left",KEY_RIGHT:"right",
    KEY_W:"up",KEY_S:"down",KEY_A:"left",KEY_D:"right"}.get(code,"")
  if pick!="":
   _command(pick)
   return
 var key:int=mapping.logical(3,raw) if joy and mapping else raw
 if code==KEY_BACKSPACE or key==JOY_BUTTON_RIGHT_STICK:
  restart();return
 var command:=""
 if joy:
  command=BUTTONS.get(key,"")
  if modifier and key==JOY_BUTTON_BACK:command="jump"
  if modifier and key==JOY_BUTTON_X:command="lock"
 elif mapping:
  for action in KEYS:
   if e.is_action_pressed("helm_"+("action" if action=="act" else action)):command=action;break
 else:command=FALLBACK.get(code,"")
 if command!="":_command(command)

func button(id:int) -> String:
 return Card.button(menu.ship.prompts,mapping,3,id)

func prompt(action:String) -> String:
 var p=menu.ship.prompts
 match action:
  "":return ""
  "retry":return button(JOY_BUTTON_RIGHT_STICK) if joy else "Backspace"
  "thrust":return p.trigger(true) if joy else (mapping.caption(1,12) if mapping else "]")
  "select":
   var arrows:="↑ ↓" if model.panel=="contacts" else "← →"
   return arrows+"   "+(p.menu_key(true) if joy else "Enter")
  "edit":return "↑ ↓    ← →"
 if not joy:
  if action=="fly":return mapping.caption(1,12)+" + "+Card.key_name("Mouse") if mapping else "] + WASD"
  if action=="brake":return mapping.caption(1,13) if mapping else "Tab"
  if action=="fire":return mapping.caption(1,18) if mapping else "LMB"
  return mapping.caption(1,KEYS[action]) if mapping else OS.get_keycode_string(FALLBACK.find_key(action))
 match action:
  "fly":return p.trigger(true)+" + RS" if model.assisted else p.trigger(true)+" + LS"
  "brake":return button(JOY_BUTTON_RIGHT_SHOULDER)
  "fire":return p.trigger(false)
  "lock":return button(JOY_BUTTON_LEFT_SHOULDER)+" + "+button(JOY_BUTTON_X)
  "jump":return button(JOY_BUTTON_LEFT_SHOULDER)+" + "+button(JOY_BUTTON_BACK)
 return button(BUTTONS.find_key(action))

func _physics_process(dt:float):
 if not model or focus_lost or menu.ship.suspended_for_focus:return
 if owner_id!=menu.ship.profile:menu.close_course();return
 if delay>0:
  delay-=dt
  if delay<=0:index+=1;restart()
  return
 var pad:Dictionary=menu.ship.helm_sample(dt,modifier,neutral)
 neutral=pad.neutral
 held=held+dt if neutral else 0.
 if not mapping and not neutral and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):pad.fire=1.
 model.tick(dt,pad)
 view.update_pose(model,dt)
 if model.complete and not credited:
  if choice=="sortie_sim" and index+1<Course.RUN.size():delay=1.4
  else:
   menu.ship.training.certify(choice)
   credited=true
 glass.queue_redraw();_refresh_lesson()

func _refresh_lesson()->void:
 if card.panel!=model.panel:
  card.abort_contacts()
  card.panel=model.panel
 var state:=[model.drill,model.step,model.panel,model.complete,model.failed,model.report,model.report_time>0.,
  model.transition>0.,held>.35,delay>0.,credited,joy,menu.ship.prompts.family,model.cue()]
 if model.drill=="dock_sim":state.append([Card.L.current(),prompt("thrust"),prompt("cruise")])
 if state==_last:return
 _last=state;card.queue_redraw()

# Keep the model's cue and report priority. Dynamic values are formatted
# after translation, never used for routing or written back into the course.
func instruction()->Array:
 var cue:=model.cue()
 if held>.35 and not model.frozen() and model.panel=="" and model.transition<=0:
  return ["",Card.t("Release flight controls"),Card.t("Centre both sticks and release thrust and fire to continue.")]
 if delay>0.:
  var next:String=Course.LESSONS[Course.RUN[index+1]][0]
  return ["",Card.t("Leg complete"),Card.t("Next · %s")%Card.title(next)]
 if credited and choice=="sortie_sim":
  return ["",Card.t("Qualification complete"),Card.t("All six legs passed, from the rings to the drone. Your record’s at the academy.")]
 if cue.is_empty():return []
 var action:=Card.caption(cue[1])
 var detail:=Card.caption(cue[2])
 if cue[0]=="fly" and model.drill=="rings_sim":
  action=Card.t("Pass through ring %d")%model.step
  if model.step==2:
   var steer:String="LS" if joy else (mapping.caption(1,7) if mapping else "X")
   detail=Card.t("Slide right with %s to line up with the next ring.")%steer
 elif model.drill=="dock_sim" and model.cruise and cue[0]=="fly":
  return [prompt("thrust"),action,Course.Cruise.t("%s exits cruise. Brake for the station at 850 m.")%prompt("cruise")]
 elif cue[0]=="jump":action=Card.t("Jump to %s")%model.destination()
 elif model.drill=="route_sim" and model.transition>0. and model.report_time<=0.:
  action=Card.t("Jumping to %s")%model.destination()
 return [prompt(cue[0]),action,detail]

func _draw_lesson()->void:
 if not model or menu.ship.speech.visible:return
 var info:Array=Course.LESSONS[model.drill]
 var series:=choice=="sortie_sim"
 var head:=Rect2(26,24,360,78)
 Paper.card(card,head,Paper.CREAM,22)
 Card.emblem(card,Vector2(60,63),info[1],Paper.SUN if series else Paper.BLUE,23.)
 Card.line(card,Rect2(94,33,198 if series else 274,25),Card.title("Flight academy"),17,Paper.HEAD)
 if series:Card.progress(card,Vector2(362,46),index,Course.RUN.size())
 Card.line(card,Rect2(94,57,277,35),Card.title(info[0]),22)
 var cue:=instruction()
 if cue.is_empty():return
 var alert:=model.failed!="" or model.report_time>0.
 var fill:=Paper.PEACH if alert else Paper.SELECTED if model.complete else Paper.CREAM
 var box:=Rect2(card.size.x*.5-406,card.size.y-146,812,102)
 Paper.card(card,box,fill,23)
 var x:=box.position.x+18.
 var y:=box.position.y
 var key:String=cue[0]
 if key!="":
  var span:=clampf(Card.width(key,19)+26.,70.,204.)
  var place:=Rect2(x,y+18,span,66)
  Paper.pill(card,place,Paper.PAPER if alert else Paper.SOFT)
  var cap:=minf(span-8.,maxf(34.,Card.width(key,19)+20.))
  if joy and key in Card.FACES:cap=28.
  Card.keycap(card,Vector2(place.get_center().x-cap*.5,y+51),key,joy,cap,19)
  x=place.end.x+16.
 else:
  var icon:String="assigned" if model.complete else "refresh" if alert else info[1]
  Card.emblem(card,Vector2(x+24,y+51),icon,Paper.SUN if model.complete else Paper.PAPER,24.)
  x+=64.
 var available:=box.end.x-x-19.
 Card.line(card,Rect2(x,y+9,available,36),cue[1],24,Paper.HEAD,false,950)
 Card.note(card,Rect2(x,y+48,available,48),cue[2],19)
 var ui=menu.ship.prompts
 card.footer(prompt("retry"),Card.pause_key(ui,joy),joy,ui.menu_key(true) if joy else "Enter",ui.menu_key(false) if joy else "Esc")
