# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A prepared kit stays at the desk until a successful commit. The pilot
## and the craftsperson both start the same machine via the same save.
const Bench=preload("bench/bench.gd")
const Ledger=preload("civic_ledger.gd")
const Sound=preload("workshop_sound.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Pointer=preload("res://scripts/menu_pointer.gd")
const TITLE:=Rect2(149.,9.,982.,59.)
const HINTS:=Rect2(31.,650.,973.,59.)
const BACK:=Rect2(1028.,650.,221.,59.)
const BACK_ID:=0
const DURATION:=6.6
const CUT:=1.15
var bench:Bench
var _bench_site:=-1
var _drive_site:=-1
var controls:Control
var pointer:=-1
var pointer_device:=0
var down:=Vector2.INF
var hover:=-1
var axis:=0
var opening:=false
var clock:=0.
var view:Transform3D
var fov:=0.

func busy()->bool:return bench!=null or opening

func align(v)->void:
 if busy() or not v.shop or v.nearby()!="worker" or not v.ship.store.frontier.yards.ready(v.id):return
 v.close_menu()
 var w=v.ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO;w.stationary=true;w.walking=false
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.panel.reset()
 bench=Bench.new()
 v.ship.add_child(bench)
 var plan=v.shore.town.plan
 bench.build(plan)
 if bench.family=="derrick" and plan.key==v.entry.key:_bench_site=v.id
 bench.pulse.connect(v.ship.sound.cue)
 controls=Control.new()
 controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
 bench.add_child(controls)
 controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 controls.draw.connect(_draw.bind(v))
 v.panel.visibility_changed.connect(_visibility.bind(v))
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _visibility(v)->void:
 pointer=-1;hover=-1;axis=0
 if bench:bench.visible=v.panel.is_visible_in_tree() and not v.ship.paused

func _draw(v)->void:
 if not bench:return
 var panel=v.panel
 var zoom:float=panel.factor()
 if zoom<=0.:return
 controls.draw_set_transform(panel.offset(),0.,Vector2.ONE*zoom)
 var keys=v.ship.prompts
 var title:=Ledger.t("Pressure steady" if bench.solved else "Connect the pipes from left to right")
 Paper.card(controls,TITLE,Paper.SOFT if bench.solved else Paper.CREAM,25)
 var badge:=TITLE.position+Vector2(35,30)
 controls.draw_circle(badge,21.,Paper.SUN,true,-1.,true)
 Paper.Icons.draw(controls,"assigned" if bench.solved else "work",badge,26.,Paper.DARK)
 Paper.print_at(controls,TITLE.position+Vector2(70,39),title,TITLE.size.x-189.,26,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER,950)
 var count:=Rect2(TITLE.end-Vector2(106,49),Vector2(92,39))
 Paper.pill(controls,count,Paper.HEAD)
 Paper.print_at(controls,count.position+Vector2(0,27),"%d / %d"%[bench.aligned,Bench.Circuit.DIALS.size()],count.size.x,21,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
 if not bench.solved:
  Paper.card(controls,HINTS,Paper.CREAM,24)
  var turn:String=keys.glyph("vertical")
  if not keys.touch and not Pointer.steering():
   var confirm:String=keys.menu_key(true) if keys.gamepad else keys.glyph("field_interact")
   if confirm!="":turn+=" / "+confirm
  _hint(HINTS.position+Vector2(18,0),keys.glyph("horizontal"),Ledger.t("Select"),64.,156.)
  _hint(HINTS.position+Vector2(269,0),turn,Ledger.t("Turn"),114.,139.)
  controls.draw_line(HINTS.position+Vector2(548,12),HINTS.position+Vector2(548,47),Paper.RULE,2.)
  Paper.print_at(controls,HINTS.position+Vector2(562,37),Ledger.t("Tap a joint to turn it"),393.,21,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER,850)
 var ink:=Paper.command(controls,BACK,false,false,hover==BACK_ID,pointer!=-1 and hover==BACK_ID)
 var back:String=v.t("Back")
 if not keys.touch:back=(keys.menu_key(false) if keys.gamepad else keys.glyph("ui_cancel"))+"   "+back
 Paper.Icons.draw(controls,"back",BACK.position+Vector2(31,30),23.,ink)
 Paper.print_at(controls,BACK.position+Vector2(49,37),back,BACK.size.x-65.,22,ink,HORIZONTAL_ALIGNMENT_CENTER)

func _hint(at:Vector2,key:String,word:String,cap:float,width:float)->void:
 Paper.pill(controls,Rect2(at+Vector2(0,11),Vector2(cap,37)),Paper.HEAD)
 Paper.print_at(controls,at+Vector2(0,36),key,cap,20,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.print_at(controls,at+Vector2(cap+12,37),word,width,21,Paper.DARK)

func _discard(v)->void:
 if not bench:return
 var watch:=_visibility.bind(v)
 if v.panel.visibility_changed.is_connected(watch):v.panel.visibility_changed.disconnect(watch)
 bench.hide()
 bench.queue_free()
 bench=null;controls=null;_bench_site=-1
 pointer=-1;hover=-1;axis=0
 if v.active:v.ship._capture_gameplay()

func _stand(v)->void:
 var w=v.ship.walker
 w.walking=true;w.stationary=false;w.require_neutral=true
 v.ship.foot.reset()

func cancel(v)->void:
 if not bench:return
 _discard(v)
 _stand(v)
 v.notify(Ledger.t("Your kit stays here"))

## The instrument fits its own 960×540 face into the same viewport. Use
## its actual dial centres and radius for ownership, then let tap turn it.
static func hit(at:Vector2)->int:
 if BACK.has_point(at):return BACK_ID
 var point:=at*Bench.FACE/Paper.CANVAS
 for i in Bench.Circuit.DIALS.size():
  if point.distance_squared_to(Bench.Circuit.DIALS[i])<=Bench.REACH*Bench.REACH:return i+1
 return -1

func contact(panel,event:InputEvent)->int:
 if event.device==InputEvent.DEVICE_ID_EMULATION:return -1
 if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:return -1
 var mouse:=event is InputEventMouse
 var id:int=-2 if mouse else event.index
 # MenuPointer drops its release when a real mouse or finger takes over.
 if pointer==-2 and pointer_device==Pointer.DEVICE and event.device!=Pointer.DEVICE and not Pointer.steering():
  pointer=-1;hover=-1
 if pointer!=-1 and (id!=pointer or event.device!=pointer_device):return -1
 var zoom:float=panel.factor()
 if zoom<=0. or not event.position.is_finite():pointer=-1;hover=-1;return -1
 var at:Vector2=(event.position-panel.offset())/zoom
 var target:=hit(at)
 if pointer!=-1 and (target!=hit(down) or at.distance_to(down)>29.):pointer=-1
 hover=target if mouse or event.is_pressed() or (event is InputEventScreenDrag and pointer==id) else -1
 if event is InputEventMouseMotion or event is InputEventScreenDrag:return -1
 if event.pressed:
  if pointer==-1 and target>=0 and not event.canceled:
   pointer=id;pointer_device=event.device;down=at
 elif pointer==id:
  pointer=-1
  if not event.canceled:return target
 return -1

func input(v,event:InputEvent)->void:
 if not bench or v.ship.paused or not bench.visible:return
 if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
  var target:=contact(v.panel,event)
  if target==BACK_ID:cancel(v)
  elif target>0:bench.tap(event.position)
  return
 if event is InputEventJoypadMotion:
  if event.axis!=JOY_AXIS_LEFT_X:return
  if absf(event.axis_value)<.32:axis=0
  elif absf(event.axis_value)>.73 and axis==0:
   pointer=-1;hover=-1
   axis=int(signf(event.axis_value));bench.select(axis)
  return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("quick_ship"):cancel(v);return
 if event.is_action_pressed("ui_left"):bench.select(-1)
 elif event.is_action_pressed("ui_right"):bench.select(1)
 elif event.is_action_pressed("ui_up"):bench.turn(-1)
 elif event.is_action_pressed("ui_down") or event.is_action_pressed("field_interact") or event.is_action_pressed("ui_accept"):bench.turn(1)
 else:return
 pointer=-1;hover=-1

# Only the live bench can confirm the pressure test. Keep its address
# across teardown, but expose it to the deed only inside this kit_start.
func _completed_drive(v)->int:
 # Bench.tick sets done only after pressure has reached the model.
 if _bench_site!=v.id or bench.family!="derrick" or not bench.done or not bench.solved:return -1
 if bench.aligned!=Bench.Circuit.SEATS.size():return -1
 if not v.shop or v.shop.craft!="exchange" or not v.shore or not v.shore.town:return -1
 var plan=v.shore.town.plan
 if not plan or plan.key!=v.entry.key or plan.craft!=v.shop.craft:return -1
 return _bench_site

func claim_drive_repair(site:int)->bool:
 if site<0 or _drive_site!=site:return false
 _drive_site=-1
 return true

func begin(v)->void:
 _start(v,-1)

func _start(v,drive_site:int)->void:
 if busy() or not v.shop or v.nearby()!="worker":return
 var book=v.ship.store.frontier
 _drive_site=drive_site
 var problem:String=book.yards.change(v.ship,"kit_start",v.id)
 _drive_site=-1 # Also on refusal before a deed could consume it.
 if problem!="":
  _stand(v);v.notify(problem);v.ship.sound.cue("warn",-13.);return
 # The rest is presentation only. Skipping, pausing, closing the app
 # or unloading the field must not replay either the fee or the save.
 v.shop.react()
 Sound.desk(v.shop,true)
 v.ship.walker.stop_maneuvers()
 v.ship.walker.walking=false;v.ship.walker.stationary=true
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.shore.town.show_works(0.)
 opening=true;clock=0.
 view=v.shore.lens.transform;fov=v.shore.lens.fov
 v.decay=0.

func step(v,dt:float)->void:
 if bench:
  bench.tick(dt);controls.queue_redraw()
  if bench.done:
   var drive_site:=_completed_drive(v)
   _discard(v);_stand(v);_start(v,drive_site)
  return
 var start:=clock
 clock+=dt
 if clock>=DURATION:finish(v);return
 if clock<CUT:
  v.shop.tick(dt,v.local()-v.shop.position)
  return
 var lens:Camera3D=v.shore.lens
 var door:Transform3D=v.shore.town.threshold
 var u:=smoothstep(CUT,DURATION,clock)
 var focus:=door*Vector3(.76,4.53+u*.74,-1.30)
 var angle:=lerpf(-.59,.52,u)
 var radius:=7.12+u*.88
 lens.position=focus+door.basis*Vector3(sin(angle)*radius,3.68-1.41*u,cos(angle)*radius)
 lens.fov=45.
 lens.look_at(v.ORIGIN+focus,Vector3.UP)
 if start<CUT:
  lens.reset_physics_interpolation();lens.make_current()
  v.shore.light_time=-1.;v.ship.sound.cue("pressure",-11.,.9)
 v.shore.town.show_works(smoothstep(CUT+.18,DURATION-1.44,clock))
 if start<2.64 and clock>=2.64:v.ship.sound.cue("lift",-12.,.81)
 if start<4.79 and clock>=4.79:v.ship.sound.cue("latch",-9.,.88)
 v.shore.stir(v.ship,dt,lens)

func finish(v)->void:
 if not opening:return
 opening=false
 v.shore.town.show_works(1.)
 v.shore.lens.transform=view;v.shore.lens.fov=fov
 v.ship.walker.camera.make_current()
 v.shore.light_time=-1.
 _stand(v)
 v.notify(Ledger.t("Workshop open for trade"))
 v.ship.sound.cue("mast",-11.)

func drop(v)->void:
 _discard(v)
 opening=false;clock=0.
