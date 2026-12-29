# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Built into the apron instead of a freestanding collision obstacle. The
## paired ripple, copper ring and three flowing lines recur in every basin.
const Form=preload("../lumi_vessels.gd").Form
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const BLUE:=Color("50d3c7")
const BONE:=Color("fff3c2")
const BRASS:=Color("d38750")
const PATINA:=Color("33797a")
const TIRE:=Color("152b36")

static func location(role:String)->Vector3:
 match role:
  "port":return Vector3(10.18,0.,-2.53)
  "dam","drive":return Vector3(-3.26,0.,6.34)
 return Vector3(5.83,0.,-4.22)

static func shape(shore,role:String)->MeshInstance3D:
 var g:=Form.new()
 var center:=location(role)+U*.068
 g.hoop(center,X*1.08,Z*1.08,.042,TIRE,.08,.08,48)
 g.hoop(center+U*.028,X*1.05,Z*1.05,.019,BRASS,.32,.42,48)
 g.hoop(center,X*.86,Z*.86,.033,BLUE,1.14,.2,48)
 for i in 16:
  var b:=Basis(U,TAU*i/16.)
  g.box(center+b.z*.947,Vector3(.025,.019,.061 if i%4==0 else .038),BONE,.42,b)
 for d in [-1,0,1]:
  var line:=PackedVector3Array()
  for i in 17:
   var a:=float(i-8)/8.
   line.append(center+X*(a*.576)+Z*(.223*d-.079*sin(PI*a)))
  g.pipe(line,.033,BONE if d==0 else BLUE,1.27)
 var node:MeshInstance3D=shore.mesh(g,"WaterworksLift")
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return node

