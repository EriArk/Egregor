# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One instanced cluster per territory, with a separate filament mesh for
## spiders. All points are relative to the surveyed site, +Z is the entrance.
const T=preload("territory.gd")
const Lace=preload("traces.gd")
static var shell:SphereMesh
var pieces:Array[Transform3D]=[]
var tints:Array[Color]=[]
var lanes:Array[PackedVector3Array]=[]
var hubs:=PackedVector3Array()
var kind:=0
var stage:=0
var gate:=Vector3.ZERO
var anchor:=Vector3.ZERO
var ink:=Color("332c49")
var stem:=Color("734459")
var moss:=Color("5e9271")
var light:=Color("fff4ae")
var rng:=RandomNumberGenerator.new()

func bead(p:Vector3,size:Vector3,tint:Color,turn:=Basis.IDENTITY)->void:
 pieces.append(Transform3D(turn*Basis.from_scale(size),p))
 tints.append(tint.srgb_to_linear())

func sprig(a:Vector3,b:Vector3,r:float,tint:Color)->void:
 var stem_axis:=b-a
 if stem_axis.length_squared()<.00001:return
 bead(a.lerp(b,.5),Vector3(r,stem_axis.length()*.61,r),tint,Basis(Quaternion(Vector3.UP,stem_axis.normalized())))

func leaves(p:Vector3,scale_factor:float)->void:
 for i in 5:
  var a:=i*2.4+p.x
  var d:=Vector3(cos(a),.63+.45*sin(a),sin(a))
  sprig(p,p+d*scale_factor,.105*scale_factor,moss.lightened(.075*i))

func burrow()->void:
 # Overlapping ribs converge over a deep, dark alcove.
 bead(Vector3(0,.34,-.47),Vector3(1.34,1.01,1.22),ink)
 bead(Vector3(0,.42,.44),Vector3(.85,.84,.51),Color("241f32"))
 bead(Vector3(0,.32,.62),Vector3(.67,.71,.41),Color("100e1e"))
 for i in 13:
  var a:=PI*i/12.
  var p:=Vector3(1.12*cos(a),1.21*sin(a)-.07,.54+.095*cos(i*3.))
  var r:=rng.randf_range(.32,.46)
  var turn:=Basis(Vector3.BACK,a+.2)
  bead(p,Vector3(r,.347,.69),ink.lerp(Color("887975"),rng.randf_range(.31,.83)),turn)
  if i>1 and i<11:
   bead(p+Vector3.UP*r*.68,Vector3(.33,.14,.59),moss,turn)
   if i%3==0:leaves(p+Vector3.UP*r,.4)
 for side in [-1.,1.]:
  for i in 4:
   var p:=Vector3(side*(.89+.19*i),.028,1.1+.28*sin(i*3.2))
   sprig(p,p+Vector3(side*.067,.35-.056*i,.08),.041,Color("debb94"))
   bead(p+Vector3(side*.067,.35-.056*i,.08),Vector3(.15,.071,.14),Color("f18154"))
  leaves(Vector3(side*1.42,0.,1.),.63)
 gate=Vector3(0.,.1,1.37)
 anchor=Vector3(0,.77,1.02)

func hive()->void:
 var honey:=Color("ffa84c")
 var resin:=Color("994435")
 var skin:=Color("ec8645")
 # A ribbed, hollow paper nest held between two forked roots.
 for side in [-1.,1.]:
  var a:=Vector3(side*1.21,-.31,.18)
  for i in 6:
   var b:=Vector3(side*(.91+.34*sin(.96*i+.52)),.47*i+.25,-.32+.21*cos(.95*i))
   var bark:=ink.lerp(stem,i*.16)
   sprig(a,b,.228-.017*i,bark)
   bead(b,Vector3.ONE*(.173-.011*i),bark)
   if i in [1,4]:sprig(b,Vector3(side*.57,b.y+.32,-.38),.137,bark)
   if i in [1,3,5]:
    var edge:=b+Vector3(.54*side,.35,.23)
    sprig(b,edge,.087,stem);leaves(edge,.51)
   a=b
  leaves(Vector3(side*1.2,.0,.42),.65)
 for i in 11:
  var t:=(i+.56)/11.
  var width:=(.31+.86*pow(sin(t*PI),.68))*(.76+.08*stage)
  var p:=Vector3(.088*sin(t*6.),.55+2.26*t,-.24)
  bead(p,Vector3(width,.38,width*.85),resin.lerp(skin,.23+i*.065),Basis(Vector3.BACK,.13*sin(4.*t)))
  bead(p-Vector3.UP*.06,Vector3(width+.025,.117,width*.86),honey.lerp(skin,.42),Basis(Vector3.BACK,.13*sin(4.*t)))
 for x in range(-2,3):
  for y in range(-1,2):
   if abs(x)==2 and y!=0:continue
   var p:=Vector3(.304*x,1.64+.34*y+.163*posmod(x,2),.63+.07*stage-.072*x*x-.05*y*y)
   var tilt:=Basis(Vector3.UP,.22*x)
   bead(p,Vector3(.19,.193,.154),honey,tilt)
   bead(p+tilt.z*.068,Vector3(.147,.15,.143),ink if x==0 and y==0 else resin,tilt)
   if (x+y)%2:bead(p+tilt.z*.139,Vector3(.098,.11,.079),light,tilt)
 anchor=Vector3(0.,1.64,1.)
 gate=Vector3(0.,.69,1.56)

func silk(anchors:PackedVector3Array)->void:
 var lace:=Lace.new()
 add_child(lace)
 # Suspended between real trunks when available. In an open gap the
 # colony builds a forked shell around an egg nursery.
 var hooks:=PackedVector3Array()
 for i in 4:
  var axis:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/4.+.30)
  var hook:=axis*2.04+Vector3.UP*(2.18+.48*sin(4.21*i))
  var lowest:=0.
  for trunk in anchors:
   var rank:=axis.dot(trunk.normalized())
   if rank>.74 and rank>lowest and trunk.length()<9. and absf(trunk.y)<1.55:
    hook=trunk+Vector3.UP*2.24;lowest=rank
  hooks.append(hook)
  if lowest>0.:continue
  var foot:=axis*1.48-Vector3.UP*.45
  for k in 5:
   var end:=axis*(1.42+.65*sin(k*.64)) + Vector3.UP*((k+1.)*.2*hook.y)
   if k==4:end=hook
   sprig(foot,end,.17-.024*k,ink.lerp(stem,k*.17))
   bead(end,Vector3.ONE*(.136-.02*k),ink.lerp(stem,k*.17))
   if k==3:leaves(end,.48)
   foot=end
 # A mature patch threads the outer canopy, reusing the nearest real
 # trunks. New snares are shootable through the same geometry as the hub.
 var spans:Array[PackedVector3Array]=[]
 for k in range(stage+1):spans.append(PackedVector3Array([hooks[k],hooks[(k+1)%4]]))
 if stage==2:
  for trunk in anchors:
   if trunk.length()<4. or absf(trunk.y)>1.45:continue
   var tip:=trunk+Vector3.UP*2.24
   if hooks.has(tip):continue
   var best:=-1
   var gap:=6.6
   for j in hooks.size():
    var d:=hooks[j].distance_to(tip)
    if d>2. and d<gap:gap=d;best=j
   if best<0:continue
   spans.append(PackedVector3Array([hooks[best],tip]))
   if spans.size()==5:break
 for k in spans.size():
  var a:=spans[k][0]
  var b:=spans[k][1]
  var axis:=b-a
  var normal:=axis.cross(Vector3.UP).normalized()
  lanes.append(PackedVector3Array([a,b]))
  var centre:=a.lerp(b,.44+.065*sin(k))-Vector3.UP*1.08
  hubs.append(centre)
  for j in 15:
   var left:=j*TAU/15.
   var right:=(j+1)*TAU/15.
   var u:=axis*.46*cos(left)+Vector3.UP*1.14*sin(left)
   var v:=axis*.46*cos(right)+Vector3.UP*1.14*sin(right)
   lace.stroke(centre,centre+u,.006,Lace.SILK,normal)
   for n in range(1,8):
    var d:=.14*n
    var mid:=centre+(u+v)*(.46*d)
    lace.stroke(centre+u*d,mid,.004,Lace.SILK,normal)
    lace.stroke(mid,centre+v*d,.004,Lace.DEW,normal)
    if (n+j*3)%11==0:bead(mid,Vector3(.024,.046,.024),Color("99edf1"))
  for tip in [a,b]:
   lace.stroke(centre,tip,.012,Lace.DEW,normal)
   lace.stroke(centre,tip-Vector3.UP*1.97,.009,Lace.SILK,normal)
   lace.stroke(tip,Vector3.UP*3.04,.013,Lace.SILK,normal)
   lace.stroke(tip,Vector3.UP*.23,.007,Lace.SILK,normal)
 lace.finish()
 for i in range(8+stage*3):
  var angle:=i*2.4
  var p:=Vector3(cos(angle)*.54,.31+.64*sin(i)*sin(i),sin(angle)*.54)
  var colour:=Color("6f5d98").lerp(Color("c1e4e4"),rng.randf_range(.18,.87))
  bead(p,Vector3(.24,.43,.24),colour)
  bead(p+Vector3.UP*.09,Vector3(.256,.115,.25),Color("89a3cf"))
  bead(p+Vector3.UP*.331,Vector3(.102,.125,.102),light)
 sprig(Vector3.UP*.37,Vector3.UP*3.14,.02,Lace.DEW)
 gate=Vector3.BACK
 anchor=Vector3.UP*.93

func build(id:String,type:int,level:int,tint:Color,anchors:PackedVector3Array)->void:
 kind=type;stage=level;rng.seed=id.hash()
 moss=moss.lerp(tint,.45)
 match kind:
  T.SILK:silk(anchors)
  T.HIVE:hive()
  T.DEN:burrow()
 assemble()

func assemble()->void:
 if not shell:
  shell=SphereMesh.new()
  shell.radius=1.;shell.height=2.;shell.radial_segments=12;shell.rings=7
  var mat:=StandardMaterial3D.new()
  mat.vertex_color_use_as_albedo=true;mat.roughness=.77
  shell.material=mat
 var batch:=MultiMeshInstance3D.new()
 var models:=MultiMesh.new()
 models.transform_format=MultiMesh.TRANSFORM_3D
 models.use_colors=true
 models.mesh=shell;models.instance_count=pieces.size()
 for i in pieces.size():
  models.set_instance_transform(i,pieces[i])
  models.set_instance_color(i,tints[i])
 batch.multimesh=models
 add_child(batch)
 pieces.clear();tints.clear()

func hit(start:Vector3,end:Vector3)->float:
 var closest:=INF
 for lane in lanes:
  var axis:=lane[1]-lane[0]
  var plane:=Plane(axis.cross(Vector3.UP).normalized(),lane[0])
  var point:Variant=plane.intersects_segment(start,end)
  if point==null:continue
  var xz:=Vector2(axis.x,axis.z)
  var t:=Vector2(point.x-lane[0].x,point.z-lane[0].z).dot(xz)/xz.length_squared()
  if t>=0. and t<=1. and absf(point.y-lane[0].lerp(lane[1],t).y+1.08)<1.26:
   closest=minf(closest,start.distance_to(point))
 return closest
