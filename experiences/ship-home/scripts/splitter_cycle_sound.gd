# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One non-looping cycle from a damped slide, two latch contacts, an
## accelerating field and the pressure head arriving in the return tube.
static var sound:AudioStreamWAV
const CONTACTS:=[.175,.363,.891]
static func sample(span:float)->AudioStreamWAV:
 if sound:return sound
 sound=AudioStreamWAV.new()
 sound.mix_rate=22050;sound.format=AudioStreamWAV.FORMAT_16_BITS
 var count:=roundi(span*sound.mix_rate)
 var bytes:=PackedByteArray();bytes.resize(count*2)
 var rng:=RandomNumberGenerator.new();rng.seed=298
 var noise:=0.;var last:=0.
 for j in count:
  var t:=j/float(count-1)
  var now:=t*span
  var angle:=TAU*now
  var white:=rng.randf_range(-1.,1.)
  noise=lerpf(noise,white,.22)
  var hiss:=noise-last;last=lerpf(last,noise,.13)
  var slide:=smoothstep(.0,.09,t)*(1.-smoothstep(.25,.35,t))+.6*smoothstep(.74,.81,t)*(1.-smoothstep(.91,.99,t))
  var motor:=(sin(angle*96.+1.7*sin(angle*4.))+sin(angle*285.)*.19+hiss*1.7)*slide
  var r:=maxf(0.,t-.35)
  var field:=smoothstep(0.,.11,r)*(1.-smoothstep(.22,.41,r))
  var carrier:=TAU*span*r*(127.+167.*r)
  var matter:=field*(sin(carrier)+.46*sin(2.*carrier+.62*sin(angle*8.))+2.7*hiss)
  var flow:=smoothstep(.63,.74,t)*(1.-smoothstep(.85,.97,t))
  var pressure:=flow*(2.9*noise+.48*sin(angle*85.)+.14*sin(TAU*span*t*(912.-340.*t)))
  var latch:=0.
  for at in CONTACTS:
   var x:float=(t-at)*span
   if x>=0. and x<.1:
    latch+=exp(-67.*x)*(sin(TAU*x*513.)+.64*sin(TAU*x*971.)+.73*white)
  var amplitude:=.15*motor+.27*matter+.18*pressure+.34*latch
  bytes.encode_s16(j*2,roundi(28150.*tanh(amplitude)))
 sound.data=bytes
 return sound
