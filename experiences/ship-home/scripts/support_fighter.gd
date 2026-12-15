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
const START:=Vector3(0,6.,-6.)
var home
var active:=false
var returning:=false
var camera:Camera3D
var speed:=Vector3.ZERO
var trail:Array[Vector3]=[]
var turn:=Vector2.ZERO
var jets:Array[Node3D]=[]
var flash:Node3D
var cooldown:=0.
var report:=""
var report_time:=0.
var contact:=-1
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
 for side in [-1,1]:
  var jet:=Node3D.new();add_child(jet);jets.append(jet)
  jet.position=Vector3(side*.47,-.06,1.24)
  var flame=home.art.cylinder(jet,Vector3(0,0,.31),.124,.64,home.art.SEA_GLASS,.025)
  flame.rotation.x=PI/2;flame.material_override=home.art.material(home.art.SEA_GLASS,true)
 flash=Node3D.new();add_child(flash);flash.hide()
 home.art.box(flash,Vector3(0,0,-.5),Vector3(.038,.038,1),Color("94f4fa"),false,true)
 camera=Camera3D.new();add_child(camera)
 camera.position=Vector3(0,1.38,4.85);camera.rotation.x=-.114;camera.fov=64;camera.far=14000
 home.Exterior.configure_camera(camera,false)

func blocker() -> String:
 var f=home.flight;var a=f.avionics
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
 speed=f.velocity;turn=Vector2.ZERO;cooldown=0.;flash.hide()
 contact=-1;next_read=0.;neutral=true
 trail.assign([position]);report_time=0.
 show();reset_physics_interpolation()
 if not crew_remote:camera.make_current()
 return ""

func finish(save:=true) -> void:
 if not active:return
 var docked:=returning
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
 if event.is_action_pressed("field_interact") or event.is_action_pressed("cancel_ship"):
  if returning:finish()
  else:returning=true
 elif not returning:
  if event.is_action_pressed("kite_mark"):mark()
  if event.is_action_pressed("quick_ship") and home.flight.mode==home.flight.Mode.FLYING:
   follow=not follow
   report="Carrier following" if follow else "Carrier holding position";report_time=2.
  if event is InputEventMouseMotion:turn-=event.screen_relative*.0024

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
 var best:=-1;var score:=.92
 for id in home.flight.avionics.contacts():
  var offset:=bearing(id)
  if offset.length_squared()<64:continue
  var aim:float=-global_basis.z.dot(offset.normalized())
  if aim>score:best=id;score=aim
 return best

func mark() -> void:
 var a=home.flight.avionics
 contact=scan();report_time=2.
 if contact<0:report="Point at a contact";return
 a.select(contact)
 report="Helm target   ·   "+str(a.CATALOG[contact].name)
 if a.CATALOG[contact].kind=="fauna":
  if bearing(contact).length()>300.:report="Close to 300 m to scan"
  else:
   a.contact_scanned.emit("veil-ray" if contact==a.Regions.VEIL_RAY else "lantern-calf",a.sector)
   report=a.reply

func ray(end:Vector3) -> Dictionary:
 var query:=PhysicsRayQueryParameters3D.create(global_position,end,home.flight.WALK_LAYER|home.Exterior.HULL_COLLISION)
 return get_world_3d().direct_space_state.intersect_ray(query)

func pulse() -> void:
 var a=home.flight.avionics
 var obstacle:=ray(global_position-global_basis.z*400.)
 var length:=global_position.distance_to(obstacle.position) if not obstacle.is_empty() else 400.
 var id:int=a.hostile_id
 if id>=0 and a.disabled_time<=0 and a.contact_present(id):
  var off:=bearing(id)
  if off.length()<=length and -global_basis.z.dot(off.normalized())>.999:
   length=off.length();a.hit_hostile(9.,position);report=a.reply;report_time=1.
 a.plant.cell=maxf(0.,a.plant.cell-.65)
 flash.scale.z=maxf(.01,length);flash.show();cooldown=.25

# The guest transmits stick samples, never transforms or a collision verdict.
func controls()->Array:
 var sticks=home.walker.sticks
 var move:Vector2=sticks.read("pilot_left","pilot_right","pilot_down","pilot_up",false)
 var aim:Vector2=sticks.read("look_left","look_right","look_down","look_up",true)
 var thrust:=Input.get_action_strength("pilot_thrust")
 var shift:=Input.is_action_pressed("previous_item")
 var yaw:bool=home.flight.guidance.simple!=shift
 var bank:=Input.get_axis("roll_left","roll_right")+(0. if yaw else aim.x)
 var pan:=Input.get_axis("pilot_yaw_left","pilot_yaw_right")+(aim.x if yaw else 0.)
 var pitch:=aim.y+Input.get_axis("pilot_pitch_down","pilot_pitch_up")
 move+=Vector2(Input.get_axis("fly_left","fly_right"),Input.get_axis("fly_down","fly_up"))
 var forward=(-thrust if shift else thrust)+Input.get_axis("throttle_down","throttle_up")
 var brake:=Input.is_action_pressed("pilot_brake") or Input.is_physical_key_pressed(KEY_TAB)
 return [clampf(move.x,-1,1),clampf(move.y,-1,1),clampf(pan,-1,1),clampf(pitch,-1,1),clampf(bank,-1,1),
  clampf(forward,-1,1),int(brake),int(Input.is_action_pressed("walk_run")),int(Input.is_action_pressed("field_use"))]

func steer(dt:float) -> void:
 var axes=orders if crew_remote else controls()
 if axes.size()!=9:return
 var move=Vector2(axes[0],axes[1])
 var forward:float=axes[5]
 var fire:bool=axes[8]>0
 if neutral:
  neutral=not (move.is_zero_approx() and axes[2]==0 and axes[3]==0 and axes[4]==0 and forward==0 and not fire)
  if neutral:return
 rotate_object_local(Vector3.UP,turn.x-axes[2]*dt*1.68)
 rotate_object_local(Vector3.RIGHT,turn.y+axes[3]*dt*1.48)
 rotate_object_local(Vector3.FORWARD,axes[4]*dt*2.05)
 turn=Vector2.ZERO;orthonormalize()
 var brake:bool=axes[6]>0
 var held:bool=axes[7]>0
 if not held or charge>=40.:recovering_boost=false
 var sprint:=held and not recovering_boost and charge>0. and not brake and absf(forward)+move.length()>.05
 charge=clampf(charge+dt*(-40. if sprint else 12.),0.,100.)
 if is_zero_approx(charge):recovering_boost=true
 var desired:=basis*Vector3(move.x*.5,move.y*.5,-forward).limit_length()*(155. if sprint else 86.)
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
 cooldown-=dt;report_time-=dt;next_read-=dt
 if cooldown<.19:flash.hide()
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
  if position.distance_to(goal)<1.:finish();return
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
  next_read=.1;contact=scan()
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
 var actions:=[["kite_power","Thrust"],["kite_brake","Brake"],["walk_run","Boost"],["field_use","Pulse"],["kite_mark","Mark / scan"]]
 if home.flight.mode==home.flight.Mode.FLYING:actions.append(["quick_ship","Hold" if follow else "Follow"])
 actions.append(["field_interact","Recall"])
 home.prompts.actions([["field_interact","Skip recovery"]] if returning else actions)
