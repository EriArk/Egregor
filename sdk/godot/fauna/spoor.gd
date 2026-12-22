# SPDX-License-Identifier: GPL-3.0-or-later
extends "colony.gd"
## +Z is the animal's direction of travel. Each set of marks shares a
## single mesh and material. No colliders or per-frame terrain queries.
var stamp:=0.
var species:=""
var mark:Marker3D

func build_prints(style:String)->void:
 var earth:=Color("39273a")
 var rim:=Color("b99566")
 for side in [-1.,1.]:
  var p:=Vector3(.137*side,0.,.14*side)
  if style=="snake":
   for n in 8:
    var at:float=float(n)*.33+side*1.32
    var x:=Vector3(sin(at*2.4)*.127,0.,at*.18-.21)
    bead(x,Vector3(.044,.013,.059),earth)
   break
  elif style=="hare":
   bead(Vector3(side*.094,0.,.11),Vector3(.041,.015,.111),earth)
   bead(Vector3(side*.036,0.,-.089+.048*side),Vector3(.034,.013,.049),earth)
  elif style=="fox":
   bead(p,Vector3(.074,.015,.065),earth)
   for j in 4:
    var q:=p+Vector3.RIGHT.rotated(Vector3.UP,-.46-.724*j)*.105
    bead(q,Vector3(.029,.013,.034),earth)
    bead(q+Vector3.BACK*.039,Vector3(.009,.01,.019),rim)
  elif style=="owl":
   for angle in [-.64,0.,.64]:
    sprig(p,p+Vector3.BACK.rotated(Vector3.UP,angle)*.164,.017,earth)
   sprig(p,p-Vector3.BACK*.068,.012,earth)
  else:
   for toe in [-1.,1.]:
    bead(p+Vector3.RIGHT*toe*.041,Vector3(.036,.014,.102),earth,Basis(Vector3.UP,-.15*toe))
   bead(p-Vector3.BACK*.118,Vector3(.053,.012,.023),rim)
 assemble()
 var surface:=get_child(0) as MultiMeshInstance3D
 surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func bearing(camera:Camera3D)->String:
 var v:=global_basis.z
 var heading:=atan2(v.dot(camera.global_basis.x),-v.dot(camera.global_basis.z.slide(Vector3.UP).normalized()))
 return ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(heading/(PI/4.)),8)]
