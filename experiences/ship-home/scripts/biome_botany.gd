# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_groves.gd"
## Atlas trees and undergrowth share one cutout stencil. Their seeds and
## fruit are part of the model, independent of the named harvest sites.
const Orchard=preload("orchard_tree.gd")
const Trees=preload("botany_tree.gd")
# Bark, shaded leaf, new growth, flower or seed.
const DYES:={
 "orchard":["805039","245642","b3d957","fff4da"],
 "autumn":["7b3e33","9d332f","ffb227","ff6947"],
 "reed":["8e6941","316c52","c7d85d","edaa5e"],
 "fen":["61354f","17495b","53cdab","79ffef"],
 "prism":["524277","314194","74e2df","eb9eff"],
 "steppe":["723833","82662e","f6cc60","ff8147"],
 "ember":["462e38","8a3031","f9692c","ffbc43"]}
# Texture repeats around the stem, along it, then susceptibility to
# lichens. A wetland root and a wind-scoured thorn use different cuts of
# the same small field. Also used in the yards inside a village.
const BARK_SURFACE:={
 "orchard":Vector3(2.,1.,.73),"autumn":Vector3(2.,.82,.48),
 "reed":Vector3(3.,.69,.84),"fen":Vector3(3.,1.23,1.),
 "prism":Vector3(1.,.83,.21),"steppe":Vector3(2.,1.37,.12),
 "ember":Vector3(1.,1.28,.03)}

# Amount of twist around the wood, depth of the plate edges, width of
# lichen patches. Bound the cut by root species instead of by tree scale.
const BARK_CUT:={
 "orchard":Vector3(.84,.68,.67),"autumn":Vector3(.64,.82,.39),
 "reed":Vector3(.43,.59,.78),"fen":Vector3(1.14,.88,.98),
 "prism":Vector3(.53,.57,.31),"steppe":Vector3(1.23,1.04,.16),
 "ember":Vector3(1.02,1.21,.05)}

# The street nurseries and the native woodland use the same per-instance
# pose, anchor and root pressure, including the compatibility renderer.
static func planted_batch(label:String,model:Mesh,frames:Array[Transform3D],material:ShaderMaterial,
 drops:=PackedFloat32Array())->MultiMeshInstance3D:
 var group:=MultiMesh.new()
 group.transform_format=MultiMesh.TRANSFORM_3D
 group.use_custom_data=true
 group.use_colors=RenderingServer.get_current_rendering_method()=="gl_compatibility"
 group.mesh=model
 group.instance_count=frames.size()
 for i in frames.size():
  var f:=frames[i]
  var p:=f.origin
  group.set_instance_transform(i,f)
  if group.use_colors:group.set_instance_color(i,Color.WHITE)
  group.set_instance_custom_data(i,Color(p.x,p.y if drops.is_empty() else drops[i],p.z,atan2(f.basis.z.x,f.basis.z.z)))
 var draw:=MultiMeshInstance3D.new()
 draw.name=label
 draw.multimesh=group
 draw.material_override=material
 draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return draw

static func timber(material:ShaderMaterial,climate:String)->void:
 material.set_shader_parameter("bark_cut",BARK_CUT[climate])
 material.set_shader_parameter("bast",load("res://assets/frontier/botany/bast.res"))
 material.set_shader_parameter("bark_surface",BARK_SURFACE[climate])
 if climate=="orchard":
  material.set_shader_parameter("cuticle",load("res://assets/frontier/botany/cuticle.res"))

static var models:Dictionary={}
static var widths:Dictionary={}
var bark:Color
var dark_leaf:Color
var new_leaf:Color
var bloom:Color

# One selection per existing grove cell, shared by its first two LODs.
# Keep the survey RNG, per-island horizon and large woodland batches intact.
static func tree_form(tile_seed:int,cell:Vector2i)->int:
 return hash(Vector3i(cell.x,cell.y,tile_seed))&1

static func model(id:String,kind:String,level:=0,form_id:=0) -> Mesh:
 var form:=(form_id&1) if kind=="tree" and level<2 else 0
 var key:=id+"/"+kind+str(level)+("b" if form else "")
 if not models.has(key):
  if kind=="tree":models[key]=Trees.new(true).grow(id,level,form,DYES[id])
  else:models[key]=new(true)._grow(id,kind)
 return models[key]

# Maximum horizontal reach over all detail levels. Understory is tilted
# with the ground, so reserve its complete bounding sphere before tilting.
static func width(id:String,kind:String) -> float:
 var key:=id+"/"+kind
 if not widths.has(key):
  var radius:=0.
  if kind=="tree":
   # The two near forms share this outline. No need to upload four meshes
   # and read every surface back just to measure a settlement courtyard.
   for edge:Array in Trees.TREES[id][0]:
    for j in range(0,edge.size(),2):radius=maxf(radius,Vector2(edge[j],edge[j+1]).length())
  else:
   var data:=model(id,kind).surface_get_arrays(0)
   for p:Vector3 in data[Mesh.ARRAY_VERTEX]:radius=maxf(radius,p.length())
  widths[key]=radius
 return widths[key]

func _grow(id:String,kind:String) -> Mesh:
 var dye:Array=DYES[id]
 bark=Color(dye[0]);dark_leaf=Color(dye[1]);new_leaf=Color(dye[2]);bloom=Color(dye[3])
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 match kind:
  "bank":_bank(id)
  "lily":_lily()
  "meadow":_meadow(id)
  "tuft":_tuft(id)
  "roots":_roots()
 return pen.commit()

# A folded, open blade. True geometry retains its profile from above,
# with only the fine outer leafy twigs using the cutout stencil.
func _blade(p:Vector3,d:Vector3,length_m:float,lift:float,width:float,tint:Color)->void:
 var side:=d.cross(U)
 for j in 3:
  var t:=j*.5
  var centre:=p+d*length_m*t+U*(lift*t+.16*length_m*sin(PI*t))
  for k in 2:
   var sign_x:=2.*k-1.
   pen.set_uv2(Vector2.ZERO)
   pen.set_uv(Vector2(t*.68,.016))
   pen.set_normal((U-d*(lift-.4*t)+side*sign_x*.39).normalized())
   pen.set_color(dark_leaf.lerp(tint,t).srgb_to_linear())
   pen.add_vertex(centre+side*sign_x*width*[.31,1.,.033][j])
   if j and k:
    for u in [count-3,count-2,count,count,count-1,count-3]:pen.add_index(u)
   count+=1

func _bank(id:String)->void:
 # A ring of sword leaves, then spikes, a shelf fungus, or iris cups.
 var cactus:=id in ["prism","ember"]
 for i in 11:
  var d:=fan(i*2.4)
  var arc:=.34+.13*cos(i*4.)
  var lift:=.48+.32*sin(i*3.82)
  if id=="reed":lift+=.49
  if id=="fen":lift*=.47
  _blade(d*.043-U*.047,d,arc,lift,.104 if cactus else .057,new_leaf)
 for i in 3:
  var d:=fan(i*2.4)
  var base:=d*(.22+.05*cos(i))
  var h:=.65+.22*cos(i*2.24)
  if id=="reed":h+=.58
  if id=="fen":h*=.66
  var head:=base+U*h+d*.14
  sweep([base-U*.13,base+U*h*.54,head],[.017,.016,.011],dark_leaf,new_leaf,3,0.,.72)
  if id=="reed":
   sweep([head-U*.15,head,head+U*.22,head+U*.26],[.02,.052,.041,.005],bark,bloom,5,0.,.82)
  elif id=="fen":
   sweep([head-U*.06,head,head+U*.057,head+U*.122],[.035,.19,.165,.013],Color("8a6acc"),bloom,7,.83,.43)
  elif cactus:
   sweep([head-U*.12,head,head+U*.19],[.025,.081,.003],new_leaf,bloom,5,.57,.64)
   for j in 4:_blade(head-U*.076,fan(j*1.57+i),.116,.155,.064,bloom)
  elif id=="autumn":
   for j in 5:
    var q:=head+fan(j*2.4)*.043+U*(j*.04-.095)
    sweep([q-U*.042,q,q+U*.057],[.02,.065,.014],bloom,Color("ffce58"),4,.13,.75)
  else:
   for j in 6:_blade(head,fan(j*TAU/6.+i),.124,.03,.053,bloom)
   sweep([head-U*.018,head+U*.031,head+U*.057],[.039,.043,.005],Color("b15424"),Color("ffde43"),5,.1,.73)

# Floating leaves have a cut in each disk and a raised, folded edge.
func _pad(p:Vector3,r:float,turn:float)->void:
 var root:=count
 pen.set_normal(U)
 pen.set_uv2(Vector2.ZERO)
 pen.set_uv(Vector2.ZERO)
 pen.set_color(dark_leaf.srgb_to_linear())
 pen.add_vertex(p);count+=1
 for j in 11:
  var d:=fan(turn+j*.587)
  var height:=.038+.021*sin(1.8*j)
  pen.set_normal((U-.16*d).normalized())
  pen.set_uv(Vector2(.04,.015))
  pen.set_color(dark_leaf.lerp(new_leaf,.43+.28*cos(2.*j)).srgb_to_linear())
  pen.add_vertex(p+(d*(.96+.05*sin(3.*j))+U*height)*r)
  if j:
   pen.add_index(root);pen.add_index(count-1);pen.add_index(count)
  count+=1

func _lily()->void:
 _pad(Vector3(-.14,0.,.02),.34,1.71)
 _pad(Vector3(.22,.016,-.23),.216,.39)
 _pad(Vector3(.27,0.,.21),.157,-.85)
 var center:=Vector3(-.07,.051,-.037)
 for i in 11:
  var t:=float(i)/11.
  var tint:=Color("ff91b6").lerp(Color("fff3ba"),t)
  _blade(center,fan(i*2.4),.147-.087*t,.065+.14*t,.047,tint)
 sweep([center,center+U*.085,center+U*.142],[.027,.061,.019],bloom,Color("ffce49"),6,.19)

# Curved sprays carry the existing cutout blade stencil. Preserve volume
# from above with staggered angles and a few wider fans near the soil.
func _meadow(id:String) -> void:
 for j in 9:
  var d:=fan(j*2.34)
  var p:=d*(.27+.21*cos(j))
  var h:=.32+.135*sin(j*4.3)
  if id in ["steppe","reed"]:h*=1.49
  var tip:=new_leaf.darkened(.23*cos(j)**2)
  spray(p-U*.071,d*.24+U*h,d.cross(U)*.301,U*.061,d*.38+U,dark_leaf,tip,.75)

# Broad outer leaves and a narrower upright heart keep their silhouette
# from the survey camera, where the fine cutout sprays mip away.
func _tuft(id:String)->void:
 var wet:=id in ["reed","fen"]
 var fleshy:=id in ["ember","prism"]
 var straw:=Color("ffdc76") if id=="autumn" else new_leaf.lightened(.18)
 if id=="autumn":dark_leaf=Color("653233")
 for i in 10:
  var d:=fan(i*2.4)
  var inner:=float(i)/9.
  var reach:=(.49-.28*inner)*(.87+.17*cos(i*4.))
  var lift:=(.13+.27*inner)*(.91+.22*sin(i*2.3))
  var tip:=new_leaf.lerp(straw,inner)
  if id=="autumn" and i%3==0:tip=bloom
  _blade(d*.047-U*.042,d,reach,lift*(1.38 if wet else 1.),.109 if fleshy else .072,tip)

# Roots start inside the lower rock lip. The thinnest strands trail in the
# spray, with old and new growth interlaced on the same suspended shelf.
func _roots()->void:
 for j in 6:
  var foot:=Vector3(-.082,.052,.054*(j-2.5))
  var elbow:=foot+Vector3(.165,-.24,.072*sin(j*7.3))
  var knot:=elbow+Vector3(-.08,-.16,.098*cos(j))
  var end:=knot+Vector3(.08,-.41+.27*sin(j*2.17),-.094)
  sweep([foot,elbow,knot,end],[.057,.046,.026,.003],bark,dark_leaf,6)
  for i in 3:
   var side:=knot.lerp(end,i*.25)
   var tip:=side+Vector3(.084,-.134,.094*cos(i*3.))
   sweep([side,tip,tip-U*.174],[.012,.008,.001],dark_leaf,new_leaf,4,0.,.018)
   spray(tip,Vector3(.09,-.071,.025),Vector3.BACK*.071,U*.042,Vector3.RIGHT,dark_leaf,new_leaf,.038)
