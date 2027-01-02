# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Everything here is in the stationary carrier frame. The sector, traffic
## and repairs continue to advance. Never serialize a pilot outside the hull.
const Suit=preload("res://addons/avatar/items/pressure_suit.gd")
const Mender=preload("res://addons/avatar/items/repair_wand.tres")
const Field=preload("eva_field.gd")
const Words=preload("eva_words.gd")
const HATCH:=Vector3(.56,-3.85,1.14)
const BASE_PORTS:={"hull":Vector3(0,-2.63,2.18),"shield-core":Vector3(0,-.67,-6.36),
 "switchboard":Vector3(0,1.54,-1.54),"shift-core":Vector3(0,-.65,6.76)}
var ports:Dictionary=BASE_PORTS.duplicate()
const LIMIT:=128.
const MASK:=16|8|32
const REACH:=2.5
enum Phase { OFF, LOCKER, SPACE, REEL, WORK }
var phase:=Phase.OFF
var active:bool:
 get:return phase!=Phase.OFF
var home
var camera:Camera3D
var suit:Suit
var equipment:=preload("res://addons/avatar/character_equipment.gd").new()
var hud:=preload("eva_hud.gd").new()
var field:Field
var beam:MeshInstance3D
var contact:OmniLight3D
var anchor:Node3D
var at:=HATCH
var speed:=Vector3.ZERO
var path:Array[Vector3]=[]
var turn:=Vector2.ZERO
var clock:=0.
var style:=0
var progress:=0.
var reaching:=0.
var task:={}
signal repaired(id:String,calibration:bool)
signal boarded
var calibrating:=false
var work_id:=""
var message:=""
var message_time:=0.
var neutral:=true
var ready_tool:=false
var shoulder:=0.
var start_region:=-1
var marks:Dictionary={}
var pickup:MeshInstance3D
var source:=Vector3.ZERO
var targets:Array=[]
var approach:={}
const APPROACH:=10.

func ship_ports() -> void:
 ports=BASE_PORTS.duplicate()
 if home.exterior.industrial:
  ports["switchboard"]=Vector3(0,2.,-2.57)
  ports["shift-core"]=Vector3(0,-.25,6.46)
  for i in 2:ports["port-drive" if i==0 else "starboard-drive"]=Vector3((2*i-1)*3.68,.22,6.08)
  return
 var hull=home.exterior.get_node("Hull")
 for i in 2:
  var nozzle:Node3D=hull.find_child("ExhaustPort" if i==0 else "ExhaustStarboard",true,false)
  ports["port-drive" if i==0 else "starboard-drive"]=home.exterior.to_local(nozzle.global_position)+Vector3.BACK*.08

func setup(ship) -> void:
 home=ship
 ship_ports()
 home.game_hud.add_child(hud);hud.setup(ship)
 add_child(equipment)
 camera=Camera3D.new();add_child(camera);camera.far=14000;camera.near=.035
 anchor=Node3D.new();add_child(anchor)
 var fill:=OmniLight3D.new();anchor.add_child(fill);fill.light_color=Color("d8edff")
 fill.position=Vector3(.68,.92,1.3);fill.omni_range=3.4;fill.light_energy=1.12
 pickup=home.art.cylinder(self,Vector3.ZERO,.076,.17,home.art.BRASS,.049);pickup.hide()
 contact=OmniLight3D.new();contact.hide();add_child(contact)
 contact.light_color=Color("74ffdf");contact.omni_range=.69;contact.shadow_enabled=false
 beam=home.art.box(self,Vector3.ZERO,Vector3(.019,.019,1.),Color("65ffcb"),false,true);beam.hide();contact.hide()
 hide()

func in_space() -> bool:
 var f=home.flight
 return f.mode==f.Mode.FLYING and f.location.distance_to(f.landing_point(f.berth))>12.

func blocker() -> String:
 if home.crew.bridge.guest:return Field.Rescue.t("Return to your own airlock")
 if home.flight.expedition.away():return Words.t("Return via Atlas before deploying")
 var f=home.flight;var a=f.avionics
 if home.transit_locked or not home.store.recall.is_empty():return Words.t("Wait for the ship")
 if not in_space() or home.outside or home.riding or home.walker.seated or f.remote_helm:return Field.Rescue.t("Return to your own airlock")
 if home.fighter.active or a.plant.deployed:return Words.t("Recover the fighter")
 if f.autopilot.active() or a.cruise or a.charge>0 or a.transit>0:
  return Field.Rescue.t("Disengage autopilot and cruise")
 if f.velocity.length()>1.:return Field.Rescue.t("Brake to a stop first")
 if f.hits_island(f.to_local(HATCH)) or f.hits_structure(f.location,f.to_local(HATCH),false):return Words.t("Move clear of the surface")
 return ""

func begin(mode:Phase) -> void:
 beam.layers=home.Exterior.CABIN_LAYER if mode==Phase.WORK else 1
 contact.layers=beam.layers
 phase=mode;clock=0.;progress=0.;reaching=0.;turn=Vector2.ZERO;ready_tool=false
 shoulder=0.;neutral=true;message_time=0.;task={}
 var w=home.walker
 w.stationary=true;w.attend(null);home.foot.reset();home.prompts.clear_world()
 home._reset_helm_input();home.message_time=0.;home.status.hide();show()

func open() -> void:
 if active or home._station()!="dock_lift":return
 var reason:=blocker()
 if reason!="":home.notify(reason);return
 begin(Phase.LOCKER)
 var f=home.flight
 start_region=f.avionics.sector;f.velocity=Vector3.ZERO;f.throttle=0.;f.avionics.boost=0.
 f.avionics.airlock_busy=true
 home.walker.hide()
 home.Exterior.configure_camera(camera,true)
 camera.fov=51
 camera.make_current()
 anchor.position=home.studio.exit_lift.position+Vector3.UP*.74
 anchor.rotation=Vector3.ZERO;anchor.show()
 var worn:int=home.fitting.FlightSet.IDS.find(home.fitting.equipped_set)
 change_suit(worn if worn>=0 else maxi(0,Suit.STYLES.find(home.store.eva_kit)))

func change_suit(index:int) -> void:
 if phase!=Phase.LOCKER or index<0 or index>=Suit.STYLES.size():return
 if suit:suit.hide();suit.queue_free()
 message_time=0.;style=index;suit=Suit.new();anchor.add_child(suit);suit.fit(style)
 for mesh in suit.find_children("*","GeometryInstance3D",true,false):mesh.layers=1 << 19
 camera.set_cull_mask_value(20,true)
 suit.scale=Vector3.ONE*1.4375;suit.position.y=-.70
 suit.rotation.y=-.32 if index==0 else .32
 camera.position=anchor.position+Vector3(0,.075,2.08)
 camera.look_at(anchor.position+Vector3(-.58,-.02,0))

func launch() -> bool:
 if phase!=Phase.LOCKER:return false
 if not is_instance_valid(suit) or not suit.sealed():
  message=Words.t("Seal the helmet first");message_time=2.;return false
 var why:=blocker()
 if why!="" or home._station()!="dock_lift":
  finish();home.notify(why if why!="" else Words.t("Return to airlock"));return false
 home.store.eva_kit=Suit.STYLES[style]
 phase=Phase.SPACE;clock=0.;speed=Vector3.ZERO;at=HATCH;path.assign([at]);turn=Vector2(PI,.18)
 home.Exterior.configure_camera(camera,false);camera.fov=65
 field=Field.new();add_child(field);field.populate(home)
 # The generic hull surrounds only the saucer. Cover the two engine pods
 # separately while outside, without changing collision for the cabin lift.
 var guard:=StaticBody3D.new();guard.collision_layer=home.Exterior.HULL_COLLISION;guard.collision_mask=0
 field.add_child(guard)
 for id in ["port-drive","starboard-drive"]:
  var shape:=CollisionShape3D.new();var size:=CylinderShape3D.new()
  size.radius=1.4 if home.exterior.industrial else .6;size.height=3.1;shape.shape=size
  guard.add_child(shape);shape.rotation.x=PI*.5;shape.position=ports[id]+Vector3.FORWARD*1.68
 for id in ports:
  var lamp:=Node3D.new();add_child(lamp);lamp.position=ports[id];marks[id]=lamp
  home.art.box(lamp,Vector3.ZERO,Vector3(.23,.053,.052),Color("ffbd6b"),false,true)
  home.art.box(lamp,Vector3.ZERO,Vector3(.052,.23,.052),Color("ffbd6b"),false,true)
 update_view();refresh()
 home._capture_gameplay()
 return true

func work(id:String) -> void:
 var p=home.flight.avionics.plant
 var panel=home.computer.engineering
 if active or not p.health.has(id) or home._station()!=id or panel.station!=id:return
 if not panel.can_patch() and not panel.calibration_available():return
 calibrating=panel.calibration_available()
 home.computer.close()
 begin(Phase.WORK);work_id=id;anchor.hide()
 var w=home.walker
 if not w.equipment.equip("mender",Mender,w.skeleton,w.guest_hand):
  finish();return
 w.equipment.finish_switch()
 var machines=home.studio.machines
 var socket_panel:Node3D=machines.panels[id]
 task=repair_site(id,machines.repair_socket(id))
 if w.sight.enabled:
  w.sight.level=0.
  w.sight.socket=task.at
  w.sight.sync(w,0.)
  return
 # Free the line from the right hand to the socket, even at a wall.
 home.Exterior.configure_camera(camera,true)
 camera.fov=58
 camera.global_position=socket_panel.to_global(Vector3(.99,1.54,2.38))
 camera.look_at(task.at.lerp(w.global_position+Vector3.UP*.95,.42))
 camera.reset_physics_interpolation();camera.make_current()

func finish() -> void:
 if not active:return
 var w=home.walker
 if phase==Phase.WORK:
  w.sight.socket=Vector3.INF
  w.pivot.rotation=Vector3(w.pitch,w.yaw,0)
  w.equipment.unequip();w.equipment.finish_switch();w.behavior.reset()
 else:
  home.flight.avionics.airlock_busy=false
  equipment.unequip();equipment.finish_switch()
  if is_instance_valid(suit):suit.queue_free()
  suit=null
  if field:field.detach();field.queue_free();field=null
  for n in marks.values():n.queue_free()
  marks.clear();path.clear()
 pickup.hide();targets.clear();approach={}
 calibrating=false;phase=Phase.OFF;work_id="";progress=0.;task={};beam.hide();contact.hide();hide()
 w.show();w.camera.make_current();w.stationary=false;w.require_neutral=true
 home.wait_neutral=true;home.prompts.clear_world();home.prompts.actions([]);home.status.hide()
 home._capture_gameplay()

func _board() -> void:
 finish()
 boarded.emit()

func recall() -> void:
 if phase!=Phase.SPACE:return
 phase=Phase.REEL;speed=Vector3.ZERO;task={};reaching=0.;message_time=0.;progress=0.
 pickup.hide();beam.hide();contact.hide();equipment.unequip()

# Navigation keeps its normal back button, unless the pilot has rebound
# Use to that exact button. Then offer the distinct Jump binding as Back.
func locker_back(pad:bool) -> String:
 if pad and home.desktop_input and home.desktop_input.physical(2,JOY_BUTTON_X)==JOY_BUTTON_A:
  return "field_jump"
 return "cancel_ship"

func input(event:InputEvent) -> void:
 if phase==Phase.LOCKER:
  if event.is_action_pressed(locker_back(event is InputEventJoypadButton)):finish()
  elif event.is_action_pressed("field_interact") or event.is_action_pressed("confirm_place") or event.is_action_pressed("interact"):launch()
  elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("previous_item") or event.is_action_pressed("next_item"):change_suit(1-style)
 elif phase==Phase.WORK:
  if event.is_action_pressed(locker_back(event is InputEventJoypadButton)) or event.is_action_pressed("field_interact"):finish()
 elif phase==Phase.SPACE:
  if event.is_action_pressed("quick_ship"):recall()
  elif event.is_action_pressed("field_interact"):interact()
  elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:turn-=event.screen_relative*.0024
  elif event is InputEventMouseButton and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:home._capture_gameplay()

func repair_site(id:String,pos:Vector3) -> Dictionary:
 var p=home.flight.avionics.plant
 return {"id":id,"at":pos,"title":"Hull" if id=="hull" else p.TITLES[p.PARTS.find(id)],"radius":0.}

func health(id:String) -> float:
 var a=home.flight.avionics
 return a.hull if id=="hull" else a.plant.health[id]

func set_health(id:String,value:float) -> void:
 var a=home.flight.avionics
 if id=="hull":a.hull=value
 else:a.plant.health[id]=value

func ray(from:Vector3,to:Vector3) -> Dictionary:
 return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,MASK))

func options() -> Array:
 var list:Array=[{"at":HATCH,"title":"Airlock","radius":0.}]
 for id in marks:
  marks[id].visible=health(id)<100.
  if marks[id].visible:list.append(repair_site(id,ports[id]))
 if field.detail.rescue:
  field.detail.rescue.offer(self,list)
 else:
  for target in field.detail.targets:
   if home.flight.avionics.world.orbital.actionable(target.step) and at.distance_to(target.at)<=target.radius+APPROACH:list.append(target)
 for site in field.sites:
  if not field.available(site):continue
  if field.room!="":
   var offset:Vector3=site.at-at
   if offset.length_squared()>196.:continue
   if not ray(at,site.at-offset.normalized()*(site.radius+.28)).is_empty():continue
  list.append(site)
 return list

func refresh() -> void:
 var score:=-INF;var next:Dictionary={}
 var best:=-INF;approach={}
 field.update(at)
 targets=options()
 var book:=Traits.current(home)
 for entry in targets:
  var offset:Vector3=entry.at-at
  var d:float=offset.length()-entry.radius
  if d>APPROACH:continue
  var alignment:float=-camera.basis.z.dot(offset.normalized())
  if d>REACH and alignment<.85:continue
  if (entry.has("sku") or entry.has("contract")) and alignment<Traits.alignment(book,entry):continue
  if entry.has("id") and alignment<.22:continue
  if entry.has("id") or entry.has("sku") or entry.has("contract"):
   var end:Vector3=entry.at-offset.normalized()*(entry.radius+.28) if entry.radius>0. else entry.at
   var hit:=ray(at,end)
   if not hit.is_empty() and hit.position.distance_to(end)>.25:continue
  var priority:=alignment-.15*d+(1.8 if entry.has("id") or entry.has("sku") else 0.)
  if entry.has("contract"):priority+=3.
  if entry.has("siskin"):
   # Favour the face under the reticle when both pod controls are reachable.
   priority=3.-camera.global_basis.z.dot((entry.at-camera.global_position).normalized())
  if d>REACH:
   if priority>best:best=priority;approach=entry
   continue
  if priority>score:score=priority;next=entry
 if task.get("id","")!=next.get("id",""):
  progress=0.;beam.hide();contact.hide();ready_tool=false
  if next.has("id"):equipment.equip("mender",Mender,null,suit.hands[0])
  else:equipment.unequip()
 task=next

func loot_id() -> String:
 return "eva/"+str(task.key) if task.has("sku") else ""

# Keep each mission target, repair socket and deposit distinct.
# A release after a camera turn must not board the ship or take someone else.
func cue_id() -> String:
 if phase==Phase.LOCKER:return "eva/launch"
 if phase not in [Phase.SPACE,Phase.WORK] or task.is_empty():return ""
 if task.has("siskin"):return "eva/siskin/"+str(task.slot)
 if task.has("contract"):return "eva/job/%s/%s"%[task.contract,task.step]
 if task.has("id"):return "eva/mend/"+task.id
 if task.has("sku"):return loot_id()
 return "eva/board"

func cue_label() -> String:
 if phase==Phase.LOCKER:return Words.t("Seal & exit")
 if task.has("siskin"):return task.cue
 if task.has("contract"):
  if task.has("cue"):return task.cue
  return Words.t({"power":"Hold to restore power","rescue":"Evacuate crew","recorder":"Download flight log","assay":"Extract crystal"}[task.family])
 if task.has("id"):return Words.t("Hold to test tool" if calibrating else "Hold to repair")
 if task.has("sku"):return Words.t("Collect · %s")%Words.item(home.store.drift.GOODS[task.sku][0])
 return Words.part("Board ship")

func interact(expected:="") -> void:
 if phase==Phase.LOCKER and expected=="eva/launch":launch();return
 if phase!=Phase.SPACE:return
 refresh()
 if expected!="" and (cue_id()!=expected or task.has("id")):return
 if task.is_empty():return
 if task.has("siskin"):
  if not task.has("id"):field.detail.complete(self,task)
  return
 if task.has("id"):
  if at.distance_to(HATCH)<1.4:_board()
  return
 if task.has("contract"):field.detail.complete(self,task);return
 if not task.has("sku"):_board();return
 var sku:String=task.sku
 var before:int=home.store.drift.stock.get(sku,0)
 var book=home.flight.avionics.world.orbital
 var units:int=book.collected()
 var error:String=home.store.drift.collect(home,task)
 message_time=2.4
 if error!="":message=Words.L.t(error,"frontier") if error=="Hold full" else Words.t(error);return
 speed=Vector3.ZERO;reaching=.62
 source=task.at+(at-task.at).normalized()*task.radius;pickup.show()
 field.last_clock=-1
 var gained:=maxi(1,home.store.drift.stock.get(sku,0)-before)
 var title:=Words.item(home.store.drift.GOODS[sku][0])
 var dest:=Words.L.t("Cargo","mission") if home.store.drift.stock.get(sku,0)>before else Words.L.t("Inventory","notebook")
 message="+%d %s   ·   %s"%[gained,title,dest]
 if book.job.get("family")=="mining" and book.collected()>units:
  var label:String=book.Pay.OreWords.t("Sealed · %d/%d")%[book.collected(),book.job.units]
  message=label+"   ·   "+message if home.store.drift.stock.get(sku,0)>before else title+"   ·   "+label
 if home.store.drift.casing(task):message=Words.t("+%d %s   ·   +1 Hull scrap")%[gained,title]
 refresh()

func mend(dt:float) -> void:
 var inside:=phase==Phase.WORK
 var gear=home.walker.equipment if inside else equipment
 var model:Node3D=gear.equipped_model()
 if not model:return
 var delta:Vector3=task.at-model.global_position
 if delta.length_squared()<.0001:return
 var aim:=Basis.looking_at(delta,Vector3.RIGHT if absf(delta.normalized().y)>.97 else Vector3.UP)
 if inside and home.walker.skeleton:
  var behavior=home.walker.behavior
  aim=behavior.carry_device("R",aim,0.)
  gear.orient_model(aim,1.,behavior.palm_offset("R"))
 else:model.global_basis=aim
 var hold:bool=Input.is_action_pressed("field_use") or home.prompts.holding(cue_id())
 if not hold:ready_tool=true
 if not ready_tool or not hold:
  if inside:home.walker.sight.level=0.
  progress=0.;beam.hide();contact.hide();return
 var origin:=model.to_global(Vector3(0,.098,-.242))
 if inside:origin=home.walker.sight.emitter(origin)
 if task.has("siskin") and not field.detail.rescue.clear_beam(self,origin):
  progress=0.;beam.hide();contact.hide()
  message=Field.Rescue.t("Aim Mender at the jumper");message_time=1.
  return
 var hold_seconds:=Traits.repair_hold(Traits.current(home),2.,inside,speed.length())
 progress=minf(1.,progress+dt/hold_seconds)
 if inside:home.walker.sight.level=progress
 beam.show()
 contact.global_position=task.at-delta.normalized()*.09
 contact.light_cull_mask=home.Exterior.CABIN_LAYER if inside else 1|home.Exterior.OWNER_HULL_LAYER
 contact.light_energy=.86+.12*sin(clock*31.);contact.show()
 beam.position=origin.lerp(task.at,.5)
 if beam.position.distance_squared_to(task.at)>.00001:
  beam.look_at(task.at,Vector3.RIGHT if absf(aim.z.y)>.97 else Vector3.UP,true)
 var width:=.25 if inside and home.walker.sight.active else 1.
 beam.scale=Vector3((1.9+sin(clock*47.)*.5)*width,1.7*width,maxf(.01,origin.distance_to(task.at)))
 if progress<1.:return
 if task.has("siskin"):
  field.detail.complete(self,task)
  beam.hide();contact.hide();ready_tool=false;progress=0.
  return
 beam.hide();contact.hide();ready_tool=false;progress=0.
 if task.has("contract"):field.detail.complete(self,task);return
 var id:String=task.id
 if inside and calibrating:
  finish();home.notify(Words.t("Tool calibrated · Integrity unchanged"))
  repaired.emit(id,true);return
 var deed = preload("pilot_deeds/deeds.gd").watch(home,"repair",id)
 var old:=health(id)
 var saved:Dictionary=home.store.systems.duplicate(true)
 var cap:float=home.flight.avionics.plant.FIELD_LIMIT if inside else 100.
 if old>=cap or not gear.use_item():return
 set_health(id,cap)
 var ok:bool=deed.save()
 if not ok:
  set_health(id,old);home.store.systems=saved
 message=("%s   ·   %d%%"%[Words.part(task.title),int(cap)]) if ok else Words.t("Could not save repair")
 message_time=2.
 if ok:repaired.emit(id,false)
 if inside:finish();home.notify(message)
 else:refresh()

func steer(dt:float) -> void:
 var sticks=home.walker.sticks
 var lift:=Input.get_action_strength("field_jump")-Input.get_action_strength("field_aim")
 if neutral:
  # The walking filter retains a held stick for 24 ms. It must not latch
  # the first new trigger press after the pause menu or an airlock exit.
  sticks.clear_history()
  if Input.is_action_pressed("field_jump") or Input.is_action_pressed("field_aim"):return
  for device in Input.get_connected_joypads():
   if sticks.physical(device,false)>.18 or sticks.physical(device,true)>.18:return
  neutral=false
 var stick:Vector2=sticks.read("pilot_left","pilot_right","pilot_down","pilot_up",false)
 var aim:Vector2=sticks.read("look_left","look_right","look_down","look_up",true)
 turn+=Vector2(-aim.x,aim.y)*dt*2.1
 turn.y=clampf(turn.y,-1.47,1.47)
 stick+=Vector2(Input.get_axis("walk_key_left","walk_key_right"),Input.get_axis("walk_key_back","walk_key_forward"))
 var heading:=Basis.from_euler(Vector3(turn.y,turn.x,0))
 var wish:=heading*Vector3(stick.x,0,-stick.y)+Vector3.UP*lift
 var boost:=Input.is_action_pressed("walk_run")
 if home.desktop_input:
  boost=Input.is_action_pressed("run_key")
  var button:int=home.desktop_input.physical(2,JOY_BUTTON_LEFT_STICK)
  for device in Input.get_connected_joypads():
   if Input.is_joy_button_pressed(device,button):boost=true;break
 var top:=17. if boost else 6.
 var decel:=32.
 if wish.is_zero_approx() and not speed.is_zero_approx() and not task.is_empty():
  decel=Traits.brake(Traits.current(home),task,decel)
 speed=speed.move_toward(wish.limit_length()*top,dt*(decel if wish.is_zero_approx() else 21.))
 if speed.length()<.001:return
 var next:=at+speed*dt
 var hit:=ray(at,next+speed.normalized()*.64)
 if not hit.is_empty():
  speed=speed.slide(hit.normal);next=at+speed*dt
 for site in field.sites:
  var away:Vector3=next-site.at
  if away.length()<site.radius+.78:
   speed=speed.slide(away.normalized());next=at+speed*dt
 var f=home.flight
 if next.distance_to(HATCH)>LIMIT:
  message=Field.Rescue.t("Tether limit")
  message_time=1.;speed=Vector3.ZERO;return
 if f.hits_island(f.to_local(next)) or f.hits_structure(f.to_local(at),f.to_local(next),false) or not ray(at,next).is_empty():
  speed=Vector3.ZERO;return
 at=next
 # Save the turn before a shortcut across a door frame could become possible.
 if path.back().distance_to(at)>.37:path.append(at)
 if path.size()>1200:recall()

func update_view() -> void:
 turn.y=clampf(turn.y,-1.47,1.47)
 var facing:=Basis.from_euler(Vector3(turn.y,turn.x,0))
 anchor.position=at+Vector3.UP*.034*sin(clock*2.)
 anchor.basis=facing
 suit.rotation=Vector3(.16+speed.length()*.038,PI,.02*speed.dot(facing.x))
 suit.pose(clock,minf(1.,clock*2.),speed.length()/17.,maxf(shoulder,minf(1.,reaching*4.)))
 if pickup.visible:
  var t:=1.-reaching/.62
  pickup.position=source.lerp(suit.hands[0].global_position,smoothstep(0.,.76,t))
  pickup.scale=Vector3.ONE*maxf(.01,1.-smoothstep(.76,1.,t));pickup.rotation.z=clock*5.
  if reaching<=0.:pickup.hide()
 var boom:=facing*Vector3(.71+1.32*shoulder,.43+.26*shoulder,3.31-.78*shoulder)
 # Keep the chase camera on the near side of a salvage body.
 for site in field.sites:
  var rel:Vector3=site.at-at
  var axial:=rel.dot(boom.normalized())
  if axial<=0.:continue
  var cross_section:float=pow(site.radius+.24,2)-rel.length_squared()+axial*axial
  if cross_section>0.:boom=boom.limit_length(maxf(.04,axial-sqrt(cross_section)))
 var obstruction:=ray(at,at+boom)
 if not obstruction.is_empty():boom=boom.normalized()*maxf(.01,at.distance_to(obstruction.position)-.18)
 camera.position=at+boom;camera.basis=facing
 if shoulder>0. and boom.length()>1.24:
  camera.look_at(at-facing.z*2.5,facing.y)
  camera.basis=facing.slerp(camera.basis,shoulder)
 # Enter helmet view against a bulkhead instead of looking through armor.
 camera.set_cull_mask_value(20,boom.length()>1.24)

func step(dt:float) -> void:
 clock+=dt;message_time=maxf(0.,message_time-dt);reaching=maxf(0.,reaching-dt)
 if phase==Phase.WORK:
  if home._station()!=work_id:finish()
  elif calibrating and home.training.lesson!="repair":finish()
  elif not calibrating and health(work_id)>=home.flight.avionics.plant.FIELD_LIMIT:finish()
  else:mend(dt)
  return
 if not in_space() or home.flight.avionics.sector!=start_region:
  finish();return
 if phase==Phase.LOCKER:
  if not is_instance_valid(suit):finish();return
  suit.pose(clock,0,0,0);suit.helmet.rotation.y=.12*sin(clock*1.6);return
 if not is_instance_valid(suit) or not suit.sealed():finish();return
 if phase==Phase.REEL:
  shoulder=move_toward(shoulder,0.,dt*4.)
  var length_left:=dt*28.
  while length_left>0. and not path.is_empty():
   var point:Vector3=path.back()
   var d:=at.distance_to(point)
   at=at.move_toward(point,length_left)
   length_left-=d
   if length_left>=0.:path.pop_back()
  if path.is_empty():_board();return
  update_view();return
 shoulder=move_toward(shoulder,1. if task.has("id") else 0.,dt*4.)
 steer(dt);update_view()
 if phase==Phase.SPACE:
  refresh()
  if task.has("id"):mend(dt)

func present() -> void:
 var p=home.prompts
 var id:=cue_id()
 if id=="":
  p.clear_world()
 elif task.has("sku"):
  p.show_pickup(id,cue_label(),camera,task.at+Vector3.UP*(task.radius+.18),at+Vector3.UP*1.1)
 else:
  var tool:bool=task.has("id")
  p.show_focus(id,cue_label(),"tool_primary" if tool else "field_interact",tool)
 var back:="field_jump" if locker_back(p.gamepad)=="field_jump" else "eva_back"
 match phase:
  Phase.LOCKER:p.actions([["tab_pair",Words.t("Suit")],[back,Words.part("Back")]])
  Phase.WORK:p.actions([[back,Words.t("Stow")]])
  Phase.REEL:p.actions([])
  Phase.SPACE:
   var actions:=[["field_jump","Up"],["field_aim","Down"],["eva_boost","Boost"],["quick_ship","Reel in"]]
   if task.has("id") and at.distance_to(HATCH)<1.4:actions.push_front(["field_interact","Board"])
   for row:Array in actions:row[1]=Field.Rescue.t(row[1])
   p.actions(actions)
