# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument.gd"
## The red seconds hand follows the ship's clock. The blue-green train gets
## through the clutch only between the two rims. Its recorder can travel
## independently of this scene once the captain winds the spring.
const Words=preload("inscription.gd")
const Probe=Words.Recorder
const Sight=Probe.Sight
const Lenses=preload("lenses.gd")
const Image03=preload("reed_model.gd")
const SCALE:=.00412
const VITRINE:=Vector3(0.,.61,.43)
var arc
var glass
var image
var bell
var _leg:=-1
var _span:=Vector2i.ZERO
var _last:=-1.
var _motion:=false
var _engaged:=false
var _run:Dictionary={}
var crossing:=false
var lit_time:=0.
var _last_hand:=false

func mount(stand:Node3D,flank:float,radius:float)->void:
 stand.add_child(self)
 position=Vector3(2.43*flank,0.,-radius-3.94)
 arc=Node3D.new()
 add_child(arc)
 arc.position=VITRINE
 arc.rotation.y=PI*.5
 glass=Lenses.new((Sight.first-Sight.centre)*SCALE,(Sight.last-Sight.centre)*SCALE,Sight.RADIUS*SCALE)
 arc.add_child(glass)
 image=Image03.new()
 arc.add_child(image)
 image.visible=false
 bell=preload("chime.gd").new()
 add_child(bell)
 bell.position=SPINDLE

func follow(h,drive:float)->void:
 var world=h.flight.avionics.world
 var clock:float=world.now+world.fraction
 var note:Dictionary=world.record.escapement
 var wound:=drive>=1. or Probe.running(note)
 var leg:=floori(clock/Sight.Line.LEG)
 if leg!=_leg:
  _leg=leg
  _run=Sight.service(clock)
  _span=Sight.transit(_run)
 var sample:=Sight.hull(_run,clock)
 # Do not project a second ship while a landing waits for confirmation.
 if Sight.Line.travelling(world.passage) and Sight.Line.route(world.passage)==Sight.LINE and clock>Sight.Line.arrival(world.passage):
  sample=Vector3.INF
 var cut:=wound and Sight.inside(sample)
 if _last>=0. and clock-_last<.45 and clock>_last:
  if cut!=_motion and wound:bell.sound("in" if cut else "out")
  elif wound and not _engaged:bell.sound("clutch")
 _last=clock
 _motion=cut
 _engaged=wound
 crossing=cut
 var p:Vector3=sample-Sight.centre
 var in_view:=wound and Sight.on_axis(sample) and absf(p.z)<Sight.HALF+125.
 image.visible=in_view
 if in_view:
  image.position=p*SCALE
  image.rotation.y=0. if _run.origin==Sight.Course.COVE else PI
  image.illuminate(1. if cut else .12)
 glass.signal_at(p*SCALE if in_view else Vector3.INF)
 var time_in_leg:=clock-_leg*Sight.Line.LEG
 var duration:=(_span.y-_span.x)*.001
 # Escapement hands are read against the instant of engagement. The
 # temporary enlargement below the dial shows the actual Reed, never
 # how many times the UI opened or how many ticks the client rendered.
 var motion:=clampf(time_in_leg-_span.x*.001,0.,duration)
 if not note.is_empty() and not note.lost:
  if not wound:motion=lit_time if _last_hand else Probe.length_ms(note)*.001
  elif _leg<note.number:motion=0.
  elif _leg==note.number and note.out_ms:motion=Probe.length_ms(note)*.001
  elif _leg>note.number:motion+=(_leg-note.number)*duration
 elif wound:motion+=_leg*duration
 else:motion=0.
 lit_time=motion
 _last_hand=true
 var dial:=fmod(clock,43200.)
 display(TAU*dial/43200.,TAU*fmod(dial,3600.)/3600.,TAU*fmod(clock,60.)/60.,
  TAU*fmod(motion,60.)/60.,drive,1. if cut else (.13 if wound else 0.))
