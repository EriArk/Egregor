# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The fox's pocket gyroscope on the front lip of the charging nest.
## A local prop, with no inventory item, collision body or player input.
const Cast=preload("companion_cast.gd")
const Gyro=preload("companion_gyro.gd")
const GOLD:=Color("e8ae69")
const BRASS:=Color("995232")
const DARK:=Color("162734")
const TEAL:=Color("216466")
const SOCKET:=Vector3(.0,.048,1.544)
const BUTTON:=Vector3(-.69,.063,1.218)
const END:=5.04
var gyro:=Gyro.new()
var cap:=Node3D.new()
var status:=Cast.lacquer(.2,.28,.36)
var elapsed:=0.
var idle:=0.
var cooldown:=0.
var returning:=0.
var released:=Transform3D.IDENTITY
var pressed:=false
var phase:=0.
var held:=false

func build(unit:float):
 name="Gyroscope"
 scale=Vector3.ONE*unit
 var shoe:=Cast.new()
 # Receiver cup and the recessed plunger. Their top surfaces are also
 # the targets used by the arm solver.
 shoe.loft([[0,-.325,1.455,.199,.143,DARK],[0,-.223,1.469,.263,.202,BRASS],
  [0,-.107,1.52,.314,.246,TEAL],[0,-.063,1.537,.316,.254,GOLD],
  [0,-.047,1.54,.268,.235,BRASS],[0,-.045,1.54,.239,.207,DARK],[0,-.038,1.54,.0,.0,DARK]],DARK,28,Vector3.UP)
 for s in [-1.,1.]:
  var x:float=s*.23
  shoe.pipe(Vector3(x,-.103,1.55),Vector3(x,.045,1.55),.044,GOLD,.049)
 var x:=BUTTON.x;var z:=BUTTON.z
 shoe.loft([[x,-.134,z,.173,.173,TEAL],[x,-.019,z,.181,.181,BRASS],
  [x,.018,z,.163,.163,GOLD],[x,.027,z,.122,.122,BRASS],
  [x,-.003,z,.108,.108,DARK],[x,-.008,z,0.,0.,DARK]],TEAL,24,Vector3.UP)
 shoe.draw_on(self,"Catch",Cast.lacquer(.43,.31))
 var key:=Cast.new()
 key.loft([[0,-.069,0,.108,.108,DARK],[0,-.018,0,.111,.111,BRASS],
  [0,-.012,0,.106,.106,GOLD],[0,0,0,.093,.093,Color("49baa9")],
  [0,0,0,.0,.0,Color("84ead9")]],TEAL,20,Vector3.UP)
 add_child(cap);cap.position=BUTTON
 key.draw_on(cap,"Spin",status)
 add_child(gyro);gyro.name="Flywheel";gyro.build()
 reset()

func reset():
 elapsed=0.;idle=0.;returning=0.;cooldown=0.
 cap.position=BUTTON;pressed=false;held=false;phase=0.
 gyro.transform=Transform3D(Basis(Vector3.RIGHT,-PI*.5),SOCKET)
 gyro.spin(.0,false)
 status.emission_energy_multiplier=.0

func release():
 if elapsed>0.:
  released=gyro.transform;returning=1.
  cooldown=9.
 elapsed=0.;idle=0.;held=false;pressed=false

func advance(dt:float,enabled:bool):
 cooldown=maxf(.0,cooldown-dt)
 if returning>0.:
  returning=maxf(.0,returning-dt*3.23)
  var target:=Transform3D(Basis(Vector3.RIGHT,-PI*.5),SOCKET)
  gyro.transform=target.interpolate_with(released,smoothstep(.0,1.,returning))
  cap.position=cap.position.move_toward(BUTTON,dt*.64)
  gyro.spin(phase*returning,enabled and returning>.15)
 status.emission_energy_multiplier=(.99 if pressed else .31) if enabled else 0.

# Called only while she is physically at the charging nest. Existing
# conversation and commands always take precedence over the idle action.
func use(dt:float,fox,delay:float)->bool:
 idle+=dt
 if cooldown>0. or (elapsed<=0. and idle<delay) or returning>0.:return false
 elapsed+=dt
 var t:=elapsed
 if t>=END:
  cooldown=32.;elapsed=0.;idle=0.;pressed=false;held=false
  return false
 var ready:=smoothstep(.0,.39,t)*(1.-smoothstep(4.56,END,t))
 var press:=smoothstep(.58,.692,t)*(1.-smoothstep(.746,.86,t))
 var key:=smoothstep(.09,.58,t)*(1.-smoothstep(.834,1.11,t))
 var catch:=smoothstep(1.08,1.58,t)*(1.-smoothstep(4.11,4.62,t))
 var lift:=smoothstep(1.65,2.24,t)*(1.-smoothstep(3.52,4.04,t))
 var turn:=smoothstep(2.17,3.51,t)
 var swing:=sin(turn*TAU)
 # Follow the stone across the handles, present it, then look back
 # down at the cradle before setting the wheel on its pins.
 var offer:=smoothstep(2.79,3.04,t)*(1.-smoothstep(3.32,3.59,t))
 var crank:=smoothstep(.867,1.43,t)*(1.-smoothstep(4.53,5.,t))
 cap.position=BUTTON-Vector3.UP*press*.034
 var click:=not pressed and press>.77
 pressed=press>.77
 held=t>=1.58 and t<=4.11
 phase=TAU*smoothstep(1.64,4.12,t)
 gyro.position=SOCKET+Vector3(.193*swing,.175*crank+(.383-.05*cos(turn*TAU))*lift,.097*lift+.091*offer)
 gyro.rotation=Vector3(-PI*.5*(1.-crank)+.312*lift,-.34*swing,.34*swing)
 gyro.spin(phase,fox.lit and crank>.12)
 fox.rest=lerpf(fox.rest,0.,ready)
 fox.focus=fox.focus.lerp(Vector2(.21*swing-.28*key,-.54+.19*lift+.64*offer),ready)
 fox.tilt=lerpf(fox.tilt,-.12*swing-.052*key-.095*offer,ready)
 fox.awake=maxf(fox.awake,(.69+.31*offer)*ready)
 if key>0.:fox.rig.grasp(0,cap.position,Vector3.DOWN,key)
 if catch>0.:
  for i in 2:
   var handle:Vector3=gyro.basis.x*(-1. if i==0 else 1.)
   fox.rig.grasp(i,gyro.position+handle*Gyro.GRIP,-handle,catch)
 return click
