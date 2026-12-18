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
var last_call:=""
var cached_call:AudioStreamWAV
var render_task:=-1
var rendering:=""
var rendered:=[PackedByteArray()]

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
 var request:bool=channel.get("kind")=="request"
 var identity:String=channel.key if request else tone
 if identity!=current:
  current=""
  voice.stop()
  if tone!="":
   var clip:=call_clip(channel) if request else loop(a,tone)
   if not clip:return
   current=identity
   voice.stream=clip
   voice.play()
 if current!="":
  voice.pitch_scale=1.35 if tone=="fauna" and channel.source!=a.Regions.VEIL_RAY else 1.
  voice.volume_db=linear_to_db(maxf(.0001,.31*quality*strength))

# Keep only one incident in memory. A passing relay must sound like the
# original transmitter, even if a later broadcast uses the same family.
static func render(result:Array,tone:String,level:int,variation:int):
 result[0]=signature(tone,level,variation)

func _exit_tree():
 if render_task>=0:
  WorkerThreadPool.wait_for_task_completion(render_task)
  render_task=-1

func call_clip(row:Dictionary)->AudioStreamWAV:
 if row.key==last_call:return cached_call
 # Only the audio bytes go through the worker. Stream resources and the
 # player stay on the scene thread, and no frame waits for a new call.
 if render_task>=0:
  if not WorkerThreadPool.is_task_completed(render_task):return null
  WorkerThreadPool.wait_for_task_completion(render_task)
  render_task=-1
 if rendering!=row.key:
  rendering=row.key
  var job:=render.bind(rendered,row.tone,row.density,hash(row.key))
  render_task=WorkerThreadPool.add_task(job,false,"Radio carrier")
  if render_task>=0:return null
  job.call()
 last_call=rendering
 rendering=""
 cached_call=AudioStreamWAV.new()
 cached_call.mix_rate=RATE
 cached_call.format=AudioStreamWAV.FORMAT_16_BITS
 cached_call.data=rendered[0]
 rendered[0]=PackedByteArray()
 cached_call.loop_end=cached_call.data.size()/2
 cached_call.loop_mode=AudioStreamWAV.LOOP_FORWARD
 return cached_call

# Soft-edged notes with a tunable glide. Each call is a short identification
# phrase, with a second voice or a distant answer on the larger transfers.
static func note(track:PackedFloat32Array,at:float,length:float,hz:float,level:float,glide:=0.,attack:=.016,decay:=3.):
 var start:=roundi(at*RATE)
 var count:=roundi(length*RATE)
 for i in mini(count,track.size()-start):
  var t:=float(i)/RATE
  var phase:=TAU*t*(hz+.5*glide*i/count)
  var env:=smoothstep(0.,attack,t)*exp(-decay*t)*(1.-smoothstep(.72,1.,float(i)/count))
  track[start+i]+=level*env*(sin(phase)+.14*sin(2.005*phase))

static func signature(tone:String,level:int,variation:int)->PackedByteArray:
 var track:=PackedFloat32Array()
 track.resize(RATE*4)
 var root:=220.*pow(2.,(posmod(variation,8)-3)/12.)
 match tone:
  "power":
   # Paired chimes, then a softer response from the other end.
   for n in 4:
    var pitch:=root*(1.5 if n%2 else 1.)*(1.25 if n>=2 else 1.)
    note(track,[.04,.36,1.62,2.08][n],1.3,pitch,.49,0.,.032,2.6)
    note(track,[.04,.36,1.62,2.08][n],.58,pitch*3.01,.13,0.,.01,6.)
  "rescue":
   # Three short, three long, three short. Keep capsule traffic distinct.
   for n in 3:
    for k in 3:
     var long_note:=n==1
     var start:float=[.04,.82,2.31][n]+k*(.41 if long_note else .19)
     note(track,start,.32 if long_note else .12,root*2.8,.4,-14.,.007,.45)
     note(track,start,.27,root*.75,.19,-34.,.006,8.)
  "recorder":
   # A reversed swell followed by two progressively shorter echoes.
   for n in 3:
    var start:float=[0.,1.52,2.5][n]
    var duration:float=[1.72,1.25,1.15][n]
    note(track,start,duration,root*1.8,.58-n*.11,-root*.96,duration*.68,.38)
    note(track,start+.08,duration,root*.51,.26,root*.06,.43,.85)
  "assay":
   # Inharmonic crystal overtones ring through the next strike.
   for n in 5:
    var pitch:float=root*[1.5,2.,2.5,3.,2.5][n]
    var start:float=[.03,.53,.86,1.85,2.54][n]
    note(track,start,1.42,pitch,.52,0.,.006,3.1)
    note(track,start,.51,pitch*2.71,.17,0.,.003,7.8)
 if level>=1:
  note(track,.02,3.86,root*.5,.19,0.,.23,.34)
  note(track,1.65,1.84,root*.75,.14,0.,.21,.58)
 if level>=2:
  for i in 4:note(track,2.91+.134*i,.61,root*(1.+i*.25),.24,20.,.019,5.2)
 var pcm:=PackedByteArray()
 pcm.resize(track.size()*2)
 for i in track.size():pcm.encode_s16(i*2,roundi(30000.*tanh(track[i])))
 return pcm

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
 if tone in ["power","assay","recorder"]:return signature(tone,0,0)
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
   "visitor","echo":
    phase+=(TAU/RATE)*(215.+65.*sin(t*TAU*.5))
    sample=.28*(sin(phase)+.57*sin(phase*1.501)+.4*sin(phase*(2.51 if tone=="visitor" else 2.)))*sin(t*PI*.5)
  var envelope:=minf(1.,float(mini(i,length-1-i))/140.)
  data.encode_s16(i*2,roundi(sample*envelope*32000.))
 return data
