# SPDX-License-Identifier: GPL-3.0-or-later
class_name ShipInterior
extends RefCounted
# Original, editable geometry. Units are metres; +Z runs from lounge to cabins.
const HELM_KEY:=1.62
const WINDOW_KEY:=1.92
const RING_KEY:=1.16
const WORK_KEY:=1.64
const SPACE_FILL:=.194
const SPACE_KEY:=.48
const SPACE_AMBIENT:=Color("ccd9ee")
const SPACE_TINT:=Color("d4e7ff")
const PAPER = Color("e7e0d3")
const TRIM = Color("354a49")
const ENAMEL = Color("225b60")
const NIGHT = Color("273e48")
const COPPER = Color("bd815d")
const SEA_GLASS = Color("91dfd4")
const LAMP = Color("ffd5a2")
const WOOD = Color("a47c55")
const WALNUT = Color("996344")
const Trim=preload("res://scripts/hull_trim.gd")
var trim:=Trim.new()
var wayfarer:=preload("res://scripts/wayfarer.gd").new()
const Finish=preload("res://scripts/cabin_finishes.gd")
var finishes:=Finish.new()
const WEAVE = Color("59493c")
const BRASS = Color("d0ac72")
# One shallow oval pressure hull; rooms are clipped by its actual footprint.
const HULL_RADII = Vector2(6.05,6.2)
const HULL_CENTER = Vector2(0,0.6)
const ROOMS = {
 "Cockpit": Rect2(-1.85,-5.6,3.7,3.6), "Studio": Rect2(-6.05,-2.0,12.1,8.8)}
const LIFT = Vector2(-1.6,3.65)
const SHAFT_RADIUS = 0.84
const LOWER_Y = -2.65
const BOOTH_SCALE := 0.85
const BOOTH = Vector3(2.45,0,3.95)

static func inside_hull(point:Vector2,margin:float=0.0) -> bool:
 var normalized=(point-HULL_CENTER)/(HULL_RADII-Vector2.ONE*margin)
 return normalized.length_squared()<1.0

const DECOR_LAYER:=32
const ITEMS = ["armchair","low-table","plant","lamp","stool","books","rug","picture-frame","poster"]
var materials: Dictionary = {}
var meshes: Dictionary = {}
var grain_textures:Dictionary={}
var ports:=ShaderMaterial.new()
var tank_glass:=ShaderMaterial.new()
var tank_light:SpotLight3D
var deck_finish:=ShaderMaterial.new()
var service_finish:=ShaderMaterial.new()
const Contacts=preload("res://scripts/deck_contacts.gd")
var cabin_contacts:=Contacts.new()
var service_contacts:=Contacts.new()

func grain_texture(wood:bool) -> NoiseTexture2D:
 if grain_textures.has(wood):return grain_textures[wood]
 var noise=FastNoiseLite.new();noise.seed=1411;noise.frequency=0.12;noise.fractal_octaves=3
 var texture=NoiseTexture2D.new();texture.width=128;texture.height=128;texture.seamless=true;texture.noise=noise
 var ramp=Gradient.new();ramp.set_color(0,Color("c2b39d") if wood else Color("e3ded3"));ramp.set_color(1,Color.WHITE)
 texture.color_ramp=ramp;grain_textures[wood]=texture;return texture

func material(color: Color, glow: bool=false) -> StandardMaterial3D:
 var key = str(color)+str(glow)
 if materials.has(key): return materials[key]
 var m=StandardMaterial3D.new();m.albedo_color=color;m.roughness=0.62
 if color==BRASS:m.metallic=0.72;m.roughness=0.26
 elif color==ENAMEL or color==COPPER or color==NIGHT:
  m.metallic=0.63 if color==COPPER else 0.22
  m.roughness=0.28 if color==ENAMEL else (0.34 if color==COPPER else 0.46)
 elif color==PAPER:m.metallic=0.08;m.roughness=0.55
 elif color==Color("637580"):m.metallic=0.30;m.roughness=0.48
 if color in [WOOD,Color("897c69"),Color("b5734d"),Color("c77f50"),Color("698773"),Color("b36549"),Color("b36343")]:
  var wood=color==WOOD
  m.albedo_texture=grain_texture(wood);m.uv1_triplanar=true;m.uv1_world_triplanar=true
  m.uv1_scale=Vector3(0.45,9,9) if wood else Vector3.ONE*18
  m.roughness=0.70 if wood else 0.95
 if color==WALNUT or color==WEAVE:
  var veneer:=color==WALNUT
  m.albedo_color=Color.WHITE
  m.albedo_texture=preload("res://assets/cabin/walnut-veneer.png") if veneer else preload("res://assets/cabin/bronze-weave.png")
  m.uv1_triplanar=true
  m.uv1_scale=Vector3(0.90,1.45,1.45) if veneer else Vector3.ONE*19.0
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  m.roughness=0.44 if veneer else 0.79
  m.metallic=0.0 if veneer else 0.16
 if glow: m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=1.3
 materials[key]=m;return m

# Template indices span flat faces, cylindrical edges and spherical octants.
# Each octant is a triangular grid. Its boundaries are shared with adjacent
# edges, so even a thin brass strip has continuous normals and no split seams.
var bevel_templates:Dictionary={}

func _bevel_template(steps:int) -> Array:
 if bevel_templates.has(steps):return bevel_templates[steps]
 var normals:=PackedVector3Array()
 var corners:=PackedVector3Array()
 var indices:=PackedInt32Array()
 var lookup:={}
 for bits in 8:
  var corner:=Vector3(1 if bits&1 else -1,1 if bits&2 else -1,1 if bits&4 else -1)
  var grid:={}
  for x in steps+1:
   for y in steps+1-x:
    var p:=Vector2i(x,y)
    var weights:=Vector3i(x,y,steps-x-y)
    grid[p]=normals.size()
    lookup[[bits,weights]]=normals.size()
    corners.append(corner)
    normals.append((Vector3(weights)*corner).normalized())
    if x>0 and y>0:
     var a:int=grid[p-Vector2i.ONE];var b:int=grid[p-Vector2i.DOWN]
     var c:int=grid[p-Vector2i.RIGHT];var d:int=grid[p]
     indices.append_array([a,c,b,b,c,d] if corner.x*corner.y*corner.z>0 else [a,b,c,b,d,c])
  # The last diagonal ends at x + y = steps.
  for x in steps:
   var p:=Vector2i(x,steps-1-x)
   var a:int=grid[p];var b:int=grid[p+Vector2i.RIGHT];var c:int=grid[p+Vector2i.DOWN]
   indices.append_array([a,c,b] if corner.x*corner.y*corner.z>0 else [a,b,c])
 for axis in 3:
  var u:=(axis+1)%3;var v:=(axis+2)%3
  var along:=1<<axis;var across:=1<<u;var up:=1<<v
  var face:=Vector3i.ZERO;face[axis]=steps
  for side in [0,along]:
   var a:int=lookup[[side,face]];var b:int=lookup[[side|across,face]]
   var c:int=lookup[[side|up,face]];var d:int=lookup[[side|across|up,face]]
   indices.append_array([a,c,b,b,c,d] if side else [a,b,c,b,d,c])
  for edge in [0,across,up,across|up]:
   for i in steps:
    var w:=Vector3i.ZERO;w[u]=steps-i;w[v]=i
    var a:int=lookup[[edge,w]];var b:int=lookup[[edge|along,w]]
    w[u]-=1;w[v]+=1
    var c:int=lookup[[edge,w]];var d:int=lookup[[edge|along,w]]
    indices.append_array([a,b,c,b,d,c] if edge==0 or edge==(across|up) else [a,c,b,b,c,d])
 bevel_templates[steps]=[corners,normals,indices]
 return bevel_templates[steps]

func rounded_box(size:Vector3) -> ArrayMesh:
 if meshes.has(size):return meshes[size]
 var half:=size*0.5
 var bevel:=minf(0.045,minf(size.x,minf(size.y,size.z))*0.26)
 var template:=_bevel_template(1 if bevel<.004 else (2 if bevel<=.016 else (3 if bevel<.04 else 4)))
 var bevel_corners:PackedVector3Array=template[0]
 var bevel_normals:PackedVector3Array=template[1]
 var bevel_indices:PackedInt32Array=template[2]
 var inner:=half-Vector3.ONE*bevel
 var vertices:=PackedVector3Array()
 vertices.resize(bevel_normals.size())
 for i in vertices.size():vertices[i]=bevel_corners[i]*inner+bevel_normals[i]*bevel
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=bevel_normals;arrays[Mesh.ARRAY_INDEX]=bevel_indices
 var result:=ArrayMesh.new()
 result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 meshes[size]=result
 return result

# Keep detailed props, their collisions and instrument markers in one local frame.
static func fixture_mount(parent:Node3D,at:Vector3,factor:float) -> Node3D:
 var fixture:=Node3D.new()
 fixture.position=at
 fixture.scale=Vector3.ONE*factor
 parent.add_child(fixture)
 return fixture

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, solid: bool=false, glow: bool=false) -> MeshInstance3D:
 var mesh=MeshInstance3D.new()
 mesh.mesh=rounded_box(size);mesh.position=pos;mesh.material_override=material(color,glow);parent.add_child(mesh)
 if solid:
  var body=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0
  var collider=CollisionShape3D.new();var bounds=BoxShape3D.new();bounds.size=size
  collider.shape=bounds;body.add_child(collider);mesh.add_child(body)
 return mesh

# Cylinders and supports differ in placement and finish far more often than
# in shape. Keep exact dimensions, and bound the cache for generated scenery.
var cylinder_sections:Dictionary={}
func section(bottom:float,top:float,height:float,sides:int) -> CylinderMesh:
 var key:=Vector4(bottom,top,height,sides)
 if cylinder_sections.has(key):return cylinder_sections[key]
 var shape:=CylinderMesh.new()
 shape.rings=0;shape.bottom_radius=bottom;shape.top_radius=top
 shape.height=height;shape.radial_segments=sides
 if cylinder_sections.size()<1024:cylinder_sections[key]=shape
 return shape

func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, top: float=-1.0) -> MeshInstance3D:
 var mesh:=MeshInstance3D.new()
 var sides:=16 if maxf(radius,top)<.055 else (32 if maxf(radius,top)<.24 else 64)
 mesh.mesh=section(radius,radius if top<0 else top,height,sides)
 mesh.position=pos;mesh.material_override=material(color);parent.add_child(mesh);return mesh

func label(parent: Node3D, text: String, pos: Vector3, rotation: float=0.0, size: int=48, ink:Color=TRIM) -> void:
 var l=Label3D.new();l.text=text;l.position=pos;l.rotation.y=rotation;l.font_size=size;l.pixel_size=0.004
 l.modulate=ink;l.outline_size=0;l.no_depth_test=false;l.double_sided=false;parent.add_child(l)

# Smooth structural profiles. No downloaded room meshes or texture sheets.
func beam(parent:Node3D, a:Vector3, b:Vector3, radius:float, color:Color, glow:bool=false) -> void:
 var mesh:=MeshInstance3D.new()
 mesh.mesh=section(radius,radius,a.distance_to(b),12 if radius<.025 else 24)
 mesh.position=(a+b)*0.5
 mesh.quaternion=Quaternion(Vector3.UP,(b-a).normalized());mesh.material_override=material(color,glow);parent.add_child(mesh)

func tube(parent:Node3D, points:Array[Vector3], radius:float, color:Color, glow:bool=false) -> MeshInstance3D:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Share the same cross-section at every joint, avoiding gaps between segments.
 var frames:Array[Basis]=[]
 for i in points.size():
  var axis=(points[min(i+1,points.size()-1)]-points[max(i-1,0)]).normalized()
  # Transport the previous cross-section through elbows. Rebuilding it
  # against a fixed axis twists hoses just as they approach that axis.
  var across:Vector3=axis.cross(Vector3.FORWARD)
  if i>0:across=Quaternion(frames[-1].z,axis)*frames[-1].x
  if across.length_squared()<.00001:across=axis.cross(Vector3.UP)
  across=across.normalized()
  frames.append(Basis(across,axis.cross(across).normalized(),axis))
 var sides:=8 if radius<.024 else 12
 # Share each ring across both adjoining spans. Keep the endpoint at
 # TAU and the original winding so bent tubes retain their exact normals.
 var stride:=sides+1
 for i in points.size():
  for j in stride:
   var angle:=j*TAU/sides
   var normal:=frames[i].x*cos(angle)+frames[i].y*sin(angle)
   st.set_normal(normal);st.add_vertex(points[i]+normal*radius)
 for i in range(points.size()-1):
  for j in sides:
   var start:=i*stride+j
   st.add_index(start);st.add_index(start+stride+1);st.add_index(start+1)
   st.add_index(start);st.add_index(start+stride);st.add_index(start+stride+1)
 var mesh=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=material(color,glow);parent.add_child(mesh)
 return mesh

func panel(parent:Node3D, vertices:Array[Vector3], color:Color, solid:bool=false) -> MeshInstance3D:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Facing is explicit in the vertex ordering; collision uses the same surface.
 for i in range(1,vertices.size()-1):
  var normal=(vertices[i]-vertices[0]).cross(vertices[i+1]-vertices[0]).normalized()
  for k in [0,i+1,i]:st.set_normal(normal);st.add_vertex(vertices[k])
 var mesh=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=material(color);parent.add_child(mesh)
 if solid:mesh.create_trimesh_collision()
 return mesh

# Thin formed faceplates use a rounded outline and share the fixed cabin material batches.
func face_outline(size:Vector2,radius:float) -> Array[Vector3]:
 var contour:Array[Vector3]=[]
 var r:=minf(radius,minf(size.x,size.y)*0.5)
 for corner in 4:
  var mid_angle:float=(corner+0.5)*PI/2
  var center:=Vector2(signf(cos(mid_angle)),signf(sin(mid_angle)))*(size*0.5-Vector2.ONE*r)
  for step in 7:
   var angle:float=(corner+step/6.0)*PI/2
   var point:=center+Vector2(cos(angle),sin(angle))*r
   contour.append(Vector3(point.x,point.y,0))
 return contour

func faceplate(parent:Node3D,at:Vector3,size:Vector2,radius:float,color:Color,glow:=false) -> MeshInstance3D:
 var plate:=panel(parent,face_outline(size,radius),color);plate.position=at
 if glow:plate.material_override=material(color,true)
 return plate

# A bent veneer casing with rounded corners and a rolled front lip.
# The supplied origin is the front face; the shell extends behind it.
func veneer_case(parent:Node3D, at:Vector3, size:Vector2, depth:float, radius:float) -> void:
 var lip:=minf(0.012,depth*0.18)
 var front:=face_outline(size-Vector2.ONE*(2.0*lip),radius-lip)
 var shoulder:=face_outline(size,radius)
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in front.size():
  var j:=(i+1)%front.size()
  var sections: Array[Vector3]=[front[i],shoulder[i]+Vector3.FORWARD*lip,shoulder[i]+Vector3.FORWARD*(depth-lip),front[i]+Vector3.FORWARD*depth]
  var next: Array[Vector3]=[front[j],shoulder[j]+Vector3.FORWARD*lip,shoulder[j]+Vector3.FORWARD*(depth-lip),front[j]+Vector3.FORWARD*depth]
  for k in 3:
   for point in [sections[k],next[k],next[k+1],sections[k],next[k+1],sections[k+1]]:surface.add_vertex(point)
 surface.generate_normals()
 var shell:=MeshInstance3D.new()
 shell.mesh=surface.commit();shell.material_override=material(WALNUT);shell.position=at;parent.add_child(shell)
 faceplate(parent,at,size-Vector2.ONE*(2.0*lip),radius-lip,WALNUT)
 var back:=faceplate(parent,at+Vector3.FORWARD*depth,size-Vector2.ONE*(2.0*lip),radius-lip,WALNUT)
 back.rotation.y=PI

func bezel(parent:Node3D,at:Vector3,size:Vector2,radius:float,lip:float,color:Color) -> void:
 var outer:=face_outline(size,radius)
 var inner:=face_outline(size-Vector2.ONE*2*lip,maxf(0.015,radius-lip))
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in outer.size():
  var j:=(i+1)%outer.size()
  for v in [outer[i],inner[j],outer[j],outer[i],inner[i],inner[j]]:
   st.set_normal(Vector3.BACK)
   st.add_vertex(v + Vector3.BACK*(lip*0.17 if v==inner[i] or v==inner[j] else 0.0))
 var frame:=MeshInstance3D.new();frame.mesh=st.commit();frame.position=at
 frame.material_override=material(color);parent.add_child(frame)

func enamel_print(parent:Node3D,texture:Texture2D,size:Vector2) -> MeshInstance3D:
 var panel_mesh:=QuadMesh.new();panel_mesh.size=size
 var finish:=StandardMaterial3D.new();finish.albedo_texture=texture;finish.roughness=0.8
 finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 finish.metallic_specular=0.12
 var print_mesh:=MeshInstance3D.new();print_mesh.mesh=panel_mesh;print_mesh.material_override=finish
 parent.add_child(print_mesh);return print_mesh

# A pressure-wall bay follows the outer ellipse between its structural joints.
# Render curvature sits outside the original chord collision, never in the aisle.
func curved_wall(parent:Node3D,width:float,low:float,high:float,color:Color,offset:float=0.0,flat:=false) -> void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var sag=0.0 if flat else width*width/44.0
 for i in 16:
  var vertices:Array[Vector3]=[];var normals:Array[Vector3]=[]
  for spec in [[i,low],[i+1,low],[i+1,high],[i,high]]:
   var t=float(spec[0])/16;var y=float(spec[1]);var x=(t-0.5)*width
   vertices.append(Vector3(x,y,y/2.35*0.34-sag*4*t*(1-t)+offset))
   normals.append(Vector3(-8*sag*x/(width*width),-0.34/2.35,1).normalized())
  for k in [0,2,1,0,3,2]:st.set_normal(normals[k]);st.add_vertex(vertices[k])
 var mesh=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=material(color);parent.add_child(mesh)

func curved_rail(parent:Node3D,width:float,y:float,radius:float,color:Color,glow:bool=false,flat:=false) -> void:
 var sag:=0. if flat else width*width/44.
 var points:Array[Vector3]=[]
 for i in 17:
  var t=float(i)/16
  points.append(Vector3((t-0.5)*width,y,y/2.35*0.34-sag*4*t*(1-t)+0.025))
 tube(parent,points,radius,color,glow)

# Folded louvres have a dark pocket, a sloping blade and a narrow catching
# edge. Their three finishes join the normal fixed batches on each deck.
func vent(parent:Node3D,at:Vector3,size:Vector2,rows:int,pitch:=0.,rim:=BRASS) -> Node3D:
 var grille:=Node3D.new();parent.add_child(grille);grille.position=at;grille.rotation.x=pitch
 faceplate(grille,Vector3.ZERO,size,.044,Color("101e26"))
 bezel(grille,Vector3.BACK*.002,size,.044,.014,rim)
 var step:float=(size.y-.058)/rows
 var half:=size.x*.5-.072
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in rows:
  var base:float=(i-(rows-1)*.5)*step
  var fold:=[Vector2(-step*.34,.004),Vector2(step*.16,.023),Vector2(step*.29,.022)]
  for j in 2:
   var d:Vector2=fold[j+1]-fold[j]
   var normal:=Vector3(0,-d.y,d.x).normalized()
   for index in [0,2,1,0,3,2]:
    var p:Vector2=fold[j+int(index>=2)]
    st.set_normal(normal)
    st.add_vertex(Vector3(-half if index in [0,3] else half,base+p.x,p.y))
 var blades:=MeshInstance3D.new();blades.mesh=st.commit();blades.material_override=material(Color("637580"));grille.add_child(blades)
 for side in [-1.,1.]:
  beam(grille,Vector3(side*(half+.033),0,0),Vector3(side*(half+.033),0,.012),.012,rim)
 return grille

# Cove liner follows the two radii of the cabin. Local +Z is down and inward.
func overhead(roof:Node3D,angle:float,index:int) -> void:
 var base:=Node3D.new();roof.add_child(base)
 var r:=.845
 base.position=ceiling_point(angle,r,.089)
 var right:=(ceiling_point(angle+.01,r,0)-ceiling_point(angle-.01,r,0)).normalized()
 var inward:=(ceiling_point(angle,r-.01,0)-ceiling_point(angle,r+.01,0)).normalized()
 base.basis=Basis(right,inward,right.cross(inward)).orthonormalized()
 if index%2==0:
  vent(base,Vector3.ZERO,Vector2(1.08,.31),5)
 else:
  # Flush inspection latch, with a short light facing the aisle.
  box(base,Vector3.ZERO,Vector3(.75,.188,.05),NIGHT)
  box(base,Vector3(0,0,.027),Vector3(.55,.058,.013),LAMP,false,true)
  for side in [-1.,1.]:box(base,Vector3(side*.325,0,.013),Vector3(.035,.149,.045),BRASS)
 for side in [-1.,1.]:
  var x:float=side*.88
  box(base,Vector3(x,0,-.004),Vector3(.066,.39,.036),TRIM)
  for y in [-.136,.136]:
   beam(base,Vector3(x,y,.012),Vector3(x,y,.024),.017,COPPER)

func window_clamps(root:Node3D,rim:Array[Vector3]) -> void:
 # Same tapered outline as the glass. Lift the gasket towards the cabin,
 # leaving the transparent opening and wall-mount surface unchanged.
 var surround:Array[Vector3]=[]
 for v in rim:
  var p:=v-Vector3(0,1.48,1.48*.34/2.35)
  var outward:=Vector3(p.x*.64,p.y,p.y*.34/2.35).normalized()
  surround.append(v+outward*.075+Vector3.BACK*.016)
 tube(root,surround,.023,COPPER)
 for side in [-1.,1.]:
  var saddle:=Node3D.new();root.add_child(saddle)
  saddle.position=Vector3(side*.416,1.48,.262);saddle.rotation.x=.144
  for high in [-1.,1.]:
   var ear:=Node3D.new();saddle.add_child(ear)
   ear.position=Vector3(0,high*.368,0);ear.rotation.z=-side*high*.46
   box(ear,Vector3.ZERO,Vector3(.088,.134,.05),TRIM)
   beam(ear,Vector3(0,.025*high,.02),Vector3(0,.025*high,.035),.022,BRASS)
 # A reading light and a small louvred return below the sill.
 box(root,Vector3(0,2.046,.297),Vector3(.57,.092,.098),NIGHT).rotation.x=.144
 box(root,Vector3(0,2.024,.344),Vector3(.432,.028,.018),LAMP,false,true)
 vent(root,Vector3(0,.882,.142),Vector2(.805,.168),3,.144)

func hull_segment(parent:Node3D,a:Vector2,b:Vector2,glazing:SurfaceTool,glazed:bool, panoramic:bool=false, brace:bool=false, route_chart:=false) -> void:
 var root=Node3D.new();var center=(a+b)*0.5;var width=a.distance_to(b)
 root.position=Vector3(center.x,0,center.y);root.rotation.y=-atan2(b.y-a.y,b.x-a.x);parent.add_child(root)
 var h=2.35;var inset=0.34
 # Sloping pressure wall, with a shaped aperture cut into an opaque panel.
 if panoramic:
  # Continuous bow canopy: only a low sill and upper rail between the facets.
  for span in [[0.0,0.58],[2.22,h]]:
   var lo=span[0];var hi=span[1]
   curved_wall(root,width,lo,hi,PAPER)
  for y in [0.60,2.21]:curved_rail(root,width,y,0.045,TRIM)
  if brace:
   strut(root,Vector3(-width/2+0.14,0.58,0.10),Vector3(-width/2-0.10,2.23,0.34),0.065,0.09,TRIM)
 elif glazed:
  # Smooth tapered oval glazing, with a real opening in the opaque pressure wall.
  var w=width*0.43;var cy=1.48;var ry=0.40
  var angles:Array[float]=[]
  for i in 64:angles.append(i*TAU/64)
  # Include the four outer corners so the surrounding wall has no tiny gaps.
  for corner in [Vector2(-width/2,-cy),Vector2(width/2,-cy),Vector2(width/2,h-cy),Vector2(-width/2,h-cy)]:angles.append(fposmod(corner.angle(),TAU))
  angles.sort()
  var rim:Array[Vector3]=[];var outside_ring:Array[Vector3]=[]
  for angle in angles:
   var ray=Vector2(cos(angle),sin(angle))
   var extent=min(width*0.5/max(abs(ray.x),0.0001),(h-cy if ray.y>0 else cy)/max(abs(ray.y),0.0001))
   var outer=Vector2(0,cy)+ray*extent
   var inner=Vector2(ray.x*w*(0.94+0.06*ray.y),cy+ray.y*ry)
   outside_ring.append(Vector3(outer.x,outer.y,outer.y/h*inset))
   rim.append(Vector3(inner.x,inner.y,inner.y/h*inset))
  # Bake contact falloff into the inset, keeping the glass and the
  # solid mounting wall independent. The gasket casts a narrow dark lip.
  var liner:=SurfaceTool.new();liner.begin(Mesh.PRIMITIVE_TRIANGLES)
  var fractions:=[0.,.17,.56,1.]
  for i in rim.size():
   var j=(i+1)%rim.size()
   for band in 3:
    for k in [0,2,1,0,3,2]:
     var index:int=i if k in [0,3] else j
     var depth:int=band+int(k>=2)
     var vertex:Vector3=outside_ring[index].lerp(rim[index],fractions[depth])
     var shade:float=[.42,.94,1.,.44][depth]
     var warm:=clampf(1.-Vector2(vertex.x,vertex.y-2.044).length()*2.8,0.,1.)
     liner.set_color(Color.WHITE.lerp(Color(1.,.76,.48),warm)*shade)
     liner.set_normal(Vector3(0,-inset/h,1).normalized())
     liner.set_uv(Vector2(vertex.x*2.,vertex.y*4.))
     liner.add_vertex(vertex)
  var skin:=MeshInstance3D.new();skin.mesh=liner.commit();skin.material_override=brushed(PAPER);root.add_child(skin)
  # One pane batch fits the existing rings. Keep the whole bow clear for the HUD.
  var normal:Vector3=root.transform.basis*Vector3(0,-inset/h,1).normalized()
  var hub:=Vector3(0,cy,cy/h*inset)
  for i in rim.size():
   for point:Vector3 in [hub,rim[(i+1)%rim.size()],rim[i]]:
    glazing.set_normal(normal)
    glazing.set_uv(Vector2(.5+.5*point.x/(w*.94),.5+.5*(point.y-cy)/ry))
    glazing.add_vertex(root.transform*point)
  rim.append(rim[0]);tube(root,rim,0.045,TRIM)
  var seal:Array[Vector3]=[]
  for v in rim:seal.append(v+Vector3(0,0,0.033))
  tube(root,seal,0.012,BRASS)
  window_clamps(root,rim)
 else:
  curved_wall(root,width,0,h,PAPER)
 # The whole wall remains solid, including glazing. Hidden geometry is collision-only.
 var boundary=panel(root,[Vector3(-width/2,0,0),Vector3(width/2,0,0),Vector3(width/2,h,inset),Vector3(-width/2,h,inset)],PAPER,true)
 boundary.visible=false;boundary.set_meta("collision_only",true)
 # The punched panel lies on a chord. Its trim must use the same surface.
 curved_wall(root,width,0.0,0.44,WOOD,0.015,glazed)
 curved_rail(root,width,0.48,0.022,Color("edc58b"),true,glazed)
 # The raised valance and recessed teal waist connect the individual bays into one liner.
 curved_wall(root,width,2.14 if not panoramic else 2.23,h,ENAMEL,0.046,glazed)
 curved_rail(root,width,2.30,0.018,COPPER,false,glazed)
 if not panoramic:
  curved_wall(root,width,0.52,0.79,ENAMEL,0.032,glazed)
  var rib:Array[Vector3]=[Vector3(-width/2,0.10,0.085),Vector3(-width/2,0.79,0.16),
   Vector3(-width/2+0.075,0.98,0.21),Vector3(-width/2+0.075,2.00,0.34),Vector3(-width/2,2.24,0.41)]
  tube(root,rib,0.047,NIGHT)
  if not glazed:
   var at:=Vector3(0,1.46,0.252)
   faceplate(root,at,Vector2(width*0.77,1.06),0.16,Color("947e66")).rotation.x=0.144
   faceplate(root,at+Vector3(0,0,0.009),Vector2(width*0.73,1.022),0.15,Color("d5cbb5")).rotation.x=0.144
   # The framed liner stands proud of the structural hull. Aim against its face.
   var mounting:=StaticBody3D.new();mounting.collision_layer=DECOR_LAYER;mounting.collision_mask=0
   mounting.position=at+Vector3(0,0,0.018 if route_chart else 0.003);mounting.rotation.x=0.144
   var shape:=CollisionShape3D.new();var plate:=BoxShape3D.new()
   plate.size=Vector3(width*0.74,1.02,0.017);shape.shape=plate;mounting.add_child(shape);root.add_child(mounting)
   if route_chart:
    var chart:=enamel_print(root,preload("res://assets/cabin/route-inlay.svg"),Vector2(width*0.70,width*0.437))
    chart.position=at+Vector3(0,0,0.025);chart.rotation.x=0.144
 else:
  curved_wall(root,width,0.18,0.50,ENAMEL,0.045)
  # Position the segmented guide lights directly in the curved sill.
  for i in 3:
   var x:float=width*(i-1)*0.11
   var inset_z:float=0.37*inset/h-width*width/44.0*(1.0-4*x*x/(width*width))+0.052
   faceplate(root,Vector3(x,0.37,inset_z),Vector2(width*0.078,0.021),0.01,SEA_GLASS,true).rotation.x=0.144

 if panoramic:register_helm_body(root)
 Trim.original_visuals(root)

# Share a CPU budget across small builds. One render per tiny subassembly
# makes boarding time depend on display refresh and shader compilation.
var build_slice_start:=0
var build_slice_us:=14000
func build_slice_due() -> bool:
 var now:=Time.get_ticks_usec()
 if build_slice_start==0:build_slice_start=now
 return now-build_slice_start>=build_slice_us

func yield_build(tree:SceneTree) -> void:
 var submitted:=Time.get_ticks_usec()
 await tree.process_frame
 build_slice_start=Time.get_ticks_usec()
 # On slow renderers, allow several small tasks per expensive frame.
 build_slice_us=clampi((build_slice_start-submitted)>>1,14000,48000)

func saucer(parent:Node3D,staged:=false) -> void:
 var glazing:=SurfaceTool.new();glazing.begin(Mesh.PRIMITIVE_TRIANGLES)
 var floor_mesh=SurfaceTool.new();floor_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 var underside=SurfaceTool.new();underside.begin(Mesh.PRIMITIVE_TRIANGLES)
 var roof_mesh=SurfaceTool.new();roof_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 var roof=Node3D.new();roof.name="HullRoof";parent.add_child(roof)
 for i in 144:
  if staged and i%12==0 and build_slice_due():await yield_build(parent.get_tree())
  var a=i*TAU/144;var b=(i+1)*TAU/144
  var pa=HULL_CENTER+Vector2(sin(a),-cos(a))*HULL_RADII
  var pb=HULL_CENTER+Vector2(sin(b),-cos(b))*HULL_RADII
  # An annulus around the lift leaves a real shaft through the pressure deck.
  var ia=LIFT+(pa-LIFT).normalized()*SHAFT_RADIUS
  var ib=LIFT+(pb-LIFT).normalized()*SHAFT_RADIUS
  for point in [ia,pa,pb,ia,pb,ib]:
   floor_mesh.set_normal(Vector3.UP);floor_mesh.add_vertex(Vector3(point.x,0,point.y))
  for point in [ib,pb,pa,ib,pa,ia]:
   underside.set_normal(Vector3.DOWN);underside.add_vertex(Vector3(point.x,-0.14,point.y))
  var shaft_normal=Vector3(LIFT.x-ia.x,0,LIFT.y-ia.y).normalized()
  for vertex in [Vector3(ia.x,0,ia.y),Vector3(ib.x,0,ib.y),Vector3(ib.x,-0.14,ib.y),Vector3(ia.x,0,ia.y),Vector3(ib.x,-0.14,ib.y),Vector3(ia.x,-0.14,ia.y)]:
   underside.set_normal(shaft_normal);underside.add_vertex(vertex)
  for ring in 16:
   var vertices:Array[Vector3]=[]
   for spec in [[a,ring],[b,ring],[b,ring+1],[a,ring+1]]:
    var r=float(spec[1])/16;var p=HULL_CENTER+Vector2(sin(spec[0]),-cos(spec[0]))*(HULL_RADII-Vector2.ONE*0.34)*r
    vertices.append(Vector3(p.x,3.03-0.68*r*r,p.y))
   for k in [0,1,2,0,2,3]:
    var v=vertices[k];var q=Vector2(v.x,v.z)-HULL_CENTER;var radii=HULL_RADII-Vector2.ONE*0.34
    roof_mesh.set_normal(Vector3(-1.36*q.x/(radii.x*radii.x),-1,-1.36*q.y/(radii.y*radii.y)).normalized());roof_mesh.add_vertex(v)
  # Six smooth deck segments share one structural porthole bay.
  if i%6==0:
   var end=HULL_CENTER+Vector2(sin(a+TAU/24),-cos(a+TAU/24))*HULL_RADII
   hull_segment(parent,pa,end,glazing,i in [24,30,36,72,102,108,114],i in [0,6,12,126,132,138],i in [12,126,132],i in [18,120])
 ports.shader=preload("res://shaders/cabin_glazing.gdshader")
 var panes:=MeshInstance3D.new()
 panes.name="PortholeGlass";panes.mesh=glazing.commit();panes.material_override=ports
 panes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(panes)
 Trim.mark(panes,Trim.HAULER)
 var deck=MeshInstance3D.new();deck.mesh=floor_mesh.commit()
 deck_finish.shader=preload("res://shaders/cabin_deck.gdshader");deck_finish.set_shader_parameter("grain",grain_texture(true))
 deck_finish.set_shader_parameter("veneer",preload("res://assets/cabin/walnut-veneer.png"))
 deck.material_override=deck_finish;parent.add_child(deck);deck.create_trimesh_collision()
 for collider in deck.find_children("*","CollisionShape3D",true,false):
  collider.shape.backface_collision=true
 var liner=MeshInstance3D.new();liner.mesh=underside.commit()
 liner.material_override=material(Color("46565a")).duplicate()
 liner.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
 parent.add_child(liner)
 var ceiling=MeshInstance3D.new();ceiling.mesh=roof_mesh.commit();ceiling.material_override=material(NIGHT);roof.add_child(ceiling);ceiling.create_trimesh_collision()
 # Broad curved ceiling cassettes follow the pressure dome. Their exposed borders
 # reveal the dark backing and the indirect perimeter light between the two tiers.
 for bay in 12:
  var a:=TAU*bay/12
  ceiling_leaf(roof,a,0.24,0.70,PAPER if bay%3 else Color("c8bc9f"))
  ceiling_leaf(roof,a,0.738,0.974,ENAMEL)
  overhead(roof,a+PI/12,bay)
  var cove:Array[Vector3]=[]
  for i in 15:
   cove.append(ceiling_point(a+0.028+(TAU/12-0.056)*i/14.0,0.72,0.040))
  tube(roof,cove,0.021,LAMP if bay not in [0,1,10,11] else SEA_GLASS,true)

func ceiling_point(angle:float,r:float,drop:float) -> Vector3:
 var p:=HULL_CENTER+Vector2(sin(angle),-cos(angle))*(HULL_RADII-Vector2.ONE*0.34)*r
 return Vector3(p.x,3.03-0.68*r*r-drop,p.y)

var liners:Dictionary={}
func brushed(color:Color) -> StandardMaterial3D:
 if not liners.has(color):
  var finish:=material(color).duplicate() as StandardMaterial3D
  finish.vertex_color_use_as_albedo=true
  finish.albedo_texture=grain_texture(false)
  finish.roughness=.46
  liners[color]=finish
 return liners[color]

func ceiling_leaf(parent:Node3D,angle:float,inner:float,outer:float,color:Color) -> void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rings:=[inner,inner+0.018,outer-0.018,outer]
 for i in 12:
  for k in 3:
   for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
    var band:int=k+corner.y;var step:int=i+corner.x
    var gap:=0.013 if band in [0,3] else 0.005
    var a:float=angle+gap+(TAU/12-2*gap)*step/12.0
    var depth:=0.034 if band in [0,3] or step in [0,12] else 0.078
    var v:=ceiling_point(a,rings[band],depth)
    var roll:float=.5 if depth<.06 else 1.
    var light:float=1.20 if rings[band]>.6 and rings[band]<.79 else .82
    st.set_color(Color.WHITE*minf(1.,roll*light))
    st.set_uv(Vector2(v.x,v.z)*Vector2(1.64,7.2))
    st.set_normal(Vector3(-0.23*sin(a),-1,0.20*cos(a)).normalized());st.add_vertex(v)
 var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=brushed(color);parent.add_child(mesh)

func strut(parent:Node3D,a:Vector3,b:Vector3,width:float,depth:float,color:Color) -> void:
 var member=box(parent,(a+b)*0.5,Vector3(width,a.distance_to(b),depth),color)
 member.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func console_pod(parent:Node3D,width:float,depth:float) -> void:
 # Rounded metal side consoles, with a thin rolled edge and a recessed base.
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rings:Array=[]
 for layer in [[0.18,0.72],[0.24,0.78],[0.65,1.0],[0.71,1.0],[0.75,0.93]]:
  var contour:Array[Vector3]=[];var radius=0.105*layer[1]
  for corner in 4:
   var sx=1.0 if corner in [0,3] else -1.0
   var sz=1.0 if corner in [0,1] else -1.0
   for step in 9:
    var angle=corner*PI/2+step*PI/16
    var x=sx*(width*0.5*layer[1]-radius)+cos(angle)*radius
    var z=sz*(depth*0.5*layer[1]-radius)+sin(angle)*radius
    contour.append(Vector3(x,layer[0]-z/depth*0.14,z))
  rings.append(contour)
 for layer in range(rings.size()-1):
  for j in 36:
   var next=(j+1)%36
   var vertices=[rings[layer][j],rings[layer][next],rings[layer+1][next],rings[layer+1][j]]
   for k in [0,1,2,0,2,3]:st.add_vertex(vertices[k])
 # Top faces upward, with a separate normal from the rounded side wall.
 st.generate_normals()
 var mesh=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=material(WALNUT);parent.add_child(mesh)
 var cap:Array[Vector3]=[]
 for point in rings[-1]:cap.append(point)
 cap.reverse();panel(parent,cap,TRIM)
 var rim:Array[Vector3]=[]
 for point in rings[-2]:rim.append(point)
 rim.append(rim[0]);tube(parent,rim,0.012,BRASS)
 var body=StaticBody3D.new();var collider=CollisionShape3D.new();var bounds=BoxShape3D.new()
 bounds.size=Vector3(width,0.82,depth);collider.shape=bounds;collider.position.y=0.41;body.add_child(collider);parent.add_child(body)
 chair.pods.append(body.get_rid())

# Rounded octagonal sections describe the castings and upholstery. Each row is
# (height, half-width, front Z, back Z), so the chair narrows through the waist.
func formed_shell(parent:Node3D,rows:Array[Vector4],color:Color) -> void:
 var previous: Array[Vector3]=[]
 for row in rows:
  var x:=row.y;var f:=row.z;var b:=row.w
  var bevel:=minf(x*0.42,(b-f)*0.30)
  var ring:Array[Vector3]=[]
  for point:Vector2 in [Vector2(-x+bevel,f),Vector2(x-bevel,f),Vector2(x,f+bevel),Vector2(x,b-bevel),Vector2(x-bevel,b),Vector2(-x+bevel,b),Vector2(-x,b-bevel),Vector2(-x,f+bevel)]:
   ring.append(Vector3(point.x,row.x,point.y))
  if previous.is_empty():panel(parent,ring,color)
  else:
   for j in ring.size():
    var k:=(j+1)%ring.size()
    panel(parent,[previous[j],ring[j],ring[k],previous[k]],color)
  previous=ring
 previous.reverse();panel(parent,previous,color)

const SEAT_RAIL=Vector3(0,0.10,-0.37)
var helm_root:Node3D
var chair:=preload("pilot_chair.gd").new()
var stick:Node3D
var throttle:Node3D
var left_grip:Marker3D
var right_grip:Marker3D
var helm_keys:Array[Node3D]=[]
var helm_dials:Array[Node3D]=[]
const FixtureAir=preload("res://scripts/fixture_air.gd")
var shafts:FixtureAir
var ring_lamp:OmniLight3D
var return_light:SpotLight3D
var work_lamps:Array[OmniLight3D]=[]
var diffusers:Array[StandardMaterial3D]=[]
var helm_light:SpotLight3D
var field_lamp:SpotLight3D
var foot_light:SpotLight3D
var radar:Node3D
var field_stars:MultiMeshInstance3D
const Streams:=preload("res://scripts/field_streams.gd")
var field_streams:Streams
const Belt:=preload("res://scripts/cradle_belt.gd")
var cradle_belt:Belt
var sky_environment:Environment
var sun:DirectionalLight3D

# Keep one cockpit copy per finish so fixed geometry still batches. The salon
# and station meshes continue to use the originals, including their emission.
var story:=preload("story_finish.gd").new()
var helm_finishes:Dictionary[StandardMaterial3D,StandardMaterial3D]={}

func register_helm_body(branch:Node3D) -> void:
 for mesh:MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
  var original:=mesh.material_override as StandardMaterial3D
  if original==null or not mesh.visible:continue
  if not helm_finishes.has(original):helm_finishes[original]=original.duplicate()
  mesh.material_override=helm_finishes[original]

func shade_helm(amount:float) -> void:
 finishes.pilot_dim(amount)
 wayfarer.dim(amount)
 for original:StandardMaterial3D in helm_finishes:
  var finish:=helm_finishes[original]
  var ink:=original.albedo_color
  finish.albedo_color=ink.lerp(ink*Color(.29,.34,.38,1),amount)
  finish.metallic_specular=lerpf(original.metallic_specular,.21,amount)
  finish.roughness=lerpf(original.roughness,.70,amount)
  if original.emission_enabled:
   finish.emission_energy_multiplier=lerpf(original.emission_energy_multiplier,.012,amount)
 deck_finish.set_shader_parameter("helm_shade",amount)
 if shafts:shafts.pilot_dim(amount)

func pilot_seat(root:Node3D,movable:=false) -> void:
 var frame:=Color("364854");var leather:=Color("784e3a");var pad:=Color("b5734d")
 # Twin slide rails and a shock pedestal below the single-piece seat pan.
 for side in [-1,1]:
  box(root,Vector3(side*0.25,0.055,0.30),Vector3(0.09,0.085,0.84),frame)
  strut(root,Vector3(side*0.24,0.10,0.55),Vector3(side*0.18,0.37,0.16),0.066,0.075,BRASS)
 # Side consoles reuse the same upholstery on a fixed base. Only the
 # captain's carriage has bearings independent of the cabin mesh batch.
 if movable:chair.mount(root)
 cylinder(chair.rail if movable else root,Vector3(0,0.23,0.34),0.23,0.28,frame,0.16)
 if movable:root=chair.shell
 formed_shell(root,[Vector4(0.35,0.27,0.03,0.69),Vector4(0.43,0.34,0.15,0.76),Vector4(0.48,0.32,0.15,0.74)],frame)
 finishes.apply(box(root,Vector3(0,0.45,0.44),Vector3(0.58,0.12,0.50),leather,true),Finish.Surface.HIDE,Finish.Cut.PAD,Vector2i(0,2))
 finishes.apply(box(root,Vector3(0,0.50,0.41),Vector3(0.49,0.086,0.40),pad),Finish.Surface.HIDE,Finish.Cut.PAD,Vector2i(0,2))
 # The reclined back, scapular wings and neck cushion follow the same rake.
 var back:=Node3D.new();back.position=Vector3(0,0.47,0.50);back.rotation.x=0.16;root.add_child(back)
 formed_shell(back,[Vector4(0,0.27,0,0.15),Vector4(0.22,0.29,0,0.18),Vector4(0.53,0.39,0,0.20),Vector4(0.68,0.36,0.02,0.20),Vector4(0.79,0.20,0.045,0.17)],frame)
 box(back,Vector3(0,0.36,0.08),Vector3(0.55,0.74,0.15),frame,true)
 for i in 4:
  finishes.apply(box(back,Vector3(0,0.10+i*0.145,-0.017),Vector3(0.40+0.032*i,0.136,0.11),pad),Finish.Surface.HIDE,Finish.Cut.PAD)
 finishes.apply(box(back,Vector3(0,0.81,0.065),Vector3(0.40,0.23,0.15),leather),Finish.Surface.HIDE,Finish.Cut.PAD)
 # An inset rear service panel and the shoulder handle are visible on boarding.
 box(back,Vector3(0,0.42,0.197),Vector3(0.37,0.39,0.028),Color("24343c"))
 for i in 4:
  box(back,Vector3(0,0.32+i*0.064,0.217),Vector3(0.24-i*0.014,0.018,0.021),Color("637580"))
 tube(back,[Vector3(-0.16,0.68,0.17),Vector3(-0.13,0.71,0.226),Vector3(0.13,0.71,0.226),Vector3(0.16,0.68,0.17)],0.022,BRASS)
 if movable:
  back.add_child(chair.handle);chair.handle.position=Vector3(0,0.71,0.226)
 for side in [-1,1]:
  var cheek=finishes.apply(box(back,Vector3(side*0.274,0.43,-0.022),Vector3(0.12,0.41,0.15),leather),Finish.Surface.HIDE,Finish.Cut.PAD)
  cheek.rotation.z=-side*0.19
  var bolster=finishes.apply(box(root,Vector3(side*0.29,0.53,0.35),Vector3(0.12,0.13,0.51),leather),Finish.Surface.HIDE,Finish.Cut.PAD,Vector2i(0,2))
  bolster.rotation.z=side*0.15
  strut(back,Vector3(side*0.18,0.63,-0.085),Vector3(side*0.115,0.10,-0.087),0.043,0.016,Color("333a3a"))
  box(back,Vector3(side*0.12,0.15,-0.099),Vector3(0.055,0.062,0.018),BRASS)
  strut(back,Vector3(side*0.23,0.09,0.18),Vector3(side*0.29,0.56,0.21),0.052,0.045,Color("637580"))
  box(back,Vector3(side*0.22,0.61,0.204),Vector3(0.14,0.040,0.018),BRASS)
  var arm:=chair.arm(side) if movable else root
  strut(arm,Vector3(side*0.32,0.42,0.57),Vector3(side*0.38,0.70,0.38),0.06,0.075,frame)
  finishes.apply(box(arm,Vector3(side*0.38,0.71,0.30),Vector3(0.13,0.075,0.41),leather,movable),Finish.Surface.HIDE,Finish.Cut.PAD,Vector2i(0,2))
 wayfarer.pilot(chair.rail.get_parent() if movable else root,chair,movable)

func scope_arc(parent:Node3D,origin:Vector3,radius:float,start:float,end:float,color:Color,wire:float) -> void:
 var path:Array[Vector3]=[]
 for i in 49:
  var a:=lerpf(start,end,i/48.0)
  path.append(origin+Vector3(sin(a)*radius,0,cos(a)*radius))
 tube(parent,path,wire,color,true)

func flight_deck(root:Node3D) -> void:
 var graphite:=Color("253136")
 formed_shell(root,[Vector4(0.006,0.86,-1.14,0.94),Vector4(0.029,0.83,-1.12,0.92)],Color("475453"))
 var dash:=Node3D.new()
 dash.position=Vector3(0,0,-0.84)
 root.add_child(dash)
 # A single swept casting supported at the ends. The centre stays open below the emitter.
 var upper:Array[Vector3]=[]
 var lower:Array[Vector3]=[]
 var lip:Array[Vector3]=[]
 for i in 33:
  var angle:=lerpf(-1.09,1.09,i/32.0)
  var aft:=Vector3(.99*sin(angle),.815,.35*(1.0-cos(angle))+.07)
  var front:=aft+Vector3(.055*sin(angle),.035,-.235*cos(angle))
  if i>0:
   panel(dash,[lower[-1],aft,front,upper[-1]],graphite)
   panel(dash,[lower[-1]-Vector3.UP*.049,aft-Vector3.UP*.049,aft,lower[-1]],WALNUT)
  lower.append(aft);upper.append(front);lip.append(aft-Vector3.UP*.036)
 tube(dash,lip,.004,BRASS)
 for side in [-1,1]:
  strut(dash,Vector3(side*.56,.04,.03),Vector3(side*.70,.82,.12),.093,.13,graphite)
 var scope:=Node3D.new()
 scope.position=Vector3(0,.897,-.016);scope.rotation.x=.24;scope.scale=Vector3.ONE*.82
 dash.add_child(scope);radar=scope
 cylinder(scope,Vector3.DOWN*.052,.106,.09,graphite,.074)
 cylinder(scope,Vector3.DOWN*.002,.099,.012,TRIM)
 cylinder(scope,Vector3.UP*.006,.054,.006,SEA_GLASS)
 for side in [-1,1]:
  var dial:=Node3D.new()
  dial.position=Vector3(side*.294,.903,-.052)
  dial.rotation=Vector3(-.52,-side*.14,0)
  dash.add_child(dial);helm_dials.append(dial)
  var back=cylinder(dial,Vector3.FORWARD*.015,.118,.032,TRIM)
  back.rotation.x=PI/2
  var key:=Node3D.new()
  key.position=Vector3(side*.629,.927,-.025)
  key.rotation=Vector3(-.56,-side*.32,0)
  dash.add_child(key);helm_keys.append(key)
  veneer_case(key,Vector3.ZERO,Vector2(.454,.201),.030,.023)
  faceplate(key,Vector3.BACK*.002,Vector2(.442,.189),.018,Color("142128"))
  bezel(key,Vector3.BACK*.003,Vector2(.442,.189),.018,.0025,BRASS)
 root=helm_root
 for side in [-1,1]:
  var wing:=Node3D.new()
  wing.position=Vector3(side*0.32,0.0,0.13);wing.scale=Vector3(0.66,0.88,0.63);root.add_child(wing)
  console_pod(wing,0.32,0.94)
  var pedal=box(root,Vector3(side*0.13,0.18,-0.045),Vector3(0.13,0.045,0.19),graphite);pedal.rotation.x=0.27
  for i in 3:box(pedal,Vector3(0,0.027,-0.055+i*0.046),Vector3(0.10,0.008,0.012),BRASS)

# Bearings are fixed to the consoles; these two moving assemblies are built after the cabin batch.
const POST_CENTER:=Vector3(-.018,.108,-.002)
const BAR_CENTER:=Vector3(.018,.09,0)

func moving_controls() -> void:
 var mount:=Node3D.new();helm_root.add_child(mount)
 pilot_seat(mount,true)
 register_helm_body(mount)
 batch_static(chair.shell)
 chair.cache_bounds()
 stick=Node3D.new();throttle=Node3D.new();left_grip=Marker3D.new();right_grip=Marker3D.new()
 for side in [-1,1]:
  var lever:=stick if side>0 else throttle
  helm_root.add_child(lever);lever.position=Vector3(side*0.265,0.715,0.18)
  var top:=POST_CENTER+Vector3(0,-.018,.002) if side>0 else BAR_CENTER
  strut(lever,Vector3.ZERO,top,0.034,0.036,TRIM)
  if side>0:
   var handle=cylinder(lever,POST_CENTER,0.025,0.105,Color("303e45"),0.031)
   handle.rotation.x=-0.12
   cylinder(lever,top+Vector3.UP*0.074,0.019,0.012,BRASS)
  else:
   var bar=box(lever,top,Vector3(0.095,0.047,0.060),Color("303e45"))
   for offset in [-0.027,0.027]:box(bar,Vector3(offset,0.025,0),Vector3(0.009,0.003,0.04),BRASS)
  register_helm_body(lever)
  wayfarer.grip(lever,side>0)
  var marker:=right_grip if side>0 else left_grip
  lever.add_child(marker);marker.position=POST_CENTER+Vector3(.040,-.001,-.019) if side>0 else BAR_CENTER+Vector3(.004,.042,-.019)

func deflect(axes:Vector2,power:float) -> void:
 stick.rotation=Vector3(-axes.y*0.29,0,-axes.x*0.29)
 throttle.rotation.x=-power*0.54

func console(parent:Node3D) -> void:
 var root:=Node3D.new();root.position=Vector3(0,0,-3.75);parent.add_child(root)
 helm_root=Node3D.new();helm_root.position=SEAT_RAIL;root.add_child(helm_root)
 flight_deck(root)
 register_helm_body(root)
 wayfarer.bridge(root,helm_root)
 var canopy_frame:=Node3D.new();parent.add_child(canopy_frame)
 # Two outer canopy spars carry a small overhead panel, leaving the centre open.
 for side in [-1,1]:
  strut(canopy_frame,Vector3(side*2.65,0.60,-4.65),Vector3(side*1.25,2.55,-3.5),0.065,0.10,TRIM)
 box(canopy_frame,Vector3(0,2.60,-3.40),Vector3(1.20,0.07,0.32),TRIM)
 for x in [-0.35,0,0.35]:box(canopy_frame,Vector3(x,2.55,-3.40),Vector3(0.20,0.015,0.15),Color("6c777b"))
 register_helm_body(canopy_frame)
 Trim.original_visuals(canopy_frame)

# Low-profile luminous fixtures: a warm diffuser inside a machined housing.
# Fixed housings share the cabin mesh batches.
func halo(parent:Node3D,pos:Vector3,radius:float) -> void:
 var root=Node3D.new();root.position=pos;parent.add_child(root)
 cylinder(root,Vector3(0,0.17,0),0.035,0.30,BRASS)
 cylinder(root,Vector3(0,0.045,0),radius*0.72,0.07,PAPER)
 cylinder(root,Vector3(0,0.005,0),radius*0.40,0.03,WOOD)
 for spec in [[radius,0.036,TRIM,false],[radius-0.046,0.025,Color("ffe0a6"),true],[radius+0.043,0.008,BRASS,false]]:
  var path:Array[Vector3]=[]
  for i in 97:path.append(Vector3(cos(i*TAU/96)*spec[0],-0.035,sin(i*TAU/96)*spec[0]))
  tube(root,path,spec[1],spec[2],spec[3])
 for i in 3:
  var a=i*TAU/3
  beam(root,Vector3(cos(a)*radius*0.55,0.015,sin(a)*radius*0.55),Vector3(cos(a)*radius,-0.015,sin(a)*radius),0.014,BRASS)

# A practical fixture aims in its parent's local space. The cockpit key is the
# single shadow caster on the upper deck; the smaller fittings use short throws.
func fixture_light(parent:Node3D, origin:Vector3, aim:Vector3, tint:Color, energy:float, reach:float, angle:float) -> SpotLight3D:
 var lamp:=SpotLight3D.new()
 lamp.position=origin
 lamp.light_color=tint
 lamp.light_energy=energy
 lamp.spot_range=reach
 lamp.spot_angle=angle
 lamp.spot_angle_attenuation=0.85
 parent.add_child(lamp)
 lamp.look_at(parent.to_global(aim),parent.global_basis.z.normalized() if absf((aim-origin).normalized().y)>0.98 else Vector3.UP)
 return lamp

func strip_lamp(parent:Node3D,pos:Vector3,length:float) -> void:
 box(parent,pos,Vector3(length,0.085,0.14),TRIM)
 box(parent,pos+Vector3(0,-0.048,0),Vector3(length-0.12,0.018,0.085),Color("ffdfa7"),false,true)
 for side in [-1,1]:box(parent,pos+Vector3(side*(length/2-0.04),0,0),Vector3(0.035,0.09,0.15),BRASS)

func lighting_details(parent:Node3D) -> void:
 var roof=parent.get_node("HullRoof")
 # Flush orbital lens at the centre of the saucer, held by a copper retaining ring.
 var lens_center:=Vector3(0,2.88,HULL_CENTER.y)
 cylinder(roof,lens_center+Vector3.UP*0.06,1.17,0.16,ENAMEL,1.25)
 cylinder(roof,lens_center,1.07,0.065,COPPER,1.12)
 cylinder(roof,lens_center-Vector3.UP*0.045,1.02,0.05,NIGHT)
 for band in [0.91,0.66,0.26]:
  var path:Array[Vector3]=[]
  for i in 73:
   var a:=TAU*i/72
   path.append(lens_center+Vector3(cos(a)*band,-0.077,sin(a)*band))
  tube(roof,path,0.019 if band==0.91 else 0.009,LAMP if band==0.91 else SEA_GLASS,true)
 for i in 8:
  var a:=i*TAU/8.0+0.28;var radius:float=[0.66,0.26,0.91][i%3]
  cylinder(roof,lens_center+Vector3(cos(a)*radius,-0.078,sin(a)*radius),0.039 if i%3 else 0.068,0.02,COPPER)
 for x in [-2.65,2.65]:halo(roof,Vector3(x,2.57,2.5),0.29)
 var eyebrow:=Node3D.new();parent.add_child(eyebrow)
 # Recessed chart lights share the seated lighting transition.
 for x in [-0.35,0,0.35]:
  cylinder(eyebrow,Vector3(x,2.535,-3.40),0.065,0.025,BRASS)
  var lens=cylinder(eyebrow,Vector3(x,2.518,-3.40),0.048,0.012,Color("ffe0a6"))
  lens.material_override=material(Color("ffe0a6"),true)
 register_helm_body(eyebrow)
 Trim.original_visuals(eyebrow)
 Trim.original_visuals(roof)
 # A gentle deck border replaces the giant triangular floor facets.
 for r in [0.87,0.89]:
  var path:Array[Vector3]=[]
  for i in 145:
   var a=i*TAU/144;var p=HULL_CENTER+Vector2(sin(a),-cos(a))*HULL_RADII*r
   path.append(Vector3(p.x,0.008,p.y))
  tube(parent,path,0.008,Color("d6b57d"))
const GALLEY_ORIGIN:=Vector3(-4.11,0,3.34)
const GALLEY_SCALE:=0.76
var galley_room:Node3D
static var galley_frame:=Transform3D(Basis(Vector3.UP,2.22).scaled(Vector3.ONE*GALLEY_SCALE),GALLEY_ORIGIN)

func fittings(parent:Node3D) -> void:
 # Owner: machinery is beneath the deck. Only flush service access remains above it.
 for side in [-1,1]:
  var hatch_plate=box(parent,Vector3(side*2.4,0.012,-2.6),Vector3(1.1,0.02,0.75),Color("8d795e"))
  for x in [-0.44,0.44]:
   for z in [-0.27,0.27]:cylinder(hatch_plate,Vector3(x,0.014,z),0.018,0.006,Color("89979a"))
  box(hatch_plate,Vector3(0,0.014,0),Vector3(0.18,0.008,0.025),TRIM)
  Trim.mark(hatch_plate,Trim.HAULER)
  wayfarer.mount(parent,"_hatch",.41).position=Vector3(side*2.4,0,-2.6)
 # Small galley integrated into the opposite shoulder, with overhead storage.
 var galley=Node3D.new();galley.transform=galley_frame;parent.add_child(galley)
 galley_room=galley
 box(galley,Vector3(0,1.13,-.52),Vector3(2.02,2.26,.39),TRIM,true)
 for side in [-1,1]:
  box(galley,Vector3(.94*side,1.13,-.10),Vector3(.09,2.26,.63),WALNUT,true)
 box(galley,Vector3(0,2.24,-.09),Vector3(2.04,.13,.85),WALNUT,true)
 box(galley,Vector3(0,1.63,-.12),Vector3(1.43,.03,.06),LAMP,false,true)
 box(galley,Vector3(0,0.42,0),Vector3(1.7,0.84,0.64),Color("74917b"),true)
 box(galley,Vector3(0,0.88,0.085),Vector3(1.74,0.08,0.87),WALNUT,true)
 # Lidded ceramic cups nest in a brass rack at the end of the breakfast ledge.
 for i in 2:
  var at:=Vector3(0.57+i*0.15,0.976,0.33)
  cylinder(galley,at,0.052,0.11,PAPER,0.063)
  cylinder(galley,at+Vector3.UP*0.059,0.061,0.012,ENAMEL)
 # Clear counter edge and a footrail make a perch without another table.
 tube(galley,[Vector3(-0.63,0.24,0.32),Vector3(-0.63,0.24,0.48),Vector3(0.63,0.24,0.48),Vector3(0.63,0.24,0.32)],0.019,BRASS)
 box(galley,Vector3(0,1.91,-0.23),Vector3(1.7,0.52,0.3),ENAMEL)
 faceplate(galley,Vector3(0,1.28,-0.26),Vector2(1.67,0.70),0.11,NIGHT)
 bezel(galley,Vector3(0,1.28,-0.244),Vector2(1.67,0.70),0.11,0.035,COPPER)
 strip_lamp(galley,Vector3(0,1.62,-0.14),1.47)
 fixture_light(galley,Vector3(-0.30,1.55,-0.12),Vector3(0,0.81,0.21),Color("ffdda5"),1.3,2.4,59)
 for x in [-0.56,0,0.56]:
  box(galley,Vector3(x,0.44,0.329),Vector3(0.52,0.70,0.025),Color("7f9c85"))
  faceplate(galley,Vector3(x,1.91,-0.065),Vector2(0.51,0.43),0.080,PAPER)
  faceplate(galley,Vector3(x,1.79,-0.060),Vector2(0.27,0.033),0.014,BRASS)
 for x in [-0.52,0,0.52]:box(galley,Vector3(x,0.5,0.33),Vector3(0.42,0.035,0.025),BRASS)
 box(galley,Vector3(0.3,0.93,0),Vector3(0.5,0.025,0.40),Color("243b43"))
 # Induction rings, sink and a curved tap share the compact galley surface.
 for x in [0.15,0.43]:
  var hob=cylinder(galley,Vector3(x,0.949,0),0.105,0.009,Color("679da2"))
  cylinder(hob,Vector3(0,0.006,0),0.081,0.008,TRIM)
 box(galley,Vector3(-0.41,0.944,0.10),Vector3(0.41,0.018,0.30),TRIM)
 tube(galley,[Vector3(-0.58,0.94,-0.08),Vector3(-0.58,1.18,-0.08),Vector3(-0.55,1.22,0.07),Vector3(-0.52,1.18,0.10)],0.018,BRASS)
 preload("galley_tools.gd").mount(self,galley)

func build_sky(space:Node3D) -> void:
 var env=WorldEnvironment.new();env.environment=Environment.new()
 env.add_to_group("egregore_vault")
 env.environment.background_mode=Environment.BG_SKY
 var sky=Sky.new()
 # Rough cabin materials only need a low-resolution reflection cubemap.
 sky.radiance_size=Sky.RADIANCE_SIZE_64
 var sky_mat=ShaderMaterial.new();sky_mat.shader=load("res://shaders/space.gdshader");sky.sky_material=sky_mat
 sky_mat.set_shader_parameter("coast",preload("res://assets/islands/archipelago.jpg"))
 sky_mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 field_stars=preload("res://scripts/field_sky.gd").stars()
 cradle_belt=Belt.new()
 cradle_belt.custom_aabb=field_stars.custom_aabb
 field_stars.add_child(cradle_belt)
 field_streams=Streams.new()
 field_streams.custom_aabb=field_stars.custom_aabb
 field_stars.add_child(field_streams)
 space.add_child(field_stars);sky_environment=env.environment
 env.environment.sky=sky;env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=SPACE_AMBIENT;env.environment.ambient_light_energy=SPACE_FILL
 env.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC;space.add_child(env)
 sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-25,-28,0);sun.light_color=SPACE_TINT;sun.light_energy=SPACE_KEY
 sun.add_to_group("egregore_sun");sun.shadow_opacity=.72;sun.shadow_enabled=false;sun.directional_shadow_max_distance=38;space.add_child(sun)

func build(parent:Node3D,space:Node3D,staged:=false) -> void:
 build_sky(space)
 await saucer(parent,staged)
 if staged and build_slice_due():await yield_build(parent.get_tree())
 console(parent)
 if staged and build_slice_due():await yield_build(parent.get_tree())
 fittings(parent);lighting_details(parent)
 # Rake the chair and brass from the overhead optics. A dim cyan return under
 # the coaming separates the controls from the glass at night.
 var key:=fixture_light(parent,Vector3(-0.34,2.48,-3.39),Vector3(0.16,0.79,-4.26),Color("ffd3a4"),HELM_KEY,3.7,46)
 helm_light=key
 key.light_specular=0.48
 key.shadow_enabled=true;key.shadow_bias=0.06;key.shadow_normal_bias=1.1
 var footwell:=Node3D.new();helm_root.add_child(footwell)
 for side in [-1,1]:
  box(footwell,Vector3(side*0.44,0.59,-0.37),Vector3(0.23,0.012,0.023),SEA_GLASS,false,true)
 register_helm_body(footwell)
 Trim.original_visuals(footwell)
 foot_light=fixture_light(helm_root,Vector3(0,0.62,-0.37),Vector3(0,0.27,0.18),Color("76c9cf"),0.68,1.6,64)
 var ceiling:=OmniLight3D.new();parent.add_child(ceiling)
 ceiling.position=Vector3(0,2.65,HULL_CENTER.y)
 ring_lamp=ceiling
 ceiling.light_color=Color("ffdbad");ceiling.light_energy=RING_KEY;ceiling.omni_range=4.2
 # Soft return from the panoramic window, cut off before the pilot's displays.
 var rim:=fixture_light(parent,Vector3(0,2.22,-3.24),Vector3(0,.78,-.45),Color("86d8ec"),WINDOW_KEY,5.4,55)
 return_light=rim
 rim.light_specular=.52
 field_lamp=fixture_light(parent,Vector3(0,1.62,-4.05),Vector3(0,.82,-4.67),Color.WHITE,0.,2.3,48.)
 field_lamp.light_specular=1.15
 field_lamp.hide()

func light_from_field(amount:float,tint:Color,bearing:Vector3,dim:float) -> void:
 if amount<=0. and not field_lamp.visible:return
 field_lamp.visible=amount>0.
 field_lamp.light_energy=amount*lerpf(.85,3.1,dim)
 if amount<=0.:return
 field_lamp.light_color=tint
 # Cast the colour on physical trim and controls through the forward glass.
 field_lamp.position=Vector3(1.24*bearing.x,1.55+.21*bearing.y,-4.05+.20*bearing.z)
 var aim:=Vector3(.48*bearing.x,.82,-4.67)
 field_lamp.basis=Basis.looking_at(aim-field_lamp.position,Vector3.UP)

func footprint(id: String) -> Vector2:
 return {"armchair":Vector2(1.02,1.02),"low-table":Vector2(1.6,1.0),"plant":Vector2(0.7,0.7),"lamp":Vector2(0.5,0.5),"stool":Vector2(0.48,0.48),"books":Vector2(0.5,0.38),"rug":Vector2(2.8,2.0)}.get(id,Vector2.ONE)

func rest_anchor(parent:Node3D,kind:String,at:Vector3,approach:Vector3) -> Marker3D:
 var seat:=Marker3D.new();parent.add_child(seat);seat.position=at
 seat.set_meta("rest",kind);seat.set_meta("approach",approach-at)
 seat.add_to_group("ship_rest")
 return seat

static func mount_basis(normal:Vector3,turn:float) -> Basis:
 var top:=Vector3.FORWARD if absf(normal.y)>0.95 else Vector3.UP
 return Basis.looking_at(top.slide(normal).normalized(),normal).rotated(normal,turn)

func wall_picture(root:Node3D, framed:bool, picture:Texture2D) -> Vector2:
 var aspect:=float(picture.get_width())/picture.get_height() if picture else 1.4
 var size:=Vector2(minf(1.34,1.02*aspect),minf(1.02,1.34/aspect))
 var border:=0.058 if framed else 0.0
 var outer:=size+Vector2.ONE*border*2.0
 if framed:
  box(root,Vector3(0,0.022,0),Vector3(outer.x,0.044,outer.y),WALNUT)
  box(root,Vector3(0,0.045,0),Vector3(size.x+0.022,0.008,size.y+0.022),BRASS)
 var face:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=size;face.mesh=quad
 var mat:=StandardMaterial3D.new();mat.albedo_texture=picture
 mat.roughness=0.95;mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 face.material_override=mat;face.rotation.x=-PI/2;face.position.y=0.051 if framed else 0.006
 root.add_child(face)
 return outer

func furniture(id: String, solid: bool=true, picture:Texture2D=null) -> Node3D:
 var root=Node3D.new();root.set_meta("item",id)
 var size:=footprint(id)
 match id:
  "picture-frame","poster":
   size=wall_picture(root,id=="picture-frame",picture)
   root.set_meta(&"picture_size",size)
  "armchair":
   if solid:rest_anchor(root,"armchair",Vector3(0,0.40,0),Vector3(0,0,-1.05)).set_meta("seat_edge",0.44)
   cylinder(root,Vector3(0,0.06,0),0.34,0.12,TRIM)
   cylinder(root,Vector3(0,0.19,0),0.12,0.26,BRASS)
   finishes.apply(cylinder(root,Vector3(0,0.34,0),0.44,0.12,Color("bd906b")),Finish.Surface.FABRIC,Finish.Cut.TURNED,Vector2i(0,2))
   # Curved pressure-moulded shell wraps around the padded seat.
   var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
   for i in 48:
    var a=-PI*0.64+i*PI*1.28/48;var b=-PI*0.64+(i+1)*PI*1.28/48
    for radius in [0.45,0.50]:
     var va=Vector3(sin(a)*radius,0,cos(a)*radius);var vb=Vector3(sin(b)*radius,0,cos(b)*radius)
     var vertices=[va+Vector3.UP*0.30,vb+Vector3.UP*0.30,vb+Vector3.UP*(0.62+0.21*cos(b)),va+Vector3.UP*(0.62+0.21*cos(a))]
     var order=[0,2,1,0,3,2] if radius>0.48 else [0,1,2,0,2,3]
     for k in order:
      var normal=Vector3(vertices[k].x,0,vertices[k].z).normalized()*(1 if radius>0.48 else -1)
      surface.set_normal(normal);surface.add_vertex(vertices[k])
   var mesh=MeshInstance3D.new();mesh.mesh=surface.commit();mesh.material_override=material(PAPER);root.add_child(mesh)
   var rim:Array[Vector3]=[]
   for i in 49:
    var a=-PI*0.64+i*PI*1.28/48;rim.append(Vector3(sin(a)*0.475,0.62+0.21*cos(a),cos(a)*0.475))
   tube(root,rim,0.035,Color("bd906b"))
  "low-table":
   cylinder(root,Vector3(0,0.04,0),0.38,0.08,TRIM)
   cylinder(root,Vector3(0,0.24,0),0.07,0.45,BRASS)
   var top=finishes.apply(cylinder(root,Vector3(0,0.49,0),0.78,0.09,WOOD),Finish.Surface.WOOD,Finish.Cut.TURNED,Vector2i(0,2));top.scale.z=0.6
  "plant":
   cylinder(root,Vector3(0,0.22,0),0.27,0.44,PAPER,0.34)
   cylinder(root,Vector3(0,0.40,0),0.345,0.06,BRASS)
   for i in 9:
    var angle=i*TAU/9
    var leaf=MeshInstance3D.new();var shape=SphereMesh.new();shape.radius=0.1;shape.height=0.64;shape.radial_segments=24;shape.rings=16
    leaf.mesh=shape;leaf.scale=Vector3(0.8,1,0.45);leaf.position=Vector3(sin(angle)*0.16,0.68,cos(angle)*0.16)
    leaf.rotation=Vector3(sin(angle)*0.45,angle,cos(angle)*0.4);leaf.material_override=material(Color("618b7a"));root.add_child(leaf)
  "lamp":
   cylinder(root,Vector3(0,0.04,0),0.23,0.08,TRIM)
   cylinder(root,Vector3(0,0.8,0),0.035,1.6,BRASS)
   # Shield the light at eye level; aim the reading head toward the seating.
   var head:=Node3D.new();head.position=Vector3(0,1.56,-0.09);head.rotation.x=0.57;root.add_child(head)
   cylinder(head,Vector3(0,0.049,0),0.205,0.17,Color("698773"),0.092)
   cylinder(head,Vector3(0,-0.036,0),0.209,0.025,BRASS)
   var lens=cylinder(head,Vector3(0,-0.050,0),0.184,0.008,Color("e4c294"))
   lens.material_override=material(Color("e4c294"),true)
  "stool":
   finishes.apply(cylinder(root,Vector3(0,0.36,0),0.24,0.10,Color("8eaa92")),Finish.Surface.FABRIC,Finish.Cut.TURNED,Vector2i(0,2))
   for i in 3:
    var a=i*TAU/3;cylinder(root,Vector3(sin(a)*0.16,0.16,cos(a)*0.16),0.028,0.32,WOOD)
  "books":
   for i in 4:box(root,Vector3(0,0.045+i*0.075,0),Vector3(0.42,0.07,0.3),[Color("a55e48"),Color("d4b978"),TRIM,Color("6e8d80")][i])
  "rug":
   var pad=finishes.apply(cylinder(root,Vector3(0,0.015,0),1.4,0.025,Color("a8634a")),Finish.Surface.FABRIC,Finish.Cut.RUG,Vector2i(0,2));pad.scale.z=0.7
   for r in [1.27,1.32]:
    var edge:Array[Vector3]=[]
    for i in 65:edge.append(Vector3(cos(i*TAU/64)*r,0.029,sin(i*TAU/64)*r*0.7))
    tube(root,edge,0.006,Color("cea27d"))
 if id in ["armchair","low-table","plant","lamp","stool","books","rug"]:
  Trim.original_visuals(root)
  wayfarer.mount(root,"_"+id,1.54 if id=="rug" else .44)
  trim.apply_to(root)
 if solid:
  var flat:=id in ["rug","poster","picture-frame"]
  var body=StaticBody3D.new();body.collision_layer=DECOR_LAYER if flat else 2;body.collision_mask=0
  var c=CollisionShape3D.new();var b=BoxShape3D.new()
  var height:float={"armchair":0.81,"stool":0.41,"rug":0.03,"poster":0.006,"picture-frame":0.051,"low-table":0.535,"books":0.305}.get(id,0.6)
  b.size=Vector3(size.x,height,size.y);c.shape=b;c.position.y=height/2
  body.add_child(c);root.add_child(body)
 return root

# Keep the static mesh builder resumable. A ship can turn around halfway
# through a station build, so the cursor belongs to the current visit.
class StaticBatch:
 var parent:Node3D
 var nodes:Array[Node]
 var originals:Array[MeshInstance3D]=[]
 var groups:Dictionary={}
 var prepared:Dictionary={}
 var surfaces:Array=[]
 var read:=0
 var removed:=0
 var written:=0
 var collected:=false
 func _init(branch:Node3D) -> void:
  parent=branch
  nodes=parent.find_children("*","MeshInstance3D",true,false)

func batch_static(parent:Node3D,staged:=false,service:Node3D=null,salon:Node3D=null) -> void:
 if parent.has_node("HullRoof"):await batch_static(parent.get_node("HullRoof"),staged)
 var batch:=StaticBatch.new(parent)
 while not advance_static(batch,0,staged,service,salon):
  await yield_build(parent.get_tree())

func advance_static(batch:StaticBatch,budget_us:int,staged:=false,service:Node3D=null,salon:Node3D=null) -> bool:
 # One mesh per shared material for fixed room geometry. Collision bodies stay.
 var deadline:=Time.get_ticks_usec()+budget_us
 var parent:=batch.parent
 var groups:=batch.groups
 var prepared:=batch.prepared
 while batch.read<batch.nodes.size():
  if (budget_us>0 and Time.get_ticks_usec()>=deadline) or (staged and build_slice_due()):return false
  var node:=batch.nodes[batch.read] as MeshInstance3D
  batch.read+=1
  if node.get_meta("collision_only",false) or (parent.name!="HullRoof" and node.find_parent("HullRoof")!=null):continue
  if not node.material_override is StandardMaterial3D and not finishes.owns(node.material_override):continue
  var local:Transform3D=parent.global_transform.affine_inverse()*node.global_transform
  # Split only the cabin. Keep walls crossing the floor in the persistent batch.
  var target:=parent
  if service:
   var bounds:AABB=local*node.get_aabb()
   var below:=bounds.end.y<-.14
   if below:target=service
   elif salon and bounds.position.y>=0.:target=salon
   # Keep the convertible passenger compartment as one independent batch.
   var port:=node.find_parent("PortCabin")
   if port:target=port
   var contacts:=service_contacts if below else cabin_contacts
   contacts.stamp(contacts.fixed,bounds,LOWER_Y if below else 0.)
  # Keep moving sleds independent of the static floor and the reader.
  var sled:=node.find_parent("Sled") if service else null
  if sled:target=sled
  var model:=Trim.variant(node,parent)
  var id:=[node.material_override.get_instance_id(),target,model]
  if not groups.has(id):
   var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
   groups[id]=[surface,node.material_override,target,model]
  # Primitive meshes are indexed; our authored meshes may be unindexed.
  # Mixing those directly loses unindexed geometry once a group has indices.
  var source:Mesh=prepared.get(node.mesh)
  if not source:
   source=node.mesh
   var indices=source.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
   if indices==null or indices.is_empty():
    var indexed=SurfaceTool.new();indexed.create_from(source,0);indexed.index();source=indexed.commit()
   prepared[node.mesh]=source
  var placement:Transform3D=target.global_transform.affine_inverse()*node.global_transform if target!=parent and target!=service and target!=salon else local
  groups[id][0].append_from(source,0,placement)
  batch.originals.append(node)
 if not batch.collected:
  batch.surfaces=groups.values()
  batch.collected=true
  if service:
   cabin_contacts.refresh(deck_finish)
   service_contacts.refresh(service_finish)
 while batch.removed<batch.originals.size():
  if budget_us>0 and Time.get_ticks_usec()>=deadline:return false
  var node:=batch.originals[batch.removed]
  batch.removed+=1
  for child in node.get_children():child.reparent(node.find_parent("PortCabin") if service and node.find_parent("PortCabin") else parent,true)
  node.get_parent().remove_child(node);node.queue_free()
 while batch.written<batch.surfaces.size():
  if (budget_us>0 and Time.get_ticks_usec()>=deadline) or (staged and build_slice_due()):return false
  var group:Array=batch.surfaces[batch.written]
  batch.written+=1
  var mesh:=MeshInstance3D.new()
  mesh.mesh=group[0].commit()
  # Finish only baked geometry. The helm dimmer still owns its live copies.
  var source:Material=group[1]
  if source is StandardMaterial3D and not helm_finishes.find_key(source):source=story.finish(source)
  mesh.material_override=source
  if not group[3].is_empty():
   Trim.mark(mesh,group[3])
   mesh.visible=trim.select(group[3])
  group[2].add_child(mesh)
 return true
