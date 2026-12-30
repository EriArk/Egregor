# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## All emitters belong to the local mixer. Traffic hulls may be removed at any time.
const ROOT:="res://assets/audio/ambience/"
const SLOTS:=3
const RANGE:=175.
const SCAN:=.12
var room:=preload("ship_acoustics.gd").new()
var ears:=AudioListener3D.new()
var filter:AudioStreamPlayer3D
var carriage:AudioStreamPlayer3D
var drum:AudioStreamPlayer3D
var motors:Array[AudioStreamPlayer3D]=[]
var flybys:Array[AudioStreamPlayer3D]=[]
var nearby:Array[Node3D]=[]
var distances:=PackedFloat32Array()
var closing_speeds:=PackedFloat32Array()
var sector:=-1
var next_scan:=0.
var home
var last_x:=0.
var fan_speed:=0.
var full_draw:=0.

func emitter(parent:Node,clip:AudioStream) -> AudioStreamPlayer3D:
 var voice:=AudioStreamPlayer3D.new()
 voice.bus=&"Ambience"
 # Apply one distance curve per type below. Godot handles the stereo image.
 voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
 voice.panning_strength=1.65
 voice.volume_db=-80.
 voice.stream=clip
 parent.add_child(voice)
 return voice

func loop_clip(key:String) -> AudioStreamOggVorbis:
 var clip:AudioStreamOggVorbis=load(ROOT+key+".ogg")
 clip.loop=true
 return clip

func setup(parent:Node,scene) -> void:
 home=scene
 for mw in scene.flight.avionics.MODULE_MW:full_draw+=mw
 parent.add_child(ears)
 filter=emitter(parent,loop_clip("filter"))
 carriage=emitter(parent,loop_clip("servo"))
 drum=emitter(parent,loop_clip("drum"))
 var pump:AudioStreamWAV=scene.studio.machines.circulating_pump()
 for i in 2:motors.append(emitter(parent,pump))
 var propulsion:=loop_clip("pass")
 for i in SLOTS:flybys.append(emitter(parent,propulsion))
 for voice in flybys:voice.bus=&"Hull"
 var air:=loop_clip("vent")
 room.setup(scene.studio,[filter,carriage,drum,motors[0],motors[1],emitter(parent,air),emitter(parent,air)])
 distances.resize(SLOTS)
 closing_speeds.resize(SLOTS)
 nearby.resize(SLOTS)

func _listen() -> void:
 var camera:Camera3D=home.get_viewport().get_camera_3d()
 if not camera:return
 var pose:=camera.get_camera_transform()
 # Third-person camera collision or zoom must not put the listener behind a wall.
 if camera==home.walker.camera:pose.origin=home.walker.pivot.global_position
 ears.global_transform=pose
 if not ears.is_current():ears.make_current()

func _fade(v:AudioStreamPlayer3D,dt:float,gain:float,pitch:float) -> void:
 if gain<.001 and not v.playing:return
 var volume:=move_toward(db_to_linear(v.volume_db),gain,dt*1.5)
 if volume<.001:
  v.stop();v.volume_db=-80.
  return
 v.pitch_scale=move_toward(v.pitch_scale,pitch,dt*2.7) if v.playing else pitch
 v.volume_db=linear_to_db(volume)
 if not v.playing:v.play()

func _fixture(index:int,dt:float,source:Vector3,gain:float,pitch:float) -> void:
 var v:=room.sources[index]
 var d:=source.distance_to(ears.global_position)
 var volume:=gain*(1.-smoothstep(1.,5.7,d))/(1.+.21*d*d)
 v.global_position=source
 _fade(v,dt,volume*db_to_linear(-13.*room.damping[index]),pitch)

func _cabin(dt:float,level:float,paused:bool) -> void:
 var studio=home.studio
 var plant=studio.machines
 var upper:float=level*(.18 if home.walker.seated else 1.)
 var travel:float=studio.toolhead.position.x
 var speed:=clampf(absf(travel-last_x)/dt,0.,1.) if dt>0. and not paused else 0.
 last_x=travel
 var working:bool=(plant.printing or studio.scan>0.) and not paused
 var refining:bool=plant.running_jobs[1]>0 and not paused
 _fixture(0,dt,studio.aquarium.to_global(Vector3(0,1.8,.04)),.36*upper,1.)
 _fixture(1,dt,studio.toolhead.to_global(Vector3(0,1.42,0)),upper*(.25+.4*speed) if working else 0.,.79+speed*.69)
 _fixture(2,dt,studio.refinery.to_global(Vector3(0,.72,0)),.42*upper if refining else 0.,.95)
 var demand:=clampf(plant.rpm/273.,0.,1.)
 var book:=Traits.current(home) if plant.spooling>=1. and plant.rpm>0. else null
 for i in motors.size():
  var gain:=level*(.064+.085*demand) if plant.rpm>0. else 0.
  var tone:=demand
  if book and Traits.slower_rotor(book,plant.drive_speed[i],plant.rpm,home.flight.avionics.plant.FIELD_LIMIT):
   tone=clampf(plant.drive_speed[i]/273.,0.,1.)
  _fixture(3+i,dt,plant.rotors[i].global_position,gain,.88+.69*tone+i*.011)

 # Cooling reacts slowly to reactor, drive and workshop load. Air circulation
 # continues at low speed with the propulsion system switched off.
 var a=home.flight.avionics
 var draw:=float(a.reactor_draw())/full_draw
 var load:=.32*draw+.48*demand+(.1 if plant.printing else 0.)+(.1 if plant.running_jobs[1]>0 else 0.)
 if not paused:fan_speed=move_toward(fan_speed,load,dt*(.24 if load>fan_speed else .12))
 var flow:=level*(.074+.29*fan_speed*fan_speed)
 _fixture(5,dt,plant.supply.global_position,flow,.82+.36*fan_speed)
 _fixture(6,dt,plant.return_air.global_position,flow*1.14,.94+.38*fan_speed)

func _consider(body:Node3D,selected:Array[Node3D],cost:Array[float]) -> void:
 if not body.is_visible_in_tree():return
 var d:=body.global_position.distance_squared_to(ears.global_position)
 if d>=RANGE*RANGE:return
 # Retain the same voice for near-ties, even when the order of packets changes.
 if body in nearby:d*=.81
 for i in SLOTS:
  if i<cost.size() and d>=cost[i]:continue
  selected.insert(i,body);cost.insert(i,d)
  if cost.size()>SLOTS:cost.pop_back();selected.pop_back()
  break

func _choose(f) -> void:
 var selected:Array[Node3D]=[]
 var cost:Array[float]=[]
 var nav=f.avionics
 if nav.feeder.audible():_consider(nav.feeder.craft,selected,cost)
 for id:int in nav.traffic_plumes:
  if nav.traffic_plumes[id].power>0.:_consider(nav.bodies[id],selected,cost)
 var traffic=f.traffic
 var now:=Time.get_ticks_msec()
 for id:String in traffic.models:
  if not traffic.tracks.has(id):continue
  var track:Dictionary=traffic.tracks[id]
  if not track.get("underway",true) or track.duration<=0 or Vector3(track.from).is_equal_approx(track.end):continue
  # A silent disconnected pilot should not keep revving on the last packet.
  var age:int=now-traffic.live_ids.get(id,traffic.received)
  if id not in traffic.LOCAL_RUNS and age>track.duration*1000.+750.:continue
  _consider(traffic.models[id],selected,cost)
 for i in SLOTS:
  if not is_instance_valid(nearby[i]) or nearby[i] not in selected:nearby[i]=null
 for body in selected:
  if body in nearby:continue
  # Let departing voices fade in place. Other slots may already be free.
  for i in SLOTS:
   if nearby[i]!=null or flybys[i].playing:continue
   nearby[i]=body;distances[i]=-1.;closing_speeds[i]=0.
   break

func _passes(f,dt:float,level:float,paused:bool) -> void:
 var reset:bool=sector!=f.avionics.sector or f.avionics.transit>0 or level==0.
 sector=f.avionics.sector
 if reset:
  nearby.fill(null);next_scan=0.
 elif not paused:
  next_scan-=dt
  if next_scan<=0.:_choose(f);next_scan=SCAN
 var ears_at:=ears.global_position
 for i in SLOTS:
  var voice:=flybys[i]
  if not is_instance_valid(nearby[i]) or not nearby[i].is_visible_in_tree():
   _fade(voice,dt,0.,1.)
   continue
  var pos:=nearby[i].global_position
  var d:=pos.distance_to(ears_at)
  # Measure relative range, not world velocity: the entire scene rotates and
  # translates under the cockpit. Do not turn a network correction into a chirp.
  var delta:=distances[i]-d
  if distances[i]<0. or dt<=0. or paused or absf(delta)>dt*310.+.65:
   closing_speeds[i]=0.
  else:
   # A pose may be unchanged for several render frames between physics ticks.
   closing_speeds[i]=lerpf(closing_speeds[i],delta/dt,1.-exp(-dt*10.))
  var rate:=clampf(closing_speeds[i],-145.,145.)
  distances[i]=d
  voice.global_position=pos
  var proximity:=(1.-smoothstep(50.,RANGE,d))/(1.+d/39.)
  var gain:=level*proximity*(.56+.25*absf(rate)/145.)
  _fade(voice,dt,gain,1.+rate*.00165)

func tick(dt:float,level:float,opening:float) -> void:
 _listen()
 var hull:=.17 if home.walker.seated else (.84 if room.engineering(home) else .61)
 room.mix(dt,hull*(1.-opening))
 _cabin(dt,level*(1.-opening),home.paused)
 var exterior:=1. if home.walker.seated else lerpf(.37,1.,opening)
 _passes(home.flight,dt,exterior*level,home.paused)
