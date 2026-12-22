# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bison C6. The spine carries the bridge and lift between two removable
## panniers. Nose points along -Z, in the same pad frame as the starter.
const IVORY:=Color("efdfba")
const TEAL:=Color("226165")
const INK:=Color("162635")
const STEEL:=Color("536974")
const COPPER:=Color("bd612e")
const GOLD:=Color("f3ab43")
const AQUA:=Color("6af4ed")
const GLASS:=Color("103247")
const POD:=Vector3(3.68,.22,5.86)
const FOOT:=Vector3(4.34,-1.49,3.35)
var art
var root:Node3D
var lamps:Array[MeshInstance3D]=[]

func block(x:float,y:float,z:float,w:float,h:float,d:float,tone:Color,lit:=false) -> MeshInstance3D:
 return art.box(root,Vector3(x,y,z),Vector3(w,h,d),tone,false,lit)

# Successive rounded-rectangle sections give the bridge its sloped glazing,
# armoured brow and curved waist. Coordinates are (height, half width, half
# length, longitudinal centre). Keep crisp normals on the horizontal seams.
func shell(rings:Array,colors:Array,opening:=false) -> void:
 var prev:=PackedVector3Array()
 for i in rings.size():
  var row:Vector4=rings[i]
  var points:=PackedVector3Array()
  var r:=minf(.66,minf(row.y,row.z)*.64)
  for q in 4:
   var base:Vector2=Vector2(row.y-r,row.z-r)*[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)][q]
   for j in 6:
    var pt:Vector2=base+Vector2.from_angle(PI*.5*(q+j/5.))*r
    points.append(Vector3(pt.x,row.x,row.w+pt.y))
  if i>0:
   var mesh:=SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
   for j in points.size():
    var k:=(j+1)%points.size()
    if opening and i==1:
     _keel(mesh,[prev[j],prev[k],points[k]])
     _keel(mesh,[prev[j],points[k],points[j]])
    else:
     for point in [prev[j],prev[k],points[k],prev[j],points[k],points[j]]:mesh.add_vertex(point)
    if i==rings.size()-1:
     for point in [Vector3(0,row.x,row.w),points[j],points[k]]:mesh.add_vertex(point)
    if i==1 and opening:
     _keel(mesh,[Vector3(0,rings[0].x,rings[0].w),prev[k],prev[j]])
    elif i==1:
     for point in [Vector3(0,rings[0].x,rings[0].w),prev[k],prev[j]]:mesh.add_vertex(point)
   mesh.generate_normals();mesh.index()
   var panel:=MeshInstance3D.new();panel.mesh=mesh.commit()
   panel.material_override=art.material(colors[i-1]);root.add_child(panel)
  prev=points

# Clip the bottom cap and the bevel against the same lift opening. Retain
# the outer part of each face with its original winding and panel colour.
func _keel(mesh:SurfaceTool,face:PackedVector3Array)->void:
 var axis:=Vector3(.56,0,1.14)
 for i in 16:
  var normal:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
  var edge:=Plane(normal,normal.dot(axis)+.776)
  var keep:=Geometry3D.clip_polygon(face,-edge)
  for j in range(1,keep.size()-1):
   mesh.add_vertex(keep[0]);mesh.add_vertex(keep[j]);mesh.add_vertex(keep[j+1])
  face=Geometry3D.clip_polygon(face,edge)
  if face.size()<3:return

func drum(x:float,y:float,z:float,r:float,depth:float,tone:Color,lit:=false) -> void:
 var unit:MeshInstance3D=art.cylinder(root,Vector3(x,y,z),r,depth,tone)
 unit.rotation.x=PI/2
 if lit:unit.material_override=art.material(tone,true)

func build(parent:Node3D,builder,local_lift:=false) -> void:
 art=builder;root=parent
 shell([Vector4(-2.43,1.15,3.25,.12),Vector4(-1.42,1.94,5.55,.13),Vector4(-.68,2.49,6.27,-.06),
  Vector4(-.40,2.5,6.31,-.04),Vector4(.23,2.24,6.03,.08),Vector4(.74,1.79,5.33,.22)],
  [INK,TEAL,STEEL,IVORY,TEAL],local_lift)
 shell([Vector4(.03,2.28,2.41,-3.64),Vector4(.36,2.34,2.48,-3.68),Vector4(.52,2.26,2.38,-3.67),
  Vector4(1.41,1.81,1.82,-3.39),Vector4(1.56,1.95,1.98,-3.42),Vector4(1.87,1.53,1.56,-3.38)],
  [IVORY,INK,GLASS,INK,IVORY])
 for i in [-2,-1,0,1,2]:
  art.beam(root,Vector3(i*.78,.45,-6.10),Vector3(i*.6,1.47,-5.24),.052,STEEL)
 block(0,.08,-6.174,2.67,.11,.08,INK)
 for i in 8:block((i-3.5)*.315,.08,-6.223,.21,.044,.022,AQUA,true)
 block(0,.81,2.07,3.36,.56,5.78,INK)
 block(0,1.15,2.23,2.55,.29,5.31,TEAL)
 for i in 12:block(0,1.32,.12+i*.38,1.83,.13,.24,STEEL)
 block(0,1.86,-3.27,1.03,.049,2.68,GOLD)
 for side in [-1,1]:
  bank(side)
  art.beam(root,Vector3(side*1.82,.55,-5.93),Vector3(side*1.38,1.44,-5.19),.078,IVORY)
  for j in 4:
   art.beam(root,Vector3(side*(.18+j*.29),1.41,-5.248),Vector3(side*(.18+j*.29),1.35,-5.30),.031,AQUA,true)
  for z in [-4.13,-3.42,-2.71]:
   art.beam(root,Vector3(side*2.28,.54,z),Vector3(side*1.86,1.41,z),.06,STEEL)
  for z in [1.0,3.15]:
   block(side*1.94,1.32,z,.33,.28,1.81,COPPER)
   for j in 4:block(side*1.94,1.47,z-.51+j*.34,.24,.016,.18,STEEL)
 # Recessed stern service hatch and dorsal floodlamps.
 block(0,-.25,6.29,3.18,.96,.19,INK)
 for j in 10:block((j-4.5)*.282,-.25,6.405,.19,.66,.045,STEEL)
 for x in [-1.3,1.3]:block(x,.35,6.13,.64,.083,.095,COPPER,true)
 # Entry collar, underbody lights and service head.
 if local_lift:
  # The owner's boarding car and two leaves close this aperture. Keep the
  # solid, lower-cost collar on traffic, previews and distant ships.
  var lift=preload("lift_assembly.gd")
  lift.collar(art,root,Vector3(.56,-2.5,1.14),.775,.95,.22,STEEL)
  lift.collar(art,root,Vector3(.56,-2.62,1.14),.775,.82,.049,INK)
 else:
  art.cylinder(root,Vector3(.56,-2.5,1.14),.95,.22,STEEL)
  art.cylinder(root,Vector3(.56,-2.62,1.14),.82,.049,INK)
 for i in 14:
  var angle:=TAU*i/14.
  block(.56+.86*sin(angle),-2.632,1.14+.86*cos(angle),.06,.035,.06,AQUA,true)
 art.cylinder(root,Vector3(0,1.39,-.45),.62,.35,STEEL)
 art.cylinder(root,Vector3(0,1.64,-.45),.37,.23,GOLD)
 block(0,1.94,-.45,1.31,.4,.42,INK).rotation.y=.17
 for side in [-1,1]:
  block(side*1.56,1.26,3.45,.28,.48,2.19,IVORY)
  art.beam(root,Vector3(side*1.56,1.39,3.3),Vector3(side*1.56,2.35,3.49),.046,STEEL)
  block(side*1.56,2.35,3.49,.111,.11,.11,GOLD,true)
 art.batch_static(root)

func bank(side:int) -> void:
 var x:=side*POD.x
 block(x,-.49,.17,2.98,1.07,9.8,INK)
 for z in [-3.88,-1.41,1.06,3.53]:
  block(x,-.13,z,3.89,1.44,.26,STEEL)
  block(x,.68,z,3.82,.27,.31,IVORY)
  block(x+side*1.86,.05,z,.21,1.56,.32,INK)
 for i in 3:
  var z:=-2.645+i*2.47
  var c:=COPPER if i!=1 else GOLD
  block(x+side*.39,.02,z,3.10,1.94,2.21,c)
  block(x+side*1.937,.02,z,.068,1.55,1.86,INK)
  block(x+side*1.98,.02,z,.072,1.43,1.75,c)
  for j in 5:
   block(x+side*2.03,.04,z+(j-2)*.305,.05,1.16,.12,c.lightened(.12))
   block(x+side*.4,1.009,z+(j-2)*.305,2.46,.056,.12,c.lightened(.12))
  for f in [-1,1]:
   block(x+side*.38,1.045,z+f*.92,3.27,.13,.13,INK)
   block(x+side*2.037,0,z+f*.92,.13,2.03,.13,STEEL)
   for y in [-.85,.85]:block(x+side*2.11,y,z+f*.92,.078,.15,.22,IVORY)
  block(x+side*2.08,-.44,z,.10,.22,.65,INK)
  block(x+side*2.14,-.44,z,.04,.064,.45,AQUA,true)
 block(x,.0,-4.59,3.06,1.98,1.36,TEAL)
 block(x,.84,-4.69,2.98,.51,1.27,IVORY)
 block(x,-.14,-5.32,2.9,.94,.27,INK)
 for j in 9:block(x+side*(-1.14+.17*j),-.14,-5.49,.085,.62,.1,STEEL)
 for j in 2:
  drum(x+side*(.58+j*.54),-.10,-5.50,.249,.18,STEEL)
  drum(x+side*(.58+j*.54),-.10,-5.60,.196,.05,IVORY,true)
 block(x,-.87,-4.79,2.9,.37,1.33,STEEL)
 block(x,.99,-4.74,.53,.23,1.20,GOLD)
 block(x+side*1.53,.13,-4.57,.13,.89,1.24,IVORY)
 art.label(root,"C6",Vector3(x+side*1.619,.13,-4.57),side*PI/2,118,INK)
 # Gantry and pressure pipes run over the containers, tied into the engine nacelles.
 for offset in [-.15,.15]:
  art.beam(root,Vector3(x-side*1.17+offset,1.11,-4.47),Vector3(x-side*1.17+offset,1.11,4.11),.116,STEEL)
 for i in 7:
  block(x-side*1.17,1.13,-3.96+i*1.26,.73,.36,.134,GOLD)
 drum(x,POD.y,4.55,1.41,2.13,TEAL)
 for z in [3.67,4.,5.1,5.48]:drum(x,POD.y,z,1.445,.166,IVORY if z==4. else STEEL)
 drum(x,POD.y,5.65,1.194,.33,INK)
 drum(x,POD.y,5.77,.92,.19,AQUA,true)
 drum(x,POD.y,5.84,.77,.16,INK)
 drum(x,POD.y,5.925,.46,.05,AQUA,true)
 for j in 16:
  var t:=TAU*j/16
  var fin:=block(x+1.22*cos(t),POD.y+1.22*sin(t),5.59,.22,.27,.46,STEEL if j%4 else GOLD)
  fin.rotation.z=t
 for z in [-FOOT.z,FOOT.z]:
  var p:=Vector3(side*FOOT.x,FOOT.y,z)
  art.cylinder(root,p+Vector3.UP*.32,.75,.57,STEEL,.87)
  art.cylinder(root,p,.64,.13,INK)
  var rim:MeshInstance3D=art.cylinder(root,p+Vector3.DOWN*.078,.51,.063,AQUA)
  rim.material_override=art.material(AQUA,true)

# One cargo cell per bin. Bins are automatic density sorters and the lamps
# show which of the five minerals and the general salvage bin are loaded.
func hold(parent:Node3D,builder) -> void:
 root=parent;art=builder
 block(.10,1.05,0,1.26,2.05,2.53,INK)
 for y in [.13,1.82,2.13]:
  block(-.05,y,0,1.35,.10,2.66,TEAL)
  block(-.72,y,0,.03,.042,2.55,STEEL)
 for z in [-1.26,1.26]:
  block(-.62,1.13,z,.22,2.02,.14,IVORY)
  for y in [.33,.58,1.43,1.68]:
   block(-.74,y,z,.04,.12,.14,GOLD)
 for j in 3:
  var offset:=.16*j
  art.beam(root,Vector3(-.22+offset,2.16,1.26),Vector3(-.22+offset,2.16,-1.26),.04,STEEL)
 art.label(root,"BISON     /     ORE SORTER",Vector3(-.60,1.97,0),-PI/2,30,IVORY)
 block(-.64,1.81,0,.18,.07,2.26,AQUA,true)
 for i in 6:
  var y:=1.39-.73*floori(i/3.)
  var z:=(i%3-1)*.76
  var shade:Color=[COPPER,STEEL,Color("8e709e"),TEAL,Color("af8252"),GOLD][i]
  block(-.6,y,z,.31,.68,.706,shade)
  block(-.765,y+.05,z,.024,.41,.56,INK)
  var badge:String=["Cu","Ti","Si","Fe","Al","＋"][i]
  art.label(root,badge,Vector3(-.79,y+.07,z),-PI/2,48,IVORY)
  for end in [-1,1]:
   block(-.796,y-.22,z+.205*end,.105,.09,.06,STEEL)
  block(-.86,y-.22,z,.053,.062,.476,IVORY)
  block(-.79,y+.216,z,.03,.032,.35,STEEL)
 for j in 13:
  block(-.54,.24,(j-6)*.169,.13,.062,.083,STEEL)
 art.batch_static(root)
 var body:=StaticBody3D.new();body.collision_mask=0;root.add_child(body)
 var shape:=CollisionShape3D.new();var size:=BoxShape3D.new()
 size.size=Vector3(1.49,2.14,2.53);shape.shape=size;shape.position=Vector3(-.06,1.07,0)
 body.add_child(shape)
 for i in 6:
  lamps.append(block(-.811,1.606-.73*floori(i/3.),(i%3-1)*.76,.026,.032,.35,AQUA,true))
 art.fixture_light(root,Vector3(-1.24,2.18,0),Vector3(-.68,.83,0),Color("a0efff"),.68,2.7,61)

func sync(stock:Dictionary,minerals:Array) -> void:
 for i in lamps.size():
  lamps[i].visible=stock.get(minerals[i],0)>0 if i<minerals.size() else stock.keys().any(func(sku):return sku not in minerals and stock[sku]>0)
