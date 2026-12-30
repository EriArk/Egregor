# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Moving parts are mounted after the room batch. One transform per pressure
## leaf, one per safety rail. Only the two local lifts own physical interlocks.
const STEEL:=Color("435966")
const ENAMEL:=Color("263a42")
var platform:AnimatableBody3D
var plate:Node3D
var suspension:Node3D
var viewer_peer:=""
var head:Node3D
var barrier:StaticBody3D
var landing:Node3D
var rail:Node3D
var cuff:Node3D
var doors:Array[Node3D]=[]
var radius:float
var upper:float
var lower:float
var outer:bool
var travel:float
var parked:=INF
var closed:=0.

# A hollow lip keeps the original outside dimensions and leaves a real
# aperture. It also lines the sliding seal seen from below the local ship.
static func collar(art,parent:Node3D,at:Vector3,inner:float,outer_radius:float,height:float,color:Color)->MeshInstance3D:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var previous:Array[Vector3]=[]
 for i in 49:
  var a:=TAU*float(i)/48.
  var d:=Vector3(cos(a),0,sin(a))
  var up:=Vector3.UP*height*.5
  var row:Array[Vector3]=[d*outer_radius+up,d*inner+up,d*inner-up,d*outer_radius-up]
  if i:
   for j in 4:
    var k:=(j+1)%4
    var normal:Vector3=(previous[k]-previous[j]).cross(row[j]-previous[j]).normalized()
    for v in [previous[j],row[j],previous[k],row[j],row[k],previous[k]]:
     st.set_normal(normal);st.add_vertex(v)
  previous=row
 var mesh:=MeshInstance3D.new()
 mesh.mesh=st.commit();mesh.material_override=art.material(color);mesh.position=at;parent.add_child(mesh)
 return mesh

func fit(art,car:AnimatableBody3D,top:float,bottom:float,width:float,accent:Color,exterior:bool)->void:
 platform=car;upper=top;lower=bottom;radius=width;outer=exterior
 travel=upper-lower
 head=Node3D.new();platform.get_parent().add_child(head)
 head.position=Vector3(car.position.x,top,car.position.z)
 for sign_side in [-1,1]:
  var leaf:=Node3D.new();head.add_child(leaf);doors.append(leaf)
  var points:Array[Vector3]=[]
  for i in 25:
   var angle:float=sign_side*(PI*.5-PI*i/24.)
   points.append(Vector3(sign_side*cos(angle),0,sin(angle))*(radius+.004))
  art.panel(leaf,points,STEEL)
  points.reverse()
  for i in points.size():points[i].y=-.067
  art.panel(leaf,points,ENAMEL)
  # Ribbed seam, locator lights and a recessed brass guide on either face.
  var axis:Vector3=Vector3.RIGHT*sign_side
  art.box(leaf,axis*.018+Vector3.DOWN*.032,Vector3(.036,.068,2.*radius),art.BRASS)
  for height in [.002,-.069]:
   for lane in [-1,1]:
    art.box(leaf,axis*.064+Vector3(0,height,lane*radius*.58),Vector3(.018,.009,.29),accent,false,true)
   for i in 3:
    art.box(leaf,axis*(.19+.079*i)+Vector3.UP*height,Vector3(.031,.012,.36-.048*i),art.TRIM)
  art.batch_static(leaf)
 landing=_railing(art,head,radius-.03,accent)
 # Keep the render parts together. A remote trip can then follow received
 # feet without moving a local collider or the observer standing on it.
 plate=Node3D.new();platform.add_child(plate)
 for part in platform.get_children():
  if part is MeshInstance3D:part.reparent(plate,false)
 rail=_railing(art,plate,radius-.105,accent)
 # A person may not walk into the aperture or stand on a moving door. The
 # landing rail remains in place whenever the car is away from this level.
 barrier=StaticBody3D.new();head.add_child(barrier);barrier.collision_mask=0
 var bound:=CylinderShape3D.new();bound.radius=radius-.024;bound.height=1.04
 var collision:=CollisionShape3D.new();collision.shape=bound;collision.position.y=.49;barrier.add_child(collision)
 if outer:
  cuff=Node3D.new();head.add_child(cuff)
  collar(art,cuff,Vector3.DOWN*.5,radius+.008,radius+.045,1.,ENAMEL)
  for band in [.06,.29,.67,.96]:
   collar(art,cuff,Vector3.DOWN*band,radius+.001,radius+.049,.037,art.BRASS)
  for i in 16:
   var a:=i*TAU/16.
   var light=art.box(cuff,Vector3(sin(a)*radius,-.49,cos(a)*radius),Vector3(.029,.27,.014),accent,false,true)
   light.rotation.y=a
  art.batch_static(cuff)
  # This pressure sleeve is shared by the inner room and outer hull. Neither
  # the floor nor the lamps vanish when the eye crosses the hull boundary.
  for branch in [platform,head]:
   for mesh:VisualInstance3D in branch.find_children("*","VisualInstance3D",true,false):
    mesh.layers=(1<<17)|(1<<18)
 update(0.)

func _railing(art,parent:Node3D,r:float,accent:Color)->Node3D:
 var guard:=Node3D.new();parent.add_child(guard)
 for half in [-1,1]:
  var arc:Array[Vector3]=[]
  for i in 17:
   var a:=lerpf(-1.43,1.43,i/16.)
   var at:=Vector3(sin(a),0,half*cos(a))*r
   arc.append(at+Vector3.UP*.78)
   if i in [0,6,10,16]:
    art.cylinder(guard,at+Vector3.UP*.378,.021,.75,STEEL)
    art.cylinder(guard,at+Vector3.UP*.064,.037,.128,ENAMEL)
    art.cylinder(guard,at+Vector3.UP*.719,.028,.05,accent)
  art.tube(guard,arc,.023,art.BRASS)
  art.beam(guard,arc[6]+Vector3.UP*.021,arc[10]+Vector3.UP*.021,.009,accent,true)
 art.batch_static(guard)
 return guard

func _height(node:Node3D,amount:float)->void:
 node.visible=amount>.01
 node.scale.y=maxf(.01,amount)

func update(guard:float)->void:
 var depth:=upper-platform.position.y
 parked=platform.position.y
 viewer_peer="";plate.position.y=0.
 # An outer shutter closes the same aperture the car seals when up.
 # A walker below uses the hull layer, a passenger above the cabin layer.
 barrier.collision_layer=platform.collision_layer if depth>.008 else 0
 _render(depth,guard)

func watch(peer:String,at:Vector3,observer:Vector3)->bool:
 if viewer_peer!="" and peer!=viewer_peer:return false
 if at.y<lower-.02 or at.y>upper+.15:return false
 if (at-platform.position).slide(Vector3.UP).length()>radius+.12:return false
 if (observer-platform.position).slide(Vector3.UP).length()<radius+.35:return false
 var height:=clampf(at.y-.019,lower,upper)
 viewer_peer=peer
 plate.position.y=height-platform.position.y
 var depth:=upper-height
 _render(depth,smoothstep(.0,.13,minf(depth,travel-depth)))
 return true

func unwatch(peer:String)->void:
 if peer==viewer_peer:update(0.)

func _render(depth:float,guard:float)->void:
 # Start sliding only after the rider's head clears the deck. On the return,
 # the very same curve ensures the aperture is open before the car arrives.
 closed=smoothstep(1.62,2.47,depth)
 for i in doors.size():
  doors[i].visible=closed>.001
  doors[i].position=Vector3((2*i-1)*(radius+.01)*(1.-closed),-.033,0)
 _height(rail,guard)
 _height(landing,smoothstep(.008,.50,depth))
 if outer:
  if suspension:suspension.scale.y=maxf(.005,depth)
  var sleeve:=smoothstep(.40,1.01,depth)*(1.-smoothstep(1.77,2.5,depth))
  cuff.position.y=.108+.155*sleeve
  _height(cuff,.144+1.17*sleeve)
