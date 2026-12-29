# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The two sources resolve into a fifth. The last action rings both
## together at the collector. Playback lives and dies with this deck.
const Circuit=preload("circuit.gd")
const RATE:=22050
static var notes:Array[AudioStreamWAV]=[]
var voices:Array[AudioStreamPlayer3D]=[]
var base:=1.

static func _ring(pair:bool)->AudioStreamWAV:
 var sample:=AudioStreamWAV.new()
 sample.format=AudioStreamWAV.FORMAT_16_BITS
 sample.mix_rate=RATE
 var pcm:=PackedByteArray()
 var count:=int(RATE*(1.69 if pair else .86))
 pcm.resize(count*2)
 for i in count:
  var t:=i/float(RATE)
  var s:=TAU*t*220.
  var attack:=smoothstep(0.,.009,t)*(1.-smoothstep(.65,1.,i/float(count)))
  var decay:=exp(-(1.72 if pair else 3.3)*t)
  var tone:=.55*sin(s+.55*sin(TAU*4.*t)*decay)+.22*sin(2.*s+.03)
  tone+=.115*sin(4.08*s)*decay+.062*sin(7.16*s+.2)*exp(-14.*t)
  if pair:
   tone=.68*tone+.28*sin(1.5*s)+.12*sin(3.*s)*smoothstep(.07,.24,t)
   tone+=.069*sin(5.005*s)*smoothstep(.21,.5,t)
  pcm.encode_s16(2*i,roundi(24400.*tone*attack*decay))
 sample.data=pcm
 return sample

func build(root:Node3D,plan:Circuit)->void:
 if notes.is_empty():notes=[_ring(false),_ring(true)]
 base=pow(2.,floorf(plan.sample("pitch")*5.)/12.)
 for i in 3:
  var voice:=AudioStreamPlayer3D.new()
  voice.stream=notes[1 if i==2 else 0]
  voice.name="Chime"+str(i)
  voice.bus=&"Effects";voice.max_db=-10.;voice.volume_db=-9.
  voice.unit_size=5.4;voice.max_distance=24.
  voice.position=plan.receiver if i==2 else plan.optic(i)
  root.add_child(voice)
  voices.append(voice)

func strike(side:int,n:Vector2i,limits:Vector2i)->void:
 var source:=voices[2 if side<0 else side]
 var rate:=base
 if side>=0:rate*=(1. if side==0 else 1.5)*pow(2.,(n[side]-limits[side])/6.)
 source.pitch_scale=rate
 source.play()

func stop()->void:
 for voice in voices:voice.stop()
