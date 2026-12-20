# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## No timer or input of its own. The deck supplies a stable support plane,
## look direction and contact requests. Tests drive exactly the same pose.
const Shell=preload("res://scripts/companion_shell.gd")
const Rig=preload("res://scripts/companion_rig.gd")
const UNIT:=.124
var head:=Node3D.new()
var face:=Shell.new()
var rig:=Rig.new()
var shade:=preload("companion_shade.gd").new()
var clock:=0.
var cursor:=Vector2.ZERO
var rolling:=0.
var pulse:=true
var awake:=0.
var happy:=0.
var tilt:=0.
var lit:=true
var focus:=Vector2.ZERO
var lift:=0.
var rest:=0.
var reach:=0.
var look_at_tip:=false

func build():
 head.name="Head";add_child(head)
 face.build(head)
 rig.name="Tentacles";add_child(rig)
 rig.build(face.metal)
 add_child(shade);shade.build()
 animate(.016)

func support_frame()->Transform3D:
 # In local units relative to the parent, never relative to the moving
 # world or the camera. A planted tip moves with the flying deck.
 return Transform3D(basis.orthonormalized(),position/maxf(scale.x,.001))

func animate(dt:float):
 clock+=dt
 var focus_point:=focus
 if look_at_tip:focus_point=Vector2(clampf(rig.contact.x,-.76,.76),.058)
 cursor=cursor.lerp(focus_point,1.-exp(-dt*21.))
 rolling=lerpf(rolling,tilt,1.-exp(-dt*7.5))
 var y:=1.296+lift*.777-.386*rest
 y+=.026*sin(clock*2.85)+.045*lift*cos(clock*2.38)-.064*happy+.057*awake
 rig.happy=happy
 head.position=Vector3(.0,y,.0)+rig.balance
 head.rotation=Vector3(-cursor.y*.349+rest*.121+.029*cos(clock*2.21)+.081*happy,
  cursor.x*.52+.018*sin(clock*1.69),rolling+.026*sin(clock*1.26)-rig.balance.x*.624)
 face.pose(clock,rest,cursor,awake,pulse,happy)
 face.thruster(lift,lit)
 if not lit:face.glow.emission_energy_multiplier=0.
 rig.contact_weight=reach
 rig.update(dt,clock,support_frame(),lift,head.transform,face,rest)
 shade.track(rig,head.position,lift)
