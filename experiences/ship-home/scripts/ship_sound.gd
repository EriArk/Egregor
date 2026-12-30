# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Presentation only. Never advance simulation, change shared RNG, or send audio events over the network.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Score=preload("adaptive_score.gd")
const Programme=preload("score_places.gd")
const FrontierAudio=preload("frontier_sound.gd")
const Drive=preload("ship_drive_audio.gd")
const ROOT:="res://assets/audio/"
const STEMS:=["frost","arc","fire","wind","growth"]
const FORMS:=["flow","link","seal"]
const VOLUMES:={"Game volume":&"Master","Music":&"Music","Ambience":&"Ambience","Effects":&"Effects"}
const AMBIENT_OUTSIDE:=["windscape","birds","marsh","tide","port"]
const BEDS:=["hull","port","birds","marsh","windscape","tide"]+Drive.BEDS+FrontierAudio.BEDS
const CUES:=["warn","hit","clear","mark","ping","toggle","latch","lift","pressure","relay","rail","flex","loose","collapse","boost","jump","rise",
 "launch","cruise","bleed","arrive","approach","touch","moor","jet","scanner","incoming","cannon","beam","seeker","shield","armour",
 "pickup","spinner","mast","freight",
 "swish","splash","bite","reel","deck0","deck1","deck2","grass0","grass1","grass2","bloom","charge"]
const PIER:=["pier_waybill","pier_lock","pier_rollers","pier_retract"]
const PRIORITY:=["incoming","warn","collapse","bite"]
const VARIATION:=[1.,.974,1.031,.987,1.014]
var home
var drive:=Drive.new()
var score:=Score.new()
var quay:=preload("quay_music/ensemble.gd").new()
const Footing=preload("tidelands/footing.gd")
var boots:=preload("soles/boots.gd").new()
var _floor_room:=-1
var _floor_walker:=0
var _right:=false
var spatial:=preload("ship_spatial.gd").new()
var mechanics:=preload("ship_mechanics_audio.gd").new()
var samples:={}
var voices:Array[AudioStreamPlayer]=[]
var started:={}
var priority_streams:={}
var distant:Array[AudioStreamPlayer3D]=[]
var charge:=AudioStreamPlayer.new()
var rise:=AudioStreamPlayer.new()
var scanner:=AudioStreamPlayer.new()
var beds:={}
var last_play:={}
var previous:={}
var variation:={}
var profile:=""
var protection:=-1.
var previous_aboard:=true
var time:=0.
var duck:=0.
var danger:=0.
var place:=""
var step:=0.
var stride:=0
# Avoid decoding or scheduling streams in servers/headless simulations.
var soundings:=preload("frontier_soundings.gd").new()
var lumi_chime:=preload("lumi_chime.gd").new()
# The mix test explicitly enables the engine's offline audio renderer.
var enabled:=AudioServer.get_driver_name()!="Dummy" or OS.get_cmdline_args().has("--write-movie")
var silent:=true
var values:={}

func setup(scene) -> void:
 home=scene
 process_mode=PROCESS_MODE_ALWAYS
 add_child(score)
 if "day" in home and home.day:
  home.day.trial.accepted.connect(score.took_off)
 add_child(soundings)
 add_child(lumi_chime)
 spatial.setup(self,home)
 boots.bind(self,home)
 for key in BEDS:
  var player:=_voice(&"Ambience")
  player.stream=load(ROOT+"ambience/"+key+".ogg")
  player.stream.loop=true
  player.volume_linear=0.
  beds[key]=player
 for key in CUES+STEMS+FORMS:samples[key]=load(ROOT+"effects/"+key+".ogg")
 for key in PIER:samples[key]=load("res://assets/pier_audio/"+key+".ogg")
 for key in PRIORITY:priority_streams[samples[key]]=true
 mechanics.setup(self,home)
 for i in 10:voices.append(_voice(&"Effects"))
 for i in 4:
  var remote:=AudioStreamPlayer3D.new()
  remote.bus=&"Effects";remote.unit_size=4.;remote.max_distance=28.;remote.max_db=-9.
  add_child(remote);distant.append(remote)
 for player in [charge,rise,scanner]:
  player.bus=&"Effects";player.volume_db=-11.;add_child(player)
 charge.stream=samples.charge
 rise.stream=samples.rise;scanner.stream=samples.scanner
 rise.volume_linear=0.;scanner.volume_linear=0.
 home.flight.avionics.impact_received.connect(_impact)

func _voice(bus:StringName) -> AudioStreamPlayer:
 var voice:=AudioStreamPlayer.new()
 voice.bus=bus;add_child(voice)
 return voice

func configure(settings:Dictionary) -> void:
 values=settings
 set_levels(settings)
 var changed:bool=profile!=home.profile
 if changed:
  profile=home.profile
  score.reset()
  previous.clear();last_play.clear();variation.clear()
  danger=0.;protection=-1.;duck=0.;drive.spool=0.;drive.relief=0.
  mechanics.resync()
  for key in Drive.BEDS:
   beds[key].stop()
   beds[key].volume_linear=0.
 if changed or not _effects_audible():
  _quiet_feet()
  for player in voices:player.stop()
  for player in distant:player.stop()
  charge.stop();rise.stop();scanner.stop()
  rise.volume_linear=0.;scanner.volume_linear=0.

func _effects_audible() -> bool:
 return values.get("Effects",0)>0 and values.get("Game volume",0)>0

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
 if value:
  mechanics.resync()
  _quiet_feet()
 # Pausing voices alone leaves a short reverb tail under Home.
 AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Engineering"),value)
 for node in get_children():
  if node is AudioStreamPlayer or node is AudioStreamPlayer3D:node.stream_paused=value
 score.hold(value)

func _impact(direction:Vector3,hull:bool) -> void:
 if not enabled or silent or home.paused or home.outside:return
 mechanics.impact(direction,hull)
 danger=8.

func _free_voice(key:String,db:float) -> AudioStreamPlayer:
 # Prefer an old tail to the quieter half of a fresh, multi-layer action.
 # Use the presentation clock even if several frames share one audio buffer.
 var chosen:AudioStreamPlayer
 var cost:=INF if key in PRIORITY else db+.01
 for v in voices:
  if not v.playing:return v
  var age:float=(time-started.get(v,time))*v.pitch_scale/maxf(.01,v.stream.get_length())
  var weight:=v.volume_db-14.*clampf(age,0.,1.)
  if priority_streams.has(v.stream) and age<1.:weight+=30.
  if weight<cost:chosen=v;cost=weight
 return chosen

func cue(key:String,db:=-6.,pitch:=1.) -> void:
 if silent or not _effects_audible():return
 if time-last_play.get(key,-1.)<.065:return
 # Rate-limit requests even if the bank is full.
 last_play[key]=time
 var chosen:=_free_voice(key,db)
 if not chosen:return
 started[chosen]=time
 if key in ["toggle","relay","pickup","cannon","beam","deck0","deck1","deck2"]:
  var index:int=variation.get(key,0)
  pitch*=VARIATION[index]
  variation[key]=(index+1)%VARIATION.size()
 # Assign on every reuse. An alert must never inherit the room of a footstep.
 var physical:=key in ["deck0","deck1","deck2","lift","pressure","swish","pickup","spinner","mast","freight"]
 chosen.bus=&"Engineering" if physical and spatial.room.engineering(home) else &"Effects"
 chosen.stream=samples[key];chosen.volume_db=db;chosen.pitch_scale=pitch;chosen.play()
 if key in ["warn","incoming","bite","ping","clear"]:duck=maxf(duck,.7)
 if key in ["launch","boost","jump","arrive","touch","cannon","beam","seeker","collapse"]:drive.relief=.38

func cast(spell:Spell,local:bool,at:Vector3,impact:bool) -> void:
 if silent or home.paused or not _effects_audible():return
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
 drive.events(self,flight,aboard)
 if _edge("permission",aboard and a.permit>=0):cue("ping")
 if _edge("inbound",flying and (a.incoming>0. or a.raid.pulling)):cue("incoming",-3.)
 if _edge("alert",flying and a.pirate_warning) and a.incoming<=0. and not a.raid.pulling:cue("warn",-5.)
 # Shot type is latched by the weapon, independent of the next selected group.
 var pulse:float=a.pulse_time if flying else 0.
 if pulse>previous.get("pulse",pulse):cue("cannon" if a.shot_group==a.Group.PULSE else "beam",-6.)
 previous.pulse=pulse
 if _edge("missile",flying and a.missile_time>0.):cue("seeker",-6.)
 if _edge("strafe",flying and a.raid.active(a) and a.raid.aim.is_finite()):cue("warn",-8.,.9)
 if _edge("volley",flying and a.raid.active(a) and a.raid.volley>0.):cue("beam",-12.,.82)
 if _edge("flare",flying and a.flare_time>0.):cue("jet",-8.,.86)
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

func _exit_tree()->void:
 quay.drop()
 boots.drop()

func _quiet_feet()->void:
 boots.hush()
 step=0.;_right=false
 _floor_room=-1;_floor_walker=0
 previous.erase("landed")

func _contact(soft:bool,land:bool,speed:float)->void:
 var w=home.walker
 var up:Vector3=w.get_floor_normal() if w.is_on_floor() else Vector3.UP
 if not up.is_finite() or up.length_squared()<.5:up=Vector3.UP
 var key:=Footing.material(home,soft,up)
 if enabled:boots.play(key,land,w.motor.crouched,speed)
 var v=home.frontier
 _right=not _right
 if not v.visiting or not v.shore or not v.shore.climate:return
 if v.under.room or v.room or v.garden.room or v.hydro.inside() or v.shop or v.waterfront.on_deck():return
 var lateral:Vector3=-w.visual.global_basis.x if is_instance_valid(w.visual) else w.global_basis.x
 var offset:=.036 if land else .102
 var step_at:Vector3=v.local()+lateral.slide(up).normalized()*offset*(1. if _right else -1.)
 v.shore.tread.emit(key,step_at,up,land,w.motor.crouched,speed,_right)

func _walk(dt:float,soft:bool,below=null) -> void:
 var w=home.walker
 if _edge("lift",home.riding):cue("lift",-10.)
 # The clamp in pressure.ogg falls 0.45s after the hiss, at mid-travel.
 var airlock:bool=home.riding and home.ride_platform==home.studio.exit_lift
 if _edge("pressure",airlock and home.ride_time>=.24):cue("pressure",-5.)
 if _edge("chair",w.seated):cue("toggle",-11.)
 if _edge("jet",w.motor.gait=="jetpack"):cue("jet",-10.)
 if _edge("leap",w.motor.gait in ["roll","slide","bullet_jump"]):cue("swish",-9.)
 _stride(dt,soft,below)

func _stride(dt:float,soft:bool,below=null)->void:
 var w=home.walker
 var room:=Footing.room_id(home)
 if _floor_room!=room or _floor_walker!=w.get_instance_id():
  _quiet_feet()
  _floor_room=room;_floor_walker=w.get_instance_id()
 if _edge("landed",w.motor.landed and w.motor.landing_speed>4.):
  if below:below.step(0,false,true)
  else:_contact(soft,true,w.motor.landing_speed)
  step=0.;return
 if home.riding or not w.can_explore() or not w.is_on_floor() or not w.is_moving or w.motor.gait in ["roll","slide"]:
  step=0.;return
 var speed:float=w.motor.actual_speed
 step+=minf(speed,8.)*dt
 if step<lerpf(.68,1.52,smoothstep(1.5,7.,speed)):return
 step=0.;stride=(stride+1)%3
 if below:below.step(stride,w.motor.crouched);return
 _contact(soft,false,speed)

func _sustain(voice:AudioStreamPlayer,dt:float,goal:float,pitch:float) -> void:
 if not _effects_audible():goal=0.
 if goal<=0. and not voice.playing:return
 voice.volume_linear=move_toward(voice.volume_linear,goal,dt*5.)
 if voice.volume_linear<.0001:
  voice.stop()
  return
 voice.pitch_scale=move_toward(voice.pitch_scale,pitch,dt*1.8) if voice.playing else pitch
 if not voice.playing:voice.play()

func _tools(dt:float,f,aboard:bool) -> void:
 var a=f.avionics
 var charging:bool=aboard and f.mode==f.Mode.FLYING and a.charge>0. and not home.paused
 var progress:=clampf(a.charge/a.SHIFT_CHARGE_SECONDS,0.,1.)
 _sustain(rise,dt,.16+.35*progress if charging else 0.,.72+.67*progress*progress)
 var kit=home.kit
 # The existing record() call owns the post-save confirmation. A lost
 # target, a cancelled hold or a failed save only releases the scanning bed.
 var reading:bool=not aboard and not home.paused and kit.slot==1 and kit.held and kit.progress>0. \
    and (kit.locked!="" or ("study" in home and home.study.scanning()))
 _sustain(scanner,dt,.246 if reading else 0.,.83+.29*clampf(kit.progress/kit.SCAN_SECONDS,0.,1.))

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
  var rate:=.65 if crossing else (.75 if key in Drive.BEDS else .15)
  var power:=move_toward(v.volume_linear,goal,dt*rate)
  v.volume_linear=power
  if power<=.0001:v.stop()
  elif not v.playing:v.play()

func _physics_process(dt:float) -> void:
 if not enabled or silent or not home.cabin_ready:return
 spatial.room.probe(home,spatial.ears.global_position,dt)

func _process(dt:float) -> void:
 lumi_chime.tick(self)
 if not home.cabin_ready:return
 var inactive:bool=home.suspended_for_focus or home.transit_locked or home.closing or values.is_empty()
 if (inactive or home.paused) and _floor_walker!=0:_quiet_feet()
 if not enabled:
  # A silent driver still needs the same foot clock for visual contacts.
  if not inactive and not home.paused and home.frontier.visiting and home.frontier.shore and home.frontier.shore.climate and not home.frontier.under.room:
   _stride(minf(dt,.1),true)
  elif _floor_walker!=0:_quiet_feet()
  return
 if inactive!=silent:suspend(inactive)
 if silent:
  quay.tick(dt)
  return
 dt=minf(dt,.1)
 time+=dt;duck=maxf(0.,duck-dt)
 var f=home.flight
 var a=f.avionics
 var field=home.frontier
 var under=field.get(&"under") if field.active else null
 var below=under.echo if under else null
 var aboard:bool=not (home.outside or field.active)
 var opening:float=1. if field.active else spatial.room.aperture(home)
 var climate=f.climates.get(home.passage_site()) if not field.active and (not aboard or opening>0.) else null
 if field.active and field.shore:climate=field.shore.climate
 var soft:bool=climate!=null and not home.fold_space
 if not home.paused:
  danger=maxf(0.,danger-dt)
  if _edge("charge",home.kit.charging and home.kit.windup>.10) and _effects_audible():charge.play()
  _helm(a,f,aboard)
  var grass:=soft
  if field.visiting:
   var p:Vector3=field.local()
   grass=soft and not field.get(&"shop") and p.length()>8.85 and not (p.x>7.5 and p.x<18.5 and absf(p.z)<4.5)
  elif not aboard and soft and climate.key=="orchard":
   var point:Vector3=f.to_local(home.walker.global_position)-f.BERTHS[1]-f.ISLAND_CENTER
   grass=not preload("pier03/ground_sound.gd").hard(point,f.workrooms.has(1))
  _walk(dt,grass,below)
 _tools(dt,f,aboard)
 var wanted:={}
 if field.active:
  if field.ride:wanted.port=.048
  elif not field.visiting:
   wanted.drive=.14*(1.-smoothstep(.1,1.,field.elapsed/field.ARRIVAL))
  elif field.level()>0:
   wanted.port=.12*(1.-smoothstep(4.,22.,field.local().distance_to(field.shore.desk)))
 else:drive.mix_beds(self,dt,wanted)
 if opening<1.:
  wanted.hull=(.13 if home.walker.position.y< -1.7 else .08)*(1.-opening)
 if aboard:
  place=flight_program(f)
 if opening>0. and soft:
  var clock:float=a.world.now+a.world.fraction if field.active else a.orbit_time
  var daylight:=preload("island_biome.gd").Rhythm.light_at(climate.hour(clock))
  var wet:float=climate.weather.rain
  var grove:bool=climate.id in ["orchard","autumn","reed"]
  if not aboard:place="grove" if grove else "wild"
  wanted.windscape=(.075 if grove else .15)+.076*climate.weather.wind.length()+.055*wet
  if grove:wanted.birds=.14*daylight*(1.-.89*wet)
  if climate.id in ["fen","reed"]:wanted.marsh=.11+.055*(1.-daylight)+.041*wet
  var here:int=home.visit_berth()
  if field.active:
   var local:Vector3=home.walker.global_position-field.shore.child.global_position
   var r:float=field.entry.land.radius
   wanted.tide=.19*smoothstep(.55,.91,Vector2(local.x,local.z).length()/r)*(1.-smoothstep(.15,8.,local.y))
  elif f.fishing_spots.has(here):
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
 if field.active and danger<=0.:
  if field.ride:place="line"
  elif not field.visiting:place="approach"
  elif field.get(&"hydro") and field.hydro.inside():place=field.hydro.score_zone(home)
  elif field.get(&"shop"):place="craft"
  elif field.get(&"garden") and field.garden.room:place="glasshouse"
  elif field.get(&"room"):place="line"
 elif aboard and danger<=0. and f.mode==f.Mode.FLYING and f.expedition.away():
  var book=home.store.frontier
  if book.passengers.aboard() and book.available(home):place="settler"
 if below or (field.active and (field.ride or (field.get(&"hydro") and field.hydro.inside()))):wanted.clear()
 elif field.active:FrontierAudio.mix(wanted,field,a.world.now+a.world.fraction)
 var isle=f.nearshore if "nearshore" in f and home.outside and not field.active and home.visit_berth()==Programme.DECK else null
 place=Programme.sample(home,isle,place,wanted,score,aboard)
 _beds(dt,wanted,opening)
 mechanics.tick(dt)
 var paused_low:bool=home.paused and home.menu.page not in ["audio","intro"] and place!="mirror" \
    and (home.menu.page!="desktop" or home.menu.desktop_settings.tab!=1)
 var quiet:bool=(below!=null and danger<=0.) or paused_low or duck>0. or a.receiver.playing or home.fishing.phase in [home.fishing.Phase.BITE,home.fishing.Phase.FIGHT]
 if field.active and field.get(&"conversation") and field.conversation.active():quiet=true
 if home.get(&"speech") and home.speech.is_inside_tree() and home.speech.visible:quiet=true
 if not quiet and Programme.speaking(home,isle):quiet=true
 score.tick(place,dt,quiet,values.Music==0 or values["Game volume"]==0)
 if isle and isle.ready:quay.tick(dt,isle.origin,isle.slip.running(),isle.slip.seconds())
 else:quay.tick(dt)
