# SPDX-License-Identifier: GPL-3.0-or-later
extends "formation_mesh.gd"
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const INK:=Color("182336")
const SLATE:=Color("37405b")
const BRONZE:=Color("ba854d")
var stone:Color
var tile:Color
var glow:Color
var gold:Color
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,solid:=false,shine:=0.) -> void:
 var start:=count
 for p in [a,b,c,d]:vertex(p,tint,Vector2(0.,shine))
 for i in [0,1,2,0,2,3]:pen.add_index(start+i)
 if solid:faces.append_array(PackedVector3Array([a,b,c,a,c,d]))

func block(p:Vector3,size:Vector3,color:Color,solid:=false,shine:=0.,basis:=Basis.IDENTITY) -> void:
 var x:=basis.x*size.x*.5;var y:=basis.y*size.y*.5;var z:=basis.z*size.z*.5
 var foot:=p-y;var start:=count
 var outline:=PackedVector3Array([foot-x-z,foot+x-z,foot+x+z,foot-x+z])
 var top:=PackedVector3Array()
 for v in outline:top.append(v+2.*y)
 var uv:=Vector2(0.,shine)
 for v in outline:vertex(v,color.darkened(.19),uv)
 for v in top:vertex(v,color,uv)
 join_rows(outline,top,true,solid)
 for i in [0,1,2,0,2,3,4,6,5,4,7,6]:pen.add_index(start+i)
 if solid:
  for i in [0,1,2,0,2,3]:faces.append(outline[i])
  for i in [0,2,1,0,3,2]:faces.append(top[i])

func rod(a:Vector3,b:Vector3,width:float,height:float,c:Color,solid:=false,shine:=0.) -> void:
 var dir:=a.direction_to(b)
 var side:=U.cross(dir).normalized()
 if side.length_squared()<.01:side=X
 block((a+b)*.5,Vector3(width,height,a.distance_to(b)),c,solid,shine,Basis(side,dir.cross(side).normalized(),dir))

func arc(center:Vector3,right:Vector3,up:Vector3,r:float,start:float,end:float,thickness:float,c:Color,shine:=0.) -> void:
 var n:=maxi(5,ceili(absf(end-start)*6.))
 var points:=[];var sizes:=[]
 for i in n+1:
  var a:=lerpf(start,end,float(i)/n)
  points.append(center+r*(right*cos(a)+up*sin(a)));sizes.append(thickness)
 tube(points,sizes,c,c,6,shine)
