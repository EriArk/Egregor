# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Presentation only. Never advance simulation, change shared RNG, or send audio events over the network.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Score=preload("adaptive_score.gd")
const ROOT:="res://assets/audio/"
const STEMS:=["frost","arc","fire","wind","growth"]
const FORMS:=["flow","link","seal"]
const VOLUMES:={"Game volume":&"Master","Music":&"Music","Ambience":&"Ambience","Effects":&"Effects"}
const AMBIENT_OUTSIDE:=["windscape","birds","marsh","tide","port"]
const BEDS:=["hull","drive","port","birds","marsh","windscape","tide"]
const CUES:=["warn","hit","clear","mark","ping","toggle","latch","lift","pressure","relay","rail","flex","loose","collapse","boost","jump","rise",
 "swish","splash","bite","reel","deck0","deck1","deck2","grass0","grass1","grass2","bloom","charge"]
var home
var score:=Score.new()
var spatial:=preload("ship_spatial.gd").new()
var mechanics:=preload("ship_mechanics_audio.gd").new()
var samples:={}
var voices:Array[AudioStreamPlayer]=[]
var distant:Array[AudioStreamPlayer3D]=[]
var charge:=AudioStreamPlayer.new()
var rise:=AudioStreamPlayer.new()
var beds:={}
var last_play:={}
var previous:={}
var protection:=-1.
var previous_aboard:=true
var time:=0.
var duck:=0.
var danger:=0.
var place:=""
var step:=0.
var stride:=0
# Avoid decoding or scheduling streams in servers/headless simulations.
# The mix test explicitly enables the engine's offline audio renderer.
var enabled:=AudioServer.get_driver_name()!="Dummy" or OS.get_cmdline_args().has("--write-movie")
var silent:=true
var values:={}

func setup(scene) -> void:
 home=scene
 process_mode=PROCESS_MODE_ALWAYS
 add_child(score)
 spatial.setup(self,home)
 for key in BEDS:
  var player:=_voice(&"Ambience")
  player.stream=load(ROOT+"ambience/"+key+".ogg")
  player.stream.loop=true
  player.volume_linear=0.
  beds[key]=player
 for key in CUES+STEMS+FORMS:samples[key]=load(ROOT+"effects/"+key+".ogg")
 mechanics.setup(self,home)
 for i in 10:voices.append(_voice(&"Effects"))
 for i in 4:
  var remote:=AudioStreamPlayer3D.new()
  remote.bus=&"Effects";remote.unit_size=4.;remote.max_distance=28.;remote.max_db=-9.
  add_child(remote);distant.append(remote)
 for player in [charge,rise]:
  player.bus=&"Effects";player.volume_db=-11.;add_child(player)
 charge.stream=samples.charge;rise.stream=samples.rise
 home.flight.avionics.impact_received.connect(_impact)

func _voice(bus:StringName) -> AudioStreamPlayer:
 var voice:=AudioStreamPlayer.new()
 voice.bus=bus;add_child(voice)
 return voice

func configure(settings:Dictionary) -> void:
 values=settings
 set_levels(settings)

static func set_levels(settings:Dictionary) -> void:
 for field:String in VOLUMES:
  var bus:=AudioServer.get_bus_index(VOLUMES[field])
  var gain:float=settings[field]/100.
  AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(.0001,gain)))
  AudioServer.set_bus_mute(bus,gain<=0.)

func suspend(value:bool) -> void:
 # The Start menu only ducks the score. Home, window focus loss and loading
 # must also silence one-shots, menu previews and any half-played crossfade.
 silent=value
 if value:mechanics.resync()
 # Pausing voices alone leaves a short reverb tail under Home.
 AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Engineering"),value)
 for node in get_children():
  if node is AudioStreamPlayer or node is AudioStreamPlayer3D:node.stream_paused=value
 for deck in score.decks:deck.stream_paused=value

func _impact(direction:Vector3,hull:bool) -> void:
 mechanics.impact(direction,hull)
 danger=8.
 if time-last_play.get("hit",-1.)>.42:cue("hit",-4.)

func cue(key:String,db:=-6.,pitch:=1.) -> void:
 if silent or values.get("Effects",0)==0:return
 if time-last_play.get(key,-1.)<.065:return
 last_play[key]=time
 var chosen:=voices[0]
 for v in voices:
  if not v.playing:chosen=v;break
  if v.volume_db<chosen.volume_db:chosen=v
 if chosen.playing and chosen.volume_db>db:return
 # Assign on every reuse. An alert must never inherit the room of a footstep.
 var physical:=key in ["deck0","deck1","deck2","lift","pressure","swish"]
 chosen.bus=&"Engineering" if physical and spatial.room.engineering(home) else &"Effects"
 chosen.stream=samples[key];chosen.volume_db=db;chosen.pitch_scale=pitch;chosen.play()
 if key in ["warn","bite","ping","clear"]:duck=.7

func cast(spell:Spell,local:bool,at:Vector3,impact:bool) -> void:
 if silent or home.paused or values.get("Effects",0)==0:return
 if not local and at.distance_squared_to(home.walker.global_position)>784.:return
 var pair:=Spell.Fields.parts(spell.element)
 var area:=spell.form==Spell.Form.RING
 var pitch:=1.055-.0011*spell.charge
 if not impact:
  _play(FORMS[spell.form],local,at,-7.,1. if area else pitch)
  if area:return
 elif area:_play("bloom",local,at,-6.,pitch)
 elif spell.form==Spell.Form.LINK:
  _play("mark",local,at,-10.,.8)
  return
 else:return
 var gain:=-5. if pair.y<0 else -8.
 _play(STEMS[pair.x],local,at,gain,pitch)
 if pair.y>=0:_play(STEMS[pair.y],local,at,gain,pitch)

func _play(key:String,local:bool,at:Vector3,db:float,pitch:float) -> void:
 if local:cue(key,db,pitch);return
 for player in distant:
  if player.playing:continue
  player.global_position=at;player.stream=samples[key]
  player.volume_db=db-4.;player.pitch_scale=pitch;player.play()
  break

func _edge(key:String,value:bool) -> bool:
 var old:bool=previous.get(key,value)
 previous[key]=value
 return value and not old

func _helm(a,flight,aboard:bool) -> void:
 var flying:bool=aboard and flight.mode==flight.Mode.FLYING
 if _edge("boost",flying and a.boost>0.):cue("boost")
 if _edge("engage",flying and a.cruise):cue("swish", -6.,.72)
 if _edge("rise",flying and a.charge>0.):rise.play()
 if rise.playing and (a.charge<=0. or not flying):rise.stop()
 if _edge("transit",flying and a.transit>0.):cue("jump",-4.)
 if _edge("permission",aboard and a.permit>=0):cue("ping")
 if _edge("depart",aboard and flight.mode==flight.Mode.DEPARTING):cue("lift")
 if _edge("docked",flight.mode==flight.Mode.BERTH) and aboard:cue("latch")
 if _edge("inbound",flying and a.incoming>0. or a.raid.pulling):cue("warn",-3.)
 if _edge("alert",flying and a.pirate_warning):cue("warn",-5.,.82)
 if _edge("pulse",flying and a.pulse_time>0.):cue("arc",-9.,.68)
 if _edge("strafe",flying and a.raid.active(a) and a.raid.aim.is_finite()):cue("warn",-9.,1.3)
 if _edge("volley",flying and a.raid.active(a) and a.raid.volley>0.):cue("arc",-9.,1.23)
 if _edge("flare",flying and a.flare_time>0.):cue("swish")
 var health:float=a.shield+a.hull
 if aboard!=previous_aboard:danger=0.;previous_aboard=aboard
 if flying and (a.raid.pulling or (a.raid.active(a) and a.disabled_time<=0. and a.range_to(a.hostile_id)<600.) or health<protection-.01 or a.incoming>0. or a.missile_time>0. or (a.pulse_time>0. and a.hostile_id>=0 and a.disabled_time<=0. and a.range_to(a.hostile_id)<650.)):danger=8.
 protection=health if flying else -1.
 if aboard and not flying:danger=0.

func flight_program(f) -> String:
 var a=f.avionics
 if f.mode==f.Mode.BERTH:return "cabin"
 if danger>0.:return "alert"
 if a.pirate_warning and not a.cruise and a.transit<=0. and a.charge<=0. and a.disabled_time<=0.:return "tension"
 if a.cruise or a.transit>0. or a.charge>0.:return "cruise"
 if f.mode==f.Mode.LANDING or a.permit>=0 or f.local_air>.35:return "approach"
 return "orbit"

func _walk(dt:float,soft:bool) -> void:
 var w=home.walker
 if _edge("lift",home.riding):cue("lift",-10.)
 # The clamp in pressure.ogg falls 0.45s after the hiss, at mid-travel.
 var airlock:bool=home.riding and home.ride_platform==home.studio.exit_lift
 if _edge("pressure",airlock and home.ride_time>=.24):cue("pressure",-5.)
 if _edge("chair",w.seated):cue("toggle",-11.)
 if _edge("jet",w.motor.gait=="jetpack"):cue("boost",-12.,1.35)
 if _edge("leap",w.motor.gait in ["roll","slide","bullet_jump"]):cue("swish",-9.)
 if _edge("landed",w.motor.landed and w.motor.landing_speed>4.):cue("grass0" if soft else "deck0",-7.,.82)
 if home.riding or not w.can_explore() or not w.is_on_floor() or not w.is_moving or w.motor.gait in ["roll","slide"]:
  step=0.;return
 var speed:float=w.motor.actual_speed
 step+=minf(speed,8.)*dt
 if step<lerpf(.68,1.52,smoothstep(1.5,7.,speed)):return
 step=0.;stride=(stride+1)%3
 cue(("grass" if soft else "deck")+str(stride),-15. if w.motor.crouched else -11.,.95+stride*.044)

func _beds(dt:float,wanted:Dictionary,opening:float) -> void:
 var amount:=.45 if home.paused and home.menu.page!="audio" else 1.
 if values.Ambience==0 or values["Game volume"]==0:amount=0.
 spatial.tick(dt,amount,opening)
 var crossing:bool=home.riding and home.ride_platform==home.studio.exit_lift
 for key in beds:
  var v:AudioStreamPlayer=beds[key]
  var goal:float=wanted.get(key,0.)*amount
  if key in AMBIENT_OUTSIDE:goal*=opening
  if goal<=0. and not v.playing:continue
  var rate:=.65 if crossing else (.41 if key=="drive" else .15)
  var power:=move_toward(v.volume_linear,goal,dt*rate)
  v.volume_linear=power
  if power<=.0001:v.stop()
  elif not v.playing:v.play()

func _physics_process(dt:float) -> void:
 if not enabled or silent or not home.cabin_ready:return
 spatial.room.probe(home,spatial.ears.global_position,dt)

func _process(dt:float) -> void:
 if not home.cabin_ready or not enabled:return
 var inactive:bool=home.suspended_for_focus or home.transit_locked or home.closing or values.is_empty()
 if inactive!=silent:suspend(inactive)
 if silent:return
 dt=minf(dt,.1)
 time+=dt;duck=maxf(0.,duck-dt)
 var f=home.flight
 var a=f.avionics
 var aboard:bool=not home.outside
 var opening:=spatial.room.aperture(home)
 var climate=f.climates.get(home.passage_site()) if not aboard or opening>0. else null
 var soft:bool=climate!=null and not home.fold_space
 if not home.paused:
  danger=maxf(0.,danger-dt)
  if _edge("charge",home.kit.charging and home.kit.windup>.10):charge.play()
  _helm(a,f,aboard)
  var grass:=soft
  if not aboard and soft and climate.key=="orchard":
   var point:Vector3=f.to_local(home.walker.global_position)-f.BERTHS[1]-f.ISLAND_CENTER
   grass=not preload("pier03/ground_sound.gd").hard(point,f.workrooms.has(1))
  _walk(dt,grass)
 var wanted:={}
 if opening<1.:
  wanted.hull=(.13 if home.walker.position.y< -1.7 else .08)*(1.-opening)
 if aboard:
  place=flight_program(f)
  if f.mode!=f.Mode.BERTH:
   var force:=clampf(maxf(absf(f.throttle),f.velocity.length()/100.),0.,1.)
   if f.mode!=f.Mode.FLYING:force=.68
   if a.boost>0. or a.transit>0.:force=1.
   var motor:AudioStreamPlayer=beds.drive
   motor.pitch_scale=move_toward(motor.pitch_scale,.75+.49*force+(.18 if a.cruise else 0.),dt*.65)
   wanted.drive=(.075+.13*force)*(1. if home.walker.seated else .62)*(.72 if a.cruise else 1.)
 if opening>0. and soft:
  var daylight:=preload("island_biome.gd").Rhythm.light_at(climate.hour(a.orbit_time))
  var wet:float=climate.weather.rain
  var grove:bool=climate.id in ["orchard","autumn","reed"]
  if not aboard:place="grove" if grove else "wild"
  wanted.windscape=(.075 if grove else .15)+.076*climate.weather.wind.length()+.055*wet
  if grove:wanted.birds=.14*daylight*(1.-.89*wet)
  if climate.id in ["fen","reed"]:wanted.marsh=.11+.055*(1.-daylight)+.041*wet
  var here:int=home.visit_berth()
  if f.fishing_spots.has(here):
   var dist:float=home.walker.global_position.distance_to(f.to_global(f.fishing_spots[here]))
   wanted.tide=.24*(1.-smoothstep(4.,25.,dist))
   if climate.key=="orchard":
    # Carry the surf along the seafront, beyond the pier itself.
    var local:Vector3=f.to_local(home.walker.global_position)-f.BERTHS[1]-f.ISLAND_CENTER
    var level:=smoothstep(49.,71.,local.z)
    wanted.tide=maxf(wanted.tide,.174*level)
    wanted.birds*=1.-.46*level
 elif opening>0.:
  if not aboard:place="wild" if home.fold_space else "port"
  wanted.port=.14
 if not aboard:
  if home.fishing.phase not in [home.fishing.Phase.AWAY,home.fishing.Phase.AQUARIUM]:wanted.tide=.24
  if home.echoes.started or home.echoes.hurt_flash>0.:danger=7.
  if danger>0.:place="rift"
 _beds(dt,wanted,opening)
 mechanics.tick(dt)
 var quiet:bool=(home.paused and home.menu.page!="audio") or duck>0. or a.receiver.playing or home.fishing.phase in [home.fishing.Phase.BITE,home.fishing.Phase.FIGHT]
 score.tick(place,dt,quiet,values.Music==0 or values["Game volume"]==0)
