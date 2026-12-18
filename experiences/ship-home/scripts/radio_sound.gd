# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Local effects only. Reuse the paired call from flight. All other loops
## use short, band-limited tones and a separate bed of receiver hiss.
const RATE=12000
const NOTES=[0,7,14,16,12,7,4,11,-3,4,9,14,12,9,4,7]
const MORSE="101010001110111011100010101000000000"
var hiss:=AudioStreamPlayer.new()
var voice:=AudioStreamPlayer.new()
var pulse:=AudioStreamPlayer.new()
var library:={}
var current:=""

func _ready():
 for layer in [hiss,voice,pulse]:
  add_child(layer)
  layer.bus=&"Effects"

func silence():
 pulse.stop()
 hiss.stop()
 voice.stop()
 current=""

# A short falling thump with a quieter resonant tail. Never loop the ping.
func ping():
 if not pulse.stream:
  var clip:=AudioStreamWAV.new()
  clip.format=AudioStreamWAV.FORMAT_16_BITS
  clip.mix_rate=RATE
  var data:=PackedByteArray()
  data.resize(RATE*2)
  var phase:=0.
  for i in RATE:
   var t:=float(i)/RATE
   phase+=TAU*(58.+138.*exp(-t*20.))/RATE
   var envelope:=minf(1.,t*180.)*exp(-t*5.8)*(1.-smoothstep(.76,1.,t))
   var wave:=sin(phase)+.44*sin(phase*2.)+.15*sin(phase*3.)+.13*sin(t*TAU*376.)
   data.encode_s16(i*2,roundi(wave*envelope*12900.))
  clip.data=data
  pulse.stream=clip
 pulse.play()

func mix(a,channel:Dictionary,quality:float):
 if not a.enabled[2] or a.transit>0:
  silence()
  return
 if not hiss.playing:
  hiss.stream=loop(a,"noise")
  hiss.play()
 var strength:float=channel.get("power",0.)
 hiss.volume_db=linear_to_db(.004+.093*(1.-quality)*(.85+.15*strength))
 var tone:String=channel.get("tone","")
 if tone!=current:
  current=tone
  voice.stop()
  if tone!="":
   voice.stream=loop(a,tone)
   voice.play()
 if current!="":
  voice.pitch_scale=1.35 if tone=="fauna" and channel.source!=a.Regions.VEIL_RAY else 1.
  voice.volume_db=linear_to_db(maxf(.0001,.31*quality*strength))

func loop(a,tone:String)->AudioStreamWAV:
 if library.has(tone):return library[tone]
 var clip:AudioStreamWAV
 if tone=="fauna":clip=a.ray_song()
 else:
  clip=AudioStreamWAV.new()
  clip.format=AudioStreamWAV.FORMAT_16_BITS
  clip.mix_rate=RATE
  clip.data=synth(tone)
 clip.loop_end=clip.data.size()/2
 clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
 library[tone]=clip
 return clip

static func synth(tone:String)->PackedByteArray:
 var length:=RATE if tone=="noise" else RATE*4
 var data:=PackedByteArray()
 data.resize(length*2)
 var rng:=RandomNumberGenerator.new()
 rng.seed=tone.hash()
 var phase:=0.
 var smoothed:=0.
 var note:=0.
 var bass:=0.
 for i in length:
  var t:=float(i)/RATE
  var beat:=int(t*4.)
  var u:=fposmod(t*4.,1.)
  var sample:=0.
  match tone:
   "noise":
    smoothed=smoothed*.57+rng.randf_range(-.43,.43)
    sample=smoothed
   "station":
    # Short interval tune, with two broken chords on a soft bass.
    if i%(RATE/4)==0:
     note=220.*pow(2.,NOTES[beat]/12.)
     bass=110. if beat<8 else 92.5
    sample=(sin(TAU*note*u*.25)+.20*sin(TAU*note*u*.5))*sin(PI*sqrt(u))*.33
    sample+=.22*sin(TAU*bass*t)*sin(PI*fposmod(t*.5,1.))
   "rescue":
    var dot:=t*.25*MORSE.length()
    if MORSE[int(dot)]=="1":
     var gate:=minf(1.,minf(fposmod(dot,1.),1.-fposmod(dot,1.))*15.)
     sample=.48*sin(TAU*720.*t)*gate
   "ship","hostile":
    # Alternating relay chirps or bursts of encrypted digital traffic.
    var cipher:=tone=="hostile"
    var rate:=28. if cipher else 7.
    var symbol:=int(rate*t)
    var pitch:=310.+float((symbol*37+symbol*symbol)%13)*(69. if cipher else 32.)
    phase+=TAU*pitch/RATE
    sample=.41*sin(phase)*sin(PI*fposmod(t*rate,1.))*smoothstep(.12,.41,sin(t*5.6))
   "power","assay","recorder":
    var base:float={"power":330.,"assay":526.,"recorder":440.}[tone]
    phase+=TAU*base*(1. if beat%3 else 1.5)/RATE
    sample=.48*sin(phase)*sin(PI*sqrt(u)) if beat%8<4 else 0.
   "visitor","echo":
    phase+=(TAU/RATE)*(215.+65.*sin(t*TAU*.5))
    sample=.28*(sin(phase)+.57*sin(phase*1.501)+.4*sin(phase*(2.51 if tone=="visitor" else 2.)))*sin(t*PI*.5)
  var envelope:=minf(1.,float(mini(i,length-1-i))/140.)
  data.encode_s16(i*2,roundi(sample*envelope*32000.))
 return data
