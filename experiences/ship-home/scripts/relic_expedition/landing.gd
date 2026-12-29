# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The ordinary flight builders put a site 3.9 m above the walking frame.
## The frontier field already puts its origin at the feet of the visitor.
const Builder=preload("../relic_mesh.gd")
const Masonry=preload("../ark_masonry.gd")
const Strata=preload("../strata_mesh.gd")
const Machine=Builder.Machine
const Ark=Masonry.Ark
const Dig=Strata.Dig
const Form=preload("res://addons/avatar/lumi/form.gd")
const X:=Vector3.RIGHT
const U:=Vector3.UP
const Z:=Vector3.BACK
const SLATE:=Color("324352")
const BRONZE:=Color("bb8058")
const IVORY:=Color("ece4cf")
const AMBER:=Color("ffbb53")
const MINT:=Color("90ffed")

# Rare six-storey orreries exhaust the original plane search. Two secondary
# pitches keep the swept teeth off all spans including the vertical shafts.
static func safe_plane(trail:Machine,radius:float,plane:Basis)->Basis:
 if Builder.clears_route(trail,radius,plane):return plane
 return Basis(X,PI/6. if radius<100. else -5.*PI/12.)

static func assemble(parent:Node3D,trail:Machine,layer:int,gate:Vector3)->CollisionShape3D:
 var builder:Builder
 if trail is Ark:
  # Null build budget is the synchronous path in the flight builder.
  # The apron supplies the first metres of the pier. Extending the
  # gallery rail under the hull would bisect the walk to the ship lift.
  var pier:Dictionary=trail.spans[0]
  trail.spans[0]=_pier_end(pier)
  builder=Masonry.new()
  (builder as Masonry).make(trail,parent,layer)
  trail.spans[0]=pier
  # The habitat draws its return conduit backwards, reversing the packed
  # points by reference. Keep edge.a → edge.b canonical for this visit.
  for edge in trail.spans:
   if edge.points[0]==trail.nodes[edge.b].p:edge.points.reverse()
 elif trail is Dig:
  builder=Strata.new()
  (builder as Strata).make(trail,parent,layer)
 else:
  builder=Builder.new()
  builder.construct(trail,parent,layer)
  for ring in trail.rotors:
   ring.basis=safe_plane(trail,ring.get_meta("radius"),ring.basis)
 # The masonry shader stores a linear vertex palette. In Compatibility
 # the sRGB lighting pass otherwise loses the dark treads against space.
 # Each builder owns this material exclusively for the current landing.
 if RenderingServer.get_current_rendering_method()=="gl_compatibility":
  builder.mat.set_shader_parameter("light_filter",Vector3(1.82,1.9,2.01))
 trail.frame.position=Vector3.ZERO
 # These keys are local to the expedition. A regular catalogue survey must
 # never see them, even on the frame in which the ship leaves the field.
 for marker in trail.frame.find_children("*","Marker3D",true,false):
  if marker.is_in_group(Builder.Target.GROUP):marker.remove_from_group(Builder.Target.GROUP)
 _apron(parent,gate)
 var body:=StaticBody3D.new()
 body.name="ApronAndHandrails"
 body.collision_layer=layer;body.collision_mask=0
 parent.add_child(body)
 var pad:=CylinderShape3D.new()
 pad.radius=9.;pad.height=.4
 var floor_shape:=CollisionShape3D.new()
 floor_shape.shape=pad
 body.add_child(floor_shape);floor_shape.position.y=-.2
 var faces:=PackedVector3Array()
 for edge in trail.spans:
  if edge.kind=="lift":continue
  if trail is Ark:_gallery(faces,edge)
  else:_bridge(faces,edge,trail is Dig)
 var rails:=ConcavePolygonShape3D.new()
 rails.backface_collision=true;rails.set_faces(faces)
 var rail_shape:=CollisionShape3D.new()
 rail_shape.shape=rails;body.add_child(rail_shape)
 # Cover the plinths for both the walking capsule and the camera arm.
 # The floating core is solid only once both exhibits have been read.
 if trail is Dig:
  for id in trail.circuit:_post(body,trail.marker(id)-U*1.53,.71,2.21)
  var p:Vector3=trail.marker(trail.stops.crown)-U*1.53
  _post(body,p,.7,.78)
  return _post(body,p+U*.78,.86,1.76)
 if trail is Ark:
  for deck in trail.tier:
   for id:int in [deck.pump,deck.nest]:
    _post(body,trail.nodes[id].p+trail.outward(id)*3.15,.79,1.1)
 return null

static func _post(body:StaticBody3D,base:Vector3,radius:float,height:float)->CollisionShape3D:
 var shape:=CylinderShape3D.new()
 shape.radius=radius;shape.height=height
 var post:=CollisionShape3D.new()
 post.shape=shape
 body.add_child(post);post.position=base+U*(.5*height)
 return post

# Catch a sideways step where there is an actual rail. Keep both ends
# open at junctions and leave room to jump over it as on the home islands.
static func _rail(faces:PackedVector3Array,a:Vector3,b:Vector3,h:float)->void:
 var v:=U*h
 faces.append_array(PackedVector3Array([a,b,b+v,a,b+v,a+v]))

static func _bridge(faces:PackedVector3Array,edge:Dictionary,dig:bool)->void:
 var a:Vector3=edge.points[0]
 var b:Vector3=edge.points[-1]
 var d:=a.direction_to(b)
 if dig:
  a+=d*(7. if edge.a==0 else 5.2)
  b-=d*5.2
 elif edge.a==0:a.z=7.5
 var length:=a.distance_to(b)
 var end:=length/ceili(length/4.)
 for side:float in [-1.,1.]:
  var offset:=d.cross(U)*2.76*side
  _rail(faces,a+offset+d*end,b+offset-d*end,1.04)

static func _pier_end(edge:Dictionary)->Dictionary:
 var result:=edge.duplicate()
 var path:PackedVector3Array=edge.points
 for i in path.size():
  if path[i].z>=7.:
   result.points=path.slice(i)
   break
 return result

static func _gallery(faces:PackedVector3Array,edge:Dictionary)->void:
 var path:PackedVector3Array=_pier_end(edge).points if edge.a==0 else edge.points
 var pier:bool=edge.kind=="pier"
 var width:=3.05 if pier else 3.94
 var pivot:=Ark.BASIN+U*path[0].y
 for i in range(5,path.size()-4):
  var a:=path[i-1];var b:=path[i]
  var u:=X if pier else pivot.direction_to(a)
  var v:=X if pier else pivot.direction_to(b)
  for s:float in [-width,width]:_rail(faces,a+u*s,b+v*s,.9)

# Match the field's brass boarding mark, with the pier opening toward +Z.
static func _apron(parent:Node3D,gate:Vector3)->void:
 var g:=Form.new()
 for row in [[-1.22,6.2,SLATE],[-.53,8.78,SLATE],[-.4,9.,BRONZE],[-.05,9.,BRONZE],[.012,8.96,SLATE],[.012,.01,SLATE]]:
  g.ring(U*row[0],X*row[1],Z*row[1],row[2],64,0.,.46)
  if g.pos.size()>64:g.join(64)
 for r:float in [5.25,5.42,8.52,8.65]:
  g.hoop(U*.024,X*r,Z*r,.018,IVORY if r in [5.25,8.65] else BRONZE,.12,.44,72)
 for i in 32:
  var basis:=Basis(U,TAU*i/32.)
  var p:=basis.z*8.17
  g.pipe([basis.z*5.46+U*.017,basis.z*8.5+U*.017],.012,Color("162535"))
  if i in [0,1,31]:continue
  g.pipe([p+U*.025,p+basis.z*.22+U*.025],.049,IVORY if i%4==0 else BRONZE,.08)
  if i%2:continue
  g.box(basis.z*8.83+U*.056,Vector3(.26,.05,.115),SLATE,.42,basis)
  g.oval(basis.z*8.83+U*.11,Vector3(.2,.046,.068),MINT,1.6,.12,basis,8)
 g.hoop(gate+U*.048,X*.91,Z*.91,.032,AMBER,1.05,.3)
 for j in range(-2,3):
  var p:=gate+X*j*.147+U*.045
  g.box(p,Vector3(.044,.017,.54-absf(j)*.075),IVORY,.34,Basis(U,.27))
 var floor_mesh:=MeshInstance3D.new()
 floor_mesh.name="BoardingApron";floor_mesh.mesh=g.bake()
 floor_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(floor_mesh)
