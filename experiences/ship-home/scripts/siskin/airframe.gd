# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Continuous pressure fairing, dorsal freight rack and two low drive bells.
## Section order runs from the boarding collar (+Z) to the engines (-Z).
const Hull=preload("bulkheads.gd")
const AXLE=Vector3(PI*.5,0,0)
const PROFILE=[
 Vector2(1,0),Vector2(1,.47),Vector2(.945,.78),Vector2(.8,.95),Vector2(.52,1),
 Vector2(-.52,1),Vector2(-.8,.95),Vector2(-.945,.78),Vector2(-1,.47),
 Vector2(-1,0),Vector2(-1,-.47),Vector2(-.945,-.78),Vector2(-.8,-.95),Vector2(-.52,-1),
 Vector2(.52,-1),Vector2(.8,-.95),Vector2(.945,-.78),Vector2(1,-.47)]
# Half beam, half height, longitudinal station. Cross sections share y=3.4.
const STATIONS=[
 Vector3(6.35,7.38,-27.5),Vector3(6.76,7.62,-29.4),Vector3(8.42,7.97,-32.7),
 Vector3(15.45,8.23,-37.),Vector3(17.,8.35,-38.7),Vector3(17.,8.35,-49.5),
 Vector3(17.,8.35,-58.6),Vector3(16.76,8.15,-59.6),Vector3(13.8,7.,-62.6),
 Vector3(10.55,5.55,-64.6)]
var hull:Hull
var skin:=SurfaceTool.new()
var faces:=PackedVector3Array()

static func nozzle(side:int) -> Vector3:
 return Vector3(5.78*side,2.6,-68.8)

func build(body:Hull,damaged:bool) -> void:
 hull=body
 skin.begin(Mesh.PRIMITIVE_TRIANGLES)
 var previous:=PackedVector3Array()
 for i in STATIONS.size():
  var station:Vector3=STATIONS[i]
  var ring:=PackedVector3Array()
  for p:Vector2 in PROFILE:
   ring.append(Vector3(p.x*station.x,p.y*station.y+3.4,station.z))
  for j in ring.size():
   var k:=(j+1)%ring.size()
   if i==0:
    var inside:=throat(j);var next:=throat(k)
    quad(inside,next,ring[k],ring[j],Hull.HONEY if j in [2,3,4,5,6] else Hull.PINE)
    # Line the throat through to the actual doorway. A short collar alone
    # leaves a gap behind the bow where a suit can slip between skins.
    quad(jamb(j),jamb(k),next,inside,Hull.PINE)
    quad(inside,next,next+Vector3.BACK*1.63,inside+Vector3.BACK*1.63,Hull.IRON)
   else:
    var tone:=paint(i,j)
    if damaged and i==6 and j in [9,10]:
     if j==9:breach(previous,ring)
    else:quad(previous[j],previous[k],ring[k],ring[j],tone)
   if i==STATIONS.size()-1:
    triangle(Vector3(0,3.4,station.z),ring[j],ring[k],Hull.IRON)
  previous=ring
 var mesh:=MeshInstance3D.new();mesh.mesh=skin.commit()
 var enamel:=StandardMaterial3D.new()
 enamel.vertex_color_use_as_albedo=true;enamel.vertex_color_is_srgb=true
 enamel.roughness=.48;enamel.metallic=.18
 mesh.material_override=enamel;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 hull.add_child(mesh)
 if hull.solid:
  var shell:=ConcavePolygonShape3D.new()
  shell.backface_collision=true;shell.set_faces(faces)
  var cover:=CollisionShape3D.new();cover.shape=shell;hull.solid.add_child(cover)
 bow(damaged)
 gallery()
 for side:int in [-1,1]:
  engine(side,damaged)
  radiator(side,damaged)

func throat(i:int) -> Vector3:
 var point:Vector2=PROFILE[i]
 point=point.normalized()*3.27
 return Vector3(point.x,point.y,-27.5)

func jamb(i:int) -> Vector3:
 # Flare just past the rectangular opening into the 0.42 m thick frame.
 var p:Vector2=PROFILE[i]
 p/=maxf(absf(p.x)/3.13,absf(p.y)/2.77)
 return Vector3(p.x,p.y,-29.)

func paint(i:int,j:int) -> Color:
 if i in [1,8]:return Hull.PINE
 if i==9 or j in [12,13,14]:return Hull.IRON
 if j in [0,8]:return Hull.PINE
 if j in [2,6,9,17]:return Hull.BONE
 return Hull.HONEY

func triangle(a:Vector3,b:Vector3,c:Vector3,tone:Color) -> void:
 var normal:=(c-a).cross(b-a).normalized()
 skin.set_normal(normal);skin.set_color(tone)
 skin.add_vertex(a);skin.add_vertex(b);skin.add_vertex(c)
 if hull.solid:
  faces.append(a);faces.append(b);faces.append(c)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color) -> void:
 triangle(a,b,c,tone);triangle(a,c,d,tone)

func breach(front:PackedVector3Array,rear:PackedVector3Array) -> void:
 # Replace two port panels with torn lips and a recessed scorched liner.
 # The pocket sits behind the switchboard, outside the aft centre room.
 var rim:=[front[9],front[10],front[11],rear[11],rear[10],rear[9]]
 var centre:=Vector3(-12.6,.21,-54.3)
 var torn:=PackedVector3Array()
 for i in rim.size():
  var edge:Vector3=rim[i]
  torn.append(edge.lerp(centre,.23 if i%2 else .48))
 for i in rim.size():
  var k:=(i+1)%rim.size()
  quad(rim[i],rim[k],torn[k],torn[i],Hull.IRON if i%2 else Hull.SOOT)
  triangle(torn[i],torn[k],centre,Hull.SOOT)
  var lip:Vector3=rim[i].lerp(torn[i],.22)
  var lean:=Vector3(.39*i,.16*i,-.3-.23*i)
  hull.part(lip,Vector3(2.75,.32,1.55),Hull.IRON,false,lean)
  hull.guard(lip,Vector3(2.75,.32,1.55),lean)
  hull.part(torn[i],Vector3(.29,.28,1.46),Hull.RED,true,lean)
 if hull.stage==2:
  for i in 3:
   var a:=Vector3(-17.05,2.8-i*.7,-49.4)
   var b:=a+Vector3(-1.2,.45-i*.43,-2.8-i*.44)
   hull.cable(a,b,.23,Hull.SOOT)
   hull.cable(b,b+Vector3(.7,-1.,-.7),.18,Hull.HONEY)

func bow(damaged:bool) -> void:
 var mouth:=Vector3(0,0,-26.72)
 # Leave an unobstructed bore all the way to the forward bulkhead.
 if not damaged:
  hull.part(mouth,Vector3(6.97,.39,6.97),Hull.IRON,false,AXLE,true)
  hull.part(mouth+Vector3.BACK*.24,Vector3(5.74,.18,5.74),Hull.PINE,false,AXLE,true)
  hull.part(mouth+Vector3.BACK*.37,Vector3(.13,5.26,.11),Hull.BONE)
 for i in 16:
  var angle:=TAU*i/16.
  var radial:=Vector3(cos(angle),sin(angle),0)
  var at:=mouth+radial*3.54
  var turn:=Vector3(0,0,angle)
  hull.part(at,Vector3(.69,1.39,2.52),Hull.HONEY if i%4 else Hull.BONE,false,turn)
  hull.guard(at,Vector3(.69,1.39,2.52),turn)
  hull.part(at+Vector3.BACK*1.32,Vector3(.23,1.2,.12),Hull.MINT if damaged else Hull.AMBER,true,turn)
 # Recessed bridge visor, ivory brow and swept navigation lights.
 hull.part(Vector3(0,7.15,-27.44),Vector3(10.64,2.47,.52),Hull.SOOT)
 hull.part(Vector3(0,8.52,-27.31),Vector3(10.93,.39,.84),Hull.BONE)
 hull.guard(Vector3(0,7.27,-27.32),Vector3(10.94,2.9,.78))
 hull.part(Vector3(0,4.83,-27.38),Vector3(8.46,1.75,.32),Hull.PINE)
 if hull.stage==2:hull.sign_at("Siskin",Vector3(0,4.87,-27.17),0,6.8,Hull.BONE)
 for side:int in [-1,1]:
  if hull.stage==2:hull.sign_at("Siskin",Vector3(17.06*side,1.43,-44.),side*PI*.5,7.2,Hull.PINE)
  for i in 2:
   var glass:=Vector3(side*(1.3+i*2.57),7.17,-27.14)
   hull.part(glass,Vector3(2.42,1.98,.17),Hull.PINE if not damaged else Hull.IRON)
   hull.part(glass+Vector3(0,.78,.1),Vector3(2.17,.12,.08),Hull.RED if damaged else Hull.MINT,true)
  var angle:=Vector3(0,side*.55,0)
  var cheek:=Vector3(side*11.9,4.9,-34.62)
  hull.part(cheek,Vector3(7.39,1.33,.67),Hull.PINE,false,angle)
  hull.guard(cheek,Vector3(7.39,1.33,.67),angle)
  for j in 3:
   var light:=cheek+Basis.from_euler(angle)*Vector3(side*(j*1.19+.4),0,.41)
   hull.part(light,Vector3(.96,.42,.21),Hull.RED if side<0 else Hull.MINT,true,angle)
  if damaged and side<0:
   for j in 4:
    var shard:=cheek+Vector3(1.84-j*1.07,-3.6+.32*j,.93-j*.57)
    var twist:=Vector3(.54,-.49,-.56+j*.26)
    hull.part(shard,Vector3(1.1,4.3,.68),Hull.SOOT,false,twist)
    hull.guard(shard,Vector3(1.1,4.3,.68),twist)
    hull.part(shard+Vector3(0,.18,.54),Vector3(.16,2.67,.24),Hull.RED,true,twist)

func gallery() -> void:
 # Cross-loaded cargo under an open gantry. The free space above each
 # sling is visible from either broadside and through both end frames.
 hull.wall(Vector3(0,11.96,-47.9),Vector3(13.44,.69,22.1),Hull.IRON)
 for side:int in [-1,1]:
  var beam:=Vector3(6.23*side,18.23,-47.9)
  hull.wall(beam,Vector3(.73,.78,22.7),Hull.PINE)
  hull.part(beam+Vector3.UP*.42,Vector3(.67,.14,20.5),Hull.HONEY)
  for end:int in [-1,1]:
   var strut:=Vector3(6.23*side,15.3,-47.9+end*10.38)
   hull.wall(strut,Vector3(.78,6.1,.78),Hull.BONE)
   hull.part(strut+Vector3.UP*3.47,Vector3(.62,.34,.62),Hull.AMBER,true)
  hull.wall(Vector3(0,18.23,-47.9+side*10.38),Vector3(12.,.67,.77),Hull.PINE)
  # The ventral twin runners also carry the coolant returns.
  var keel:=Vector3(4.3*side,-5.31,-48.)
  hull.wall(keel,Vector3(1.9,1.75,25.8),Hull.PINE)
  hull.part(keel+Vector3.DOWN*.9,Vector3(1.36,.22,21.5),Hull.HONEY)
  for end:int in [-1,1]:
   hull.part(keel+Vector3(0,-.89,end*11.69),Vector3(1.44,.22,1.11),Hull.BONE)
 for i in 4:
  var p:=Vector3(0,14.31,-40.7-4.81*i)
  hull.wall(p,Vector3(10.96,3.97,4.28),Hull.HONEY if i in [0,3] else Hull.PINE)
  for side:int in [-1,1]:
   hull.part(p+Vector3(3.87*side,0,0),Vector3(.35,4.12,4.41),Hull.IRON)
   if hull.stage!=2:continue
   var door:=p+Vector3(5.52*side,0,0)
   hull.part(door,Vector3(.18,3.68,3.97),Hull.IRON)
   for j in 5:
    hull.part(door+Vector3(.1*side,0,(j-2)*.72),Vector3(.18,3.24,.56),Hull.BONE if j==0 else Hull.PINE)
   hull.part(door+Vector3(.23*side,-1.29,0),Vector3(.1,.24,3.21),Hull.HONEY)

func engine(side:int,damaged:bool) -> void:
 var at:=nozzle(side)
 var drum:=at+Vector3.BACK*2.87
 hull.part(drum,Vector3(8.2,5.96,8.2),Hull.PINE,false,AXLE,true)
 if hull.solid:
  var shape:=CollisionShape3D.new()
  var body:=CylinderShape3D.new();body.radius=4.19;body.height=6.2
  shape.shape=body;shape.position=drum;shape.rotation=AXLE;hull.solid.add_child(shape)
 for i in 4:
  hull.part(at+Vector3.BACK*(.37+i*1.14),Vector3(8.53,.51,8.53),Hull.HONEY if i==2 else Hull.IRON,false,AXLE,true)
 hull.part(at+Vector3.FORWARD*.23,Vector3(7.22,.32,7.22),Hull.SOOT,false,AXLE,true)
 hull.part(at+Vector3.FORWARD*.42,Vector3(5.74,.2,5.74),Hull.IRON if damaged else Hull.MINT,not damaged,AXLE,true)
 hull.part(at+Vector3.FORWARD*.58,Vector3(4.91,.2,4.91),Hull.SOOT,false,AXLE,true)
 if hull.stage==2:
  for i in 10:
   var angle:=i*TAU/10.
   var lug:=at+Vector3(3.87*cos(angle),3.87*sin(angle),.26)
   hull.part(lug,Vector3(.68,.69,1.43),Hull.BONE,false,Vector3(0,0,angle))

func radiator(side:int,damaged:bool) -> void:
 var anchor:=Vector3(side*17.,5.6,-51.)
 hull.wall(anchor,Vector3(1.14,2.31,19.7),Hull.PINE)
 hull.part(anchor+Vector3(side*.61,0,0),Vector3(.24,.26,18.4),Hull.HONEY)
 for i in 7:
  if damaged and side<0 and i in [4,5]:continue
  var axis:=Vector3(-.41,0,-side*.34)
  var fin:=anchor+Vector3(side*1.51,3.79,6.7-2.55*i)
  var dims:=Vector3(.56,10.5,2.04)
  hull.part(fin,dims,Hull.PINE,false,axis)
  hull.guard(fin,dims,axis)
  var top:=fin+Basis.from_euler(axis).y*4.86
  hull.part(top,Vector3(.67,.89,2.12),Hull.HONEY,false,axis)
  if hull.stage==2:
   for j in 5:
    var stripe:=fin+Basis.from_euler(axis).y*(j*1.43-2.55)
    hull.part(stripe,Vector3(.65,.16,2.07),Hull.IRON,false,axis)
