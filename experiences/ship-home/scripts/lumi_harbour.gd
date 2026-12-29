# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A private side passage. The ordinary helm stays anchored at the beacon.
## No fictitious network berth, jump edge or out-of-sector player coordinate.
const Port=preload("res://scripts/lumi_quays.gd")
const Trade=Port.Trade
const Talk=preload("res://scripts/conversations/lumi.gd")
const Paper=preload("res://scripts/world_paper.gd")
const ORIGIN:=Vector3(0.,1500.,0.)
const ARRIVAL:=8.
const REACH:=2.34
var active:=false
var ship
var port:Port
var lens:Camera3D
var panel:Control
var elapsed:=0.
var visiting:bool
var saved:Dictionary
var conversation:=-1
var visit_id:=0
var spoken_page:=-1
var notice:=""
var decay:=0.

func begin(home)->bool:
 var f=home.flight
 var a=f.avionics
 if active or not a.world.lumi or home.paused or not home.walker.seated:return false
 var issue:String=a.optical.departure_issue(a)
 if home.crew.bridge.guest or home.crew.roster.size()>1:issue="The passage is for solo pilots"
 if home.fighter.active or a.plant.deployed:issue="Recall deployed craft"
 if a.optical.time>=0.:issue="Waiting for reply"
 if issue!="":a.say(issue);return false
 if not home.store.save(home.rows):a.say("Save failed  ·  Still at beacon");return false
 ship=home
 active=true;elapsed=0.;visiting=false;conversation=-1;decay=0.;notice=""
 ship._reset_helm_input();ship.foot.reset()
 ship.training.hide();ship.training.set_process(false)
 f.velocity=Vector3.ZERO;f.turn_rate=Vector3.ZERO;f.throttle=0.;a.boost=0.
 ship.instruments.clear();ship.instruments.tick(0.,false)
 for node in [ship.station_key,ship.suit_hud,ship.dot,ship.status]:node.hide()
 ship.prompts.clear_world();ship.prompts.actions([])
 var w=ship.walker
 saved={"point":w.standing_position,"yaw":w.standing_yaw,"pitch":w.standing_pitch,
  "far":w.camera.far,"mask":w.camera.cull_mask,"env":w.camera.environment,"field":w.field_controls,"arm":w.arm.position}
 w.stationary=true;w.walking=false
 port=Port.new();ship.add_child(port);port.position=ORIGIN;port.build(ship)
 lens=Camera3D.new();port.add_child(lens)
 lens.environment=port.environment;lens.far=190.;lens.cull_mask=Port.LAYER
 lens.make_current()
 panel=Control.new();panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 ship.game_hud.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 panel.draw.connect(draw)
 approach()
 return true

func approach()->void:
 var t:=elapsed
 var blend:=smoothstep(2.35,4.35,t)
 var dock:=smoothstep(3.4,ARRIVAL,t)
 port.sky.set_shader_parameter("drift",t)
 port.sky.set_shader_parameter("dive",1.-blend)
 lens.cull_mask=Port.HORIZON|(Port.LAYER if t>2.63 else 0)
 port.hull.position=Port.APRON+Vector3(0.,-ship.flight.GROUND_Y+6.*(1.-dock),17.*(1.-dock))
 port.hull.set_propulsion(dock,1.-dock)
 lens.position=Vector3(0.,14.,55.).lerp(Vector3(12.,10.,30.),dock)
 lens.fov=lerpf(91.,62.,blend)
 lens.look_at(port.global_position+Vector3(0,lerpf(14.,3.,blend),lerpf(0.,9.,dock)))
 if t>=ARRIVAL:land()

func land()->void:
 if visiting:return
 visiting=true
 port.sky.set_shader_parameter("dive",0.)
 port.hull.position=Port.APRON-Vector3.UP*ship.flight.GROUND_Y
 port.hull.set_propulsion(1.,0.)
 var w=ship.walker
 w.camera.environment=port.environment;w.camera.far=lens.far
 w.camera.cull_mask=Port.LAYER|Port.HORIZON|ship.Exterior.CABIN_LAYER
 w.arm.position.x=.64
 w.stand(ORIGIN+Port.SPAWN);w.walking=true;w.stationary=false;w.field_controls=true
 w.require_neutral=true;w.yaw=0.;w.pitch=-.14;w.reset_physics_interpolation()
 ship._capture_gameplay()
 port.citizens[0].signal_light(Port.Citizen.Phrase.REPLY)
 port.citizens[0].react("welcome")

func finish()->void:
 if not active:return
 _leave_counter()
 active=false
 var w=ship.walker
 ship.prompts.clear_world();ship.prompts.actions([])
 w.arm.position=saved.arm;w.field_controls=saved.field;w.walking=true;w.stationary=false
 w.camera.environment=saved.env;w.camera.far=saved.far;w.camera.cull_mask=saved.mask
 if visiting:w.sit()
 w.standing_position=saved.point;w.standing_yaw=saved.yaw;w.standing_pitch=saved.pitch
 w.pilot_camera.make_current();w.require_neutral=true;w.reset_physics_interpolation()
 port.queue_free();panel.queue_free();port=null;panel=null;lens=null;saved.clear()
 ship.training.set_process(true)
 ship._reset_helm_input();ship._capture_gameplay()
 var a=ship.flight.avionics
 a.select(a.Regions.BEACON);a.say("Prism Shoal  ·  Returned along the lightstream")
 ship=null

func local()->Vector3:
 return ship.walker.global_position-ORIGIN

func close_to()->int:
 if not active or not visiting:return -1
 var at:=local()
 if at.distance_to(Port.LIFT)<2.1:return 3
 for i in 3:
  if at.distance_to(Port.TRADERS[i])<REACH:return i
 return -1

func step(dt:float)->void:
 elapsed+=dt;decay=maxf(0.,decay-dt)
 var world=ship.flight.avionics.world
 world.advance(dt,ship.flight.avionics.sector)
 port.convoy(world,dt)
 if not visiting:approach();return
 var at:=local()
 port.fill.position=at+Vector3(1.45,2.,1.)
 if at.y< -2.4 or at.length()>48.:back_to_pier()
 var near:=close_to()
 if conversation>=0:
  if near!=conversation:_leave_counter()
  elif ship.speech.visible and spoken_page!=ship.speech.page.page:
   _speak(conversation)
 for i in 3:
  port.citizens[i].attend(ship.walker.global_position+Vector3.UP if near==i else Vector3.INF)

func back_to_pier()->void:
 _leave_counter()
 var w=ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO;w.global_position=ORIGIN+Port.SPAWN
 w.yaw=0.;w.pitch=-.14;w.require_neutral=true;w.reset_physics_interpolation()
 ship.prompts.clear_world()

func cue()->String:
 if not active or ship.speech.visible:return ""
 if not visiting:return "lumi/skip"
 var i:=close_to()
 if i<0:return ""
 if i==3:return "lumi/return"
 return "lumi/talk/"+str(i)

func use(id:String)->void:
 if not active or ship.paused or id=="" or id!=cue():return
 ship.prompts.clear_world()
 if not visiting:land();return
 var i:=close_to()
 if i==3:finish();return
 if i<0 or conversation>=0:return
 var citizen=port.citizens[i]
 var identity:=Talk.identity(i)
 var visits:int=ship.speech.visits(identity)
 var offer:=Talk.offer(ship,i,visits,port.flock.family>=0)
 var heading:=Trade.heading(ship.flight.avionics.world,i)
 visit_id+=1
 var options:={"species":"Lumi","range":REACH,"height":citizen.eye_height,
  "mood":"warm" if not visits else "pleased","note":offer.note,"choices":offer.choices,
  "alive":_at_counter.bind(i,visit_id),"done":_answered.bind(i,visit_id,offer.action,heading)}
 if not ship.speech.begin(identity,Talk.name_tag(i),offer.pages,citizen,options):return
 conversation=i;notice="";decay=0.
 panel.hide()
 citizen.react("welcome")
 _speak(i)

func _speak(i:int)->void:
 spoken_page=ship.speech.page.page
 var citizen=port.citizens[i]
 citizen.say(2.1)
 citizen.signal_light(Port.Citizen.Phrase.REPLY)

func _at_counter(i:int,token:int)->bool:
 return token==visit_id and active and visiting and conversation==i and close_to()==i

func _leave_counter()->void:
 if conversation>=0:ship.speech.interrupt()

# A dismissal (including Back, loss of the actor or a different captain)
# must never be an implicit Yes. Consume the visit before entering Trade.
func _answered(answer:String,i:int,token:int,action:String,heading:String)->void:
 if token!=visit_id or conversation!=i:return
 var confirmed:=not action.is_empty() and answer==action and _at_counter(i,token)
 conversation=-1
 if not is_instance_valid(port) or not is_instance_valid(panel):return
 panel.show();panel.queue_redraw()
 var citizen=port.citizens[i]
 if not is_instance_valid(citizen):return
 citizen.say(0.)
 if confirmed and not ship.paused:_confirm(i,action,heading)

func _confirm(i:int,action:String,heading:String)->void:
 var world=ship.flight.avionics.world
 # Boats keep moving during a conversation. Never accept a new destination
 # (or replace a delivery by barter) under the previous choice.
 if Trade.waiting(world,i) or heading!=Trade.heading(world,i):
  notice=Talk.t("The offer changed. Ask again before confirming.")
 else:
  var result:=Trade.deal(ship,i)
  var complete:bool=not world.lumi_market.has("to") if action=="deliver" else Trade.served(world,i)
  if complete:
   notice=Talk.receipt(world,i,action)
   port.citizens[i].react("succeed")
   port.citizens[i].signal_light(Port.Citizen.Phrase.REPLY)
  else:notice=Talk.refusal(world,i,result)
 decay=4.5

func input(event:InputEvent)->void:
 if ship.speech.visible:return
 if ship.prompts.pointer(event):return
 if event.is_action_pressed("field_interact"):use(cue());return
 if not visiting:return
 if event.is_action_pressed("quick_ship"):back_to_pier();return
 if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  ship.walker.mouse_look(event.screen_relative)
 if event is InputEventJoypadButton:ship.foot.movement(ship.walker,event.button_index,event.pressed)

func present()->void:
 if ship.speech.visible:return
 panel.queue_redraw()
 var p=ship.prompts
 if not visiting:
  p.show_focus("lumi/skip",Talk.t("Skip approach"),"field_interact")
  return
 p.actions([["quick_ship",Talk.t("Back to pier")]])
 var i:=close_to()
 if i<0:p.clear_world();return
 var at:Vector3=Port.LIFT if i==3 else Port.TRADERS[i]
 var title:=Talk.t("Return to beacon") if i==3 else Talk.t("Talk to %s")%Talk.name_tag(i)
 p.show_world(cue(),title,ship.walker.camera,ORIGIN+at+Vector3.UP*1.57,ship.walker.global_position+Vector3.UP*1.53,"field_interact")

func text_at(value:String,point:Vector2,px:int,ink:Color,center:=false)->void:
 var font:=Paper.face()
 if center:point.x-=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
 point=point.round()
 panel.draw_string_outline(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("08102ae6"))
 panel.draw_string(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func quay_card(nearest:int,to:int)->float:
 var title:=Talk.t("Lumi")+"  ·  "+Talk.port_name(nearest)
 var detail:=""
 var near:=close_to()
 if to:detail=Talk.t("Spool → %s")%Talk.address(to)
 var update:=""
 if decay>0. and notice!=detail:update=notice
 elif near>=0 and near<3 and Trade.waiting(ship.flight.avionics.world,near):
  update=Talk.wait_note(ship.flight.avionics.world,near)
 if detail.is_empty():detail=update;update=""
 var width:=maxf(Paper.face().get_string_size(title,0,-1,22).x+80.,
  Paper.face(850).get_string_size(detail,0,-1,20).x+40.)
 if not update.is_empty():width=maxf(width,Paper.face(850).get_string_size(update,0,-1,20).x+40.)
 var card:=Rect2(22,18,clampf(width,252.,590.),58. if detail.is_empty() else 91. if update.is_empty() else 124.)
 Paper.card(panel,card,Paper.CREAM,22)
 # Echo the lit arches of the three bridges without replacing their waymarks.
 var lamp:=card.position+Vector2(31,29)
 panel.draw_circle(lamp,15.,Paper.HEAD,true,-1,true)
 panel.draw_arc(lamp,10.,0.,TAU,24,Paper.CREAM,1.5,true)
 panel.draw_circle(lamp,6.,Port.DYES[nearest],true,-1,true)
 Paper.print_at(panel,card.position+Vector2(56,37),title,card.size.x-74.,22,Paper.HEAD)
 if not detail.is_empty():
  Paper.print_at(panel,card.position+Vector2(19,73),detail,card.size.x-38.,20,Paper.DARK,HORIZONTAL_ALIGNMENT_LEFT,850)
 if not update.is_empty():
  Paper.print_at(panel,card.position+Vector2(19,106),update,card.size.x-38.,20,Paper.DARK,HORIZONTAL_ALIGNMENT_LEFT,850)
 return card.end.y

func draw()->void:
 if not active:return
 var scale:=minf(panel.size.x/Paper.CANVAS.x,panel.size.y/Paper.CANVAS.y)
 if scale<=0.:return
 var canvas:=panel.size/scale
 panel.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale)
 if not visiting:
  # Mask the reveal while the camera clears the mouth of the current.
  var flash:=1.-smoothstep(.0,.59,absf(elapsed-2.63))
  if flash>.0:panel.draw_rect(Rect2(Vector2.ZERO,canvas),Color(.43,.93,.91,flash))
  text_at(Talk.t("Lumi  ·  Lightstream"),Vector2(36,52),19,Port.MINT)
  text_at(Talk.port_name(0),Vector2(34,94),32,Port.IVORY)
  return
 var world=ship.flight.avionics.world
 var to:=int(world.lumi_market.get("to",0))
 var nearest:=0
 for i in [1,2]:
  if local().distance_to(Port.DISKS[i])<local().distance_to(Port.DISKS[nearest]):nearest=i
 var top:=quay_card(nearest,to)
 var cam:Camera3D=ship.walker.camera
 for i in 4:
  var p:Vector3=Port.LIFT if i==3 else Port.TRADERS[i]
  var d:=local().distance_to(p)
  if d<REACH or (to and i!=to and i!=3):continue
  var point:=p+ORIGIN+Vector3.UP*3.45
  if cam.is_position_behind(point):continue
  var label:=Talk.t("Your ship") if i==3 else (Talk.port_name(i) if d>10. else Talk.name_tag(i))
  label+="   "+Talk.t("%d m")%roundi(d)
  var screen:=cam.unproject_position(point)/scale
  var margin:=Paper.face().get_string_size(label,0,-1,19).x*.5+10.
  if screen.y<top+32. or screen.y>canvas.y-90 or screen.x<margin or screen.x>canvas.x-margin:continue
  text_at(label,screen,19,Port.MINT if to==i else Port.IVORY,true)
