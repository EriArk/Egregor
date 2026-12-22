# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fixed sends keep filtering local to the source. Music, radio and UI stay dry.
const Art=preload("interior.gd")
const BUSES:=[&"Tank",&"Carriage",&"Drum",&"PortPump",&"StarboardPump",&"Supply",&"ReturnAir",&"Hull"]
const CLEAR:=18000.
const SHAFT:=.34
const WALL:=.77
const FLOOR:=1.
var sources:Array[AudioStreamPlayer3D]=[]
var owners:Array[Node3D]=[]
var bus_ids:=PackedInt32Array()
var filters:Array[AudioEffectLowPassFilter]=[]
var blocked:=PackedFloat32Array()
var damping:=PackedFloat32Array()
var query:=PhysicsRayQueryParameters3D.new()
var next_source:=0
var delay:=0.

func setup(studio,fixtures:Array[AudioStreamPlayer3D]) -> void:
 sources=fixtures
 var plant=studio.machines
 owners=[studio.aquarium,studio.printer,studio.refinery,plant.panels["port-drive"],plant.panels["starboard-drive"],plant.supply,plant.return_air]
 query.collision_mask=1|2 # Interior shell and solid furnishings, not the walker or exterior terrain.
 for name in BUSES:
  var id:=AudioServer.get_bus_index(name)
  bus_ids.append(id)
  var effect:AudioEffectLowPassFilter=AudioServer.get_bus_effect(id,0)
  filters.append(effect)
  effect.cutoff_hz=CLEAR
  AudioServer.set_bus_effect_enabled(id,0,false)
 blocked.resize(sources.size())
 damping.resize(BUSES.size())
 for i in sources.size():sources[i].bus=BUSES[i]

# The dock lift is the only route through the pressure hull. Follow its height
# in either direction, including while the transition is paused.
static func aperture(home) -> float:
 if home.riding and home.ride_platform==home.studio.exit_lift:
  var y:float=home.studio.exit_lift.position.y
  return smoothstep(.14,.86,inverse_lerp(Art.LOWER_Y,home.flight.GROUND_Y,y))
 return 1. if home.outside or home.viewing_exterior else 0.

static func engineering(home) -> bool:
 return not home.outside and not home.viewing_exterior and home.walker.position.y<Art.LOWER_Y*.5

func obstruction(home,listener:Vector3,i:int) -> float:
 var point:=sources[i].global_position
 if (listener.y<0.)!=(point.y<0.):
  # A raised platform plugs the floor. When it descends, only the shaft
  # carries a direct path. The steel floor still transmits a little bass.
  var crossing:=listener.lerp(point,-listener.y/(point.y-listener.y))
  if Vector2(crossing.x,crossing.z).distance_to(Art.LIFT)>Art.SHAFT_RADIUS:return FLOOR
  return lerpf(FLOOR,SHAFT,smoothstep(.05,.9,-home.studio.lift.position.y))
 if listener.distance_squared_to(point)<.09:return 0.
 query.from=listener
 query.to=point
 var hit:=sources[i].get_world_3d().direct_space_state.intersect_ray(query)
 if hit.is_empty() or owners[i].is_ancestor_of(hit.collider):return 0.
 return WALL

func probe(home,listener:Vector3,dt:float) -> void:
 # One active source per physics tick at most. No queries in exterior scenes.
 if home.outside or home.viewing_exterior or home.paused:return
 delay-=dt
 if delay>0.:return
 delay=.02
 for j in sources.size():
  var i:=next_source
  next_source=(i+1)%sources.size()
  if not sources[i].playing:continue
  blocked[i]=obstruction(home,listener,i)
  break

func _apply(i:int,value:float,dt:float) -> void:
 var prior:=damping[i]
 if is_equal_approx(prior,value):return
 var amount:=move_toward(prior,value,dt*5.)
 damping[i]=amount
 # Log sweep avoids a conspicuous step near the low end of the range.
 filters[i].cutoff_hz=CLEAR*pow(.022,amount)
 if (prior==0.)!=(amount==0.):AudioServer.set_bus_effect_enabled(bus_ids[i],0,amount>0.)

func mix(dt:float,hull:float) -> void:
 for i in sources.size():
  if not sources[i].playing:blocked[i]=0.
  _apply(i,blocked[i],dt)
 _apply(sources.size(),hull,dt)
