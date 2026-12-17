# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## A single coloured mesh per colony. The trap endpoints also drive contact
## tests and pulse intersection. No physics bodies, persistent drops or lights.
const Eco=preload("ecology.gd")
var signature:=[]
var verts:=PackedVector3Array()
var paint:=PackedColorArray()
var material:=StandardMaterial3D.new()
const DEW=Color("b8e4ee")
const SILK=Color("7891a8")
const WICK=Color("554056")

func _init():
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 material.vertex_color_use_as_albedo=true
 material.vertex_color_is_srgb=true
 material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 material_override=material

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
 verts.append(a);verts.append(b);verts.append(c)
 paint.append(tint);paint.append(tint);paint.append(tint)

func stroke(a:Vector3,b:Vector3,wide:float,tint:Color,plane:Vector3)->void:
 var normal:=(b-a).cross(plane).normalized()*wide
 tri(a-normal,b-normal,b+normal,tint)
 tri(a-normal,b+normal,a+normal,tint)

func bud(p:Vector3,size:Vector3,tint:Color)->void:
 for k in 6:
  var a:=p+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/6.)*size
  var b:=p+Vector3.RIGHT.rotated(Vector3.UP,(k+1)*TAU/6.)*size
  tri(a,b,p+Vector3.UP*size.y,tint.lightened(k*.047))
  tri(b,a,p-Vector3.UP*size.y,tint.darkened(.46-k*.037))

func sheet(lane:PackedVector3Array,seed_id:int)->void:
 var across:=lane[1]-lane[0]
 var normal:=across.cross(Vector3.UP).normalized()
 var centre:=lane[0].lerp(lane[1],.44+.042*seed_id)+Vector3.UP*(.95+.085*sin(seed_id))
 var rim:PackedVector3Array=[]
 for k in 17:
  var angle:float=TAU*k/17.+.054*sin(k+seed_id)
  var x:=cos(angle)
  var y:=sin(angle)
  var f:=.39+.04*sin(5.*angle+seed_id)
  var edge:=lane[0].lerp(lane[1],.5+x*f)+Vector3.UP*(.91+1.92*y*f+.108*cos(angle*2.+seed_id))
  rim.append(edge)
  stroke(centre,edge,.0041,SILK,normal)
  if k%2==0:
   var tie:Vector3=lane[int(x>0.)]+Vector3.UP*(1.02+.95*y)
   stroke(edge,tie,.0049,SILK,normal)
 for k in 17:
  var a:=rim[k]
  var b:=rim[(k+1)%17]
  for j in range(1,10):
   var r:=.10*j+.017*sin(k+j)
   var left:=centre.lerp(a,r)
   var right:=centre.lerp(b,r)
   var bend:=left.lerp(right,.5).lerp(centre,.062)
   var tint:=SILK.lerp(DEW,.35+.29*sin(1.4*k+j*.77))
   stroke(left,bend,.0029,tint,normal)
   stroke(bend,right,.0029,tint,normal)
   if (k*3+j*7+seed_id)%13==0:bud(bend,Vector3(.012,.021,.012),DEW)
  stroke(a,b,.005,SILK,normal)
 # Drooping trip lines run close to the soil below the flight snare.
 for k in range(2,10):
  var left:=lane[0].lerp(lane[1],k/12.)+Vector3.UP*.06
  stroke(left,rim[10+k%6],.003,SILK,normal)
 for edge in lane:
  var axis:=across.normalized()
  var previous:Vector3=edge-Vector3.UP*.08
  bud(edge+Vector3.UP*.12,Vector3(.17,.39,.15),Color("47384b"))
  for j in 8:
   var tip:Vector3=edge+Vector3.UP*(.27*(j+1))+axis*.089*sin(j*1.4+seed_id)
   stroke(previous,tip,.06-j*.004,WICK,normal)
   stroke(previous,tip,.042,Color("795879"),axis)
   if j%2==0 or j==7:
    var twig:=tip+normal*.34*sin(j+1)+Vector3.UP*.123+axis*.22*cos(j)
    stroke(tip,twig,.023,WICK,normal)
    bud(twig,Vector3(.067,.104,.067),Color("618475"))
    bud(twig+axis*.068+Vector3.UP*.038,Vector3(.047,.115,.052),Color("8baf74"))
   previous=tip
  for j in 4:
   var spot:Vector3=edge+Vector3(.13*cos(j*1.57),.14+.12*(j%2),.13*sin(j*1.57))
   bud(spot,Vector3(.095,.14,.095),Color("aaa0c5"))
   bud(spot+Vector3.UP*.086,Vector3(.054,.072,.054),DEW)

func nest(at:Vector3,colour:Color,eggs:bool)->void:
 for k in 24:
  var angle:=TAU*k/24.
  var start:=Vector3.RIGHT.rotated(Vector3.UP,angle)*(.23+.025*cos(k))
  var tip:=start.rotated(Vector3.UP,.94)+Vector3.UP*.067
  var pos:=at+Vector3.UP*(.018+.04*(k%3))
  stroke(pos+start,pos+tip,.029,Color("926347").lightened(.1*(k%3)),Vector3.UP)
  stroke(pos+start,pos+tip,.025,Color("674941"),start)
 if not eggs:
  for k in 11:bud(at+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/11.)*.24,Vector3(.06,.164,.06),Color("89814c"))
  return
 for k in 3:bud(at+Vector3.UP*.111+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/3.)*.09,Vector3(.068,.104,.068),colour.lightened(.52))

func update(eco:Eco)->void:
 var id:=[eco.webs(),eco.brood,eco.pollen>.28,eco.humus>.38,eco.cover>.43]
 if id==signature:return
 signature=id
 for k in eco.webs():sheet(eco.lanes[k],k)
 var patches:=eco.food.patches
 if eco.brood>=0:
  var m:Dictionary=eco.colony[eco.brood]
  nest(patches[m.den].point,eco.food.consumers[eco.brood].genes.coat.shine,m.role not in ["grazer","browser","gardener","stalker"])
 if id[2] or id[3] or id[4]:
  for site in patches:
   for k in 5:
    var p:Vector3=site.point+Vector3.RIGHT.rotated(Vector3.UP,1.27*k)*(.24+.074*cos(k))
    var tip:=p+Vector3.UP*(.16+.13*sin(k*5.)+.12)
    stroke(p-Vector3.UP*.016,tip,.014,Color("557450"),Vector3.RIGHT.rotated(Vector3.UP,float(k)))
    if id[4]:bud(p.lerp(tip,.6),Vector3(.047,.148,.049),Color("95ac5b"))
    if id[2] or id[3]:
     bud(tip,Vector3(.08,.047,.08),Color("ffb483") if id[2] else Color("8cd8ca"))
     bud(tip+Vector3.UP*.035,Vector3(.031,.034,.031),Color("ffeda8"))
 finish()

func finish()->void:
 if verts.is_empty():mesh=null;return
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_COLOR]=paint
 var surface:=ArrayMesh.new()
 surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 mesh=surface
 verts.clear();paint.clear()
