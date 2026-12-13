# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_masonry.gd"
## The whole vault uses one render mesh and a separate walkable shell.
const Fold=preload("res://scripts/fold_space.gd")
const R:=Fold.RADIUS
var field:Fold

func bridge(p:Vector3,leg:Dictionary) -> void:
 var basis:=Basis(Z,leg.face*Fold.QUARTER)
 var up:=basis.y;var side:=basis.x
 var start:=p-up*R
 var length:float=leg.length
 var centre:=start-Z*length*.5
 block(centre-up*.53,Vector3(5.3,1.06,length),INK,true,0.,basis)
 var n:=int(length/2.)
 for i in n:
  var a:=start-Z*(2.*i+1.)
  block(a-up*.077,Vector3(5.24,.2,1.97),tile if i%4 else SLATE,false,0.,basis)
  for signum in [-1.,1.]:
   var rim:Vector3=a+side*signum*2.39
   block(rim,Vector3(.21,.09,1.99),BRONZE,false,0.,basis)
   block(rim-side*.27*signum,Vector3(.064,.08,1.82),glow,false,1.5,basis)
   if i>1 and i<n-2:
    block(rim+up*.46,Vector3(.14,.98,.16),tile,false,0.,basis)
    block(rim+up*.94,Vector3(.16,.09,2.),gold,false,0.,basis)
    rod(a-up*1.9,rim,.25,.24,BRONZE)
  if i%3==2:
   for signum in [-1.,1.]:
    rod(a+up*.03+side*signum*.62,a+up*.03-Z*.45,.093,.055,gold,false,.86)
 var axis:=p-Z*length*.5
 for signum in [-1.,1.]:
  var rib:Vector3=axis+Z*signum*length*.23
  arc(rib,side,up,R+2.,0,TAU,.69,SLATE)
  arc(rib,side,up,R+1.24,0,TAU,.086,glow,1.28)
 match leg.kit:
  0:
   # A broken iris. Its blades never enter the usable cylinder.
   for j in 19:
    var rot:=basis*Basis(Z,TAU*j/19.)
    var tip:=axis+rot.x*11.7
    var end:=axis+rot.x*15.7+rot.y*3.+Z*sin(j*.8)*5.
    rod(tip,end,2.42,.7,stone if j%4 else BRONZE)
    rod(tip,tip+rot.y*1.64,.12,.28,gold,false,.94)
   arc(axis,side,up,11.,-.8,5.3,.24,BRONZE)
  1:
   # Tuned ribs run the length of the gallery.
   for i in 15:
    var angle:=PI*i/14.
    var v:=side*cos(angle)+up*sin(angle)
    var top:=axis+v*11.
    var foot:=top-v*(2.+sin(angle)*4.)+Z*cos(i*1.94)*3.
    tube([top,foot,foot-v*.82],[.76,.53,.08],tile,gold,7,.32)
    rod(foot-v,foot-v*1.55,.1,.1,glow,false,1.55)
  2:
   for j in 5:
    var pivot:=axis+up*3.+Z*(j-2)*.96
    arc(pivot,side.rotated(up,j*.7),up,4.8+j*.43,.9*j,5.4+.9*j,.14,gold if j%2 else glow,.75)
   tube([axis,axis+up*3.,axis+up*6.],[.03,1.35,.03],glow,gold,8,1.3)

func joint(p:Vector3,index:int) -> void:
 for i in 4:
  var basis:=Basis(Z,i*Fold.QUARTER)
  var side:=basis.x;var up:=basis.y
  var base:=p-up*R
  var powered:bool=(index>0 and field.legs[index-1].face==i) or (index<field.legs.size() and field.legs[index].face==i)
  block(base-up*.31,Vector3(7.,.62,7.8),tile if powered else INK,true,0.,basis)
  for j in 3:arc(base+up*.08,side,Z,1.46+.29*j,0.,TAU,.056,gold if j==1 else glow,.82 if powered else .15)
  for signum in [-1.,1.]:
   var start:Vector3=base+side*signum*3.24
   var end:Vector3=start+up*2.6+side*signum*3.75
   rod(start,end,.44,.98,stone)
   rod(start-Z*1.58,end-Z*1.58,.19,.4,BRONZE)
   rod(start+up*.3,end+up*.3,.12,.15,glow,false,.84)
 for j in [-1.,1.]:
  arc(p+Z*j*3.48,X,U,R+1.37,0.,TAU,.66,BRONZE)
  arc(p+Z*j*3.48,X,U,R+.63,0.,TAU,.099,gold,1.4)
 if index!=0 and index!=field.legs.size():return
 var signum:float=1. if index==0 else -1.
 var centre:=p+Z*signum*3.95
 for i in 8:
  var rot:=Basis(Z,i*PI/4.)
  rod(centre+rot.x*6.,centre+rot.x*14.+Z*signum*4.,.73,2.,tile)
  arc(centre,X,U,4.+i*.34,i*.47,i*.47+4.3,.13,glow if i%2 else gold,.79)
 var orientation:int=field.legs[0 if index==0 else -1].face
 var door:=p-Basis(Z,Fold.QUARTER*orientation).y*(R-2.26)+Z*signum*2.95
 for j in 4:arc(door+Z*j*signum*.29,X,U,2.22-.15*j,.7*j,.7*j+5.6,.11,glow if j%2 else gold,1.16)

func build(shape:Fold,layer:int) -> void:
 field=shape
 stone=Color("bd9a72");gold=Color("ffce74")
 tile=Color("604569" if shape.archive else "225069")
 glow=Color("fa96e0" if shape.archive else "82fff4")
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var depth:float=-shape.nodes[shape.legs.size()].p.z
 for i in 20:
  var v:=Basis(Z,TAU*i/20.)
  var a:=v.x*(16.+4.*shape.sample("rib/"+str(i)))
  var b:=a.rotated(Z,.55)-Z*depth
  rod(a,b,1.43,.97,tile)
  rod(a*.94,b+v.x*(-1.),.1,.08,gold if i%3 else glow,false,.88)
 for i in shape.legs.size()+1:
  var p:Vector3=shape.nodes[i].p
  joint(p,i)
  if i<shape.legs.size():bridge(p,shape.legs[i])
 var rotation:=Basis(Z,shape.legs[-1].face*Fold.QUARTER)
 var sample_pos:=rotation*(shape.sample_at-U*R)
 tube([sample_pos-rotation.y,sample_pos,sample_pos+rotation.y],[.01,.58,.01],gold,glow,8,1.4)
 Target.attach(shape.rolling,"fold-"+shape.key,sample_pos)
 var material:=ShaderMaterial.new()
 material.shader=preload("res://shaders/city_shard.gdshader")
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 material.set_shader_parameter("resonance",glow)
 material.set_shader_parameter("light_filter",Vector3(.57,.61,.71))
 plan={"frame":shape.rolling}
 finish_mesh(layer,material)
