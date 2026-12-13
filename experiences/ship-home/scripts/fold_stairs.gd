# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_masonry.gd"
## Fixed world-up annexes are separate from the rotating cylinder.
const Fold=preload("res://scripts/fold_space.gd")
var field:Fold

func gateway(p:Vector3,normal:Vector3,tone:Color,scale:float) -> void:
 var side:=U.cross(normal)
 var hub:=p+U*scale
 for i in 3:
  var phase:=float(i)*1.71
  arc(hub+normal*i*.09,side,U,scale*(1.+.12*i),phase,phase+5.77,.074 if i!=1 else .2,tone if i!=1 else BRONZE,.98 if i!=1 else .14)
 for i in 12:
  var spoke:=side.rotated(normal,i*TAU/12.)
  rod(hub+spoke*scale*.81,hub+spoke*scale*.96,.059,.061,tone,false,.7)
 for i in [-1.,1.]:
  var foot:Vector3=p+side*scale*.92*i
  tube([foot-U*.28,foot+U*.6,foot+U*scale*1.71],[.32,.2,.04],tile,gold,6)
 arc(p+U*.054,X,Z,scale*.85,0.,TAU,.054,tone,1.)

func ramp(path:PackedVector3Array) -> void:
 var a:=path[1];var b:=path[-2]
 var flat:=Vector3(b.x-a.x,0.,b.z-a.z)
 var d:=flat.normalized();var side:=U.cross(d)
 # One continuous walk plane. Treads are visual only, never snag the capsule.
 var v:=side*2.06
 var foot:=a-d*.04;var end:=b+d*.04
 quad(foot+v,foot-v,end-v,end+v,INK,true)
 var n:=ceili(flat.length()/.57)
 for j in n:
  var point:=a.lerp(b,(j+.5)/n)
  block(point-U*.142,Vector3(4.16,.325,flat.length()/n+.01),tile if j%5 else stone,false,0.,Basis(side,U,d))
  for s in [-1.,1.]:
   var rim:Vector3=point+v*s*.87
   rod(rim-U*.05-side*.15,rim-U*.05+side*.15,.53,.17,gold,false,.66)
 for s in [-1.,1.]:
  var edge:Vector3=side*s*2.09
  rod(a+edge-U*.49,b+edge-U*.49,.27,1.,SLATE)
  rod(a+edge+U*.93,b+edge+U*.93,.12,.11,BRONZE)
  rod(a+edge+U*.99,b+edge+U*.99,.063,.055,glow,false,1.1)
  for j in 7:
   var post:=a.lerp(b,j/6.)+edge
   rod(post-U*.08,post+U*.92,.113,.127,stone)

func spindle(o:Vector3,rad:float,phase:float) -> void:
 var north:=X.rotated(U,phase)
 for j in 5:
  var v:=north.rotated(U,j*.62)
  arc(o,v,U,rad*(1.+j*.13),.48*j+phase,5.39+.48*j+phase,.048*rad,BRONZE if j%2 else glow,.67 if j%2==0 else .12)
 for j in 12:
  var v:=X.rotated(U,j*PI/6.)
  var tip:=o+v*rad*1.81
  tube([o+v*rad*1.44,tip,tip+v*rad*.26],[.03,rad*.086,.01],gold,glow,5,.7)
 tube([o-U*rad*1.3,o-U*rad*.28,o+U*rad*.28,o+U*rad*1.3],[.01,.5*rad,.5*rad,.01],glow,gold,7,1.05)

func stairs(wing:Dictionary) -> void:
 var run:Array=wing.run
 var top:Vector3=field.nodes[run.back()].p
 var core:Vector3=wing.base+U*top.y*.5
 spindle(core,3.23,wing.sign*.7)
 for j in [-1.,1.]:
  var tip:Vector3=core+U*21.*j
  tube([tip,tip-U*j*10.,core+U*j*5.],[2.71,1.44,.12],SLATE,gold,8)
  for i in 6:
   var h:Vector3=core+U*(5.+pow(i,1.32))*j
   arc(h,X,Z,1.1+i*.52,0.,TAU,.17,gold if i%2 else glow,.48)
 for i in run.size():
  var id:int=run[i]
  var p:Vector3=field.nodes[id].p
  var dir:Vector3=wing.base.direction_to(p-U*p.y)
  block(p-U*.42,Vector3(5.8,.84,5.8),tile,true)
  tube([p-U*.55,p-U*1.32,p-U*4.2],[2.93,2.23,.21],SLATE,BRONZE,8)
  arc(p+U*.05,X,Z,2.52,0.,TAU,.055,gold,.55)
  if i==0 or i==run.size()-1:
   var disp:=Z
   if i>0:
    disp=p-field.nodes[run[-2]].p;disp.y=0.;disp=disp.normalized()
   gateway(p+disp*1.08,disp,Fold.EXIT_TINT if i==0 else gold,1.41)
  elif id==wing.seal:
   for j in 4:
    var axis:=X.rotated(U,PI*.5*j)
    rod(p+axis*1.49+U*.07,p+axis.rotated(U,PI*.5)*1.49+U*.07,.062,.073,glow,false,1.27)
   tube([p+dir*2.41,p+dir*2.41+U,p+dir*2.41+U*2.18],[.21,.45,.01],stone,glow,5,.8)
 # Broken balconies spiral past the landings without covering the walk surfaces.
 for i in 26:
  var phi:=TAU*i/26.
  var radial:=X.rotated(U,phi)
  var pos:=core+radial*(23.+2.*cos(i*3.))+U*(sin(phi*3.+.78)*9.)
  var head:=pos+U*(12.+cos(i*2.)*7.)+radial*3.
  tube([pos-U*23.,pos,head],[.15,2.7,.55],INK,tile,5)
  rod(pos-radial*2.31,head-radial*.54,.1,.19,glow,false,.8)
  if i%3==0:arc(pos,X.rotated(U,phi+PI*.5),U,3.64,0.,PI,.54,stone)

func observatory(wing:Dictionary,n:int) -> void:
 var p:Vector3=field.nodes[wing.hall].p
 var base:=p-Z*4.
 for i in 2:arc(base+U*.115,X,Z,1.34+i*.22,0.,TAU,.075,glow,1.)
 block(base-U*.53,Vector3(14.,1.06,14.),tile,true)
 # The arrival marker lies flat so the chase camera can look through it.
 for j in 3:
  arc(p+U*(.08+j*.033),X,Z,1.42+j*.2,j*1.6,j*1.6+5.86,.056,Fold.EXIT_TINT,.98)
 for s in [-1.,1.]:
  var post:Vector3=p+X*s*1.98
  tube([post,post+U*.5,post+U*.9],[.25,.14,.035],BRONZE,Fold.EXIT_TINT,6,.48)
  rod(p+Z*1.26+U*.12,p+Z*.71+X*s*.53+U*.12,.13,.08,Fold.EXIT_TINT,false,1.1)
 var dial:=base+U*2.7
 spindle(dial,1.34,wing.sign*.85)
 Target.attach(field.frame,field.record_id(n),dial)
 for i in 7:
  var r:=2.+i*.64
  arc(base+U*.045,X,Z,r,i*.85,i*.85+5.69,.064,gold if i%3 else glow,.68)
  arc(dial-Z*5.4,X,U,r*1.54,i*.92,i*.92+4.78,.25 if i%2 else .083,tile if i%2 else gold,.46)
 for i in 28:
  var v:=Z.rotated(U,TAU*i/28.)
  var foot:=base+v*(10.+.8*cos(i*3.))
  var tip:=foot+U*(9.+cos(i*1.85)*3.)-v*2.
  tube([foot-U*11.,foot,tip,tip-v*3.],[.52,1.36,.65,.05],SLATE,stone,6)
  rod(foot-v*1.35,tip-v*.68,.093,.14,glow,false,1.)
  var ray:=X.rotated(Z,TAU*i/28.)
  rod(dial-Z*5.+ray*5.,dial-Z*5.+ray*(6. if i%4 else 7.),.12,.15,gold,false,.88)

func build(shape:Fold,layer:int) -> void:
 field=shape
 gold=Color("ffe396");stone=Color("bf8b66")
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 for n in shape.wings.size():
  var wing:=shape.wings[n]
  tile=Color("23546a" if n==0 else "603a6a")
  glow=Color("71ebff" if n==0 else "f791ff")
  for id:int in wing.ends:
   var outward:Vector3=X*wing.sign
   gateway(shape.nodes[id].p+outward*.23,outward,gold if id==wing.ends[0] else Fold.EXIT_TINT,1.19)
  stairs(wing);observatory(wing,n)
  for span in shape.spans:
   if span.kind=="stairs" and shape.rooms[span.a]==n:ramp(span.points)
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/city_shard.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("resonance",glow)
 mat.set_shader_parameter("light_filter",Vector3(.62,.68,.78))
 plan={"frame":shape.frame}
 finish_mesh(layer,mat)
