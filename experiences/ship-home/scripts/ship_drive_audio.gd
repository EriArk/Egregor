# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## The flight model owns all timings. In particular, a sector load can hold
## the middle of a shift for longer than the normal four-second passage.
const BEDS:=["drive","thrust","field"]
var spool:=0.
var relief:=0.

static func in_passage(f) -> bool:
 return f.avionics.transit>0. or f.expedition.moving()

func events(mix,f,aboard:bool) -> void:
 var a=f.avionics
 var flying:bool=aboard and f.mode==f.Mode.FLYING
 var landing:bool=aboard and f.mode==f.Mode.LANDING
 var passage:bool=flying and in_passage(f)
 var was_landing:bool=mix.previous.get("approach",false)
 var was_boosting:bool=mix.previous.get("boost",false)
 var was_charging:bool=mix.previous.get("rise",false)
 var was_in_passage:bool=mix.previous.get("transit",false)
 if mix._edge("depart",aboard and f.mode==f.Mode.DEPARTING):mix.cue("launch",-7.)
 if mix._edge("boost",flying and a.boost>0.):mix.cue("boost",-5.)
 if mix._edge("engage",flying and a.cruise):mix.cue("cruise",-7.)
 mix._edge("rise",flying and a.charge>0.)
 if mix._edge("transit",passage):mix.cue("jump",-4.)
 if flying and not passage:
  if was_in_passage:mix.cue("arrive",-6.)
  elif was_charging and a.charge<=0.:mix.cue("bleed",-8.,.85)
  elif was_boosting and a.boost<=0. and not a.cruise and a.charge<=0.:mix.cue("bleed",-10.)
 if mix._edge("approach",landing):mix.cue("approach",-9.)
 if mix._edge("supports",landing and f.landing.stage==f.landing.CAPTURE):mix.cue("touch",-6.)
 # A cancelled approach, a profile restore or a recovery tow is not a mooring.
 if was_landing and aboard and f.mode==f.Mode.BERTH:mix.cue("moor",-7.)

func _effort(f) -> float:
 var a=f.avionics
 if f.mode==f.Mode.DEPARTING:
  return .38+.54*sin(PI*f.transition)
 if f.mode==f.Mode.LANDING:
  if f.landing.stage==f.landing.CAPTURE:return 0.
  return .22+.55*smoothstep(0.,14.,f.velocity.length())
 if a.boost>0.:return 1.
 # A pilot can coast, translate sideways or turn with the throttle closed.
 # Speed on its own must never keep a disabled engine running.
 var local:Vector3=f.attitude.transposed()*f.velocity
 var lateral:=.55*smoothstep(0.,8.,Vector2(local.x,local.y).length())
 var turn:=.36*smoothstep(.08,1.2,f.turn_rate.length())
 return clampf(maxf(absf(f.throttle),maxf(lateral,turn)),0.,1.)

func mix_beds(mix,dt:float,wanted:Dictionary) -> void:
 var home=mix.home
 var f=home.flight
 var a=f.avionics
 var underway:bool=not home.outside and f.mode!=f.Mode.BERTH
 var passage:bool=underway and in_passage(f)
 var output:float=a.drive_output() if underway and not passage else 0.
 var command:=_effort(f)*output if output>0. else 0.
 if not home.paused:
  # Fast attack and a heavier rotor rundown. Use the live breaker, drive
  # integrity and reactor supply, just like manual and automatic flight.
  spool=lerpf(spool,command,1.-exp(-dt*(5.8 if command>spool else 2.4)))
  relief=maxf(0.,relief-dt)
 if not underway:return
 var radio=f.landing.radio
 var speaking:bool=a.receiver.playing or home.companion.voice.busy() or (radio and radio.player.playing)
 var gain:float=1. if home.walker.seated else .62
 if speaking or mix.duck>0.:gain*=Traits.value(Traits.current(home),"management","voice_overlap",.64)
 elif relief>0.:gain*=.71
 if passage or a.cruise:
  wanted.field=gain*(.218 if passage else .114+.045*spool)
  mix.beds.field.pitch_scale=move_toward(mix.beds.field.pitch_scale,1.12 if passage else .89+.11*spool,dt*.62)
 if a.cruise or a.charge>0.:gain*=.62
 var power:=gain*output
 wanted.drive=power*lerpf(.119,.061,spool)
 wanted.thrust=power*(.283 if a.boost>0. else .224)*smoothstep(.015,.97,spool)
 mix.beds.drive.pitch_scale=.91+.23*spool
 var rotor:AudioStreamPlayer=mix.beds.thrust
 var pitch:=.84+.29*spool+(.047 if a.boost>0. else 0.)
 rotor.pitch_scale=move_toward(rotor.pitch_scale,pitch,dt*1.5) if rotor.playing else pitch
