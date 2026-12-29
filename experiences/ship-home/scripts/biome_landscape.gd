# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One deterministic dressing pass for both sides of the flight / shore handoff.
## It owns no place IDs, simulation, save data, input or process callbacks.
const Coast=preload("island_coast.gd")
const Biome=preload("island_biome.gd")
const Apron=preload("atlas_coast.gd")
const Shelf=preload("biome_shelf.gd")
const Rocks=preload("biome_geology.gd")
const Plants=preload("biome_botany.gd")
const Scrub=preload("biome_scrub.gd")
const Strand=preload("biome_foreshore.gd")
const Tides=preload("biome_tidebank.gd")
const Verge=preload("biome_verge.gd")
const Fallow=preload("biome_fallow.gd")
const Colluvium=preload("biome_colluvium.gd")
const Lookout=preload("overlook/site.gd")
const Hollow=preload("hollows/site.gd")
const Lod=preload("scenery_lod.gd")
const PAD:=Coast.PAD_FROM_CENTER
const UP:=Vector3.UP
const TILES:="res://assets/pier03/coast/"
const MAPS:=["granite","ripples","turf","loam","sediment"]
# Local sediment and the cooler low growth between dry patches.
const SOILS:={
 "orchard":["ffe1a5","35745a"],"autumn":["ffda93","747839"],
 "reed":["dfca84","467454"],"fen":["699d91","215057"],
 "steppe":["ffda87","b5613b"],"ember":["af8472","563746"],
 "prism":["c5f3f5","475da0"]}
# Accents grow out of the existing Atlas palettes. The two rocks are the
# resistant high bed and the softer one cropping out below it.
const RECIPES:={
 "orchard":{"high":"tor","low":"bench","ore":"ffdf95","moss":"91bd51","wet":.86},
 "autumn":{"high":"fin","low":"tor","ore":"ffd072","moss":"b59a39","wet":.64},
 "reed":{"high":"bench","low":"tor","ore":"ffda99","moss":"a9c757","wet":.94},
 "fen":{"high":"fin","low":"bench","ore":"6dfbe4","moss":"4e9b75","wet":1.},
 "steppe":{"high":"table","low":"bench","ore":"ffcf87","moss":"dbad5b","wet":.09},
 "ember":{"high":"basalt","low":"fin","ore":"ff7637","moss":"b65f33","wet":.01},
 "prism":{"high":"crystal","low":"fin","ore":"67e9ff","moss":"6e97c5","wet":.14}}
# A fault follows the buried bed. Cutting a notch above it must not move
# unrelated obstacles or groves across the valley. Only the final mesh
# supplies contact positions and support normals to the player.
class Bed extends Apron:
 func relief(p:Vector2,r:float,a:float,f:float,kind:String)->float:
  return grade(p,r,a,f,kind)

# A private survey serves only one island. Evaluate its source relief once
# per corner, keeping a temporary second view for grove and fault planning.
class Survey extends Apron:
 var source:=Bed.new(true)
 var ray:=-1
 var extent:=0.
 func land_corner(sector:int,row:int,radius:float,angle:float,form:String)->Vector3:
  var key:=Vector2i(posmod(sector,SEGMENTS),row)
  if corners.has(key):return corners[key]
  var a:=TAU*key.x/SEGMENTS
  if key.x!=ray:
   ray=key.x
   extent=radius*headland(a,angle)
  var f:=float(row)/land_rings(form)
  var p:=polar(a,extent*f)
  var h:=grade(p,radius,angle,f,form)
  var point:=Vector3(p.x,h,p.y)
  source.corners[key]=point
  if h>SILL:point.y=_erode(p,radius,angle,f,form,h)
  corners[key]=point
  return point

var bed:Bed
var shelf:=Shelf.new()
var occupied:Dictionary={}
var coast:Coast
var land:Dictionary
var climate:Biome
var style:Dictionary
var radius:float
var phase:float
var ground:MeshInstance3D
var extra:Callable
var solids:=PackedVector3Array()
var stones:Dictionary={}
var breakers:=PackedVector3Array()
var tideline:=PackedVector3Array()
var trees:Array[Transform3D]=[]
var root_drops:Dictionary={}
var shade:Array[Transform3D]=[]
var rng:=RandomNumberGenerator.new()
var center:=Vector3.ZERO
var spans:Dictionary={}
var scarp_feet:=PackedVector3Array()
# Primary shoulders only. Reuse the measured fall line for the talus.
var ledge_faces:=PackedVector4Array()
var tiles:Dictionary={}
var drifts:Dictionary={}
var scrub:Dictionary={}
var foreshore:Dictionary={}
var strandline:Dictionary={}
var tide_feet:Array[PackedVector3Array]=[]
var verge:Array=[]
var pioneers:Array=[]
var undeveloped:=false

static func build(surface:Coast,parent:Node3D,e:Dictionary,center:=Vector3.ZERO,exclude:=Callable()) -> MeshInstance3D:
 var survey=new()
 survey.prepare(e,center,exclude)
 survey.measure()
 return survey.attach(surface,parent)

static func reserved(p:Vector2,margin:=0.) -> bool:
 var apron:=Vector2(PAD.x,maxf(PAD.y,p.y))
 if p.distance_to(apron)<18.+margin or p.length()<7.+margin:return true
 if p.distance_to(Geometry2D.get_closest_point_to_segment(p,PAD,Vector2.ZERO))<4.+margin:return true
 return p.distance_to(Vector2(clampf(p.x,PAD.x,17.),PAD.y))<4.+margin

static func footprints(terrain:MeshInstance3D) -> PackedVector3Array:
 return terrain.get_meta(&"biome_footprints",PackedVector3Array())

# Opt in on touchdown only. Rocks keep their actual ledges and openings.
# A single static body follows the same island transform as the visuals.
static func add_obstacles(terrain:MeshInstance3D,walk_layer:int) -> StaticBody3D:
 var island:=terrain.get_parent()
 var body:=island.get_node_or_null("WildObstacles") as StaticBody3D
 if body:return body
 body=StaticBody3D.new()
 body.name="WildObstacles";body.collision_layer=walk_layer;body.collision_mask=0
 # Cook each unit mesh once. Every instance uses a uniform scale.
 var groups:Dictionary=terrain.get_meta(&"biome_stones",{})
 for kind:String in groups:
  var rock:=Rocks.model(kind).create_trimesh_shape()
  for frame:Transform3D in groups[kind]:
   var owner:=body.create_shape_owner(body)
   body.shape_owner_add_shape(owner,rock)
   body.shape_owner_set_transform(owner,frame)
 var trunk:=CylinderShape3D.new()
 trunk.height=.49;trunk.radius=.061
 for tree:Transform3D in terrain.get_meta(&"biome_trees",[]):
  var owner:=body.create_shape_owner(body)
  body.shape_owner_add_shape(owner,trunk)
  body.shape_owner_set_transform(owner,tree.translated_local(UP*.19))
 island.add_child(body)
 return body

# Resource preparation and upload stay on the main thread. A survey owns its
# numeric buffers and height cache even when the pilot changes direction.
func prepare(e:Dictionary,at:Vector3,exclude:=Callable())->void:
 center=at
 # Only the Atlas district contract may release its reserved parcel to
 # temporary ground cover. Honour any other caller’s custom exclusion.
 undeveloped=not e.has("district") and exclude==preload("frontier_district.gd").reserved
 coast=Survey.new(true)
 land=e.land.duplicate();radius=land.radius;extra=exclude
 climate=Biome.new(e.key,land.form)
 style=RECIPES[climate.id]
 rng.seed=climate.tile_seed+101
 phase=rng.randf()*TAU
 for key in [style.high,style.low,"bridge","bench","drop_"+str(style.high if climate.id in ["ember","prism"] else "fin")]:
  spans[key]=Rocks.width(key)
 spans.spur=maxf(Rocks.width("spur"),Rocks.width("worn_spur"))
 scarp_feet=Rocks.model("spur").get_meta(&"toes")
 tide_feet.clear()
 for type in 2:
  tide_feet.append(Tides.piece(climate.id,type).get_meta(&"tide_toes"))
 for key in ["tree","meadow","bank"]:spans[key]=Plants.width(climate.id,key)

func measure()->void:
 shelf.measure(coast,land,climate.id,phase)
 _faults()
 _keel()
 _groves()
 _trace_channels()
 _meadow()

func attach(surface:Coast,parent:Node3D)->MeshInstance3D:
 # Keep the navigation cache of the original local ports isolated.
 if surface is Apron:
  surface.height_key=coast.height_key;surface.height_form=coast.height_form
  surface.corners=coast.corners
 coast=surface
 ground=shelf.build(coast,parent,land,climate.id,phase,center)
 climate.bind(ground.mesh,null)
 _dress()
 ground.set_meta(&"biome_swell",shelf.swell)
 ground.set_meta(&"biome_footprints",solids)
 ground.set_meta(&"biome_stones",stones)
 ground.set_meta(&"biome_trees",trees)
 return ground

func _dress()->void:
 _materials()
 _reef()
 _outcrops()
 _plant()

func _materials() -> void:
 var palette:=climate.recipe
 var earth:=climate.ground
 earth.shader=preload("res://shaders/biome_strata.gdshader")
 for key:String in MAPS:earth.set_shader_parameter(key,load(TILES+key+".res"))
 earth.set_shader_parameter("joints",coast.land.get_shader_parameter("pebbles"))
 earth.set_shader_parameter("apron",Vector3(PAD.x,PAD.y,Apron.DIAL))
 earth.set_shader_parameter("turf_tint",Color(palette.ground))
 earth.set_shader_parameter("stone_tint",Color(palette.rock))
 earth.set_shader_parameter("sand_tint",Color(SOILS[climate.id][0]))
 earth.set_shader_parameter("low_tint",Color(SOILS[climate.id][1]))
 earth.set_shader_parameter("mineral",Color(style.ore))
 earth.set_shader_parameter("lichen",Color(style.moss))
 earth.set_shader_parameter("moisture",style.wet)
 earth.set_shader_parameter("heat",float(climate.id=="ember"))
 earth.set_shader_parameter("crystal",float(climate.id=="prism"))
 earth.set_shader_parameter("bedding",Vector3(.087*cos(phase),.31+.13*sin(phase),.087*sin(phase)))
 var sea:=ShaderMaterial.new()
 sea.shader=preload("res://shaders/biome_shoals.gdshader")
 sea.set_shader_parameter("ripples",earth.get_shader_parameter("ripples"))
 sea.set_shader_parameter("channel",Color(palette.water).darkened(.19))
 var sand:Color={"fen":Color("498d82"),"reed":Color("bdd08b"),"ember":Color("76acaa"),
  "prism":Color("a0edfc")}.get(climate.id,Color("94f2c4"))
 sea.set_shader_parameter("shallows",Color(palette.water).lerp(sand,.43))
 sea.set_shader_parameter("haze",Color(palette.haze))
 var water:=ground.get_parent().get_node("Water") as MeshInstance3D
 water.mesh.surface_set_material(0,sea)

func _avoid(p:Vector2,span:float) -> bool:
 return reserved(p,span) or (extra.is_valid() and extra.call(p,span))

func _bed(p:Vector2)->float:
 return bed.shore_height(p,radius,land.angle,land.form)

func _height(p:Vector2) -> float:
 return coast.shore_height(p,radius,land.angle,land.form)

func _spot(a:float,fraction:float) -> Vector2:
 return coast.polar(a,radius*coast.headland(a,land.angle)*fraction)

func _pose(p:Vector2,y:float,angle:float,size:float) -> Transform3D:
 return Transform3D(Basis(UP,angle).scaled(Vector3.ONE*size),Vector3(p.x,y,p.y))

func _shadow(p:Vector2,h:float,size:float) -> void:
 var frame:=_pose(p,h,0.,size)
 frame.origin+=center
 shade.append(frame)

# These are the vertices of the two bottom caps, not the projecting lip.
# Fit to the same triangles the pilot walks on. At a sharp ravine wall
# try the opposite end of the split first, then leave the gully open if
# even the shorter heel would be visible. Only the steep shoulder pass
# uses this adjustment. The low foreshore has a separate landing survey.
func _seat(placement:Transform3D,limit:float)->float:
 var drop:=0.
 for foot in scarp_feet:
  var tip:=placement*foot
  var floor_y:=_height(Vector2(tip.x,tip.z))
  if not is_finite(floor_y):return INF
  drop=maxf(drop,tip.y-floor_y)
  if drop>limit:return INF
 return drop

func _stone(kind:String,p:Vector2,size:float,angle:float,offshore:=false,shoulder:=false) -> bool:
 var width:float=spans[kind]*size
 if _avoid(p,width):return false
 var h:=shelf.offshore_height(p) if offshore else _height(p)
 if not is_finite(h) or (not offshore and h<Coast.SEA_Y-.08):return false
 if shoulder:
  var height:=h-.04*size
  var drop:=_seat(_pose(p,height,angle,size),.193*size)
  if drop>.066*size:
   # The long buried wedge has a downhill side. Refit to the local
   # face without ever turning the footing back towards the camera.
   var grade:=shelf.planting_plane(p,true)
   if grade.is_finite() and grade.y<.96:
    var turn:=-Vector2(-grade.z,grade.x).angle()
    var adjusted:=_seat(_pose(p,height,turn,size),minf(drop,.193*size))
    if adjusted<drop:
     angle=turn
     drop=adjusted
  if not is_finite(drop):return false
  if drop>0.:h-=drop+.008*size
 # Salt and prevailing winds cut through the upper course first. Both
 # cuts have the same surveyed base, so erosion cannot change a landing.
 if (size>=4. and (kind==style.high or kind=="bench")) or shoulder:
  var facing:=sin(phase-angle+land.angle)+.53*cos(angle*.83-phase)
  var sheltered:=shelf.cover_at(p,h,1.) if not offshore else .24
  # On a broad ridge, alternating hard and friable courses can face
  # the same wind. Keep neighbouring summits from sharing one outline.
  var cut:=sheltered+.26*facing<.47
  if not offshore and size>=.1*radius and kind==style.high:
   var courses:Array=stones.get("worn_"+kind if cut else kind,[])
   for other:Transform3D in courses:
    var reach:=other.basis.y.length()
    var previous:=Vector2(other.origin.x,other.origin.z)
    if absf(reach-size)<.23*size and absf(other.origin.y-h)<.31*size and previous.distance_squared_to(p)<3.1*size*size:
     cut=not cut
     break
  if cut:kind="worn_"+kind
 if not stones.has(kind):stones[kind]=[]
 stones[kind].append(_pose(p,h-.04*size,angle,size))
 solids.append(Vector3(p.x,p.y,width))
 if not offshore:_shadow(p,h,1.68*width)
 elif kind=="bridge":
  # Trace the feet separately. There is open water under the arch.
  for side:float in [-1.,1.]:
   var foot:=p+Vector2.from_angle(-angle)*.5*size*side
   breakers.append(Vector3(foot.x,foot.y,size*(.26 if side<0. else .33)))
 else:breakers.append(Vector3(p.x,p.y,width*.76))
 return true

# Sample both sides of the slope. A resistant bed runs along the contour,
# then fans into a few lower slabs down the fall line. Leave breaks between
# ridges instead of scattering identical pillars at uniform intervals.
func _faults() -> void:
 bed=(coast as Survey).source
 bed.height_key=coast.height_key
 bed.height_form=coast.height_form
 rng.seed=climate.tile_seed+211
 var candidates:Array[Vector4]=[]
 var step:=radius*.024
 for i in 124:
  var p:=_spot(phase+i*2.399963,rng.randf_range(.24,.91))
  var h:=_bed(p)
  if not is_finite(h) or h<Coast.SEA_Y+.12:continue
  var slope:=Vector2(_bed(p+Vector2.RIGHT*step)-h,_bed(p+Vector2.DOWN*step)-h)/step
  if not slope.is_finite():continue
  var score:=minf(1.1,slope.length())+1.9*h/radius+rng.randf()*.59
  candidates.append(Vector4(p.x,p.y,slope.angle(),score))
 candidates.sort_custom(func(a:Vector4,b:Vector4):return a.w>b.w)
 var hubs:=PackedVector2Array()
 var count:=14 if radius>240. else 9
 for fault in candidates:
  if hubs.size()>=count:break
  var p:=Vector2(fault.x,fault.y)
  var space:=radius*.28
  for q:Vector2 in hubs:space=minf(space,p.distance_to(q))
  if space<radius*.257:continue
  var span:=rng.randf_range(.116,.223)*minf(radius,244.)
  if climate.id=="reed":span*=.58
  var yaw:=PI*.5-fault.z
  if not _stone(style.high,p,span,yaw):continue
  hubs.append(p)
  var down:=-Vector2.from_angle(fault.z)
  for j in 5:
   var q:=p+span*(down*rng.randf_range(.11,.67)+down.orthogonal()*(j-2.)*.34)
   var size:=span*rng.randf_range(.27,.72)*(1.-.13*absf(j-2.))
   _stone(style.high if j==1 else style.low,q,size,yaw+rng.randf_range(-.42,.42))
 # Fractured shoals extend out of the lagoon floor, away from the approach.
 rng.seed=climate.tile_seed+257
 var bridge:=climate.id in ["steppe","orchard","autumn","reed"] and rng.randf()<.76
 for i in 4:
  var a:=phase+i*1.58+rng.randf_range(-.29,.29)
  var p:=coast.polar(a,radius*rng.randf_range(1.72,2.24))
  var size:=radius*rng.randf_range(.14,.31)
  var heading:=PI*.5-a
  if bridge:
   if _stone("bridge",p,radius*.42,heading,true):bridge=false;continue
  var formation:=rng.randi_range(2,5)
  for j in formation:
   var offset:=Vector2((j-1.)*.54,rng.randf_range(-.24,.24))
   var q:=p+offset.rotated(a+1.27)*size
   var h:=size*(1.-.16*absf(j-1.))*rng.randf_range(.82,1.31)
   _stone(style.high if j==1 or j==2 else style.low,q,h,heading+.42*j,true)
 # Angular scree lies near the wet edge. Most of the beach remains open.
 rng.seed=climate.tile_seed+269
 for i in 22:
  var a:=phase+i*2.399963
  var p:=_spot(a,rng.randf_range(.78,.94))
  var width:=rng.randf_range(1.1,3.85)
  for j in 3:
   var q:=p+Vector2.from_angle(a+1.61)*width*.79*j
   _stone("bench",q,width/(1.+.57*j),a+.64*j)

# Follow the carved channels and crater pools, including the diagonals
# of the triangles. Neither plant placement nor foam assumes a round pond.
func _trace_channels()->void:
 const N:=Coast.SEGMENTS
 const SEA:=Coast.SEA_Y
 var points:=shelf.points
 for row in coast.land_rings(land.form):
  var base:=row*N
  for i in N:
   var k:=(i+1)%N
   var p:=points[base+i]
   for q:Vector3 in [points[base+N+i],points[base+N+k],points[base+k]]:
    if (p.y>SEA)==(q.y>SEA):continue
    var water:=p.lerp(q,(SEA-p.y)/(q.y-p.y))
    var flow:=q-p if p.y>SEA else p-q
    tideline.append(Vector3(water.x,water.z,atan2(flow.z,flow.x)))

# One small, mipmapped depth imprint. Swash follows the actual stacks and
# the three existing seabed peaks, and costs no decals or additional draws.
func _reef()->void:
 const SIDE:=320
 var image:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
 image.fill(Color.WHITE)
 var scale:=SIDE/(radius*6.33)
 for pin:Vector3 in [Vector3(-.54,-1.37,.164),Vector3(-.78,-1.48,.127),Vector3(.93,.91,.116)]:
  var foot:=Vector2(pin.x,pin.y).rotated(-land.angle)*radius
  breakers.append(Vector3(foot.x,foot.y,radius*pin.z))
 for mark in tideline:
  var at:=Vector2(mark.x,mark.y)*scale+Vector2.ONE*SIDE*.5
  coast._shade(image,at,5.,false)
 for anchor:Vector3 in breakers:
  var at:=Vector2(anchor.x,anchor.y)*scale+Vector2.ONE*SIDE*.5
  coast._shade(image,at,3.74*anchor.z*scale,false)
 image.convert(Image.FORMAT_R8)
 image.generate_mipmaps()
 var node:=ground.get_parent().get_node("Water") as MeshInstance3D
 var sea:=node.mesh.surface_get_material(0) as ShaderMaterial
 sea.set_shader_parameter("banks",ImageTexture.create_from_image(image))
 sea.set_shader_parameter("bank_scale",scale/SIDE)

# Continue the local mineral below the lagoon. Group inverted teeth where
# the shelf actually projects, without changing a single vertex of the land.
func _keel()->void:
 rng.seed=climate.tile_seed+313
 var kind:="drop_"+str(style.high if climate.id in ["ember","prism"] else "fin")
 var row:=coast.land_rings(land.form)+Shelf.LAGOON+9
 var frames:=[]
 for i in 6:
  var j:=rng.randi_range(0,Coast.SEGMENTS-1)
  var length_m:=radius*rng.randf_range(.43,.93)
  for k in 3:
   var p:=shelf.points[row*Coast.SEGMENTS+(j+k)%Coast.SEGMENTS]
   var h:=length_m*rng.randf_range(.54,.87) if k!=1 else length_m
   var r:float=spans[kind]*h
   if _avoid(Vector2(p.x,p.z),r):continue
   frames.append(_pose(Vector2(p.x,p.z),p.y,PI*.5-atan2(p.z,p.x),h))
 if not frames.is_empty():stones[kind]=frames

# All levels of a batch share their culling volume. Texture coordinates
# carry the local origin, never the flight's continuously changing basis.
func _batch(label:String,frames:Array,models:Array,material:ShaderMaterial,ends:Array,
 cover:=false,proxy:MultiMeshInstance3D=null,start:=0.) -> MultiMeshInstance3D:
 if frames.is_empty():return null
 var last:MultiMeshInstance3D
 var box:AABB=models[0].get_aabb()
 for mesh:Mesh in models:box=box.merge(mesh.get_aabb())
 var bounds:=AABB(frames[0].origin,Vector3.ZERO)
 for frame:Transform3D in frames:bounds=bounds.merge(frame*box)
 for level in models.size():
  var data:=MultiMesh.new()
  data.transform_format=MultiMesh.TRANSFORM_3D
  data.use_custom_data=true
  # GLES multiplies vertex pigment by the per-instance colour.
  data.use_colors=RenderingServer.get_current_rendering_method()=="gl_compatibility"
  data.mesh=models[level]
  data.instance_count=frames.size()
  var contact:=PackedFloat32Array()
  for i in frames.size():
   var frame:Transform3D=frames[i]
   var p:=frame.origin
   data.set_instance_transform(i,frame)
   if data.use_colors:data.set_instance_color(i,Color.WHITE)
   var y:=p.y
   if label=="Canopy" and level==0:
    y=root_drops[Vector2(p.x,p.z)]
    contact.append(y)
   data.set_instance_custom_data(i,Color(p.x,y,p.z,atan2(frame.basis.z.x,frame.basis.z.z)))
  var view:=MultiMeshInstance3D.new()
  view.name=label+str(level)
  view.multimesh=data
  view.material_override=material
  view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if not contact.is_empty():preload("fruit_focus.gd").mark(view,frames,contact)
  if cover:view.add_to_group("ground_cover")
  if label.begins_with("Fallow"):Fallow.hold(ground,view)
  Lod.band(view,bounds.grow(.24),start if level==0 else ends[level-1],ends[level])
  ground.get_parent().add_child(view)
  if proxy:view.visibility_parent=view.get_path_to(proxy)
  last=view
 return last

func _outcrops()->void:
 var paint:=climate.ground.duplicate() as ShaderMaterial
 paint.set_shader_parameter("outcrop",true)
 for kind:String in stones:
  var models:=[Rocks.model(kind),Rocks.model(kind,true)]
  var frames:Array=stones[kind]
  if kind=="bench":
   # Cull the small shoreline stones independently on approach.
   # Their shapes and walk contacts are unchanged.
   var shingle:=[]
   var slabs:=[]
   for frame:Transform3D in frames:
    if frame.basis.y.length()<4.:shingle.append(frame)
    else:slabs.append(frame)
   _batch("Shingle",shingle,models,paint,[radius*2.72,radius*3.27+60.])
   frames=slabs
  _batch("Strata_"+kind,frames,models,paint,[radius*3.86,maxf(5200.,radius*14.)])

# Local crowding cells. A sapling needs a gap in the crowns. Small plants
# can grow under that same crown, but not in a trunk or a stone.
func _occupy(p:Vector2,canopy:float,stem:float)->void:
 var a:=Vector2i(((p-Vector2.ONE*canopy)/16.).floor())
 var b:=Vector2i(((p+Vector2.ONE*canopy)/16.).floor())
 var entry:=Vector4(p.x,p.y,canopy*canopy,stem*stem)
 for x in range(a.x,b.x+1):
  for z in range(a.y,b.y+1):
   var key:=Vector2i(x,z)
   if not occupied.has(key):occupied[key]=[]
   occupied[key].append(entry)

func _crowded(p:Vector2,tall:bool)->bool:
 var key:=Vector2i((p/16.).floor())
 if not occupied.has(key):return false
 for obstacle:Vector4 in occupied[key]:
  if p.distance_squared_to(Vector2(obstacle.x,obstacle.y))<(obstacle.z if tall else obstacle.w):return true
 return false

# Number of groves, roots per grove, mature height. Open volcanic ground
# and glass have a few sheltered pockets rather than an orchard in disguise.
const GROVES:={
 "orchard":[45,9,10.],"autumn":[48,9,12.],"fen":[86,10,21.],"reed":[39,8,11.],
 "prism":[23,5,5.8],"ember":[18,5,7.4],"steppe":[17,5,7.6]}
func _rooted(soil:Coast,p:Vector2,y:float,h:float)->bool:
 if not is_finite(y) or y<-.47 or (climate.id=="reed" and y>2.56):return false
 for k in 4:
  var q:=p+Vector2.from_angle(k*PI*.5)*(.086*h)
  if absf(soil.shore_height(q,radius,land.angle,land.form)-y)>.075*h:return false
 return true

func _groves()->void:
 for item:Vector3 in solids:_occupy(Vector2(item.x,item.y),item.z+1.46,item.z*.9)
 var recipe:Array=GROVES[climate.id]
 var spread:=maxf(.72,spans.tree)
 rng.seed=climate.tile_seed+331
 for i in int(recipe[0]):
  var a:=phase+i*2.399963
  var focus:=_spot(a,sqrt(rng.randf_range(.036,.89)))
  var bearing:=Vector2.from_angle(a+rng.randf_range(.77,1.91))
  var size:float=recipe[2]*rng.randf_range(.69,1.23)
  # Several scattered groves run along the easy ground near the approach.
  if i<5:focus=PAD+Vector2.from_angle(-.48-.67*i)*rng.randf_range(28.,47.)
  for j in int(recipe[1]):
   var offset:=bearing*(j*.69-2.36)+bearing.orthogonal()*rng.randf_range(-1.17,1.17)
   var p:=focus+offset*size
   var h:=size*rng.randf_range(.62,1.36)
   if _avoid(p,h*spread+.17) or _crowded(p,true):continue
   if not _rooted(bed,p,_bed(p),h):continue
   var yaw:=rng.randf()*TAU
   _occupy(p,h*.64,h*.092)
   var y:=_height(p)
   if not _rooted(coast,p,y,h):continue
   var origin:=y-.016*h
   trees.append(_pose(p,origin,yaw,h))
   var reach:=(.342 if climate.id=="fen" else .245)*h
   var low:=shelf.root_floor(p,reach)
   # Only the tapered toes descend. Store the extra drop in model units
   # for the nearest canopy, outside the trunk and the landing outline.
   root_drops[p]=maxf(0.,(origin-low+.036)/h-.081)
   solids.append(Vector3(p.x,p.y,h*.067))
   _shadow(p,y,h)
 bed.corners.clear()
 bed=null
 _shoulders()
 _spurs()
 _sea_stacks()
 _headwalls()

# Follow the highest exposed vertices, not a fixed object catalogue. Stone
# positions use the surveyed cut in the lagoon, also used by the foam.
func _sea_stacks()->void:
 if shelf.reefs.is_empty():return
 var cuts:=Array(shelf.reefs)
 cuts.sort_custom(func(a:Vector4,b:Vector4):return a.z>b.z)
 var base:=coast.land_rings(land.form)*Shelf.N
 var hubs:=PackedVector2Array()
 rng.seed=climate.tile_seed+452
 for cut:Vector4 in cuts:
  if hubs.size()>=4:break
  var p:=Vector2(cut.x,cut.y)
  var gap:=radius
  for q:Vector2 in hubs:gap=minf(gap,p.distance_to(q))
  if gap<radius*.14:continue
  var reach:=minf(radius*.198,cut.z*.91+radius*.024)
  var axis:=Vector2.from_angle(cut.w+1.07+sin(phase+cut.w*3.)*.62)
  # At the growing settlement, keep the entire ferry approach low.
  var near_lane:=p.y>0. and absf(p.x-PAD.x)<p.y+reach+17.
  if near_lane:reach=minf(6.4,reach)
  if _avoid(p,reach) or not shelf.beyond_lip(p,reach,base):continue
  hubs.append(p)
  for j in 5:
   var main:=j==0 or j==2
   var margin:=.0 if j==0 else rng.randf_range(.31,.73)
   var q:=p+reach*margin*axis.rotated((j-1)*2.401)
   var size:=reach*(1. if not j else rng.randf_range(.36,.77))
   var kind:String=style.high if main and not near_lane else "bench"
   var width:float=spans[kind]*size
   if not shelf.beyond_lip(q,width+.32,base):continue
   var h:=shelf.offshore_height(q)
   if h<Coast.SEA_Y-size*.21:continue
   _stone(kind,q,size,-axis.angle()+rng.randf_range(-.34,.51),true)

# A broken reef grows from a resistant promontory, with a submerged tail.
# The broad courses and the receding fragments follow the same line. Keep
# the low approach clear, and the entire toe outside the landing lattice.
func _spurs()->void:
 const N:=Shelf.N
 var base:=coast.land_rings(land.form)*N
 var left:=clampi(roundi(.12*radius),14,28)
 rng.seed=climate.tile_seed+449
 var start:=rng.randi()%N
 for n in N:
  if left<=0:break
  var i:=(start+43*n)%N
  var strength:=shelf.exposure[i]
  if strength<.57 or shelf.surf[i].x<3.9:continue
  var p:=shelf.points[base+i]
  var lip:=Vector2(p.x,p.z)
  var distance:=shelf.surf[i].x
  var tide:=Vector2(shelf.swell[i].x,shelf.swell[i].y)
  var room:=distance*shelf.surf[i].y
  if tide.y>0. and absf(tide.x-PAD.x)<tide.y*.87+20.:continue
  if room<3.1 or _crowded(tide,true):continue
  var scale:=minf(minf(radius*.049,10.),room*.85)*lerpf(.73,1.,strength)
  var axis:=lip.direction_to(tide).rotated(phase*.12-.35+sin(land.angle+6.*i*TAU/N)*.78)
  var yaw:=-axis.angle()
  var count:=mini(left,rng.randi_range(3,5))
  for j in count:
   var q:=tide+scale*(axis*(.37*j-.3)+axis.orthogonal()*rng.randf_range(-.23,.23))
   var size:=scale*(1.-.16*j)*rng.randf_range(.84,1.12)
   var kind:="bench"
   if j==1 and climate.id in ["prism","ember","autumn"]:
    kind=style.high
    size*=.68
   var width:float=spans[kind]*size
   if _crowded(q,false) or not shelf.beyond_lip(q,width+.16,base):continue
   var h:=shelf.offshore_height(q)
   if h<Coast.SEA_Y-size*.31 or h>Coast.SEA_Y+1.15:continue
   if _stone(kind,q,size,yaw+rng.randf_range(-.21,.21),true):
    _shadow(q,h,width*1.42)
    _occupy(q,maxf(width,scale*1.23),width*.60)
    left-=1

# Hard courses in the grassy headlands. Read the actual fall line near
# each sea-facing break, then follow the contour in both directions.
# These are walkable rocks in the landing survey, not a grass decal.
func _headwalls()->void:
 const N:=Shelf.N
 var rings:=coast.land_rings(land.form)
 var left:=clampi(roundi(radius*.157),18,44)
 var gap:=clampf(radius*.125,14.,38.)
 var hubs:=PackedVector2Array()
 rng.seed=climate.tile_seed+509
 var start:=rng.randi()%N
 for n in N:
  if left<=0:break
  var i:=(start+43*n)%N
  var outer:=shelf.points[rings*N+i]
  var ray:=Vector2(outer.x,outer.z)
  var out:=ray.normalized()
  var spot:=Vector2.INF
  var axis:=out.orthogonal()
  var best:=.18
  for k in range(1,6):
   var q:=ray*(.998-.047*k)
   var plane:=shelf.planting_plane(q)
   if not plane.is_finite() or plane.y>.91 or plane.y<.67 or plane.w<1.42:continue
   var normal:=Vector2(plane.x,plane.z)
   var score:=normal.dot(out)+.25*shelf.exposure[i]-.33*shelf.cover_at(q,plane.w,plane.y)
   if score<=best or _crowded(q,true) or _avoid(q,6.):continue
   best=score
   spot=q
   axis=normal.normalized().orthogonal()
  if not spot.is_finite():continue
  var room:=true
  for other in hubs:
   if other.distance_squared_to(spot)<gap*gap:room=false;break
  if not room:continue
  var scale:=clampf(radius*.046,5.,10.4)*rng.randf_range(.71,1.19)
  var before:=left
  var yaw:=-axis.angle()+rng.randf_range(-.27,.27)
  for j:float in [0.,.67,-.73,1.24,-1.27]:
   var q:=spot+scale*(axis*j+out*(.16*j*j+rng.randf_range(-.14,.14)))
   var size:=scale*(1.-.49*absf(j))*rng.randf_range(.76,1.09)
   var reach:float=spans.bench*size+.28
   if _avoid(q,reach) or _crowded(q,true):continue
   if Lookout.reserved(q-PAD,reach) or Hollow.reserved(q-PAD,reach):continue
   var face:=shelf.planting_plane(q)
   if not face.is_finite() or face.y>.913 or face.y<.68 or face.w<1.15:continue
   var angle:=yaw+rng.randf_range(-.21,.21)
   var support:=_height(q)
   if not is_finite(support):continue
   # The exposed plate must meet the bank at the front and both ends.
   var seat:=true
   for foot:Vector2 in [Vector2(-.47,.05),Vector2(.37,.11),Vector2(-.19,-.41),Vector2(-.11,.36)]:
    var floor_y:=_height(q+foot.rotated(-angle)*size)
    if not is_finite(floor_y) or floor_y<support-.45*size:seat=false;break
   if not seat:continue
   if _stone("bench",q,size,angle):
    left-=1
    if left<=0:break
  if left<before:
   hubs.append(spot)
   _occupy(spot,scale*1.46,scale*.68)

# Short ledges crop out where a slope cuts across the bedding. Exposed
# shelves fracture in the same direction, trailing smaller offsets on one
# side. Survey after the groves so these never displace a mature root.
func _shoulders()->void:
 rng.seed=climate.tile_seed+407
 var rows:=coast.land_rings(land.form)
 var left:=clampi(roundi(radius*.18),22,65)
 var sample:=Shelf.N*rows
 for n in 312:
  if left<=0:break
  var at:=rng.randi_range(Shelf.N,sample-1)
  var point:=shelf.points[at]
  if point.y<5.7:continue
  var wall:=shelf.normals[at]
  if wall.y>.84 or wall.y<.29:continue
  var p:=Vector2(point.x,point.z)
  var axis:=Vector2(-wall.z,wall.x).normalized()
  if _crowded(p,true) or _avoid(p,3.3):continue
  var measure:=clampf(radius*.051,5.1,13.7)*rng.randf_range(.69,1.17)
  if shelf.cover_at(p,point.y,wall.y)>.62:measure*=.68
  var yaw:=-axis.angle()+rng.randf_range(-.17,.17)
  var grade:=rng.randf_range(-.12,.12)
  var before:=left
  # A resistant rib and a staggered return into the hillside. Across a
  # steep cut, the drop to the next rock matters more than its radius.
  # Break the seam on one side and carry a shorter slab down the face.
  var downhill:=Vector2(wall.x,wall.z).normalized()
  var grade_scale:=clampf(wall.y/maxf(.01,Vector2(wall.x,wall.z).length()),.29,1.27)
  var stagger:=-1. if sin(p.x*.47+phase+p.y*.39)<0. else 1.
  var split:=.41+.07*sin(p.y*.31+p.x*.15+phase)
  var front:=false
  for j in 4:
   var offset:=Vector2.ZERO
   var span:=measure
   var twist:=.0
   if j==1:
    offset=axis*(stagger*.167)+downhill*grade_scale*split
    span*=.625+grade
    twist=stagger*(.38+grade)
   elif j==2:
    offset=-axis*(stagger*.472)+downhill*(grade_scale*.14-grade*.58)
    span*=.644-grade*.7
    twist=-stagger*.24
   elif j==3:
    offset=axis*(stagger*.568)+downhill*grade_scale*(.21+grade)
    span*=.357+grade*.56
    twist=stagger*.17
   var q:=p+measure*offset
   var width:float=span*spans.spur
   if _avoid(q,width) or _crowded(q,false):continue
   var y:=_height(q)
   if not is_finite(y) or y<(2.24 if j==1 else 3.8) or absf(y-point.y)>measure*.62:continue
   if j==1 and (not front or y>=point.y-.14*measure):continue
   if not _stone("spur",q,span,yaw+twist+rng.randf_range(-.19,.19),false,true):continue
   if not j:
    front=true
    ledge_faces.append(Vector4(p.x,p.y,downhill.angle(),measure))
   left-=1
   if left<=0:break
  if left<before:_occupy(p,measure*.88,measure*.6)

func _leaves(cover:bool) -> ShaderMaterial:
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/biome_leaves.gdshader")
 mat.set_shader_parameter("sprays",preload("leaf_spray.gd").texture())
 mat.set_shader_parameter("ripples",climate.ground.get_shader_parameter("ripples"))
 mat.set_shader_parameter("occlusion",climate.ground.get_shader_parameter("occlusion"))
 mat.set_shader_parameter("shade_scale",climate.ground.get_shader_parameter("shade_scale"))
 mat.set_shader_parameter("leaf_tint",Color(climate.recipe.leaf))
 mat.set_shader_parameter("orchard",climate.id=="orchard" and not cover)
 mat.set_shader_parameter("small",cover)
 if not cover:Plants.timber(mat,climate.id)
 return mat

func _copses()->void:
 if trees.is_empty():return
 var distant:=Plants.model(climate.id,"tree",2)
 var mat:=_leaves(false)
 # A common visibility parent replaces every individual grove cell on
 # approach. Keep its near edge outside the walkable zone even on Near.
 var last:=maxf(radius*9.,2200.)
 var horizon:=_batch("HorizonTrees",trees,[Plants.model(climate.id,"tree",3)],
  mat,[last],false,null,radius*3.18)
 var step:=101. if radius>240. else 68.
 var tiles:={}
 var belts:={}
 for tree in trees:
  var pos:=tree.origin
  var cell:=Vector2i((Vector2(pos.x,pos.z)/step).floor())
  if not tiles.has(cell):tiles[cell]=[]
  tiles[cell].append(tree)
  if radius>240.:
   var block:=Vector2i((Vector2(cell)*.5).floor())
   if not belts.has(block):belts[block]=[]
   belts[block].append(tree)
 # On the great basins a walker can see dozens of distant groves from
 # one ledge. Four of their cells share the same low-detail batch.
 for block:Vector2i in belts:
  belts[block]=_batch("Woodland",belts[block],[distant],mat,[last],false,horizon,step*3.22)
 for cell:Vector2i in tiles:
  var form:=Plants.tree_form(climate.tile_seed,cell)
  var near:=Plants.model(climate.id,"tree",0,form)
  var mid:=Plants.model(climate.id,"tree",1,form)
  if belts.is_empty():
   _batch("Canopy",tiles[cell],[near,mid,distant],mat,[step*1.21,step*2.75,last],false,horizon)
  else:
   var block:=Vector2i((Vector2(cell)*.5).floor())
   _batch("Canopy",tiles[cell],[near,mid],mat,[step*1.21,last],false,belts[block])

func _meadow()->void:
 # Shade-lovers follow the actual tree roots, sward and flowers grow in
 # drifts along the bank. A separate stream keeps the tree survey stable.
 rng.seed=climate.tile_seed+461
 var rich:=climate.id in ["orchard","reed","autumn","fen"]
 var count:=360 if rich else 215
 var reach:=[spans.meadow,spans.bank]
 for i in count:
  var angle:=phase+2.399963*i
  var p:=_spot(angle,sqrt(rng.randf_range(.025,.918)))
  if i%3==0 and not trees.is_empty():
   var foot:=trees[rng.randi()%trees.size()].origin
   p=Vector2(foot.x,foot.z)+Vector2.from_angle(angle)*rng.randf_range(1.6,6.)
  elif climate.id=="reed" and i%3==1 and not tideline.is_empty():
   var bank:=tideline[rng.randi()%tideline.size()]
   p=Vector2(bank.x,bank.y)-Vector2.from_angle(bank.z)*rng.randf_range(.39,4.)
   angle=bank.z
  elif i%5==0:
   p=PAD+Vector2.from_angle(angle)*rng.randf_range(19.,53.)
  var root:=shelf.planting_plane(p)
  if not root.is_finite():continue
  var cover:=shelf.cover_at(p,root.w,root.y)
  if cover<(.19 if rich else .29) and i%3!=0:continue
  var bearing:=Vector2.from_angle(angle+1.18)
  if root.y<.976:bearing=Vector2(-root.z,root.x).normalized()
  var size:=rng.randf_range(.61,1.26)*lerpf(.75,1.27,cover)
  if climate.id=="fen":size*=1.61
  for j in (11 if rich else 7):
   var d:=bearing*rng.randf_range(-4.,4.)+bearing.orthogonal()*rng.randf_range(-1.94,1.94)
   var q:=p+d*size
   var kind:=1 if j<3 else 0
   if _avoid(q,reach[kind]*1.3*size+.17) or _crowded(q,false):continue
   var plane:=shelf.planting_plane(q)
   if not plane.is_finite() or plane.w<-.79:continue
   var normal:=Vector3(plane.x,plane.y,plane.z)
   var tile:=Vector2i((q/56.).floor())
   if not tiles.has(tile):tiles[tile]=[[],[]]
   var s:=size*rng.randf_range(.73,1.3)
   var pose:=_pose(q,plane.w-.045*s,rng.randf_range(0.,TAU),s)
   pose.basis=Basis(Quaternion(UP,normal))*pose.basis
   tiles[tile][kind].append(pose)
 _scatter()
 if not Colluvium.spread(self):return
 _thickets()
 if not preload("biome_bank.gd").spread(self):return
 foreshore=Strand.measure(self)
 verge=Verge.measure(self)
 if undeveloped:pioneers=Fallow.measure(self)
 strandline=Tides.banks(self)

# Both layers find the same outer dripline even after different rejections.
# Step 37 visits each of the 360/4 slots once and spreads sparse LOD
# across groves. In thin woodland unused slots revert to open ground.
func _dripline(i:int,direction:Vector2)->Vector2:
 var slot:=(i>>2)*37%90
 if slot>=trees.size():return Vector2.INF
 var tree:=trees[floori((slot+.5)*maxf(1.,trees.size()/90.))]
 var root:=Vector2(tree.origin.x,tree.origin.z)
 return root+(root.normalized()*.42+direction*.22)*tree.basis.y.y

# Low thickets take hold below an escarpment and along sheltered contour
# lines. The gradient turns a single family into a low fringe on walkable
# ground and a taller tier on the steep flanks. No change to the survey.
func _thickets()->void:
 rng.seed=climate.tile_seed+983
 var thorn:=climate.id in ["steppe","ember","prism"]
 var humid:=climate.id in ["fen","reed"]
 var budget:=clampi(roundi(radius*3.1),360,745)
 if thorn:budget=roundi(budget*.68)
 var region:=clampf(radius*.034,3.1,8.3)
 var shoots:=5 if thorn else 7
 var count:=0
 for i in 336:
  if count>=budget:break
  var a:=phase+2.399963*i
  var hub:=_dripline(i,Vector2.from_angle(a)) if i%4==2 else Vector2.INF
  var edge:=hub.is_finite()
  if i%4==0:
   var k:=rng.randi()%Shelf.N
   # A radial vertex lies on two faces. Reconstructing the buried
   # toe can round it onto the opposing grade. Centre inside the
   # strip and let the group cross the seam at its individual feet.
   var row:=coast.land_rings(land.form)*Shelf.N
   var t:=.17+.66*fposmod((i+1)*.618033989,1.)
   var rim:=shelf.points[row+k].lerp(shelf.points[row+(k+1)%Shelf.N],t)
   hub=Vector2(rim.x,rim.z)*rng.randf_range(.79,.964)
  elif not edge:hub=_spot(a,sqrt(rng.randf_range(.04,.921)))
  var soil:=shelf.planting_plane(hub,true)
  if not soil.is_finite() or soil.w<Coast.SEA_Y+.23:continue
  var wet:=shelf.cover_at(hub,soil.w,soil.y)
  var flank:=smoothstep(.026,.37,1.-soil.y)
  var vigour:=lerpf(.84-wet*.63,wet,.22) if thorn else wet
  if vigour+.37*flank<.44+rng.randf_range(-.12,.24):continue
  var axis:=Vector2(-soil.z,soil.x).normalized() if soil.y<.996 else Vector2.from_angle(a)
  # Keep low crowns touching. The two arms curl downhill from a denser
  # centre, set back from the grass and scree at the foot of a grove.
  var span:=minf(region,3.2+5.1*smoothstep(.012,.152,1.-soil.y))*(.8+.83*vigour)
  var lean:=rng.randf_range(-.26,.26)
  var fall:=axis.orthogonal()
  for j in shoots:
   if count>=budget:break
   var d:=.0 if not j else (j+rng.randf_range(-.55,.55))/shoots
   if j%2==1:d=-d
   var bend:=.0 if not j else d*(.31*d+lean)+rng.randf_range(-.16,.16)
   var q:=hub+span*(axis*d+fall*(bend-(.42 if edge else .0)))
   var hit:=soil if j==0 and not edge else shelf.planting_plane(q,true)
   if not hit.is_finite() or hit.w<Coast.SEA_Y+.32 or _crowded(q,false):continue
   var scale:=lerpf(1.,.57,absf(d))*(.63+.44*vigour)*rng.randf_range(.74,1.3)
   if humid:scale*=1.14
   if thorn:scale*=.83
   # Wind prunes the summit. On a gentle bank a bush spreads sideways.
   # Only grades beyond the gear's 22-degree limit carry tall scrub.
   var flank_width:=smoothstep(.012,.152,1.-hit.y)
   var high:=smoothstep(.074,.202,1.-hit.y)
   var stagger:=.89+.11*cos(3.2*d)
   var width:=scale*(1.63+3.18*flank_width)*stagger
   var height:=minf(1.045,scale*(.76+.32*flank_width))+scale*2.43*high*stagger
   var r:=width*1.23+.16
   if _avoid(q,r) or Lookout.reserved(q-PAD,r) or Hollow.reserved(q-PAD,r):continue
   var up:=Vector3(hit.x,hit.y,hit.z)
   var rotation:=Basis(Quaternion(UP,up))*Basis(UP,rng.randf()*TAU)
   var basis:=rotation*Basis.from_scale(Vector3(width,height,width))
   var frame:=Transform3D(basis,Vector3(q.x,hit.w,q.y)-up*.04*height)
   var key:=Vector2i(int(q.x>0.),int(q.y>0.))
   if not scrub.has(key):scrub[key]=[]
   scrub[key].append(frame)
   if height>1.21 and width>3. and j%2==0:_shadow(q,hit.w,width*.88)
   count+=1

# A separate random stream after the solids and the fine sprays. Paged
# Atlas surveys run this same numerical pass before any model is uploaded.
func _scatter()->void:
 var span:=maxf(84.,radius*.46)
 var arid:=climate.id in ["ember","prism","steppe"]
 var rings:=coast.land_rings(land.form)
 const N:=Coast.SEGMENTS
 _skerries(span,rings)
 rng.seed=climate.tile_seed+473
 for i in 360:
  var angle:=phase+2.399963*i
  var axis:=Vector2.from_angle(angle)
  var focus:=_dripline(i,axis) if i%4==2 else Vector2.INF
  if i%4==0:
   # Broken verges on both sides of the open approach, not a ring of
   # scenery at a fixed distance from the harbour.
   var side:=1. if rng.randf()<.5 else -1.
   focus=PAD+Vector2(side*rng.randf_range(18.,37.),rng.randf_range(-14.,64.))
  elif i%4==1:
   var k:=floori(fposmod(angle,TAU)*N/TAU)%N
   var a:=shelf.points[rings*N+k]
   var b:=shelf.points[rings*N+(k+1)%N]
   axis=Vector2(b.x-a.x,b.z-a.z).normalized()
   var cut:=shelf.surf[k]
   focus=Vector2(a.x,a.z).lerp(Vector2(b.x,b.z),rng.randf())
   focus+=axis.orthogonal()*(cut.x*cut.y-rng.randf_range(.0,8.))
  elif not focus.is_finite():
   focus=_spot(angle,sqrt(rng.randf_range(.015,.97)))
  var face:=shelf.planting_plane(focus,true)
  if not face.is_finite() or face.w<Coast.SEA_Y-.18:continue
  if face.y<.99:axis=Vector2(-face.z,face.x).normalized()
  var cover:=shelf.cover_at(focus,face.w,face.y)
  var gravel:=cover<(.62 if arid else .405) or face.w<-.32 or face.y<.84
  var scree:=gravel and face.y<.97
  var fall:=axis.orthogonal()
  var scale:=rng.randf_range(.79,1.51)
  var count:=rng.randi_range(5,9)
  for j in count:
   # A narrowing fringe follows the contour. Loose plates fan down the
   # fall line instead, with the largest plate still across the slope.
   var size:=scale
   var q:=focus
   if j:
    var t:=(j+rng.randf_range(-.45,.45))/count
    size*=lerpf(.82,.39,t)*rng.randf_range(.84,1.07)
    var spread:=rng.randf_range(-1.,1.)
    if scree:q+=scale*(axis*(spread*(.36+.92*t))+fall*(3.06*t))
    else:q+=scale*(axis*(t*(-2.48 if j%2==1 else 2.06))+fall*(.73*t*t+.46*spread))
   if _avoid(q,.71*size+.12) or _crowded(q,false):continue
   var hit:=face if j==0 else shelf.planting_plane(q,true)
   if not hit.is_finite() or hit.w<Coast.SEA_Y-.08:continue
   var chip:=gravel
   if j>=3 and absf(cover-.51)<.22 and rng.randf()<.24:chip=not gravel
   if hit.w<-.4 or hit.y<.77:chip=true
   var normal:=Vector3(hit.x,hit.y,hit.z)
   var yaw:=-axis.angle()+rng.randf_range(-.6,.6) if chip else rng.randf()*TAU
   var basis:=Basis(Quaternion(UP,normal))*Basis(UP,yaw)
   var height:=size
   if chip:
    # Keep plates nearly flush on landing grades. Only wet shingle
    # and steep talus stand proud of the surface.
    height=minf(.36,size)
    if hit.y<.81:height=size*1.17
    if hit.w<Coast.SEA_Y+.17:height=size*1.92
   var frame:=Transform3D(basis*Basis.from_scale(Vector3(size,height,size)),Vector3(q.x,hit.w,q.y))
   if chip and not _supported(frame):continue
   _drift(frame,span,int(chip))

# A long plate can straddle a convex fold even with its centre embedded.
# Check both ends of its lower skirt against the adjacent triangles.
func _supported(frame:Transform3D)->bool:
 for end:float in [-.62,.59]:
  var tip:=frame*Vector3(end,-.105,0.)
  var plane:=shelf.planting_plane(Vector2(tip.x,tip.z),true)
  if not plane.is_finite() or plane.w<tip.y:return false
 return true

func _drift(frame:Transform3D,span:float,kind:int)->void:
 var cell:=Vector2i((Vector2(frame.origin.x,frame.origin.z)/span).floor())
 if not drifts.has(cell):drifts[cell]=[[],[]]
 drifts[cell][kind].append(frame)

# Caps breaking the surf. Keep their full horizontal bounds outside
# the last landing triangle and between the two rays of this sector.
func _skerries(span:float,rings:int)->void:
 const N:=Coast.SEGMENTS
 rng.seed=climate.tile_seed+479
 for i in N:
  var k:=(i+1)%N
  if rng.randf()>.43 or minf(shelf.surf[i].x,shelf.surf[k].x)<=0.:continue
  var left:=shelf.points[rings*N+i]
  var right:=shelf.points[rings*N+k]
  var a:=Vector2(left.x,left.z)
  var b:=Vector2(right.x,right.z)
  var along:=(b-a).normalized()
  var start:=a+coast.polar(TAU*i/N,shelf.surf[i].x)
  var end:=b+coast.polar(TAU*k/N,shelf.surf[k].x)
  var focus:=start.lerp(end,rng.randf_range(.25,.75))
  var size:=rng.randf_range(1.26,2.47)
  for j in 6:
   var d:=Vector2.ZERO if j==0 else Vector2(rng.randf_range(-1.2,1.2),rng.randf_range(-.38,.58))
   var q:=focus+size*(along*d.x+along.orthogonal()*d.y)
   var width:=size*(1. if j==0 else rng.randf_range(.21,.67))
   var margin:=width*.65
   if (q-a).dot(along.orthogonal())<margin+.4:continue
   if a.normalized().cross(q)<margin or q.cross(b.normalized())<margin:continue
   if _avoid(q,width*.71+.12) or _crowded(q,false):continue
   var h:=shelf.offshore_height(q)
   var rise:=width*rng.randf_range(2.1,3.4)
   if h>Coast.SEA_Y+.08 or h+.11*rise<Coast.SEA_Y:continue
   var yaw:=-along.angle()+rng.randf_range(-.71,.71)
   var basis:=Basis(UP,yaw)*Basis.from_scale(Vector3(width,rise,width))
   _drift(Transform3D(basis,Vector3(q.x,h,q.y)),span,1)

# One cut per existing talus cell, independent of the display density.
# Sample across the whole group since the surf rocks are inserted first.
# A beach rounds off the crown. A dry steep face exposes longer blades.
func _flake_profile(frames:Array)->int:
 if frames.is_empty():return Rocks.PLATE
 var samples:=mini(frames.size(),11)
 var surf:=0
 var slope:=0.
 for j in samples:
  var pose:Transform3D=frames[floori((j+.5)*frames.size()/samples)]
  if pose.origin.y<-.15:surf+=1
  slope+=1.-pose.basis.y.normalized().y
 if surf>=samples*.35:return Rocks.SHINGLE
 return Rocks.SCREE if slope>samples*(.042+.049*style.wet) else Rocks.PLATE

func _drifts(mat:ShaderMaterial)->void:
 # Thin along each bank, with a shared end range for the projected cell.
 # Keep the cover density prefix and the interruptible upload budget.
 for sector:Vector2i in foreshore:
  var bed:Array=foreshore[sector]
  var mesh:=Strand.fringe(climate.id,sector.y==1)
  var reach:=maxf(83.,radius*.63+42.)
  _batch("Foreshore",bed,[mesh],mat,[reach],true)
 # Coarse wrack lines and salt grasses survive to the first canopy
 # break, while the centimetre-scale shells are already gone.
 for sector:Vector2i in strandline:
  var mesh:=Tides.piece(climate.id,sector.y)
  _batch("Strandline",strandline[sector],[mesh],mat,[radius*.88+72.],true)
 if not scrub.is_empty() or not pioneers.is_empty():
  var brush:=mat.duplicate() as ShaderMaterial
  brush.set_shader_parameter("brush",true)
  if climate.id in ["prism","ember"]:
   brush.set_shader_parameter("shale",true)
   brush.set_shader_parameter("grit",climate.ground.get_shader_parameter("granite"))
   brush.set_shader_parameter("leaf_tint",Color(style.ore))
  if climate.id in ["steppe","reed"]:
   brush.set_shader_parameter("sprays",preload("leaf_spray.gd").blades())
  ground.set_meta(&"biome_scrub",brush)
  var models:=[Scrub.model(climate.id,false),Scrub.model(climate.id,true)]
  var bands:=[maxf(158.,radius*1.15),maxf(520.,radius*4.)]
  for family:Array in scrub.values():_batch("Scrub",family,models,brush,bands,true)
  if not pioneers.is_empty():_batch("FallowShrubs",pioneers[Fallow.BUSH],[models[0]],brush,[85.],true)
 var blades:=mat.duplicate() as ShaderMaterial
 blades.set_shader_parameter("sprays",preload("leaf_spray.gd").blades())
 for key in ["meadow","bank"]:
  var tier:=int(key=="bank")
  var mesh:=Plants.model(climate.id,key)
  for patch:Array in tiles.values():
   _batch("Wild_"+key,patch[tier],[mesh],mat if tier else blades,[82. if tier else 73.],true)
 # Opaque leaves and shingle share the cover controls. Allow for distance
 # to the centre of the *batch* as well as the height of the survey camera.
 var tuft:=Plants.model(climate.id,"tuft")
 var oxide:=Color(climate.recipe.rock)
 var sand:=Color(SOILS[climate.id][0])
 var talus:=mat.duplicate() as ShaderMaterial
 talus.set_shader_parameter("shale",true)
 talus.set_shader_parameter("grit",climate.ground.get_shader_parameter("granite"))
 talus.set_shader_parameter("leaf_tint",Color(SOILS[climate.id][0]))
 if not pioneers.is_empty():
  _batch("FallowGrass",pioneers[Fallow.GRASS],[tuft],mat,[77.],true)
  _batch("FallowTalus",pioneers[Fallow.TALUS],[Rocks.flake(oxide,sand,Rocks.SCREE)],talus,[85.],true)
 # Keep the short margin in its own two small draws. The rest of the
 # island retains the original cover prefixes and talus profiles.
 if not verge.is_empty():
  _batch("KerbGrass",verge[0],[tuft],mat,[78.],true)
  _batch("KerbGrit",verge[1],[Rocks.flake(oxide,sand,Rocks.SHINGLE)],talus,[78.],true)
 var reach:=maxf(158.,radius*.58+78.)
 for patch:Array in drifts.values():
  _batch("Grass",patch[0],[tuft],mat,[reach],true)
  if patch[1].is_empty():continue
  var flake:=Rocks.flake(oxide,sand,_flake_profile(patch[1]))
  _batch("Talus",patch[1],[flake],talus,[reach],true)

# The low rushes follow actual bank grade. Lilies float a few centimetres
# above the lagoon plane, in the sheltered water by the same banks.
func _pools(mat:ShaderMaterial)->void:
 if climate.id not in ["reed","orchard","autumn"] or tideline.is_empty():return
 rng.seed=climate.tile_seed+489
 var frames:=[]
 var reach:=Plants.width(climate.id,"lily")
 var tries:=106 if climate.id=="reed" else 39
 for i in tries:
  var mark:=tideline[rng.randi()%tideline.size()]
  var drift:=Vector2.from_angle(mark.z)
  var center:=Vector2(mark.x,mark.y)+drift*rng.randf_range(.86,4.6)
  for j in 3:
   var p:=center+drift.orthogonal()*1.09*j+drift*rng.randf_range(-.67,.67)
   var size:=rng.randf_range(.64,1.42)
   if _avoid(p,reach*size+.17) or _crowded(p,false):continue
   var h:=_height(p)
   if not is_finite(h) or h>Coast.SEA_Y-.24:continue
   frames.append(_pose(p,Coast.SEA_Y+.038,rng.randf()*TAU,size))
   _occupy(p,.79,.79)
 _batch("Lilies",frames,[Plants.model(climate.id,"lily")],mat,[radius*3.12+48.],true)

func _hanging_roots(mat:ShaderMaterial)->void:
 if climate.id not in ["reed","orchard","fen","autumn"]:return
 rng.seed=climate.tile_seed+517
 var frames:=[]
 # Embed in the actual third ledge below the spillways, not a nominal sphere.
 var row:=coast.land_rings(land.form)+Shelf.LAGOON+3
 for i in 17:
  var index:=(i*37+rng.randi_range(0,4))%Coast.SEGMENTS
  var p:=shelf.points[row*Coast.SEGMENTS+index]
  var h:=radius*rng.randf_range(.23,.65)
  var a:=atan2(p.z,p.x)
  frames.append(_pose(Vector2(p.x,p.z),p.y,-a,h))
 _batch("HangingRoots",frames,[Plants.model(climate.id,"roots")],mat,[maxf(3200.,radius*12.)])

func _plant()->void:
 coast.bake_canopy(ground,shade,radius,{})
 _copses()
 var mat:=_leaves(true)
 _drifts(mat)
 _pools(mat)
 _hanging_roots(mat)
