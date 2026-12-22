# SPDX-License-Identifier: GPL-3.0-or-later
extends "formation_mesh.gd"
## The shell is continuous from the two shore lips down to the far wall.
## One batch for opaque rock, luminous colonies and the recessed lake surface.
const Shell=preload("res://scripts/hollow_formation.gd")
const STONE:=Color("25213f")
const SAND:=Color("6f688b")
const N:=32
var shell:Shell
var glow:Color
var bloom:Color

func strip(a:Vector3,b:Vector3,c:Vector3,d:Vector3,low:Color,high:Color) -> void:
 var row:=PackedVector3Array([a,b]);var next:=PackedVector3Array([c,d])
 for p in row:vertex(p,low)
 for p in next:vertex(p,high)
 join_rows(row,next,false,true)

func gates() -> void:
 var mouth:=shell.MOUTH
 var x:=shell.MID
 var y:=shell.point(0.,0.).y
 var top:=shell.roof(0.,0.).y
 strip(Vector3(x-10.,top,mouth),Vector3(x+10.,top,mouth),Vector3(x-10.,0.,mouth),Vector3(x+10.,0.,mouth),STONE,SAND)
 var shaft:=shell.key==Shell.Kiln.TAG
 var end_z:=mouth+4. if shaft else mouth
 strip(Vector3(x-2.,0.,end_z),Vector3(x+2.,0.,end_z),Vector3(x-2.,0.,shell.LIP),Vector3(x+2.,0.,shell.LIP),SAND,Color("88a573"))
 if not shaft:
  strip(Vector3(x-2.,top,mouth),Vector3(x+2.,top,mouth),Vector3(x-2.,y,mouth),Vector3(x+2.,y,mouth),STONE,STONE)
 for side in [-1.,1.]:
  var p:=shell.point(side*.2,0.)
  var q:=shell.point(side,0.)
  var end:=shell.MOUTH-shell.LIP
  strip(p,q,shell.point(side*.2,end),shell.point(side,end),SAND,Color("aba892"))
  for u in [side*.2,side]:
   var low:=shell.point(u,0.)
   var high:=shell.point(u,end)
   # The side walls taper to the entrance.
   for v in [low,high,Vector3(low.x,0.,low.z)]:
    pen.add_index(count);vertex(v,STONE.lerp(SAND,(v.y-y)/-y));faces.append(v)
   tube([low+U*.22,high+U*.22],[.12,.17],glow,bloom,5,1.3)
   for i in 6:
    var at:=low.lerp(high,.1+i*.145)
    cap(at+Vector3.RIGHT*(-side if absf(u)>.5 else side)*.32,.6+random.randf()*.54,glow)
   var lip:=high-Vector3.BACK*.7
   tube([lip-U*.5,lip+U*1.6,lip+U*2.],[.58,.35,.09],STONE,glow,6,.95)

func hall() -> void:
 var floor_row:=PackedVector3Array();var roof_row:=PackedVector3Array()
 var prior:=0
 for i in roundi(shell.length/shell.STRIDE)+1:
  var d:=i*shell.STRIDE
  var offset:=count
  var bottom:=PackedVector3Array();var ceiling:=PackedVector3Array()
  for k in N+1:
   var u:=2.*k/N-1.
   var p:=shell.point(u,d)
   var q:=shell.roof(u,d)
   bottom.append(p);ceiling.append(q)
   var track:=1.-smoothstep(.03,.24,absf(absf(u)-.6))
   var tint:=STONE.lerp(SAND,.37+track*.58).lerp(glow,.29*(1.-smoothstep(1.,1.36,shell.basin(u,d))))
   vertex(p,tint)
  if i>0:join_rows(floor_row,bottom,false,true,prior)
  for k in N+1:
   var u:=float(k)/N
   vertex(ceiling[k],STONE.lerp(bloom,.07+.035*sin(28.*u+d*.33)))
  if i>0:
   join_rows(roof_row,ceiling,false,true,prior+N+1)
   for k in [0,N]:
    strip(floor_row[k],bottom[k],roof_row[k],ceiling[k],SAND.lerp(glow,.13),STONE)
  floor_row=bottom;roof_row=ceiling
  prior=offset
 for k in N:
  strip(floor_row[k],floor_row[k+1],roof_row[k],roof_row[k+1],STONE.lerp(glow,.17),STONE)
 for band in shell.lakes:
  var last:=PackedVector3Array()
  for i in 23:
   var d:float=band.x+band.y*(i-11)*.11
   var row:=PackedVector3Array()
   for side in [-.50,.50]:
    var p:=shell.point(side,d)
    p.y=-shell.depth-.25
    row.append(p);vertex(p,glow,Vector2(1.,0.))
   join_rows(last,row,false,false)
   last=row

func cap(p:Vector3,h:float,color:Color) -> void:
 var tilt:=fan(random.randf()*TAU)*h*.14
 var top:=p+U*h+tilt
 tube([p-U*.24,p+U*h*.51,top],[.12*h,.06*h,.1*h],STONE,color,6,.26)
 tube([top-U*h*.08,top,top+U*h*.16,top+U*h*.19],[h*.12,h*.46,h*.23,h*.015],color,color.lerp(STONE,.54),10,.78)
 tube([top-U*h*.05,top-U*h*.022],[h*.35,h*.45],color,color.lightened(.28),10,1.65)

func flute(p:Vector3,h:float,r:float,color:Color) -> void:
 var lean:=fan(random.randf()*TAU)*h*.13
 var tip:=p+U*h+lean
 tube([p-U,tip-U*h*.31,tip,tip+U*r*.84],[r,r*.84,r*.7,r*.06],STONE,color,6,.58)
 tube([tip-U*r*.47,tip-U*r*.36],[r*.78,r*.8],color,color.lightened(.33),6,1.4)

func habitat() -> void:
 for i in 110:
  var d:=random.randf_range(4.,shell.length-2.)
  var u:=random.randf_range(.83,.99)*(-1. if i%2 else 1.)
  var p:=shell.point(u,d)
  var h:=shell.roof(u,d).y-p.y
  var c:=glow if i%3 else bloom
  if i%4==0:
   var size:=h*random.randf_range(.64,.97)
   tube([p-U*3.,p+U*size*.55,p+U*size],[1.45,1.12,.31],STONE,SAND.darkened(.38),6)
  elif i%3==0:flute(p,random.randf_range(1.2,4.8),.65,c)
  else:
   for j in 3:cap(p+fan(j*2.)*.58,random.randf_range(.52,2.9),c)
 for i in 144:
  var d:=random.randf_range(9.,shell.length-2.)
  var u:=random.randf_range(-.98,.98)
  var p:=shell.roof(u,d)
  var h:=(p.y-shell.point(u,d).y)*random.randf_range(.09,.49)
  var tip:=p-U*h
  if i%3:
   tube([p+U*2.,p-U*h*.3,tip],[1.17,.77,.04],STONE,SAND.darkened(.35),5)
  else:
   var c:=glow if i%2 else bloom
   tube([p+U,p-U*h*.5+Vector3.LEFT*.18,tip],[.13,.068,.03],STONE,c,4,.7)
   tube([tip+U*.36,tip,tip-U*.32],[.04,.21,.02],c,c.lightened(.25),6,1.4)
 for band in shell.lakes:
  for i in 48:
   var a:=TAU*i/48.
   var p:=shell.point(.43*cos(a),band.x+band.y*sin(a))
   if p.distance_to(shell.samples["spring-eye"])<3.:continue
   cap(p,random.randf_range(.3,.94),bloom if i%4 else glow)
 var group:Vector3=shell.samples["lantern-cap"]
 cap(group,2.7,bloom)
 for i in 6:cap(group+fan(i)*1.1,random.randf_range(.5,1.6),bloom)
 Target.attach(shell.frame,"lantern-cap",group+U*2.67)
 var spring:Vector3=shell.samples["spring-eye"]
 spring.y=-shell.depth-.18
 var loop:=[];var radii:=[]
 for i in 25:
  loop.append(spring+fan(TAU*i/24.)*.91);radii.append(.065)
 tube(loop,radii,glow,glow.lightened(.32),5,1.6)
 for i in 9:
  var p:=spring+fan(i*2.4)*random.randf_range(.16,.66)+U*random.randf_range(.24,1.45)
  tube([p-U*.09,p,p+U*.09],[.01,.063,.01],glow,glow.lightened(.5),5,1.8)
 Target.attach(shell.frame,"spring-eye",spring+U*.44)
 var stone:Vector3=shell.samples["choir-stone"]
 for i in range(-4,5):flute(stone+Vector3(i*.68,0.,-.22*absf(i)),4.5-.71*absf(i),.47,bloom if i%2 else glow)
 Target.attach(shell.frame,"choir-stone",stone+U*1.72)

func build(parent:Node3D,shape:Shell,layer:int) -> void:
 shell=shape;plan=shape;glow=shell.pigment;bloom=shell.secondary
 random.seed=int(shell.sample("habitat")*2147483647.)
 shell.frame=Node3D.new();shell.frame.name="HollowIsland";parent.add_child(shell.frame)
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 gates();hall();habitat()
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/hollow_cavern.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("mineral",glow)
 mat.set_shader_parameter("spores",bloom)
 finish_mesh(layer,mat,220.)
