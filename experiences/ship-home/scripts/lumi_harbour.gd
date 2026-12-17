# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A private side passage. The ordinary helm stays anchored at the beacon.
## No fictitious network berth, jump edge or out-of-sector player coordinate.
const Port=preload("res://scripts/lumi_quays.gd")
const Trade=Port.Trade
const ORIGIN:=Vector3(0.,1500.,0.)
const ARRIVAL:=8.
const LINES:=[
 "Our boats follow the lights. Will you take a spool across?",
 "Watch the hoops. On the islands, use your scanner to find the flock.",
 "A light sail needs no wind. It opens when it hears the beacon."
]
var active:=false
var ship
var port:Port
var lens:Camera3D
var panel:Control
var elapsed:=0.
var visiting:bool
var saved:Dictionary
var conversation:=-1
var offer:=""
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
 port.citizens[0].signal_light(1)
 port.citizens[0].react("welcome")

func finish()->void:
 if not active:return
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
 if not visiting:return -1
 var at:=local()
 if at.distance_to(Port.LIFT)<2.1:return 3
 for i in 3:
  if at.distance_to(Port.TRADERS[i])<2.34:return i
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
 if conversation!=near:conversation=-1
 for i in 3:
  port.citizens[i].attend(ship.walker.global_position+Vector3.UP if near==i else Vector3.INF)

func back_to_pier()->void:
 var w=ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO;w.global_position=ORIGIN+Port.SPAWN
 w.yaw=0.;w.pitch=-.14;w.require_neutral=true;w.reset_physics_interpolation()
 conversation=-1;ship.prompts.clear_world()

func cue()->String:
 if not visiting:return "lumi/skip"
 var i:=close_to()
 if i<0:return ""
 if i==3:return "lumi/return"
 return "lumi/"+("trade/" if i==conversation else "talk/")+str(i)

func use(id:String)->void:
 if not active or id=="" or id!=cue():return
 ship.prompts.clear_world()
 if not visiting:land();return
 var i:=close_to()
 if i==3:finish();return
 var world=ship.flight.avionics.world
 var citizen=port.citizens[i]
 citizen.say(2.1);citizen.signal_light(1)
 if i!=conversation:
  conversation=i;notice=LINES[i];decay=5.
  offer="" if Trade.waiting(world,i) else Trade.heading(world,i)
  citizen.react("welcome");return
 if Trade.waiting(world,i):
  notice=Trade.wait_text(world,i);conversation=-1
 elif offer!=Trade.heading(world,i):
  notice="New delivery  ·  Check the new destination";offer=Trade.heading(world,i)
 else:
  notice=Trade.deal(ship,i);conversation=-1
  if notice.contains("  ·  +") or notice.begins_with("Spool aboard"):citizen.react("succeed")
 decay=4.5

func input(event:InputEvent)->void:
 if ship.prompts.pointer(event):return
 if event.is_action_pressed("field_interact"):use(cue());return
 if not visiting:return
 if event.is_action_pressed("quick_ship"):back_to_pier();return
 if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  ship.walker.mouse_look(event.screen_relative)
 if event is InputEventJoypadButton:ship.foot.movement(ship.walker,event.button_index,event.pressed)

func present()->void:
 panel.queue_redraw()
 var p=ship.prompts
 if not visiting:
  p.show_focus("lumi/skip","Skip approach","field_interact")
  return
 p.actions([["quick_ship","Back to pier"]])
 var i:=close_to()
 if i<0:p.clear_world();return
 var at:Vector3=Port.LIFT if i==3 else Port.TRADERS[i]
 var title:String="Return to beacon" if i==3 else "Talk to "+Trade.NAMES[i]
 if conversation==i:
  var world=ship.flight.avionics.world
  title=offer if offer!="" else "Check new delivery"
  if Trade.waiting(world,i):title=Trade.wait_text(world,i)
 p.show_world(cue(),title,ship.walker.camera,ORIGIN+at+Vector3.UP*1.57,ship.walker.global_position+Vector3.UP*1.53,"field_interact")

func text_at(value:String,point:Vector2,px:int,ink:Color,center:=false)->void:
 var font:=ThemeDB.fallback_font
 if center:point.x-=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
 point=point.round()
 panel.draw_string_outline(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("08102ae6"))
 panel.draw_string(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func draw()->void:
 if not active:return
 if not visiting:
  # Mask the reveal while the camera clears the mouth of the current.
  var flash:=1.-smoothstep(.0,.59,absf(elapsed-2.63))
  if flash>.0:panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color(.43,.93,.91,flash))
  text_at("L U M I     /     L I G H T S T R E A M",Vector2(36,52),17,Port.MINT)
  text_at("Pale Harbour",Vector2(34,94),32,Port.IVORY)
  return
 var world=ship.flight.avionics.world
 var to:=int(world.lumi_market.get("to",0))
 var nearest:=0
 for i in [1,2]:
  if local().distance_to(Port.DISKS[i])<local().distance_to(Port.DISKS[nearest]):nearest=i
 text_at("L U M I    /    "+Trade.PORTS[nearest],Vector2(22,36),20,Port.IVORY)
 if to:text_at("Spool   →   "+Trade.NAMES[to]+"   ·   "+Trade.PORTS[to],Vector2(22,64),16,Port.MINT)
 var cam:Camera3D=ship.walker.camera
 for i in 4:
  var p:Vector3=Port.LIFT if i==3 else Port.TRADERS[i]
  var d:=local().distance_to(p)
  if d<2.34 or (to and i!=to and i!=3):continue
  var point:=p+ORIGIN+Vector3.UP*3.45
  if cam.is_position_behind(point):continue
  var label:String="Your ship" if i==3 else (Trade.PORTS[i] if d>10. else Trade.NAMES[i])
  var screen:=cam.unproject_position(point)
  if screen.y<95 or screen.y>panel.size.y-90 or screen.x<91 or screen.x>panel.size.x-91:continue
  text_at(label+"   %d m"%roundi(d),screen,16,Port.MINT if to==i else Port.IVORY,true)
 if decay>0.:
  text_at(notice,Vector2(panel.size.x*.5,panel.size.y-82),clampi(int(panel.size.x/58.),13,19),Color.WHITE,true)
