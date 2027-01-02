# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One physical site for the flight camera, the suit and the return guide.
## Shared draw batches. Detailed walls and collisions exist only near the ship.
const G=preload("drift_generator.gd")
const MASK=32
const Eddies=preload("field_noise.gd")
const IRON=Color("233142")
const RIB=Color("425668")
const EDGE=Color("91a6ac")
const AMBER=Color("ffc570")
const MINT=Color("6ef9df")
const SHELL=AABB(Vector3(-24,-6,-95),Vector3(48,29,70))
var plan:Dictionary
var stage:=0
var batches:={}
var solid:StaticBody3D
var art
var lamps:Dictionary={}

static func obstructed(row:Dictionary,start:Vector3,end:Vector3) -> bool:
 var offset:Vector3=row.p
 var a:=start-offset;var b:=end-offset
 if a.length_squared()>pow(125.+a.distance_to(b),2):return false
 if row.kind=="wreck":return SHELL.grow(7).intersects_segment(a,b)!=null
 for rock in row.plan.rocks:
  if Geometry3D.get_closest_point_to_segment(rock.at,a,b).distance_to(rock.at)<rock.radius+7.:return true
 return false

func track(distance:float) -> void:
 var level:=2 if distance<420 else (1 if distance<3200 else 0)
 if stage==level or (stage==2 and distance<500) or (stage==1 and distance>=420 and distance<3600):return
 for child in get_children():
  if child==solid:solid.collision_layer=0
  remove_child(child);child.queue_free()
 stage=level;lamps.clear();solid=null
 if stage==0:return
 if stage==2:
  solid=StaticBody3D.new();solid.collision_layer=MASK;solid.collision_mask=0;add_child(solid)
 if plan.rocks.is_empty():wreck()
 else:belt()
 for child in get_children():
  if child is Label3D:child.visibility_range_end=42.
 for key in batches:
  var list:Array=batches[key]
  var mesh:PrimitiveMesh
  if key[2]:
   mesh=CylinderMesh.new();mesh.top_radius=.5;mesh.bottom_radius=.5;mesh.height=1.;mesh.rings=0
   mesh.radial_segments=12 if plan.rocks.is_empty() else 6
  else:mesh=BoxMesh.new()
  if key[1] or not plan.rocks.is_empty():instances(mesh,list,art.material(key[0],key[1]))
  else:
   # Keep the courier's shared colours intact. Lift the ribs out of the
   # dark pressure hull and pick out the entrance in worn ivory enamel.
   var paint:Color=key[0]
   if paint==IRON:paint=Color("475567")
   elif paint==RIB:paint=Color("859ba5")
   elif paint==EDGE:paint=Color("e3d2b3")
   var plating:=ShaderMaterial.new();plating.shader=preload("res://shaders/drift_plating.gdshader")
   plating.set_shader_parameter("derelict",true);plating.set_shader_parameter("drum",key[2])
   plating.set_shader_parameter("grain",Eddies.texture());plating.set_shader_parameter("paint",paint)
   instances(mesh,list,plating)
 batches.clear()

func instances(mesh:Mesh,poses:Array,mat:Material) -> void:
 var group:=MultiMesh.new();group.transform_format=MultiMesh.TRANSFORM_3D;group.mesh=mesh
 group.instance_count=poses.size()
 for i in poses.size():group.set_instance_transform(i,poses[i])
 var batch:=MultiMeshInstance3D.new();batch.multimesh=group;batch.material_override=mat
 batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(batch)

func part(p:Vector3,dim:Vector3,ink:Color,lit:=false,rot:=Vector3.ZERO,tube:=false) -> void:
 var key:=[ink,lit,tube]
 if not batches.has(key):batches[key]=[]
 batches[key].append(Transform3D(Basis.from_euler(rot).scaled_local(dim),p))

func wall(at:Vector3,dims:Vector3,ink:Color) -> void:
 part(at,dims,ink)
 if not solid:return
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=dims
 shape.shape=box;shape.position=at;solid.add_child(shape)

# A broken slab, a wedge and a split boulder, each with two host rocks.
# Both LODs cut the same planes. The original radius still bounds the mesh.
func stone(index:int) -> ArrayMesh:
 var src:=SphereMesh.new();src.radial_segments=12 if solid else 7;src.rings=8 if solid else 4
 var data:=src.get_mesh_arrays()
 var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
 var form:=index >> 1
 var axes:Vector3=[Vector3(1,.61,.91),Vector3(.81,.94,.93),Vector3(1,.79,.92)][form]
 var pigment:Color=[Color("91baca"),Color("af7858"),Color("749db8"),Color("a2907c"),Color("a4c9cf"),Color("925f4e")][index]
 for i in points.size():
  var v:=points[i].normalized()
  var chip:=.953+.042*sin(5.*v.x+index)*cos(4.*v.z-3.*v.y)
  var cut:=maxf(v.dot(Vector3(-1.1,.81,-.26)),v.dot(Vector3(.76,-.75,-.86)))
  var p:=v*axes
  if form==0:
   p.y+=.19*v.x-.07*v.z
   cut=maxf(cut,absf(v.y+.26*v.z)*1.32)
  elif form==1:
   p.x+=.21*v.y
   cut=maxf(cut,v.dot(Vector3(.73,1.26,.21)))
  else:
   var cleft:=1.-smoothstep(.0,.46,absf(v.x+.23*v.z))
   p.y*=1.-.36*cleft*smoothstep(-.2,.64,v.y)
   cut=maxf(cut,v.dot(Vector3(-.56,-1.24,.08)))
  points[i]=(p*(chip/maxf(1.,cut))).limit_length(1.)
 # Retain the large facets, but ease each face into the surrounding stone.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var squared:=axes*axes
 for i in range(0,indices.size(),3):
  var a:=points[indices[i]]
  var normal:=(points[indices[i+1]]-a).cross(points[indices[i+2]]-a)
  if normal.is_zero_approx():continue
  normal=normal.normalized()
  if normal.dot(a)<0.:normal=-normal
  st.set_color(pigment)
  for j in 3:
   var p:=points[indices[i+j]]
   st.set_normal(normal.lerp((p/squared).normalized(),.48).normalized())
   st.add_vertex(p)
 return st.commit()

func belt() -> void:
 var groups:=[[],[],[],[],[],[]]
 var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/drift_rock.gdshader");mat.set_shader_parameter("grain",Eddies.texture())
 var rng:=RandomNumberGenerator.new()
 for rock in plan.rocks:
  rng.seed=rock.key.sha256_text().left(7).hex_to_int()
  var axis:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
  var rotation:=Basis(axis,rng.randf()*TAU)
  var index:=rng.randi_range(0,2)*2+int(rock.sku!="ice")
  groups[index].append(Transform3D(rotation.scaled(Vector3.ONE*rock.radius),rock.at))
  if not solid:continue
  for i in 5:
   var drift:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
   var scale_m:=rng.randf_range(.08,.35)
   # Omit sub-pixel grit, keeping all original random draws and ore sites.
   if scale_m<.18:continue
   groups[(index+i)%6].append(Transform3D(rotation.scaled(Vector3.ONE*scale_m),rock.at+drift*(rock.radius+scale_m*5.)))
  var shape:=CollisionShape3D.new();var sphere:=SphereShape3D.new();sphere.radius=rock.radius
  shape.shape=sphere;shape.position=rock.at;solid.add_child(shape)
  if not rock in plan.nodes:continue
  var tint:Color=G.YardParts.COLORS[rock.sku]
  # A cluster on the broad cleavage face, tinted by the real seam.
  for i in 6:
   var turn:=rotation*Basis(Vector3.UP,i*.103)*Basis(Vector3.RIGHT,.061*sin(i*2.4))
   var dim:=Vector3(.115,.235+.066*cos(i*2.1),.098)*float(rock.radius)
   part(rock.at+turn.z*rock.radius*.822,dim,tint,false,(turn*Basis(Vector3.RIGHT,1.34+.24*sin(i))).get_euler(),true)
 for i in groups.size():
  if not groups[i].is_empty():instances(stone(i),groups[i],mat)

func fractured_bow() -> void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=plan.key.sha256_text().left(7).hex_to_int()
 var high:float=6.*(plan.decks-1)
 var mid:=high*.5
 # An armoured collar, fractured spine and flared docking jaws.
 for j in 12:
  var angle:=TAU*j/12.
  var radial:=Vector3(cos(angle),sin(angle),0)
  var collar:=Vector3(0,0,-28.5)+radial*3.55
  var rot:=Vector3(0,0,angle)
  part(collar,Vector3(1.34,1.87,1.83),EDGE if j%3 else RIB,false,rot)
  part(collar+Vector3.BACK*.96,Vector3(.64,1.64,.18),IRON,false,rot)
  if j%3==0:
   part(collar+Vector3.BACK*1.12,Vector3(.19,1.28,.15),AMBER if j==9 else MINT,true,rot)
  part(collar+Vector3.BACK*1.06+radial*.46,Vector3(.24,.92,.24),plan.tint,false,rot)
 for side in [-1,1]:
  var dent:=rng.randf_range(.18,.58)
  for i in 6:
   var len_m:=rng.randf_range(2.,8.)
   var p:=Vector3(side*(10.+i*.8),mid+2.+i*.82,-30.4)
   part(p,Vector3(.82,.58,len_m),EDGE if i%3==0 else RIB,false,Vector3(dent,side*.26,-side*.6))
   part(p+Vector3(0,-.4,0),Vector3(.33,.28,len_m*.8),IRON,false,Vector3(-dent,0,0))
  for i in 3:
   var p:=Vector3(side*(6.6+i*2.57),high+2.1-i*.88,-29.)
   var roll:=Vector3(.31,.13*side,-.34*side)
   part(p,Vector3(3.6,1.2,6.),RIB,false,roll)
   part(p+Basis.from_euler(roll)*Vector3(0,.67,.64),Vector3(3.32,.24,4.3),plan.tint if i else EDGE,false,roll)
  for j in plan.decks:
   var p:=Vector3(side*4.62,6.*j,-28.66)
   part(p,Vector3(1.1,5.91,1.44),RIB)
   for x in 3:
    part(p+Vector3((x-1)*.34,0,.68),Vector3(.28,6.,.28),EDGE if x!=1 else IRON,false,Vector3.ZERO,true)
   part(p+Vector3(0,1.4,.72),Vector3(1.5,.48,.43),plan.tint)
  for j in 7:
   var p:=Vector3(side*rng.randf_range(11.,21.),rng.randf_range(-4.,high+4.),rng.randf_range(-37.,-26.))
   part(p,Vector3(.24,rng.randf_range(.4,.94),rng.randf_range(.7,1.85)),RIB if j%3 else EDGE,false,Vector3(rng.randf()*TAU,rng.randf()*TAU,rng.randf()*TAU))
 part(Vector3(0,high+2.94,-49.),Vector3(3.7,1.65,44.),IRON)
 for j in 7:
  part(Vector3(0,high+3.86,-30.-j*5.),Vector3(7.8,.37,1.4),RIB)
 for i in 6:
  var p:=Vector3(0,high+.66,-28.6)
  part(p+Vector3(0,-.38*i,0),Vector3(7.3,.17,.48),EDGE,false,Vector3(0,0,-.11))
 if solid:art.label(self,"E V A     /     01",Vector3(0,4.46,-28.2),0,132,AMBER)

func wreck() -> void:
 fractured_bow()
 var accent:Color=plan.tint
 var aft:=0
 for cell:Vector3i in plan.rooms:
  var pos:=G.ENTRY+Vector3(cell)*G.STEP
  aft=mini(aft,cell.z)
  if not solid:
   part(pos,Vector3(9.8,5.8,9.8),RIB if cell.x==0 else IRON)
   continue
  var room:String=plan.rooms[cell]
  for d:Vector3i in G.DIRECTIONS:
   var shared:bool=plan.rooms.has(cell+d)
   if shared and d in [Vector3i.BACK,Vector3i.RIGHT,Vector3i.DOWN]:continue
   var opening:=G.linked(plan.rooms,cell,d) or (cell==Vector3i.ZERO and d==Vector3i.BACK)
   var centre:=pos+Vector3(d)*G.STEP*.5
   if d.y!=0:
    if not opening:wall(centre,Vector3(10,.20,10),IRON if d.y<0 else RIB)
    else:
     for sign_x in [-1,1]:
      wall(centre+Vector3(3.9*sign_x,0,0),Vector3(2.2,.18,10),RIB)
      wall(centre+Vector3(0,0,3.9*sign_x),Vector3(5.6,.18,2.2),RIB)
      part(centre+Vector3(2.84*sign_x,0,0),Vector3(.14,.23,5.8),MINT,true)
    continue
   bulkhead(centre,d,opening,not shared)
  for side in [-1,1]:
   part(pos+Vector3(3.6*side,2.72,0),Vector3(.37,.32,9.92),EDGE)
   part(pos+Vector3(3.6*side,2.54,0),Vector3(.13,.08,7.4),MINT,true)
   part(pos+Vector3(4.62*side,0,-4.65),Vector3(.53,5.85,.54),RIB)
   if room!="Shaft":
    part(pos+Vector3(side*1.86,-2.84,0),Vector3(.09,.065,8.8),AMBER,true)
    for i in 4:part(pos+Vector3(2.26*side,-2.84,3.6-i*.51),Vector3(.38,.06,.13),accent)
  if cell.x==0:
   for side in [-1,1]:
    if room!="Shaft":
     for i in 3:
      part(pos+Vector3((2.64+i*.33)*side,2.57,0),Vector3(.23,9.92,.29),RIB if i!=1 else plan.tint,false,Vector3(PI/2,0,0),true)
    for j in [-3,3]:
     var rib:=pos+Vector3(4.57*side,0,j)
     part(rib,Vector3(.41,5.38,.44),EDGE)
     part(rib+Vector3(-.28*side,.69,0),Vector3(.17,.81,.21),AMBER,true)
    if room!="Shaft":
     for j in 5:
      part(pos+Vector3(side*.92,-2.81,j*1.82-3.64),Vector3(1.58,.07,1.65),RIB)
   var door:=pos+Vector3(0,1.99,-4.76)
   if plan.rooms.has(cell+Vector3i.FORWARD):
    part(door,Vector3(2.52,.55,.11),IRON)
    art.label(self,"D %02d    /    %s"%[cell.y+1,plan.rooms[cell+Vector3i.FORWARD].to_upper()],door+Vector3.BACK*.076,0,68,AMBER)
  if cell.x!=0:outfit(pos,cell.x,room)
  elif room=="Shaft":
   for i in 5:part(pos+Vector3(4.7,i-2.,-2.9),Vector3(.14,.16,.79),AMBER,true)
 propulsion(aft)
 for side in [-1,1]:
  # Armour cheeks and trusses outline the hull without crossing the open throat.
  var z:=G.ENTRY.z+aft*5.
  part(Vector3(15.8*side,2,z),Vector3(.81,.81,9.-aft*10.),EDGE)
  for j in range(0,1-aft):
   part(Vector3(side*15.9,2,z+aft*5+j*10),Vector3(.9,1.,13.4),RIB,false,Vector3(.77*side,0,0))
  var keel:=Vector3(side*7.,-1.,G.ENTRY.z+4.)
  part(keel,Vector3(3.6,6.,7.5),IRON,false,Vector3(.09,0,.14*side))
  part(keel+Vector3(0,0,3.84),Vector3(1.82,4.7,.32),accent)
  for j in 3:
   part(keel+Vector3(0,j-1.,4.08),Vector3(1.3,.23,.11),AMBER,true)
  part(Vector3(side*3.4,0,-28.6),Vector3(.18,5.2,.28),MINT,true)
  var turbine:=Vector3(side*2.5,1.,G.ENTRY.z+aft*10-6.1)
  for j in 5:
   part(turbine+Vector3.FORWARD*j*.61,Vector3(4.55-j*.24,.68,4.55-j*.24),IRON if j%2 else EDGE,false,Vector3(PI*.5,0,0),true)
  if solid:
   wall(keel,Vector3(3.4,6.,7.45),IRON)
 if solid:
  for site in plan.nodes:
   var lamp=art.box(self,site.at+Vector3.UP*.44,Vector3(.64,.15,.23),G.YardParts.COLORS[site.sku],false,true)
   lamps[site.key]=lamp

func bulkhead(at:Vector3,d:Vector3i,open:bool,outer:bool) -> void:
 var along:=Vector3.RIGHT if d.z else Vector3.BACK
 var normal:=Vector3(d)
 var depth:=normal.abs()*.22
 if not open:
  wall(at,along*10.+Vector3.UP*6+depth,IRON)
  if outer:
   part(at+normal*.19,along*8.6+Vector3.UP*4.76+depth,RIB)
   part(at+normal*.32+Vector3.UP*1.24,along*8.52+Vector3.UP*.91+depth,plan.tint)
   # Dead observation ports sit in a dark rebate. Only the real hatch is lit.
   part(at+normal*.32-Vector3.UP*.46,along*6.8+Vector3.UP*.93+depth,IRON)
   for i in [-1,1]:
    part(at+normal*.45+along*(i*2.14)-Vector3.UP*.46,along*.34+Vector3.UP*1.26+depth,RIB)
  return
 for side in [-1,1]:
  wall(at+along*3.72*side,along*2.56+Vector3.UP*6+depth,EDGE)
  wall(at+Vector3.UP*2.69*side,along*4.88+Vector3.UP*.62+depth,RIB)
  part(at+along*2.54*side,along*.12+Vector3.UP*4.7+depth*1.38,MINT,true)
  for up in [-1,1]:
   var rot:=Vector3(0 if d.z else .78*side*up,0,.78*side*up if d.z else 0.)
   part(at+along*2.27*side+Vector3.UP*2.15*up,along*1.18+Vector3.UP*.43+depth*1.3,IRON,false,rot)

func outfit(pos:Vector3,side:int,role:String) -> void:
 var bin:=pos+Vector3(2.55*side,-.3,0)
 wall(bin,Vector3(1.33,.85,1.1),EDGE)
 part(bin,Vector3(1.4,.18,1.18),plan.tint)
 for i in [-1,1]:
  part(bin+Vector3(0,0,i*.38),Vector3(1.42,.89,.09),IRON)
  for n in 3:
   part(pos+Vector3(4.6*side,-2.+n*.65,i*1.2),Vector3(.75,.31,1.75),EDGE)
 var plate:=pos+Vector3(4.67*side,1.49,0)
 part(plate,Vector3(.24,1.25,4.85),IRON)
 part(plate+Vector3(-.16*side,.51,0),Vector3(.06,.053,4.75),AMBER,true)
 art.label(self,role.to_upper(),plate+Vector3(-.19*side,0,0),-side*PI/2,150,MINT)
 for sign_z in [-1,1]:
  var bay:=pos+Vector3(side*3.63,0,3.1*sign_z)
  if role in ["Coolant","Exchange"]:
   part(bay,Vector3(1.85,5.6,1.85),EDGE,false,Vector3.ZERO,true)
   for h in [-2,0,2]:part(bay+Vector3.UP*h,Vector3(2.,.26,2.),MINT,true,Vector3.ZERO,true)
  else:
   wall(bay,Vector3(1.78,4.64,2.3),RIB)
   for i in 6:
    part(bay+Vector3(-.94*side,1.8-.69*i,0),Vector3(.13,.11,1.7),AMBER if role=="Relay" else MINT,true)

## Two cowlings remain on the spine. The regional seed determines where the
## frame sheared off, so the outer profile also varies between discoveries.
func propulsion(aft:int) -> void:
 var height:=6.*float(plan.decks-1)
 var back:=G.ENTRY.z+aft*10.
 var broken:float=-1. if G.Seed.sample(plan.key+"/fracture")<.5 else 1.
 var axial:=Vector3(PI/2,0,0)
 for side in [-1.,1.]:
  var split:bool=side==broken
  var span:=11. if split else 25.
  var c:=Vector3(19.5*side,height*.53,back+span*.5-4.)
  # Engine drums and support spars are solid, without intruding into the rooms.
  for z in [-1.,1.]:
   var brace:=c+Vector3(-3.*side,0,z*span*.33)
   wall(brace,Vector3(3.1,3.2,1.9),RIB)
   part(brace+Vector3.UP*1.65,Vector3(3.2,.18,1.21),plan.tint)
  part(c,Vector3(7.24,span,7.24),IRON,false,axial,true)
  if solid:
   var body:=CollisionShape3D.new();var drum:=CylinderShape3D.new()
   drum.radius=3.94;drum.height=span;body.shape=drum;body.position=c;body.rotation=axial;solid.add_child(body)
  for i in (4 if split else 8):
   var p:=c+Vector3.BACK*(i*3.-span*.5+1.)
   part(p,Vector3(8.05,.73,8.05),EDGE if i in [0,3,7] else RIB,false,axial,true)
   if i%3==0:part(p+Vector3.BACK*.55,Vector3(7.6,.17,7.6),plan.tint,false,axial,true)
  var rim:=c+Vector3.BACK*(span*.5)
  part(rim,Vector3(6.4,.56,6.4),RIB,false,axial,true)
  part(rim+Vector3.BACK*.38,Vector3(5.6,.36,5.6),IRON,false,axial,true)
  for i in 12:
   var angle:=TAU*i/12.
   var radial:=Vector3(cos(angle),sin(angle),0)
   if split and i in [1,2,7,8]:continue
   var rot:=Vector3((.09*i if split else .13),0,angle-PI/2)
   part(rim+radial*3.05+Vector3.BACK*.31,Vector3(1.26,.7,2.9 if not split else 4.6),RIB,false,rot)
   part(rim+radial*2.22+Vector3.BACK*.59,Vector3(.84,.23,.14),IRON if split or i%3==2 else plan.tint,false,Vector3(0,0,angle-PI/2))
  # Swept radiator fins accent the broad aft section.
  for i in (2 if split else 4):
   var reach:float=3.7+i*.52 if split else 8.6-i*1.07
   var rake:=Vector3(-.54,0,-side*.21)
   var root:=c+Vector3(1.52*side,2.62,i*2.55-span*.5+2.1)
   var up:=Basis.from_euler(rake).y
   part(root+up*(reach*.5),Vector3(.66,reach,2.04),RIB,false,rake)
   part(root+up*(reach-.18),Vector3(.71,.63,2.12),EDGE if i==0 else plan.tint,false,rake)
 # Broken arched armour above the exposed central utility spine.
 var max_z:=G.ENTRY.z-4.
 for j in range(0,-aft):
  var p:=Vector3(0,height+3.44,max_z-j*10.)
  for side in [-1.,1.]:
   if j==0 and side==broken:continue
   # One peeled plate breaks the roof line, showing the pipes beneath.
   var peeled:bool=side==broken and j==1
   var bank:=Vector3(0,0,side*(.48 if peeled else -.08-.064*(j%3)))
   var centre:=p+Vector3(6.24*side,2.62 if peeled else 1.27,0)
   var span:=6.32 if peeled else 8.1
   part(centre,Vector3(10.55,.88,span),EDGE if j==0 or peeled else RIB,false,bank)
   var stripe:=centre+Basis.from_euler(bank)*Vector3(side*3.71,.48,0)
   part(stripe,Vector3(1.64,.21,span-.26),plan.tint,false,bank)
   part(p+Vector3(13.47*side,-.73,0),Vector3(6.5,.84,7.44),IRON,false,Vector3(0,0,-side*.62))
   # Cylinder height is local Y before rotation onto the longitudinal axis.
   for n in 3:
    part(p+Vector3((2.71+n*.64)*side,.57,0),Vector3(.48,9.95,.48),EDGE if n==1 else IRON,false,axial,true)
