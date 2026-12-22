# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A little two-axis instrument. Only the outer bearings are held by the
## suction cups. Everything inside can turn while those faces stay put.
const Cast=preload("res://scripts/companion_cast.gd")
const GRIP:=.26
const BRASS:=Color("d68a3f")
const GOLD:=Color("ffce82")
const SHADE:=Color("703920")
const INK:=Color("112429")
const TEAL:=Color("176967")
var cage:MeshInstance3D
var gimbal:MeshInstance3D
var rotor:MeshInstance3D
var opal:=Cast.lacquer(.06,.22,.6)

func _turn(mesh,axis:Vector3,profile:Array,sides:int):
 var rows:=[]
 for band in profile:
  var p:Vector3=axis*band[0]
  rows.append([p.x,p.y,p.z,band[1],band[1],band[2]])
 mesh.loft(rows,BRASS,sides,axis)

func build():
 var bearings:=Cast.new()
 var outer:=Cast.new()
 var inner:=Cast.new()
 var gem:=Cast.new()
 var finish:=Cast.lacquer(.39,.248)
 opal.emission_operator=BaseMaterial3D.EMISSION_OP_ADD
 opal.emission=Color("38ffce")
 # Rolled edges around an inlaid strip of enamel.
 _turn(outer,Vector3.BACK,[
  [-.019,.178,SHADE],[-.019,.199,BRASS],[-.015,.205,GOLD],
  [-.011,.205,BRASS],[-.006,.202,TEAL],
  [.006,.202,TEAL],[.011,.205,BRASS],
  [.015,.205,GOLD],[.019,.199,BRASS],[.019,.195,GOLD],
  [.019,.192,INK],[.019,.186,TEAL],[.019,.182,GOLD],[.019,.178,BRASS],
  [.013,.174,BRASS],[-.013,.174,SHADE],[-.019,.178,SHADE]],32)
 _turn(inner,Vector3.BACK,[
  [-.014,.134,TEAL],[-.014,.149,GOLD],[-.010,.155,BRASS],
  [-.006,.155,SHADE],[.006,.155,BRASS],[.010,.155,GOLD],
  [.014,.149,GOLD],[.014,.134,TEAL],[.010,.130,INK],
  [-.010,.130,TEAL],[-.014,.134,TEAL]],28)
 for s in [-1.,1.]:
  _turn(bearings,Vector3.RIGHT*s,[
   [.189,.021,SHADE],[.208,.021,INK],[.215,.049,BRASS],
   [.221,.075,BRASS],[.226,.084,GOLD],[.231,.084,SHADE],
   [.234,.081,INK],[.246,.081,TEAL],[.249,.084,BRASS],
   [.255,.084,GOLD],[GRIP,.076,SHADE],
   [GRIP,.068,GOLD],[GRIP,.060,INK],[GRIP,.051,TEAL],[GRIP,.0,INK]],16)
  _turn(outer,Vector3.UP*s,[
   [.145,.014,SHADE],[.160,.014,BRASS],[.164,.026,GOLD],
   [.178,.026,SHADE],[.184,.016,BRASS]],8)
  _turn(inner,Vector3.RIGHT*s,[
   [.075,.017,SHADE],[.085,.029,GOLD],[.092,.029,BRASS],
   [.102,.012,INK],[.124,.012,BRASS],[.129,.021,GOLD],[.14,.021,SHADE]],8)
 _cut_stone(gem)
 bearings.draw_on(self,"Grips",finish)
 cage=outer.draw_on(self,"Meridian",finish)
 gimbal=inner.draw_on(cage,"Equator",finish)
 rotor=gem.draw_on(gimbal,"Rotor",opal)
 spin(0.,false)

func _facet(gem,a:Vector3,b:Vector3,c:Vector3,tint:Color):
 var n:Vector3=(b-a).cross(c-a).normalized()
 var k:int=gem.points.size()
 for v in [a,c,b]:
  gem.points.append(v)
  gem.normals.append(n)
  gem.colours.append(tint)
 gem.indices.append_array(PackedInt32Array([k,k+1,k+2]))

func _cut_stone(gem):
 # Offset the crown half a facet from the girdle for travelling highlights.
 var cuts:=PackedColorArray([Color("6efadb"),Color("13817d"),Color("c4fff4"),Color("229b83")])
 for s in [-1,1]:
  var tip:=Vector3(s*.096,.0,.0)
  for i in 8:
   var a:=TAU*i/8.
   var p:=Vector3(.0,.079*cos(a),.079*sin(a))
   var q:=p.rotated(Vector3.RIGHT,s*PI*.25)
   var r:=Vector3(s*.05,.051*cos(a),.051*sin(a)).rotated(Vector3.RIGHT,s*PI*.125)
   var t:=r.rotated(Vector3.RIGHT,-s*PI*.25)
   _facet(gem,p,q,r,cuts[posmod(i*s,4)])
   _facet(gem,p,r,t,cuts[posmod(i*s+1,4)])
   _facet(gem,t,r,tip,cuts[posmod(i*s+3,4)])

func spin(phase:float,powered:bool):
 cage.rotation.x=.60*sin(phase)
 gimbal.rotation.y=.44-.89*sin(phase*2.)
 rotor.rotation.x=phase*3.
 opal.emission_energy_multiplier=.36 if powered else 0.
