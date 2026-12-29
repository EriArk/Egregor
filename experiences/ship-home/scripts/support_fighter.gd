# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The craft and the carrier move independently in the sector frame. The
## carrier still runs its own flight, damage, braking and collision model.
const RANGE:=12000.
signal recovered
var follow:=false
var charge:=100.
var recovering_boost:=false
var flight_sector:=-1
const START:=preload("res://scripts/wayfarer_track.gd").START
var home
var active:=false
var returning:=false
var camera:Camera3D
var speed:=Vector3.ZERO
var trail:Array[Vector3]=[]
var stick:=Vector2.ZERO
var turn_rate:=Vector3.ZERO
var throttle:=0.
var trigger_drive:=false
var stabilizing:=false
var boost_time:=0.
var boost_held:=false
var jets:Array[Node3D]=[]
var flash:Node3D
var cooldown:=0.
var report:=""
var report_time:=0.
var contact:=-1
var marked:=-1
var next_read:=0.
var neutral:=false
var crew_remote:=false
var orders:=[]

func setup(ship) -> void:
 home=ship;hide()

func build() -> void:
 var model:=Node3D.new();add_child(model)
 model.rotation.y=PI;model.position.y=-.82
 home.studio.mission_deck.fighter(model,false);home.art.batch_static(model)
 home.art.trim.apply_to(model)
 for side in [-1,1]:
  var jet:=Node3D.new();add_child(jet);jets.append(jet)
  jet.position=Vector3(side*.47,-.06,1.24)
  var flame=home.art.cylinder(jet,Vector3(0,0,.31),.124,.64,home.art.SEA_GLASS,.025)
  flame.rotation.x=PI/2;flame.material_override=home.art.material(home.art.SEA_GLASS,true)
 flash=Node3D.new();add_child(flash);flash.hide()
 for side in [-1.,1.]:
  var beam=home.art.box(flash,Vector3(side*.94,0,-.5),Vector3(.058,.058,1),Color("94f4fa"),false,true)
  beam.material_override=beam.material_override.duplicate()
 camera=Camera3D.new();add_child(camera)
 camera.position=Vector3(0,1.38,4.85);camera.rotation.x=-.114;camera.fov=64;camera.far=14000
 home.Exterior.configure_camera(camera,false)

func blocker() -> String:
 if home.flight.expedition.away():return "Return via Atlas before deploying"
 var f=home.flight;var a=f.avionics
 if not a.world.devices.online("fighter-bay"):return a.world.devices.hint("fighter-bay")
 if a.airlock_busy:return "Recover the spacewalker first"
 if not crew_remote and home.crew.roles[3]:return "Crew at fighter control"
 if active or a.plant.deployed:return "Fighter already deployed"
 if f.remote_helm or home.outside or not home.store.recall.is_empty():return "Return to your ship"
 if f.mode not in [f.Mode.BERTH,f.Mode.FLYING] or f.autopilot.active() or a.cruise or a.charge>0 or a.transit>0:return "Exit cruise or autopilot for local flight"
 if not a.enabled[3]:return "Switch on communications in Engineering"
 if a.plant.fighter<=5.:return "Recovering hull in cradle"
 if a.plant.cell<10.:return "Charging in cradle · 10% required"
 return ""

func cradle(parked:bool) -> void:
 var craft:Node3D=home.studio.mission_deck.parked_fighter
 craft.visible=parked
 for body:StaticBody3D in craft.find_children("*","StaticBody3D",true,false):body.collision_layer=1 if parked else 0

func deploy() -> String:
 var reason:=blocker()
 if reason!="":return reason
 if not crew_remote and not home.walker.seated and home._station()!="fighter-bay":return "Visit the fighter cradle"
 reason=home.bay.check(false)
 if reason:return reason
 if not camera:build()
 if not crew_remote:
  if home.walker.seated:home.instruments.open("")
  else:home.computer.close()
  home.walker.stationary=true
 var f=home.flight
 follow=false;flight_sector=f.avionics.sector
 if not crew_remote:
  f.throttle=0.;f.avionics.boost=0.
  home._reset_helm_input()
 f.avionics.plant.deployed=true
 cradle(false);active=true;returning=false
 transform=Transform3D(f.attitude,f.location+f.attitude*START)
 speed=f.velocity;stick=Vector2.ZERO;turn_rate=Vector3.ZERO;cooldown=0.;flash.hide()
 throttle=0.;trigger_drive=false;stabilizing=false;boost_time=0.;boost_held=false
 if not crew_remote:home._capture_gameplay()
 contact=-1;marked=-1;next_read=0.;neutral=true
 trail.assign([position]);report_time=0.
 show();reset_physics_interpolation()
 if not crew_remote:camera.make_current()
 home.bay.begin(self)
 return ""

func finish(save:=true) -> void:
 if not active:return
 if home.bay.actor==self:home.bay.reset()
 var docked:=returning
 if save and home.flight.get("deeds"):home.flight.deeds.recover(self)
 active=false;returning=false
 home.flight.avionics.plant.deployed=false
 hide();cradle(true);trail.clear()
 if not crew_remote:
  home.walker.stationary=false;home.walker.require_neutral=true
  if home.walker.seated:home.walker.pilot_camera.make_current()
  else:home.walker.camera.make_current()
  home._reset_helm_input();home.wait_neutral=true;home.status.hide()
 home.flight.update_air()
 if save:
  if home.store.save(home.rows):
   home.notify("Fighter secured in cradle")
   if docked:recovered.emit()
  else:home.notify(home.store.error)

func input(event:InputEvent) -> void:
 var desktop=home.desktop_input
 var key:=-1
 if event is InputEventJoypadButton and event.pressed:
  key=desktop.logical(3,event.button_index) if desktop else event.button_index
 if event is InputEventMouse and desktop:
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
   if event is InputEventMouseButton and event.pressed:home._capture_gameplay()
   return
  if event is InputEventMouseMotion:
   desktop.mouse_delta+=event.screen_relative
   return
 var keyboard:=event is InputEventKey or (desktop!=null and event is InputEventMouseButton)
 if key==JOY_BUTTON_B or (keyboard and (event.is_action_pressed("helm_action" if desktop else "ui_accept") or event.is_action_pressed("ui_cancel"))):
  if returning:
   if home.bay.actor==self:home.bay.skip=true
   elif not home.art.trim.industrial and home.bay.rig.blocked(false):home.notify(home.bay.text(home.bay.OBSTRUCTED))
   else:finish()
  else:returning=true
 elif home.bay.actor==self:
  var brake:bool=event.is_action_pressed("pilot_brake") or (not desktop and event is InputEventKey and event.pressed and event.physical_keycode==KEY_TAB)
  if key==JOY_BUTTON_A or brake:home.bay.skip=true
 elif not returning:
  if switch_group(event):return
  if key in [JOY_BUTTON_X,JOY_BUTTON_RIGHT_STICK] or (keyboard and (event.is_action_pressed("helm_target" if desktop else "kite_mark") or (desktop and event.is_action_pressed("helm_scope")))):mark()
  if key==JOY_BUTTON_A:stabilizing=true
  if event.is_action_pressed("quick_ship") and home.flight.mode==home.flight.Mode.FLYING:
   follow=not follow
   report="Carrier following" if follow else "Carrier holding position";report_time=2.

func separation() -> float:return position.distance_to(home.flight.location)

func carrier_tick(dt:float) -> void:
 var f=home.flight
 var go:bool=follow and not returning and f.avionics.enabled[0] and separation()>95.
 if go:
  var offset:Vector3=position-f.location
  var desired:=Basis.looking_at(offset.normalized(),Vector3.RIGHT if absf(offset.normalized().y)>.97 else Vector3.UP)
  f.attitude=f.attitude.slerp(desired,1.-exp(-dt*1.5)).orthonormalized()
  f.throttle=smoothstep(95.,190.,offset.length()) if -f.attitude.z.dot(offset.normalized())>.85 else 0.
  # A following ship must not blindly fly into a ridge or a station.
  var next:Vector3=f.location-f.attitude.z*maxf(10.,f.velocity.length()*1.6)
  if f.hits_island(next) or f.hits_structure(f.location,next):
   follow=false;go=false;report="Carrier holding · Obstacle";report_time=3.
 f.tick(dt,Vector2.ZERO,0.,0.,Vector2.ZERO,not go)

func bearing(id:int) -> Vector3:
 var f=home.flight
 return f.to_global(f.avionics.position_of(id))-global_position

func scan() -> int:
 # Vehicle HUD draws the crosshair on the gun axis at 100 m, above
 # camera centre. Keep the same parallax when picking nearby contacts.
 var eye:Vector3=position+basis*camera.position
 return preload("contact_sight.gd").new(eye,position-basis.z*100.-eye,camera.far).contact(home.flight,weapon_reach())

func mark() -> void:
 identify(scan())

func identify(id:int,scan_fauna:=true):
 var a=home.flight.avionics
 report_time=2.
 if id<0:report="No contact in sight";return
 if crew_remote or not a.focus_contact(id):report=a.reply;return
 marked=id;contact=id
 report="Helm target   ·   "+str(a.CATALOG[contact].name)
 if scan_fauna and a.CATALOG[contact].kind=="fauna":
  if bearing(contact).length()>300.:report="Close to 300 m to scan"
  else:
   a.contact_scanned.emit("veil-ray" if contact==a.Regions.VEIL_RAY else "lantern-calf",a.sector)
   report=a.reply

func ray(end:Vector3) -> Dictionary:
 var query:=PhysicsRayQueryParameters3D.create(global_position,end,home.flight.WALK_LAYER|home.Exterior.HULL_COLLISION)
 return get_world_3d().direct_space_state.intersect_ray(query)

var lance:=false
var flash_time:=0.
func switch_group(event:InputEvent)->bool:
 if event is InputEventJoypadButton:
  var button:int=home.desktop_input.physical(3,JOY_BUTTON_Y) if home.desktop_input else JOY_BUTTON_Y
  if not event.pressed or event.button_index!=button:return false
 elif event is InputEventKey or (home.desktop_input and event is InputEventMouseButton):
  if not event.pressed or event.is_echo():return false
  if not (event.is_action_pressed("helm_group") if home.desktop_input else event.physical_keycode==KEY_G):return false
 else:return false
 lance=not lance
 return true

func weapon_reach() -> float:return 310. if lance else 400.

func pulse() -> void:
 var a=home.flight.avionics
 var reach:=weapon_reach()
 var obstacle:=ray(global_position-global_basis.z*reach)
 var length:=global_position.distance_to(obstacle.position) if not obstacle.is_empty() else reach
 var id:int=a.hostile_id
 if id>=0 and a.disabled_time<=0 and a.contact_present(id):
  var off:=bearing(id)
  if off.length()<=length and -global_basis.z.dot(off.normalized())>(.992 if lance and contact==id else .999):
   length=off.length();a.hit_hostile(14. if lance else 9.,position);report=a.reply;report_time=1.
 a.plant.cell=maxf(0.,a.plant.cell-(1.45 if lance else .65))
 flash.scale.z=maxf(.01,length);flash.show();cooldown=.5 if lance else .25
 flash_time=.23 if lance else .075
 flash.rotation=Vector3.ZERO
 if lance and id>=0 and contact==id and length<reach and length>.1:flash.look_at(global_position+bearing(id))
 for beam in flash.get_children():
  beam.material_override.albedo_color=Color("4cfbe9") if lance else Color("c099ff")

# The guest transmits stick samples, never transforms or a collision verdict.
func controls(dt:float=0.)->Array:
 if dt<=0:dt=get_physics_process_delta_time()
 if home.contact_ring.visible:return [0.,0.,0.,0.,0.,throttle,0,0,0]
 var pad:Dictionary=home.helm_sample(dt,Input.is_action_pressed("previous_item"))
 var boost:int=home.desktop_input.physical(3,JOY_BUTTON_LEFT_STICK) if home.desktop_input else JOY_BUTTON_LEFT_STICK
 var boosting:bool=Input.is_action_pressed("helm_boost") if home.desktop_input else Input.is_physical_key_pressed(KEY_SHIFT)
 for device in Input.get_connected_joypads():
  if Input.is_joy_button_pressed(device,boost):boosting=true
 if not home.desktop_input:
  boosting=boosting or Input.is_physical_key_pressed(KEY_SHIFT)
  if Input.is_physical_key_pressed(KEY_F) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):pad.fire=1.
 if pad.thrust>0:
  trigger_drive=true;throttle=move_toward(throttle,pad.drive,3.5*dt)
 elif trigger_drive:trigger_drive=false;throttle=0.
 throttle=clampf(throttle+pad.trim*dt*.8,-.32,1.)
 if pad.brake:throttle=0.
 return [pad.translate.x,pad.translate.y,pad.axes.x,pad.axes.y,pad.roll,throttle,int(pad.brake),int(boosting),int(pad.fire>.35)*(-1 if lance else 1)]

func steer(dt:float) -> void:
 var axes=orders if crew_remote else controls(dt)
 if axes.size()!=9:return
 var move:=Vector2(axes[0],axes[1]).limit_length()
 var aim:=Vector2(axes[2],axes[3]).limit_length()
 var forward:float=axes[5]
 var fire:bool=axes[8]!=0
 if crew_remote and fire:lance=axes[8]<0
 if neutral:
  neutral=not (move.is_zero_approx() and aim.is_zero_approx() and axes[4]==0 and forward==0 and not fire)
  if neutral:return
 if not aim.is_zero_approx() or not move.is_zero_approx() or axes[4]!=0 or forward!=0:stabilizing=false
 stick=stick.move_toward(aim,dt*5)
 turn_rate=home.flight.turn_cmd(turn_rate,stick,axes[4],1.,dt)
 basis=(basis*Basis(Quaternion.from_euler(turn_rate*dt))).orthonormalized()
 if stabilizing:basis=home.flight.level_attitude(basis,dt)
 elif home.flight.guidance.simple and is_zero_approx(axes[4]):basis=home.flight.guidance.level_basis(basis,dt)
 var brake:bool=axes[6]>0 or stabilizing
 var held:bool=axes[7]>0
 if not held and charge>=10.:recovering_boost=false
 if held and not boost_held and not recovering_boost and charge>=10.:boost_time=1.
 boost_held=held
 boost_time=0. if brake else maxf(0.,boost_time-dt)
 var sprint:=boost_time>0. and charge>0.
 charge=clampf(charge+dt*(-40. if sprint else 12.),0.,100.)
 if is_zero_approx(charge):recovering_boost=true;boost_time=0.
 var desired:=basis*Vector3(move.x*.5,move.y*.5,-1. if sprint else -forward).limit_length()*(155. if sprint else 86.)
 speed=speed.move_toward(Vector3.ZERO if brake else desired,dt*(180 if brake else 105))
 if fire and cooldown<=0.:pulse()

func step(dt:float) -> void:
 var f=home.flight;var a=f.avionics;var plant=a.plant
 if not active:
  if not f.remote_helm:
   plant.cell=minf(100.,plant.cell+dt*2.*a.supply())
   if plant.fighter<25.:plant.fighter=move_toward(plant.fighter,25.,dt*2.)
   charge=minf(100.,charge+dt*12.)
  return
 if not plant.deployed or f.avionics.sector!=flight_sector or f.remote_helm or f.mode not in [f.Mode.BERTH,f.Mode.FLYING]:
  finish(false);return
 if home.bay.actor==self:
  if plant.cell<=2. or plant.fighter<=5. or not a.enabled[3]:returning=true
  home.bay.advance(dt);return
 cooldown-=dt;report_time-=dt;next_read-=dt
 flash_time-=dt
 if flash_time<=0.:flash.hide()
 if returning:
  # Reacquire the moving cradle. Prefer a clear intercept; in obstructed
  # space backtrack through the corridor the fighter actually flew.
  var goal:Vector3=f.location+f.attitude*START
  var target:=goal
  if not trail.is_empty() and not ray(f.to_global(goal)).is_empty():
   while not trail.is_empty() and position.distance_to(trail.back())<1.5:trail.pop_back()
   if not trail.is_empty():target=trail.back()
  var offset:=target-position
  if offset.length()>1.:
   var forward:=offset.normalized()
   var dock:=Basis.looking_at(forward,Vector3.RIGHT if absf(forward.y)>.97 else Vector3.UP)
   basis=basis.slerp(dock,1.-exp(-dt*5.)).orthonormalized()
  var before:=position
  position=position.move_toward(target,dt*clampf(separation()*.85,32.,320.))
  speed=(position-before)/dt
  if position.distance_to(goal)<1.:
   if home.art.trim.industrial:finish()
   else:home.bay.begin(self,true)
   return
 else:
  steer(dt)
  var next:=position+speed*dt
  if a.hostile_id>=0 and a.disabled_time<=0 and bearing(a.hostile_id).length()<90.:
   plant.fighter=maxf(0.,plant.fighter-5.*dt);report="Kite under pressure · Break away";report_time=.6
  if not speed.is_zero_approx() and (next.distance_to(f.location)<5. or not ray(f.to_global(next+speed.normalized()*.85)).is_empty()):
   plant.fighter=maxf(0.,plant.fighter-speed.length()*.24)
   speed=Vector3.ZERO;report="Hull contact";report_time=1.5
  else:position=next
  if position.distance_squared_to(trail.back())>=36.:trail.append(position)
  plant.cell=maxf(0.,plant.cell-dt*(.105+speed.length()*.0012))
  returning=separation()>=RANGE or position.distance_to(a.ORIGINS[a.sector])>=f.Regions.FLIGHT_RADIUS or plant.cell<=2. or plant.fighter<=5. or not a.enabled[3]
 if next_read<=0.:
  next_read=.1
  if marked>=0 and marked not in a.contacts():marked=-1
  contact=marked if marked>=0 else scan()
 for jet in jets:jet.scale.z=.24+speed.length()*.024

func caption() -> String:
 var a=home.flight.avionics
 if returning:return "Recovering   ·   "+a.Regions.range_text(separation())
 if report_time>0.:return report
 if separation()>=RANGE*.8:return "Return to carrier   ·   Link limit 12 km"
 if contact>=0:return "%s   ·   %s"%[a.CATALOG[contact].name,a.Regions.range_text(bearing(contact).length())]
 return ""

func present() -> void:
 home.prompts.clear_world();home.status.hide()
 if home.bay.actor==self:
  home.prompts.actions(home.bay.actions());return
 var actions:=[["kite_power","Thrust"],["kite_brake","Brake"],["kite_boost","Boost"],["kite_fire","Lance" if lance else "Pulse"],["kite_group","Switch"],["kite_mark","Target / hold wheel" if home.prompts.gamepad else "Mark / scan"]]
 if home.flight.mode==home.flight.Mode.FLYING:actions.append(["quick_ship","Hold" if follow else "Follow"])
 actions.append(["kite_recall","Recall"])
 home.prompts.actions([["kite_recall","Skip recovery"]] if returning else actions)
