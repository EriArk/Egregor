# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private, walkable continuations of real landings. The field retains the
## pilot, camera rig, clock and return address, including on a remote shore.
const L=preload("ledger.gd")
const Net=L.Net
const Lock=preload("transmission.gd")
const Beacon=preload("beacon.gd")
const Gauge=preload("gauge.gd")
const Score=preload("../copper_music/site.gd")
const Story=preload("story.gd")
const OFFSET:=Vector3(0.,560.,0.)
const WAKE:=Vector3(0.,.08,5.8)
const POINTS:=["door","clue","station","vista"]
const LIFT:="water_lift"
var network:Net
var room
var role:=""
var access:=Vector3.ZERO
var winch:=Lock.new()
var audio:Score
var route:Dictionary={}
var _address:=""
var _return:={}
var _hidden:Array[Node3D]=[]
var _tide:=0.
var _light:={}
var _mistakes:=0
var _destination:=-1

static func t(s:String)->String:return L.t(s)
func ledger(v)->L:return v.ship.store.frontier.water
func status(v)->L.Course:return ledger(v).run_for(network.region)
func inside()->bool:return is_instance_valid(room) and not room.is_queued_for_deletion()
func caption()->String:return t(L.LOCATIONS[role])
func score_zone(home)->String:
 return "copper_flow" if inside() and home.store.frontier.water.run_for(network.region).complete() else "copper"

func attach(v)->void:
 var book=v.ship.store.frontier
 network=book.water.for_site(book,v.id,v.ship.flight.expedition.plan)
 if not network:return
 role=network.role(v.id)
 access=Beacon.location(role)
 Beacon.shape(v.shore,role)
 _address=v.entry.key
 var follow:bool=ledger(v).follow==network.region and ledger(v).pointed==v.id
 var tracked:bool=book.water.goal(network.region,L.clock(v.ship))==v.id and v.ship.store.tracked_job==L.key(network.region)
 if follow or tracked:v.guide=LIFT

func ready(v)->bool:
 return network!=null and not inside() and v.active and v.visiting and _address==v.entry.key and not v.shore.away and not v.shop and not v.room and not v.garden.room and not v.under.room and not v.waterfront.on_deck() and not v.waterfront.busy() and not (v.shore.relic and v.shore.relic.riding)

func on_lift(v,at:Vector3)->bool:
 return ready(v) and at.distance_squared_to(access)<3.24

func release(v)->void:
 drop(v)
 network=null;role="";_address=""

func create(which:String):
 if which not in Net.ROLES:return null
 var resource:="res://scripts/copper_"+which+"/scene.gd"
 if not ResourceLoader.exists(resource):return null
 return load(resource).new()

func pose(v)->Dictionary:
 var run:=status(v)
 var s:=run.pose(network,role,L.clock(v.ship))
 s.effort=.32 if s.fixed or s.relief else .06
 s.progress=_tide
 winch.animate(s)
 return s

func enter(v)->void:
 if not ready(v) or v.nearby()!=LIFT:return
 var spec:=network.spec(v.entry,v.id,v.Shore.FLOOR)
 if spec.is_empty():return
 var source=create(role)
 if not source:
  v.notify(v.Log.t("Check the current assignment"));return
 v.close_menu();v.abort_contacts()
 room=source
 var s=v.shore
 var w=v.ship.walker
 _return={"at":v.local(),"yaw":w.yaw,"pitch":w.pitch,"arm":w.arm.position,"far":w.camera.far}
 _light={"fill":s.env.ambient_light_energy,"color":s.env.ambient_light_color,
  "power":s.sun.light_energy,"sun":s.sun.light_color,"basis":s.sun.basis,"mist":s.env.fog_enabled}
 for item in s.get_children():
  if item is Node3D and item.visible and item!=s.lens and item!=s.sun:
   _hidden.append(item);item.hide()
 s.env.fog_enabled=false
 s.env.ambient_light_energy=.75
 s.env.ambient_light_color=Color("bcd8e9")
 s.sun.rotation_degrees=Vector3(-43.,-34.,-9.)
 s.sun.light_color=Color("ffe1be");s.sun.light_energy=1.12
 s.add_child(room)
 room.position=OFFSET
 var run:=status(v)
 spec.fixed=run.complete()
 spec.relief=run.remaining(L.clock(v.ship))>0
 room.build(spec)
 route=room.points().duplicate()
 for key:String in POINTS:
  if not route.get(key) is Vector3 or not route[key].is_finite():
   drop(v);v.notify(v.Log.t("Check the current assignment"));return
 audio=Score.new()
 room.add_child(audio);audio.build(v.ship,spec,route)
 v.Shore.layer(room)
 w.camera.far=282.;w.arm.position.x=.44
 v.Exchange.place(v,OFFSET+WAKE,0.)
 v.guide=Story.next(v,self)
 _mistakes=0;_tide=0.
 sample(v,0.)
 v.ship.sound.cue("lift",-9.,.92)

func drop(v)->void:
 if not room:return
 winch.clear();_destination=-1;_mistakes=0
 v.Shops.release_portrait(v)
 if audio:audio.drop();audio=null
 var s=v.shore
 if room.has_method("drop"):room.drop()
 room.hide();room.queue_free();room=null
 for n:Node3D in _hidden:
  if is_instance_valid(n) and not n.is_queued_for_deletion():n.show()
 _hidden.clear()
 var w=v.ship.walker
 w.camera.far=_return.far;w.arm.position=_return.arm
 s.env.fog_enabled=_light.mist;s.env.ambient_light_color=_light.color
 s.env.ambient_light_energy=_light.fill
 s.sun.basis=_light.basis;s.sun.light_color=_light.sun;s.sun.light_energy=_light.power
 s.light_time=-1.
 route.clear();_return.clear();_light.clear()
 v.guide="";v.lift_time=0.

func leave(v)->void:
 if not inside() or nearby(v)!="water_door":return
 var at:Vector3=_return.at
 var yaw:float=_return.yaw
 var pitch:float=_return.pitch
 v.close_menu()
 drop(v)
 v.Exchange.place(v,at,yaw)
 v.ship.walker.pitch=pitch
 v.guide="ship"
 if ledger(v).follow==network.region:v.notify(ledger(v).direction(v.ship,network.region))
 v.ship.sound.cue("lift",-9.,1.04)

func nearby(v)->String:
 if not inside():return ""
 var feet:Vector3=v.local()-OFFSET
 for key:String in POINTS:
  if feet.distance_squared_to(route[key])<3.61:return "water_"+key
 return ""

func goal(v)->String:
 if not inside():return LIFT
 if v.guide.trim_prefix("water_") in POINTS:return v.guide
 return Story.next(v,self)

func location(key:String)->Vector3:
 return OFFSET+route.get(key.trim_prefix("water_"),WAKE) if inside() else access

func label(key:String)->String:
 match key:
  "water_lift":return caption()
  "water_door":return t("Lift to the surface")
  "water_clue":return t("Read the dispatch board") if role=="port" else t(L.READINGS[role])
  "water_vista":return t(Story.SIGHTS[role])
  "water_station":return t(Story.STATIONS[role])
 return ""

func focus(v,key:String)->void:
 var lens:Camera3D=v.shore.lens
 if v.portrait_far<=0.:
  v.shot=lens.transform;v.angle=lens.fov;v.portrait_far=lens.far
 lens.global_transform=room.global_transform*room.lens(key)
 lens.fov=50.;lens.far=282.
 lens.reset_physics_interpolation();lens.make_current()

func sample(v,dt:float)->void:
 var camera:Camera3D=v.shore.lens if v.portrait_far>0. else v.ship.walker.camera
 var state:=pose(v)
 var eye:Vector3=room.to_local(camera.global_position)
 room.tick(dt,eye,state)
 audio.set_state(state.fixed,state.relief)
 var water:float=state.growth if role=="garden" else state.water
 audio.tick(dt,true,state.progress,water,state.effort,v.conversation.active())

func tick(v,dt:float)->void:
 if not inside():return
 if not room.contains(v.local()-OFFSET):
  v.reset_position();v.notify(v.Log.t("Back on the landing pad"));return
 if v.contact!="" and v.contact!=nearby(v):v.close_menu()
 _tide=fposmod(_tide+dt*.083,1.)
 winch.update(dt)
 if _destination>=0 and winch.state==Lock.READY:
  var arc:=posmod(_destination-winch.notch,8)
  if arc==0:_destination=-1
  else:winch.rotate(1 if arc<=4 else -1)
 if winch.state==Lock.LATCHED:
  Story.commit(v,self,"water_restore")
 sample(v,dt)

func shut()->void:
 _destination=-1
 if winch.state!=Lock.IDLE:winch.cancel()

func solved(net:Net)->bool:
 return inside() and net==network and role=="drive" and winch.solved(net.target)

func operate(v,action:String)->void:
 if not inside() or role!="drive" or v.contact!="water_station" or nearby(v)!=v.contact:return
 var run:=status(v)
 if not run.understood() or run.complete():return
 match action:
  "water_brake":
   if not winch.begin(int(pose(v).angle),network.target):return
   Story.controls(v,self)
  "water_less","water_more":
   if not winch.rotate(-1 if action=="water_less" else 1):return
   _destination=-1
  "water_match":
   if winch.state!=Lock.READY or _mistakes<2:return
   _destination=network.target
  "water_release":
   if winch.state!=Lock.READY or _destination>=0:return
   if not winch.release():
    _mistakes+=1
    if _mistakes==2:Story.controls(v,self)
    v.ship.sound.cue("warn",-14.,.91)
    return
  _:return
 audio.touch("station")

func button(v,at:Vector2)->int:
 if winch.state==Lock.READY and role=="drive" and v.contact=="water_station" and inside():
  return Gauge.button(at)
 return -1

func point(v,hit:int)->void:
 if hit>Gauge.HIT or hit<=Gauge.HIT-8 or v.ship.paused or v.contact!="water_station":return
 if not inside() or winch.state!=Lock.READY or role!="drive" or nearby(v)!=v.contact:return
 var run:=status(v)
 if not run.understood() or run.complete():return
 # Selecting a notch only turns the wheel. The separate brake remains
 # the sole confirmation, including when a pointer lifts on the answer.
 _destination=Gauge.HIT-hit
 audio.touch("station")

func arrow(v,event:InputEvent)->bool:
 if winch.state in [Lock.IDLE,Lock.CANCELLING]:return false
 if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
  operate(v,"water_more" if event.is_action_pressed("ui_right") else "water_less")
  return true
 return false

func options(v)->void:Story.options(v,self)
func use(v,key:String)->void:
 if key==LIFT:enter(v);return
 if not inside() or nearby(v)!=key:return
 if key=="water_door":leave(v);return
 if winch.state!=Lock.IDLE:return
 Story.open(v,self,key)

func paint(panel)->void:
 if inside() and winch.state not in [Lock.CANCELLING,Lock.IDLE]:Gauge.draw(panel,winch,network,_destination)

