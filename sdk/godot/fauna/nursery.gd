# SPDX-License-Identifier: GPL-3.0-or-later
extends "colony.gd"
## One instanced shell, local +Z faces the meadow. A clutch is replaced
## by the actual hatchling, not drawn underneath it.
const Family=preload("families.gd")
var straw:=Color("ffca77")
var bark:=Color("82454a")
var founder:=0

func flower(p:Vector3,h:float,dye:Color)->void:
 var top:=p+Vector3(.067,h,0.)
 sprig(p,top,.021,moss)
 for k in 5:
  var a:=k*TAU/5.
  var out:=Vector3(cos(a),sin(a),0.)
  bead(top+out*.064,Vector3(.078,.041,.032),dye,Basis(Vector3.BACK,a))
 bead(top+Vector3.BACK*.028,Vector3.ONE*.048,light)

func tunnel()->void:
 # A grassy hill with a hollow beneath the curving roots of an old stump.
 var loam:=Color("814849")
 bead(Vector3(0,-.07,-.26),Vector3(1.27,1.04,1.11),loam)
 bead(Vector3(0,.25,-.37),Vector3(1.29,.79,1.08),moss)
 bead(Vector3(0,.29,.54),Vector3(.58,.51,.24),ink)
 bead(Vector3(0,.24,.61),Vector3(.47,.43,.2),Color("201829"))
 for i in 14:
  var a:=PI*i/13.
  var p:=Vector3(.69*cos(a),.74*sin(a)-.015,.57+.06*cos(5.*a))
  var q:=Vector3(cos(a),sin(a),0.)
  bead(p,Vector3(.18,.255,.275),loam.lightened(rng.randf_range(.04,.28)),Basis(Vector3.BACK,a))
  bead(p+q*.165,Vector3(.13,.27,.37),moss.lightened(.18*sin(a)),Basis(Vector3.BACK,a))
  if i%2:leaves(p+q*.21,.37)
 for s in [-1.,1.]:
  var root:=Vector3(.97*s,-.16,.75)
  for i in 8:
   var a:=i*.19
   var end:=Vector3(s*.88*cos(a),.86*sin(a),.83-.26*a)
   sprig(root,end,.085,bark.lightened(.025*i));root=end
  for i in 4:
   var p:=Vector3(s*(.69+.18*i),0.,1.03+.17*sin(i*3.7))
   bead(p,Vector3(.18,.14,.24),ink.lerp(Color("eb9781"),rng.randf_range(.13,.59)))
   leaves(p,.38)
   if i%2:flower(p+Vector3.UP*.05,rng.randf_range(.27,.57),Color("ffc563"))
 for i in 7:
  var p:=Vector3((i-3)*.23,.97-absf(i-3.)*.052,-.18+.14*sin(i))
  leaves(p,.28)
  if i%2==0:flower(p,.23+.19*sin(.47*i),Color("ffd3b4"))
 for i in 15:
  var a:=rng.randf_range(-.45,.45)
  sprig(Vector3(a,.051,.61),Vector3(a+.14,.03,.96+.22*rng.randf()),.03,straw)
 anchor=Vector3(0,.64,.77)
 gate=Vector3(0,0,1.09)

func basket()->void:
 # Split roots and a forked branch hold a hand-woven bowl of reeds.
 for i in 7:
  var a:=i*TAU/7.
  var end:=Vector3(cos(a),0.,sin(a))*(1.+rng.randf()*.24)
  sprig(Vector3.UP*.58,end-Vector3.UP*.14,.18,bark.lightened(.032*i))
  leaves(end*.84,.56)
  if i%2:flower(end,.45,Color("ff9786"))
 for s in [-1.,1.]:
  var p:=Vector3(s*.28,-.21,-.12)
  for i in 5:
   var q:=Vector3(s*(.39+.09*sin(1.4*i)),i*.23+.11,.03+.18*sin(s+i*.9))
   sprig(p,q,.26-i*.022,bark.lightened(.03*i));p=q
  var base:=Vector3(.43*s,.52,-.1)
  var tip:=Vector3(1.21*s,.91,-.38)
  sprig(base,tip,.094,bark);leaves(tip,.68)
  sprig(tip,tip+Vector3(.07*s,.48,-.27),.05,bark)
  leaves(tip+Vector3(.07*s,.48,-.27),.49)
 bead(Vector3.UP*.97,Vector3(.85,.24,.83),Color("714034"))
 bead(Vector3.UP*1.12,Vector3(.71,.11,.68),straw)
 # Uneven lining inside the rim and paired strands following the weave.
 for i in 34:
  var angle:=i*2.4
  var rim:=Vector3(cos(angle),0.,sin(angle))
  var out:=rng.randf_range(.33,.67)
  var at:=rim*out+Vector3.UP*(1.216-.07*out*out)
  sprig(at,at+rim.cross(Vector3.UP)*.22+Vector3.UP*rng.randf_range(-.035,.06),.021,straw.lightened(rng.randf_range(-.32,.36)))
 for k in 5:
  var radius:=.63+.041*k
  for j in 16:
   var a:=(j+.38*k)*TAU/16.
   var p:=Vector3(radius*cos(a),.93+.083*k+sin(5.*a+k*PI)*.041,radius*sin(a))
   var dye:=bark.lerp(straw,rng.randf_range(.09,.46)+k*.1)
   bead(p,Vector3(.073,.071,.25),dye,Basis(Vector3.UP,-a))
   if k in [1,3,4]:
    var outer:=Vector3(cos(a),.1,sin(a))
    var axis:=outer.cross(Vector3.UP)
    var piece:=p+outer*.064
    var tilt:=.042*cos(5.*a+k*PI)
    sprig(piece-axis*.19-Vector3.UP*tilt,piece+axis*.19+Vector3.UP*tilt,.022,dye.lightened(.21))
   if k==4 and j%3==0:
    var edge:=p+Vector3(.24*cos(a),.095,.24*sin(a))
    sprig(p,edge,.027,straw);leaves(edge,.24)
 if stage:
  var egg:=Vector3(0.,1.43,.13)
  bead(egg,Vector3(.193,.278,.19),Color("b4ffdb"),Basis(Vector3.BACK,-.19))
  for i in 7:
   var a:=i*2.4
   bead(egg+Vector3(.162*cos(a),.11*sin(a*3.),.167*sin(a)),Vector3.ONE*.039,Color("489398"))
 anchor=Vector3(0,1.15,.72)
 gate=Vector3.UP*1.21

func grow(id:String,family:Dictionary,tint:Color)->void:
 founder=family.parent;kind=family.kind
 stage=int(kind==Family.NEST and family.age in [1,2,3])
 rng.seed=id.hash()
 moss=moss.lerp(tint,.55)
 if kind==Family.NEST:basket()
 else:tunnel()
 assemble()
