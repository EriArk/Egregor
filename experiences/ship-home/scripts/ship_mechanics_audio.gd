# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Listen to ship state only. No gameplay timers, RNG or network events.
var mixer
var home
var rail:Array[AudioStreamPlayer3D]=[]
var relay:AudioStreamPlayer3D
var ribs:AudioStreamPlayer3D
var loose:AudioStreamPlayer3D
var strike:AudioStreamPlayer3D
var last_strike:=-1.
var strike_index:=0
var profile:=""
var synced:=false
var switches:Array[bool]=[]
var pips:Array[int]=[]
var extension:Array[float]=[]
var motion:=[0,0]
var cycle:=0.
var relay_wait:=0.
var relay_closed:=false
var orientation:=Basis.IDENTITY
var velocity:=Vector3.ZERO
var underway:=false
var stress:=0.
var loaded:=false
var flex_wait:=0.
var breach:=Vector3.BACK
var rattle_in:=0.
var broken_shield:=false
var sequence:=0

func setup(parent:Node,scene) -> void:
 mixer=parent;home=scene
 for i in 2:rail.append(parent.spatial.emitter(parent,parent.samples.rail))
 relay=parent.spatial.emitter(parent,parent.samples.relay)
 ribs=parent.spatial.emitter(parent,parent.samples.flex)
 loose=parent.spatial.emitter(parent,parent.samples.loose)
 strike=parent.spatial.emitter(parent,parent.samples.shield)

func play(voice:AudioStreamPlayer3D,at:Vector3,db:float,pitch:float,ambient:bool) -> void:
 if mixer.values["Game volume"]==0 or mixer.values["Ambience" if ambient else "Effects"]==0:return
 voice.bus=&"Ambience" if ambient else (&"Engineering" if mixer.spatial.room.engineering(home) else &"Effects")
 voice.global_position=at
 voice.volume_db=db
 voice.pitch_scale=pitch
 voice.play()

func resync() -> void:
 synced=false;underway=false
 motion.fill(0)

func impact(direction:Vector3,hull_hit:bool) -> void:
 if home.outside or home.paused or mixer.silent:return
 var f=home.flight
 var a=f.avionics
 var lost:bool=synced and a.enabled[1] and a.shield<=0. and not broken_shield
 if lost:
  broken_shield=true
  last_strike=mixer.time
  mixer.cue("collapse",-5.)
 var side:Vector3=(f.attitude.transposed()*direction).normalized()
 if hull_hit and synced:
  if not side.is_zero_approx():breach=side
  if rattle_in<=0.:rattle_in=.57
 # Continuous damage may arrive on every physics tick. The first shield
 # failure is independent of this limit and owns the low hit on that frame.
 if lost or mixer.time-last_strike<.42:return
 last_strike=mixer.time
 var key:="armour" if hull_hit else "shield"
 if not synced or home.viewing_exterior:
  mixer.cue(key,-6.)
  return
 strike.stream=mixer.samples[key]
 var pitch:float=[.98,1.04,.95,1.01][strike_index]
 strike_index=(strike_index+1)%4
 play(strike,mixer.spatial.ears.global_position+side*2.,-5.,pitch,false)
 mixer.drive.relief=.35

func _power(a,dt:float) -> void:
 relay_wait=maxf(0.,relay_wait-dt)
 var changed:=-1
 for i in switches.size():
  if switches[i]!=a.enabled[i]:
   changed=i
   switches[i]=a.enabled[i]
 var routed:bool=pips!=a.pips
 if routed:pips.assign(a.pips)
 # Thermal contactor duty rises with the actual cooling load. At most one
 # click even when an automatic redistribution moves several pips at once.
 cycle+=dt*(.018+.028*mixer.spatial.fan_speed)
 var automatic:bool=changed<0 and not routed
 if automatic and cycle<1.:return
 cycle=0.
 if relay_wait>0.:return
 relay_wait=.21
 var plant=home.studio.machines
 var at:Vector3=plant.switches[changed].global_position if changed>=0 else plant.panels.switchboard.to_global(Vector3(0,1.55,.36))
 var pitch:=1.14 if changed<0 or switches[changed] else .77
 if automatic:
  relay_closed=not relay_closed
  pitch=.91 if relay_closed else 1.06
 elif home.walker.seated:
  at=home.instruments.surfaces[1].global_position
 var d:=at.distance_to(mixer.spatial.ears.global_position)
 if automatic and (d>5.5 or not mixer.spatial.room.engineering(home)):return
 var db:float=(-13. if automatic else (-10. if routed and changed<0 else -5.))-maxf(d-1.,0.)*4.
 play(relay,at,db,pitch,automatic)

func _drawers() -> void:
 var helm=home.instruments
 for i in 2:
  var current:float=helm.extensions[i]
  var dir:=int(signf(current-extension[i]))
  if dir!=0 and dir!=motion[i] and home.walker.seated:
   play(rail[i],helm.surfaces[i].global_position,-9.,1.06 if dir>0 else .87,false)
  motion[i]=dir
  extension[i]=current

func _strain(f,dt:float) -> void:
 var flying:bool=f.mode==f.Mode.FLYING and f.avionics.transit<=0. and f.avionics.charge<=0.
 flex_wait=maxf(0.,flex_wait-dt)
 if flying and underway and dt>0.:
  # Use the actual attitude, so manual controls and autopilot sound alike.
  var turn:Vector3=(orientation.transposed()*f.attitude).get_euler()
  var brake:float=velocity.length()-f.velocity.length()
  var speed:=smoothstep(2.,21.,velocity.length())
  var demand:=maxf(turn.length()*speed/dt,brake/(dt*38.))
  # Ignore instantaneous orientation or speed corrections on a sector change.
  if turn.length()>.35 or absf(brake)>dt*240.+2.:demand=0.
  # Several renders can share a physics sample. Smooth the measured rate
  # before testing thresholds so the intervening zeroes cannot cancel braking.
  stress=lerpf(stress,clampf(demand,0.,1.9),1.-exp(-dt*7.))
  if stress<.23:loaded=false
  if stress>.59 and not loaded and stress>Traits.value(Traits.helm(f),"pilot","load_limit",.59):
   loaded=true
   if flex_wait<=0.:
    flex_wait=2.8
    var side:=signf(turn.z if absf(turn.z)>absf(turn.y) else turn.y)
    var rib:Vector3=mixer.spatial.ears.global_position+Vector3(side*1.8,.85,1.2)
    play(ribs,rib,-9.-.05*f.avionics.hull,.83+.24*stress+.09*side,true)
 else:stress=0.;loaded=false
 underway=flying;velocity=f.velocity;orientation=f.attitude

func _damage(a,dt:float) -> void:
 if a.shield>=12.:broken_shield=false
 if not a.enabled[1]:broken_shield=true
 if a.hull>=100.:
  if loose.playing:loose.stop()
  rattle_in=0.;breach=Vector3.BACK
  return
 var loss:=clampf(1.-a.hull*.01,0.,1.)
 if rattle_in<=0.:rattle_in=.65
 rattle_in-=dt
 if rattle_in>0.:return
 # Keep a damaged fitting audible at its real location after reloading.
 var key:String=a.plant.weakest()
 var panels:Dictionary=home.studio.machines.panels
 if panels.has(key):breach=(panels[key].global_position-mixer.spatial.ears.global_position).normalized()
 sequence=(sequence+1)%5
 var variation:float=[.84,1.17,.96,1.24,.89][sequence]
 rattle_in=lerpf(23.,4.,loss)*variation
 var at:Vector3=mixer.spatial.ears.global_position+breach*2.2
 play(loose,at,lerpf(-15.,-6.,loss),variation-.13*loss,true)

func tick(dt:float) -> void:
 if home.outside or home.viewing_exterior or home.paused:
  resync()
  return
 var a=home.flight.avionics
 if profile!=home.profile:
  profile=home.profile
  last_strike=-1.;strike_index=0;strike.stop()
  cycle=0.;relay_wait=0.;flex_wait=0.;rattle_in=0.;sequence=0
  breach=Vector3.BACK
  resync()
 if not synced:
  switches.assign(a.enabled);pips.assign(a.pips);extension.assign(home.instruments.extensions)
  broken_shield=not a.enabled[1] or a.shield<=0.
  synced=true
 _power(a,dt)
 _drawers()
 _strain(home.flight,dt)
 _damage(a,dt)
