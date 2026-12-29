# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared sweeps for twisted trees, reed banks, luminous reefs and stone chimneys.
const Plan=preload("res://scripts/island_plan.gd")
const Fen=preload("res://scripts/fen_layout.gd")
const U:=Vector3.UP
const ROOT:=Color("22172e")
const BARK:=Color("634355")
const MOSS:=Color("3e8782")
const SPORE:=Color("73ffeb")
var pen:SurfaceTool
var count:=0
var material:ShaderMaterial

func _init(geometry_only:=false) -> void:
 if geometry_only:return
 material=ShaderMaterial.new()
 material.shader=preload("res://shaders/wildwood.gdshader")
 material.set_shader_parameter("sprays",preload("leaf_spray.gd").texture())
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())

func sweep(path:Array,radii:Array,a:Color,b:Color,n:=6,shine:=0.,sway:=0.,canopy:=false) -> void:
 var side:=Vector3.RIGHT
 for i in path.size():
  var t:=float(i)/(path.size()-1)
  var axis:Vector3=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
  if absf(axis.dot(side))>.99:side=Vector3.FORWARD
  var front:=side.cross(axis).normalized()
  side=axis.cross(front)
  for j in n:
   var phi:=j*TAU/n+.17*sin(i*.73)
   var radial:=front*cos(phi)+side*sin(phi)
   var tint:=a.lerp(b,t).darkened(.23+.17*sin(phi+1.)+.055*cos(phi*3.))
   pen.set_uv2(Vector2.ZERO)
   pen.set_normal(radial)
   pen.set_color(tint.srgb_to_linear())
   pen.set_uv(Vector2(t*sway,1. if canopy else t*shine))
   pen.add_vertex(path[i]+radial*radii[i]*(1.+.09*sin(j*13.+i*.71)))
   if i>0:
    var next:=count+1 if j<n-1 else count+1-n
    for k in [count-n,count,next,next,next-n,count-n]:pen.add_index(k)
   count+=1

func fan(a:float) -> Vector3:return Vector3(cos(a),0,sin(a))

# A bent leafy branch. The second UV set keeps the bark and luminous pods
# opaque while carrying the stencil on the same indexed surface.
func spray(p:Vector3,reach:Vector3,span:Vector3,bend:Vector3,normal:Vector3,shade:Color,sun:Color,sway:float,orchard:=false) -> void:
 for row in 3:
  var t:=row*.5
  var mid:=p+reach*t+bend*(4.*t*(1.-t))
  for col in 2:
   var side:=col*2.-1.
   pen.set_color(shade.lerp(sun,t).srgb_to_linear())
   pen.set_normal((normal+span.normalized()*side*.32-reach.normalized()*(.42-t)).normalized())
   pen.set_uv(Vector2(t*sway,1. if orchard else 0.))
   pen.set_uv2(Vector2(1.+col,1.-t))
   pen.add_vertex(mid+span*side*(.64+.36*t))
   if row>0 and col==1:
    for k in [count-3,count-2,count,count,count-1,count-3]:pen.add_index(k)
   count+=1

# Shrubs keep the original envelope both at the shoreline and in planters.
# The latter receive tint from the MultiMesh, so use a neutral leaf there.
func bush(patch:bool) -> void:
 var r:=.186 if patch else 1.
 var center:=U*(.069 if patch else -.11)
 for j in (14 if patch else 23):
  var d:=fan(j*2.4)
  var lift:=float(j)/(14. if patch else 23.)
  var side:=d.cross(U)
  var reach:=(d*(1.17-.51*lift)+U*(-.38+1.46*lift))*r
  var shade:=Color("143632") if patch else Color("233639")
  var light:=Color("92bd65") if patch else Color("d5edbb")
  spray(center,reach,(side*.65+U*.23*sin(j))*r,U*.23*r,d*.8+U*.66,shade,light.darkened(.36*(1.-lift)),r*.32)

func blossom(violet:bool) -> void:
 var leaf:=Color("789b49")
 for j in 7:
  var d:=fan(j*2.4)
  var side:=d.cross(U)
  spray(-U*.017,d*.103+U*(.091+.026*cos(j*2.)),side*.056,U*.043,d+U,Color("153e26"),leaf,.063)
 for i in 2:
  var cap:=fan(i*3.8)*.042+U*((.221 if violet else .184)-i*.056)
  var tint:=Color("c584f1") if violet else Color("ffd55a")
  sweep([-U*.018,cap*.63+U*.012,cap],[.006,.004,.003],Color("25452c"),leaf,3,0.,.049)
  var petals:=5 if violet else 8
  for j in petals:
   var d:=fan(j*TAU/petals+i)
   var across:=d.cross(U)*(.025 if violet else .018)
   var rim:=cap+d*.03+U*(.016 if violet else .009)
   var outer:=cap+d*.056+U*((.036 if violet else .013)+.008*sin(j*7.))
   var points:=[cap,rim-across,rim+across,outer-across*.47,outer+across*.47]
   for k in points.size():
    pen.set_uv2(Vector2.ZERO)
    pen.set_uv(Vector2(.049,.072))
    pen.set_color((tint.darkened(.44) if k==0 else tint.lightened(.35 if k>2 else 0.)).srgb_to_linear())
    pen.set_normal((U-d*.28).normalized())
    pen.add_vertex(points[k])
   for k in [0,1,2,1,3,4,4,2,1]:pen.add_index(count+k)
   count+=5
  sweep([cap-U*.006,cap+U*.005,cap+U*.018],[.018,.016,.003],Color("c46430"),Color("ffcc45"),6,.19,.049)

func mantle(p:Vector3,leaf:Color,phase:float,reed:bool) -> void:
 var shade:=Color("204145") if reed else Color("101a35")
 var light:=leaf.lerp(Color("e6ff96") if reed else Color("83ead0"),.34)
 for k in 16:
  var d:=fan(phase+2.4*k)
  var side:=d.cross(U)
  var upper:=k>=10
  var start:=p+U*(.12 if upper else -.4)
  var reach:=d*(2.42 if upper else 3.6)+U*((2.3 if upper else .15)+.63*sin(k*4.+phase))
  var tip:=light if upper else leaf.lerp(light,.23+.22*cos(phase+k))
  spray(start,reach,side*1.88+U*.55*sin(k),U*1.14,d*.68+U*.66,shade,tip,.68)
  if upper:continue
  var hook:=start+reach*.78+U*.68
  var length:=1.93+3.93*(.5+.5*cos(k*7.3+phase))
  spray(hook,d*.48-U*length,side*(.72+.27*sin(k)),d*.52,d,leaf.darkened(.43),tip,1.25)
  if k%2==0:
   sweep([hook,hook+d*.68-U*length*.48,hook+d*.4-U*length*1.09],[.073,.046,.006],shade,tip,3,0.,1.3)

func willow(bare:bool,reed:bool) -> void:
 var leaf:=Color("95c65d") if reed else MOSS
 var bark:=Color("91745f") if reed else BARK
 sweep([-U*1.8,U*.22,U*1.7,Vector3(-.37,3.6,.36),Vector3(.78,5.9,.15),Vector3(.22,7.1,-.4),Vector3(-1.,9.,.6),Vector3(-.4,12.,.8)],[1.13,1.25,.64,.71,.61,.51,.35,.04],ROOT,bark,11)
 for i in 7:
  var d:=fan(i*2.694)
  var e:=d.cross(U)
  var root:=d*(2.+.67*cos(i*3.))
  sweep([U*2.,d*.65+U*.8,root+e*.38+U*.54,root*1.53+U*.14,root*2.-U*.97],[.4,.55,.36,.2,.018],bark,ROOT,6)
  var h:=4.8+i*.82
  var base:=U*h+Vector3(.39 if i<4 else -.64,0,.2)
  var elbow:=base+d*2.15-U*.38
  var fork:=base+d*3.8+U*1.6+e*.37
  var end:=fork+d*1.8+U*1.35
  sweep([base,elbow,fork,end,end+U*2.-d*.37],[.48,.32,.23,.14,.012],ROOT,bark,7)
  sweep([elbow,elbow+U*1.4-e*.51,elbow+U*2.6+d*.49,elbow+U*3.54-d*.18],[.26,.17,.12,.008],bark,leaf,5)
  sweep([fork,fork-e*1.5+U*.13,fork-e*2.27+U*1.25,fork-e*2.3+U*2.],[.15,.11,.075,.005],bark,leaf,5)
  if not bare or i%3==1:
   for j in 2:
    var p:=end-d*(j*2.9)+e*cos(i*4.3+j)*1.38
    sweep([end,p,p+U*.9],[.16,.11,.016],bark,leaf,4)
    mantle(p,leaf,i*1.73+j*3.4,reed)
    # Small pendant seed pods hang high, away from the large ground rewards.
    if not reed and j==0 and i%2==0:
     var knot:=p-U*(2.7+.8*cos(i))
     sweep([p,knot,knot-U*.46,knot-U*.63],[.058,.021,.12,.006],ROOT,Color("e5a7ff"),5,2.,.43)
  if not reed and (i%2==0 or bare):
   var at:=d*(.85+.21*sin(i))+U*(.72+1.2*absf(cos(i)))
   for j in 2:
    var hat:=at+d*.17+e*j*.4-U*.3*j
    sweep([hat-U*.15,hat,hat+U*.07,hat+U*.23],[.1,.34,.31,.01],Color("80749a"),SPORE if not bare else Color("ffb76f"),7,1.8)

func skyline() -> void:
 sweep([-U*1.,U*8.,U*11.],[.95,.49,.1],ROOT,BARK,4)
 for i in 3:
  var p:=fan(2.1*i)*2.74+U*(8.+i*2.5)
  sweep([p-U*2.4,p,p+U*2.9],[.03,5.34,.14],Color("142137"),MOSS,5)

func tuft() -> void:
 for j in 22:
  var d:=fan(j*2.4)
  var base:=d*(.2+fposmod(j*.71,1.3))
  var h:=.56+.45*sin(j*1.3)
  sweep([base-U*.32,base+U*h*.53+d*.24,base+U*h+d*.76],[.096,.11,.003],Color("182531"),Color("7ead79"),3,0.,.67)
 for j in 4:
  var p:=fan(j*2.4)*.51+U*(.4+.26*cos(j*1.3))
  sweep([p-U*.83,p,p+U*.18],[.034,.029,.01],ROOT,SPORE,4)
  sweep([p,p+U*.05,p+U*.22],[.02,.24,.001],MOSS,Color("ffd179"),6,2.1)

func reeds() -> void:
 for i in 12:
  var d:=fan(2.4*i)
  var p:=d*(.38+.22*cos(i*7.3))
  var h:=U*(.93+.46*sin(i*4.))
  sweep([p-U*.52,p+h*.58+d*.23,p+h*.89+d*.73],[.069,.06,.001],Color("426854"),Color("d7ea72"),3,0.,.7)
  if i%3==0:
   sweep([p-U*.39,p+h,p+h*1.22],[.021,.047,.03],Color("51623b"),Color("d18347"),4,0.,.73)

# Hard seams between facets, shared vertices along each face. UV.x runs
# across one facet, making the bevel independent of the size of the cluster.
func facet(p:Vector3,axis:Vector3,radius:float,rings:Array,n:int,phase:float) -> void:
 var previous:=PackedVector3Array()
 for row in rings.size():
  var level:float=rings[row][0]
  var current:=PackedVector3Array()
  for k in n:
   var angle:=phase+TAU*k/n
   var rim:=fan(angle)*radius*(1.+.16*cos(angle*3.+phase)+.08*sin(level*11.+angle))
   rim.y=radius*(.29*sin(angle+.65)+.08*cos(angle*3.1))
   current.append(p+axis*level+rim*float(rings[row][1]))
  for k in n:
   var other:=(k+1)%n
   var left:=current[k];var right:=current[other]
   var normal:=axis.cross(right-left).normalized()
   if row>0:normal=(left-previous[k]).cross(previous[other]-previous[k]).normalized()
   for edge in 2:
    pen.set_normal(normal)
    pen.set_uv(Vector2(edge,level))
    pen.set_color(Color(.85+.15*sin(k*7.+phase),radius,phase/TAU))
    pen.add_vertex(right if edge else left)
    count+=1
   if row>0:
    var a:=count-2-2*n
    for j in [a,a+1,count-2,count-2,a+1,count-1]:pen.add_index(j)
  previous=current

func mineral(kind:String,chips:bool) -> void:
 if kind=="spire":
  # Hard caprock, an undercut and an asymmetric apron of broken slabs.
  var layers:=[[-.32,1.12],[.33,.76],[.71,.54],[.82,.66],[.89,.53],[.905,0.]]
  if not chips:layers=[[-.32,1.22],[.08,1.12],[.22,.84],[.36,.79],[.39,.9],[.48,.81],[.55,.60],[.68,.56],[.73,.72],[.88,.68],[.926,.55],[.934,0.]]
  facet(Vector3.ZERO,Vector3(.046,1.,-.025),.232,layers,6 if chips else 10,.33)
  for i in (2 if chips else 4):
   var foot:=fan(i*2.4)*.146
   var axis:=U*(.54+.22*cos(i*1.3))+foot*.44
   facet(foot,axis,.091+.03*sin(i),[[-.52,1.54],[.59,.8],[.90,.68],[.96,.001]],5,i*1.1)
  return
 var glass:=kind=="crystal"
 for i in (4 if chips else 8):
  var d:=fan(i*2.4)
  var base:=d*(.12 if i else 0.)
  var h:=U*(.40+.25*cos(i*.87) if i else 1.)+base*(1.42 if glass else .17)
  var radius:=(.074+.021*sin(i*4.2)) if i else .103
  var layers:=[[-.58,1.14],[.83,1.],[.97,.86],[1.,.001]]
  if glass:layers=[[-.52,1.01],[.65+.11*cos(i),.91],[.87,.55],[1.,.001]]
  facet(base,h,radius,layers,5 if chips else 6,i*.85)

func distant(kind:String) -> void:
 if kind=="willow":
  sweep([-U,U*6.,U*9.],[.91,.49,.12],ROOT,BARK,4)
  for i in 3:
   var p:=fan(i*2.1)*1.75+U*(6.6+i*1.6)
   sweep([p-U*2.,p,p+U*2.4],[.03,3.28,.14],Color("192a39"),Color("95c65d"),5)
 elif kind=="spire":
  facet(Vector3.ZERO,U,.21,[[-.32,1.25],[.55,.61],[.78,.8],[.94,.01]],5,.33)
 else:
  for i in 3:
   var base:=fan(i*2.1)*(.12 if i else 0.)
   var axis:=U*(.59 if i else 1.)+base*(1.28 if kind=="crystal" else .14)
   facet(base,axis,.1,[[-.35,1.1],[.72,.9],[1.,.001]],4,i*1.44)

func shape(kind:String) -> Mesh:
 count=0
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 match kind:
  "willow","dead","reed":willow(kind=="dead",kind=="reed")
  "tuft":tuft()
  "leaves","plant_bushLarge":bush(kind=="plant_bushLarge")
  "flower_yellowA","flower_purpleA":blossom(kind=="flower_purpleA")
  "grass_large":
   for j in 9:
    var d:=fan(j*2.4)
    var start:=d*(.067+.037*cos(j*7.))
    spray(start-U*.023,d*.103+U*(.182+.079*cos(j*3.5)),d.cross(U)*.083,U*.052,d+U,Color("244b36"),Color("92b962"),.29)
  "reeds":reeds()
  "skyline":skyline()
  "far_fen":
   sweep([-U,U*10.],[1.08,.42],ROOT,BARK,3)
   sweep([U*5.4,U*9.5,U*15.4],[.26,7.2,.59],Color("142137"),MOSS,5)
  _:
   if kind.begins_with("distant_"):distant(kind.trim_prefix("distant_"))
   elif kind.trim_prefix("chips_") in ["spire","crystal","basalt"]:
    mineral(kind.trim_prefix("chips_"),kind.begins_with("chips_"))
   else:
    push_error("Unknown grove model "+kind)
    return null
 pen.set_material(material)
 return pen.commit()

func batch(parent:Node3D,mesh:Mesh,frames:Array,distance:=0.,start:=0.,ground_cover:=false) -> void:
 if frames.is_empty():return
 var node:=MultiMeshInstance3D.new()
 var pack:=MultiMesh.new()
 pack.transform_format=MultiMesh.TRANSFORM_3D
 pack.mesh=mesh;pack.instance_count=frames.size()
 for i in frames.size():pack.set_instance_transform(i,frames[i])
 node.multimesh=pack
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 # Only scattered undergrowth. Never remove solid trees or gathering nodes.
 if ground_cover:node.add_to_group("ground_cover")
 node.visibility_range_end=distance
 node.visibility_range_begin=start
 parent.add_child(node)

func outcrops(parent:Node3D,trees:Array[Transform3D],kind:String) -> void:
 var frames:=trees
 if kind=="willow":
  frames=[]
  for tree in trees:frames.append(Transform3D(tree.basis.scaled(Vector3.ONE*.091),tree.origin))
 if kind!="willow":
  material=ShaderMaterial.new()
  material.shader=preload("res://shaders/outcrops.gdshader")
  material.set_shader_parameter("stone",{"spire":0,"crystal":1,"basalt":2}[kind])
  material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 var high:=shape("reed" if kind=="willow" else kind)
 preload("scenery_lod.gd").grove(parent,[high,shape("distant_"+kind)],frames,[182.,1450.],96.)

# Short clusters follow the actual triangulated ledges. Tall trunks have
# their own colliders, these stay below the sight line or off the footpaths.
static func scatter_plan(coast,terrain:Array,climate,layout:Dictionary,cut:=Rect2()) -> Array[Transform3D]:
 var rand:=RandomNumberGenerator.new()
 rand.seed=climate.tile_seed
 var marsh:bool=climate.id=="reed"
 var frames:Array[Transform3D]=[]
 for i in 240:
  var a:=rand.randf()*TAU
  var fraction:=rand.randf_range(.21,.95)
  var cluster:Vector2=coast.polar(a,terrain[0]*coast.headland(a,terrain[1])*fraction)
  for j in 4:
   var p:=cluster+Vector2.RIGHT.rotated(rand.randf()*TAU)*rand.randf_range(.43,3.8)
   if p.distance_to(Fen.PAD)<13. or Plan.occupied(layout,p,1.):continue
   var height:float=coast.shore_height(p,terrain[0],terrain[1],terrain[2])
   if not is_finite(height) or height<coast.SEA_Y-.38:continue
   if marsh and height>1.2:continue
   var size_m:=rand.randf_range(.36,1.07)
   var basis:=Basis(U,rand.randf()*TAU).scaled(Vector3(2.1,1.,2.1)*size_m)
   if cut.has_area() and cut.grow(12.).has_point(p):continue
   if not marsh:
    var lip:float=coast.shore_height(p+Vector2(.46,.32),terrain[0],terrain[1],terrain[2])
    if not is_finite(lip) or absf(lip-height)>.39:continue
   frames.append(Transform3D(basis,Vector3(p.x,height-.09,p.y)))
 return frames

func thicket(parent:Node3D,coast,terrain:Array,walk_layer:int) -> Array[Transform3D]:
 Fen.generate(coast,terrain)
 var canopy:Array[Transform3D]=[]
 var tiles:={}
 var firefly:=QuadMesh.new()
 firefly.size=Vector2(.94,.94)
 var glow:=ShaderMaterial.new();glow.shader=preload("res://shaders/fen_lights.gdshader")
 firefly.material=glow
 var distance_mesh:=shape("skyline")
 var horizon:=shape("far_fen")
 var assets:=[shape("willow"),shape("dead"),shape("tuft"),firefly]
 var rand:=RandomNumberGenerator.new();rand.seed=Fen.Habitat.describe("crown-isle","crown").seed+1
 var barrier:=StaticBody3D.new()
 barrier.collision_layer=walk_layer;barrier.collision_mask=0
 parent.add_child(barrier)
 var stem:=CylinderShape3D.new();stem.radius=.71;stem.height=6.4
 for key in Fen.cells:
  var frame:=Fen.cells[key]
  var foot:=frame.origin
  var scale:=frame.basis.y.length()
  var tile:=Vector2i((Vector2(key)/5.).floor())
  if not tiles.has(tile):tiles[tile]=[[],[],[],[]]
  var group:Array=tiles[tile]
  group[0 if rand.randf()>.29 else 1].append(frame)
  canopy.append(Transform3D(frame.basis.scaled(Vector3.ONE*9.),foot+parent.position))
  var owner_id:=barrier.create_shape_owner(barrier)
  barrier.shape_owner_add_shape(owner_id,stem)
  barrier.shape_owner_set_transform(owner_id,Transform3D(frame.basis,foot+U*scale*2.45))
  for j in 5:
   var p:=foot+fan(rand.randf()*TAU)*rand.randf_range(1.3,6.2)
   var flat:=Vector2(p.x,p.z)
   if Fen.lane(flat) or preload("res://scripts/crown_plan.gd").reserved(flat):continue
   p.y=coast.shore_height(flat,terrain[0],terrain[1],terrain[2])
   if not p.is_finite():continue
   group[2].append(Transform3D(Basis(Vector3.UP,rand.randf()*TAU).scaled(Vector3.ONE*rand.randf_range(.54,1.47)),p))
   group[3].append(Transform3D(Basis.IDENTITY,p+U*rand.randf_range(.39,3.4)))
 var lod:=preload("scenery_lod.gd")
 var envelope:=distance_mesh.get_aabb().merge(horizon.get_aabb())
 for i in 2:envelope=envelope.merge(assets[i].get_aabb())
 for group:Array in tiles.values():
  var trees:Array=group[0]+group[1]
  var bounds:=AABB(trees[0].origin,Vector3.ZERO)
  for frame:Transform3D in trees:bounds=bounds.merge(frame*envelope)
  bounds=bounds.grow(.38)
  # The canopy is dense enough to mask distant twigs. Preserve the closest
  # tree on Near even when the observer is at a corner of the 60 m tile.
  var close:=maxf(99.,bounds.size.length()*.93)
  for i in 2:
   if not group[i].is_empty():lod.instances(parent,assets[i],group[i],bounds,0.,close)
  batch(parent,assets[2],group[2],67.) # short undergrowth
  batch(parent,assets[3],group[3],82.) # keep the fireflies
  lod.instances(parent,distance_mesh,trees,bounds,close,440.)
  lod.instances(parent,horizon,trees,bounds,440.,1850.)
 return canopy

# Sample existing roots in a separate sequence so graphics settings can never
# move trees, change a collision or advance the procedural gameplay stream.
func vapour_banks(parent:Node3D,trees:Array[Transform3D],climate) -> void:
 if trees.is_empty():return
 var rng:=RandomNumberGenerator.new()
 rng.seed=climate.tile_seed+214
 var bank:=QuadMesh.new()
 var mix_air:=ShaderMaterial.new()
 mix_air.shader=preload("res://shaders/marsh_vapour.gdshader")
 mix_air.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 climate.vapour=mix_air;bank.material=mix_air
 var field:=MultiMesh.new()
 field.transform_format=MultiMesh.TRANSFORM_3D;field.use_custom_data=true
 field.mesh=bank;field.instance_count=ceili(trees.size()*.32)
 var order:=range(trees.size())
 for i in field.instance_count:
  var slot:=rng.randi_range(i,order.size()-1)
  var pick:int=order[slot];order[slot]=order[i]
  var root:=trees[pick].origin+U*.82
  field.set_instance_transform(i,Transform3D(Basis.IDENTITY,root))
  field.set_instance_custom_data(i,Color(rng.randf(),0,0,0))
 var banks:=MultiMeshInstance3D.new()
 banks.name="MarshVapour";banks.multimesh=field;banks.extra_cull_margin=10.
 banks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 banks.add_to_group("sky_particles")
 parent.add_child(banks)
