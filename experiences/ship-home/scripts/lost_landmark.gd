# SPDX-License-Identifier: GPL-3.0-or-later
extends "formation_mesh.gd"
## Geometry is resolved only for this captain's extra signal.
var ink:Color

func rod(a:Vector3,b:Vector3,w:=.06) -> void:
 tube([a,b],[w,w],ink.darkened(.4),ink,7,1.)

func arc(p:Vector3,r:float,vertical:=false,sweep:=TAU,w:=.07) -> void:
 var path:=[]
 var widths:=[]
 for i in 33:
  var v:=fan(i*sweep/32.)*r
  path.append(p+(Vector3(v.x,v.z,0.) if vertical else v))
  widths.append(w)
 tube(path,widths,ink,ink.lightened(.32),7,2.)

func build(e:Dictionary) -> ArrayMesh:
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 ink=e.tint
 match e.key:
  "bell":
   rod(Vector3(-1.3,1.7,0),Vector3(1.3,1.7,0))
   for side in [-1,1]:
    var p:=Vector3(side*1.3,-.6,0)
    rod(p-U*.25,p+U*2.3)
    for i in 7:arc(p+U*i*.22,.95-.26*sqrt(i))
  "fruit":
   rod(-U*2.,U)
   for i in 11:
    var p:=fan(2.4*i)*(2.-i*.11)+U*(i*.25-.6)
    rod(-U+p.y*U,p)
    arc(p-U*.27,.32,true)
  "rain":
   arc(Vector3.ZERO,1.3,true,TAU,.15)
   for i in 19:
    var p:=fan(i*2.4)*(.7+i*.08)+U*cos(i*3.)
    rod(p-U,p+U*(.4+i*.05),.036)
  "stars":
   for i in 5:
    arc(U*(i*.37-.8),.6+i*.36)
    arc(fan(i*2.4)*(.6+i*.36)+U*(i*.37-.8),.22,true)
   arc(Vector3(2.9,1.3,0),.18,true)
  "nursery":
   for i in 7:
    var p:=fan(i*TAU/7.)*1.9
    arc(p,.64,true,-PI,.13)
    rod(p,U*2.,.025)
  "boats":
   for i in 6:
    var p:=Vector3(i%3*1.8-1.8,0,floori(i/3.)*2.-1.)
    rod(p-U*.35,p+U*1.5)
    rod(p+U*1.5,p+Vector3(.64,.22,0))
    rod(p+Vector3(.64,.22,0),p+U*.22)
    arc(p,.71,true,-PI)
  "foot":
   for i in 19:
    var v:=fan(i*.32)
    var p:=U*(i-9)*.22
    rod(p+v*.62,p+v*1.9,.13)
    rod(p+v*1.9,p+v*1.9+U*.6,.026)
  "window":
   for i in [-1,0,1]:
    rod(Vector3(i*1.5,-2,0),Vector3(i*1.5,2,0))
    rod(Vector3(-1.5,i*2,0),Vector3(1.5,i*2,0))
   arc(Vector3(.72,.9,-.5),.42,true)
 return pen.commit()
