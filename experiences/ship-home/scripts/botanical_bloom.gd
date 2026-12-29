# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Inspection only. One shared stalk mesh and two head meshes per visited species.
const Corolla=preload("botanical_corolla.gd")
const BLOOM_LAYER:=1<<14
const GREEN:=Corolla.GREEN
var heads:Array[MeshInstance3D]=[]
var forms:={}
var surface:=SurfaceTool.new()
var offset:=0

func display(species:int,tint:Color,roots:PackedVector3Array,flowers:Array[Node3D],ripe:Array[int])->void:
 if heads.is_empty():
  var lamp:=OmniLight3D.new()
  lamp.light_color=Color("fff1d8");lamp.light_energy=2.65
  lamp.omni_range=2.55;lamp.omni_attenuation=.92
  lamp.position=Vector3(0,1.94,1.04);lamp.light_cull_mask=BLOOM_LAYER
  add_child(lamp)
  begin()
  for i in roots.size():
   stalk(i,roots[i],flowers[i].position-Vector3.UP*.04)
   heads.append(instance())
  instance().mesh=bake()
 if not forms.has(species):
  var builder:=Corolla.new()
  forms[species]=[builder.build(species,tint,false,Corolla.INSPECTION),builder.build(species,tint,true,Corolla.INSPECTION)]
 for i in heads.size():
  var ripe_here:=i in ripe
  var head:=heads[i]
  head.mesh=forms[species][int(ripe_here)]
  head.position=flowers[i].position
  var lean:=.17*sin(i*2.5+.65)
  head.basis=Basis(Vector3.BACK,lean)*Basis(Vector3.RIGHT,1.13 if ripe_here else .22)*Basis(Vector3.UP,i*1.85)
 show()

func sync_heads(flowers:Array[Node3D])->void:
 for i in heads.size():heads[i].visible=flowers[i].visible

func instance()->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.layers|=BLOOM_LAYER
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 return node

func begin()->void:
 offset=0
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 surface.set_material(Corolla.paint())

func bake()->ArrayMesh:
 surface.generate_normals()
 return surface.commit()

# Join each parametric grid as a single smooth surface, keeping petal edges separate.
func point(at:Vector3,tint:Color)->void:
 surface.set_color(tint)
 surface.add_vertex(at)

func join(rows:int,columns:int)->void:
 for row in rows:
  for col in columns:
   var a:=offset+row*(columns+1)+col
   var b:=a+columns+1
   surface.add_index(a);surface.add_index(b);surface.add_index(b+1)
   surface.add_index(a);surface.add_index(b+1);surface.add_index(a+1)
 offset+=(rows+1)*(columns+1)

func oval(center:Vector3,radii:Vector3,tint:Color)->void:
 for j in 9:
  var dir:=Vector3(cos(TAU*j/8),0,sin(TAU*j/8))
  for n in 6:
   var angle:=PI*(n/5.-.5)
   point(center+(cos(angle)*dir+sin(angle)*Vector3.UP)*radii,tint.lightened(.16*n/5.))
 join(8,5)

func stem(a:Vector3,b:Vector3,width:float)->void:
 var up:=(b-a).normalized()
 var side:=up.cross(Vector3.BACK).normalized()
 for n in 3:
  var at:=a.lerp(b,n*.5)
  for j in 9:
   var radial:=side.rotated(up,TAU*j/8)
   point(at+radial*width*(1.-n*.1),GREEN.lightened(.05*n))
 join(2,8)

func stalk(index:int,base:Vector3,top:Vector3)->void:
 stem(base-Vector3.UP*.045,top,.017)
 var fork:=base.lerp(top,.52)
 var tip:=fork+Vector3(.17*cos(index*2),.11,.12)
 stem(fork,tip,.008)
 oval(tip,Vector3(.028,.048,.025),GREEN.lightened(.13))
 oval(top,Vector3(.034,.029,.032),GREEN)
 # The small green calyx is left behind after plucking.
 for n in 5:
  var angle:=TAU*n/5.+index
  var radial:=Vector3(cos(angle),0,sin(angle))
  var across:=Vector3(-sin(angle),0,cos(angle))
  for j in 6:
   var f:=j*.2
   var spine:=top+radial*(.011+.062*f)+Vector3.UP*(.060*f*f-.015)
   for side in [-1.,0.,1.]:
    var offset_side:float=sin(PI*f)*side
    point(spine+across*.024*offset_side+Vector3.UP*absf(offset_side)*.008,GREEN.lightened(f*.18))
  join(5,2)
 for side in [-1.,1.]:
  var start:=base.lerp(top,.33+side*.09)
  var end:=start+Vector3(side*(.24+.04*sin(index+side)),.22+.05*cos(index*2+side),.03)
  var across:=Vector3(.49,-.52*side,.79*side+.22*cos(index+side)).normalized()
  for row in 13:
   var u:=row/12.
   for s in [-1.,-.56,-.06,0.,.06,.56,1.]:
    var t:=u+absf(s)*sin(PI*u)*.15
    var arch:=sin(PI*t)
    var spine:=start.lerp(end,t)+Vector3(0,.075,.026)*arch
    var width:=.078*pow(maxf(0.,arch),.82)*(1.2-.4*t)
    var at:Vector3=spine+across*width*s
    at.z+=width*(.31*s*s+.18*absf(s)+s*(t-.4))
    var shade:=GREEN.lerp(Color("8dc148"),t*.81+.16*s)
    if s==0.:shade=Color("9aba51")
    elif row%2==0:shade=shade.lightened(.085*(1.-absf(s)))
    point(at,shade)
  join(12,6)
