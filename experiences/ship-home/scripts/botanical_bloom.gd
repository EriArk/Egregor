# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Inspection only. One shared stalk mesh and two head meshes per visited species.
## The regular field, studio and picked sample retain their small models.
const BLOOM_LAYER:=1<<14
const GREEN:=Color("245931")
var heads:Array[MeshInstance3D]=[]
var forms:={}
var finish:=StandardMaterial3D.new()
var surface:=SurfaceTool.new()
var offset:=0

func display(species:int,tint:Color,roots:PackedVector3Array,flowers:Array[Node3D],ripe:Array[int])->void:
 if heads.is_empty():
  finish.vertex_color_use_as_albedo=true
  finish.vertex_color_is_srgb=true
  finish.roughness=.76
  finish.cull_mode=BaseMaterial3D.CULL_DISABLED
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
  var count:int=[6,5,8][species]
  forms[species]=[flower(count,tint,false),flower(count,tint,true)]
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
 surface.set_material(finish)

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

func flower(count:int,tint:Color,open:bool)->ArrayMesh:
 begin()
 for j in count:
  var angle:=TAU*j/count
  var radial:=Vector3(cos(angle),0,sin(angle))
  var side:=Vector3(-sin(angle),0,cos(angle))
  if open:petal(radial,side,tint,count,j)
  else:bud(radial,side,tint,count)
 if open:
  oval(Vector3.UP*.052,Vector3(.052,.036,.052),Color("9e3e11"))
  for n in 10:
   var theta:=TAU*n/10
   var site:=Vector3(.041*cos(theta),.084+.009*sin(n*2.4),.041*sin(theta))
   oval(site,Vector3(.012,.018,.012),Color("ffcf44"))
  for n in 4:
   var theta:=TAU*n/4
   oval(Vector3(.016*cos(theta),.1,.016*sin(theta)),Vector3.ONE*.012,Color("fff0a4"))
 else:
  oval(Vector3.UP*.086,Vector3(.043,.069,.043),tint.darkened(.22))
 return bake()

func petal(radial:Vector3,side:Vector3,tint:Color,count:int,index:int)->void:
 var throat:=Color.from_hsv(tint.h,minf(1.,tint.s*1.31),tint.v*.55)
 for row in 11:
  var t:=row*.1
  var arch:=maxf(0.,sin(PI*t))
  var width:float=.38/count*pow(arch,.54)*(.68+.58*t)
  var shade:=throat.lerp(tint,minf(1.,t*1.28)).lightened(.28*t*t)
  var spine:=radial*(.016+t*(.169+.008*sin(index*3.6)))+side*.012*arch
  spine.y=.027+.022*t+.017*sin(t*TAU-.4)+.021*t*t+.009*cos(index*2.7)*t
  for col in 9:
   var s:=(col-4)*.25
   var at:=spine+side*width*s
   at.y+=arch*(.029*s*s+.006*cos(PI*3*s))
   point(at,shade.lightened(.2*absf(s)).darkened(.18*arch*absf(sin(PI*2*s))))
 join(10,8)

func bud(radial:Vector3,side:Vector3,tint:Color,count:int)->void:
 for calyx in [true,false]:
  for row in 9:
   var t:=row*.125
   var arch:=maxf(0.,sin(PI*t))
   var width:float=(.175 if calyx else .27)/count*pow(arch,.66)
   var spine:=radial*((.013 if calyx else .004)+(.06 if calyx else .058)*pow(arch,.7))
   spine.y=-.034+.119*t if calyx else -.022+.18*t
   if calyx:spine+=radial*.059*t*t
   var shade:=GREEN.lightened(t*.26) if calyx else tint.darkened(.52*(1.-t)).lightened(.23*t*t)
   for col in 5:
    var s:=(col-2)*.5
    var at:=spine-side*width*(s-.23)+radial*arch*(.008-.022*s*s)
    point(at,shade.darkened(.17*absf(s)))
  join(8,4)
