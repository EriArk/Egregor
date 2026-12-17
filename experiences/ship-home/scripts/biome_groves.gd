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
var material:=ShaderMaterial.new()

func _init() -> void:
 material.shader=preload("res://shaders/wildwood.gdshader")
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
   pen.set_normal(radial)
   pen.set_color(tint.srgb_to_linear())
   pen.set_uv(Vector2(t*sway,1. if canopy else t*shine))
   pen.add_vertex(path[i]+radial*radii[i]*(1.+.09*sin(j*13.+i*.71)))
   if i>0:
    var next:=count+1 if j<n-1 else count+1-n
    for k in [count-n,count,next,next,next-n,count-n]:pen.add_index(k)
   count+=1

func fan(a:float) -> Vector3:return Vector3(cos(a),0,sin(a))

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
    sweep([p-U*1.19,p-U*.27,p+U*.6,p+U*1.83,p+U*2.],[.01,2.76,3.27,1.87,.02],Color("101933"),leaf,8)
    for k in 5:
     var start:=p+fan(k*1.257)*2.42
     var length:=1.82+3.68*(.5+.5*cos(k*123.+i*5.+j))
     sweep([start,start-U*length*.44+d*.29,start-U*length*.82-e*.18,start-U*length],[.23,.14,.074,.009],Color("142838"),leaf,3,0.,1.1)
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

func mineral(kind:String) -> void:
 if kind=="spire":
  var lean:=Vector3(.046,0,-.025)
  sweep([-U*.32,U*.05,U*.23,U*.57+lean,U*.61+lean,U*.72+lean,U*.8+lean,U*.91+lean,U*.95+lean],
   [.18,.17,.127,.08,.131,.10,.242,.207,.001],Color("9d5442"),Color("ffcc85"),10)
  for j in 3:
   var foot:=fan(j*2.1)*.13
   var h:=.21+j*.13
   sweep([foot-U*.18,foot+U*.09,foot+U*h,foot+U*(h+.05)],[.134,.09,.058,.001],Color("944239"),Color("ed9962"),6)
  return
 var glass:=kind=="crystal"
 for i in 6:
  var d:=fan(i*2.4)
  var base:=d*(.12 if i else 0.)
  var h:=U*(.45+.26*cos(i*.87) if i else 1.)+base*(1.38 if glass else .14)
  if glass:
   sweep([base-U*.23,base+h*.67,base+h*.78,base+h],[.072,.091,.079,.001],Color("473099"),Color("91fffe"),5,1.01)
  else:
   sweep([base-U*.28,base+h*.81,base+h*.96,base+h],[.09,.086,.083,.0],Color("2c2339"),Color("675364"),6)
   sweep([base+h*.69,base+h*.73],[.092,.092],Color("ff5122"),Color("ffd264"),6,1.65)

func distant(kind:String) -> void:
 if kind=="willow":
  sweep([-U,U*6.,U*9.],[.91,.49,.12],ROOT,BARK,4)
  for i in 3:
   var p:=fan(i*2.1)*1.75+U*(6.6+i*1.6)
   sweep([p-U*2.,p,p+U*2.4],[.03,3.28,.14],Color("192a39"),Color("95c65d"),5)
 elif kind=="spire":
  sweep([-U*.32,U*.55,U*.78,U*.95],[.19,.09,.26,.02],Color("9d5442"),Color("ffcc85"),5)
 else:
  for i in 3:
   var p:=fan(i*2.4)*(.12 if i else 0.)
   var h:=U*(1. if i==0 else .52)
   if kind=="crystal":sweep([p-U*.23,p*2.+h*.7,p*2.38+h],[.09,.10,.005],Color("473099"),Color("91fffe"),4,1.)
   else:sweep([p-U*.28,p+h*.84,p+h],[.102,.09,.005],Color("2c2339"),Color("675364"),4)

func shape(kind:String) -> Mesh:
 count=0
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 match kind:
  "willow","dead","reed":willow(kind=="dead",kind=="reed")
  "tuft":tuft()
  "reeds":reeds()
  "skyline":skyline()
  "far_fen":
   sweep([-U,U*10.],[1.08,.42],ROOT,BARK,3)
   sweep([U*5.4,U*9.5,U*15.4],[.26,7.2,.59],Color("142137"),MOSS,5)
  _:
   if kind.begins_with("distant_"):distant(kind.trim_prefix("distant_"))
   else:mineral(kind)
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
