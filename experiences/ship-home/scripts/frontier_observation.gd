# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A private record of a living island. Audio is playback of authored
## sounds, never microphone input. The time source is the visible scene.
const Album=preload("frontier_album.gd")
const L=preload("game_language.gd")
var watching:=false
var accepting:=false
var identity:=""
var saved:Transform3D
var angle:=0.
var pan:=Vector2.ZERO
var nudge:=Vector2.ZERO
var lens_origin:Vector3
var lens_target:Vector3

static func t(msg:String)->String:return L.t(msg,"frontier-observation")

static func ready(v)->bool:
 return v.visiting and not v.film and not v.room and not v.descent.aiming and v.shore.overlook!=null and v.shore.overlook.destination.is_finite()

static func title(v)->String:
 return Album.t(Album.TRACKS[v.shore.overlook.biome][0])

static func known(v)->bool:
 return v.ship.store.frontier.album.has(v.shore.overlook.biome)

static func route(v)->Vector3:
 var point:Vector3=v.local()
 var see=v.shore.overlook
 if see.near(point):return see.destination
 return v.Lines.turn(see,point,true,see.destination)

func start(v)->void:
 if watching or not ready(v) or v.nearby()!="watch":return
 var s=v.shore
 var subject=s.overlook
 if not subject.trigger():return
 var w=v.ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO
 w.walking=false;w.stationary=true
 saved=s.lens.transform;angle=s.lens.fov
 watching=true;identity=v.ship.profile;accepting=false
 nudge=Vector2.ZERO;pan=Vector2.ZERO
 v.decay=0.
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 lens_origin=subject.destination+Vector3.UP*1.65-subject.forward*.93
 lens_target=subject.focus
 frame(v,0.)
 s.lens.make_current();s.lens.reset_physics_interpolation()
 v.ship.sound.soundings.field(subject.biome,s.to_global(subject.focus))
 v.ship.sound.soundings.contact()

func frame(v,dt:float)->void:
 var subject=v.shore.overlook
 var lens:Camera3D=v.shore.lens
 var elapsed:float=subject.elapsed
 var side:Vector3=subject.forward.cross(Vector3.UP)
 var axis:=Input.get_vector("look_left","look_right","look_up","look_down",.22)
 pan=(pan+axis*minf(dt,.08)*1.4+nudge).limit_length(1.)
 nudge=Vector2.ZERO
 # Small deliberate move from the edge of the clearing, keeping both banks
 # in view. A pan changes where we look without translating through rock.
 var focus:=smoothstep(0.,3.8,elapsed)*(1.-smoothstep(5.3,7.2,elapsed))
 lens.position=lens_origin+subject.forward*.21*focus+side*(.17*sin(elapsed*.69))
 lens.fov=58.-4.*focus
 lens.look_at(v.ORIGIN+lens_target+Vector3.UP*(.12*focus-.63*pan.y)+side*pan.x*1.17)

func valid(v)->bool:
 return watching and v.active and ready(v) and v.ship.profile==identity and v.ship.store.owner==identity and v.shore.overlook.near(v.local())

func tick(v,dt:float)->void:
 var subject=v.shore.overlook
 if not valid(v) or not subject.active:
  drop(v);return
 v.shore.stir(v.ship,dt,v.shore.lens)
 frame(v,dt)
 if subject.active:return
 if subject.progress<1. or not valid(v):
  drop(v);return
 var result:=title(v)
 if not known(v):
  accepting=true
  var saved_ok:bool=v.ship.store.frontier.album.record(v.ship,v.id)
  accepting=false
  if saved_ok:result=t("Recording saved  ·  Journal / History")
  else:result=v.t("Save failed. Nothing changed.")
 drop(v)
 v.notify(result)

func drop(v)->void:
 if not watching:return
 accepting=false;watching=false;identity=""
 var s=v.shore
 s.overlook.cancel()
 v.ship.sound.soundings.stop()
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 s.lens.transform=saved;s.lens.fov=angle
 var w=v.ship.walker
 w.camera.make_current();w.require_neutral=true
 w.walking=true;w.stationary=false
 w.reset_physics_interpolation()
 v.ship.foot.reset()
 if v.guide=="watch":v.guide="";v.freight_direction()

func steer(v,e:InputEvent)->void:
 if v.ship.prompts.pointer(e):return
 if e.is_action_pressed("field_interact") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("quick_ship"):
  drop(v)
  return
 if e is InputEventScreenDrag:nudge+=Vector2(e.relative)/280.
 if e is InputEventMouseMotion and e.device!=InputEvent.DEVICE_ID_EMULATION and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  nudge+=Vector2(e.screen_relative)/380.

static func draw(p)->void:
 var v=p.visit
 var subject=v.shore.overlook
 var ink:Color=p.ICE if known(v) else p.GOLD
 p.draw_style_box(p.slab,Rect2(25,23,411,114))
 var status:=t("Observing") if known(v) else t("Recording")
 p.label(status+"   /   "+v.Log.address(v.id),Vector2(46,52),18,ink,270.)
 p.label(title(v),Vector2(46,81),23,p.IVORY,370.)
 p.label("%.1f / 7.2"%subject.elapsed,Vector2(369,52),16,p.IVORY,95.,true)
 var bins:String=Album.WAVES[subject.biome]
 var done:=floori(subject.progress*72.)
 for i in 72:
  var high:=maxf(1.,bins.substr(2*i,2).hex_to_int()*.46)
  p.draw_rect(Rect2(48.+i*5.,110.-high,3.,high*2.),ink if i<done else Color("647887"))
 p.draw_rect(Rect2(47.+done*5.,92.,2.,36.),p.IVORY)
