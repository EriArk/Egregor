# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lower pressure deck. Fixtures use metres relative to each deck.
const Art = preload("res://scripts/interior.gd")
const Surface=Art.Finish.Surface
const Cut=Art.Finish.Cut
const SEATS := 8
const SEAT_TOP := 0.39
const CUSHION_DEPTH := 0.55
const BOARDING_ORDER := [0,3,1,2,4,7,5,6]
const LARK_CREW := 2
const BAY_LABELS := {"buggy-bay":"Surface buggy", "fighter-bay":"Fighter cradle", "reserve-bay":"Spare fighter cradle"}
var art:ShipInterior
var seats:Array[Node3D]=[]
var occupied:Array[MeshInstance3D]=[]
var buggy_mount:Node3D
var rescue_seat:Node3D
var parked_buggy:Node3D
var fighter_mount:Node3D
var parked_fighter:Node3D
var freight_mount:Node3D
var cases:Node3D

func mount(room:Node3D, point:Vector3, yaw:float) -> Node3D:
 var base:=Node3D.new()
 room.add_child(base)
 base.position=point
 base.rotation.y=yaw
 return base

# Starboard shoulder on the living deck. Local -X opens onto the aisle.
var saloon:Node3D
var saloons:Array[Node3D]=[]

func manifest_point(at:Vector3) -> Vector3:
 var closest:=saloon
 for booth in saloons:
  if booth.visible and booth.global_position.distance_squared_to(at)<closest.global_position.distance_squared_to(at):closest=booth
 return closest.to_global(Vector3(-0.63,0.63,0))

func build_saloon(room:Node3D,builder:ShipInterior,twin:=true) -> void:
 art=builder
 saloon=mount(room,Vector3(4.08,0,-1.76),0.38)
 saloons.append(saloon)
 if twin:saloons.append(mount(room,Vector3(-4.08,0,-1.76),PI-.38))
 if twin:saloons[1].name="PortCabin"
 for booth in saloons:_compartment(booth,booth!=saloon)

func _compartment(booth:Node3D,port:bool) -> void:
 var velvet:=Color("256260") if port else Color("864747")
 var piping:=Color("87b5a4") if port else Color("b77b66")
 for row in 2:
  var bench:=mount(booth,Vector3(0,0,-1.02 if row==0 else 1.02),0 if row==0 else PI)
  art.finishes.apply(art.box(bench,Vector3(0,0.16,-0.03),Vector3(1.70,0.28,0.49),Art.WALNUT,true),Surface.WOOD,Cut.PLAIN)
  art.box(bench,Vector3(0,0.30,0),Vector3(1.83,0.05,0.57),Art.BRASS)
  art.finishes.apply(art.box(bench,Vector3(0,0.69,-0.29),Vector3(1.84,0.88,0.10),Art.WALNUT,true),Surface.WOOD,Cut.PLAIN)
  for place in 2:
   var x:float=(place-0.5)*0.85
   var seat:=mount(bench,Vector3(x,0,0),0)
   seats.append(seat)
   art.finishes.apply(art.box(seat,Vector3(0,SEAT_TOP-0.05,0),Vector3(0.84,0.10,CUSHION_DEPTH),velvet,true),Surface.FABRIC,Cut.RIBBED,Vector2i(0,2))
   var back:=mount(seat,Vector3(0,0.73,-0.23),0)
   back.rotation.x=-0.12
   art.finishes.apply(art.box(back,Vector3.ZERO,Vector3(0.84,0.66,0.13),velvet),Surface.FABRIC,Cut.RIBBED)
   # Vertical channels and a linen headrest, like an upholstered railway bench.
   art.bezel(back,Vector3(0,0,.066),Vector2(.78,.60),.057,.007,piping)
   art.finishes.apply(art.box(back,Vector3(0,0.23,0.075),Vector3(0.53,0.22,0.045),Art.PAPER),Surface.FABRIC,Cut.LINEN)
   # Offer the aisle-side place on each bench when it is free.
   if place==row:
    var approach_x:float=-1.24 if row==0 else 1.24
    var anchor:=art.rest_anchor(seat,"bench",Vector3(0,SEAT_TOP,0),Vector3(approach_x-x,0,0.27))
    anchor.set_meta("seat_edge",CUSHION_DEPTH*.5)
    anchor.set_meta("guest_index",seats.size()-1)
  for side in [-1,1]:
   art.finishes.apply(art.box(bench,Vector3(side*0.89,0.46,-0.04),Vector3(0.095,0.19,0.48),Art.WALNUT),Surface.WOOD,Cut.PLAIN,Vector2i(2,1))
   art.tube(bench,[Vector3(side*0.82,1.13,-0.30),Vector3(side*0.82,1.50,-0.32),
    Vector3(side*0.82,1.50,-0.07)],0.023,Art.BRASS)
  for z in [-0.32,-0.24,-0.16,-0.07]:
   art.beam(bench,Vector3(-0.82,1.50,z),Vector3(0.82,1.50,z),0.016,Art.BRASS)
 # A single pedestal keeps both footwells clear. The lamp sits at the window end.
 art.cylinder(booth,Vector3(0.21,0.045,0),0.21,0.08,Art.TRIM)
 art.cylinder(booth,Vector3(0.21,0.33,0),0.055,0.55,Art.BRASS)
 art.finishes.apply(art.box(booth,Vector3(0.08,0.62,0),Vector3(1.39,0.074,0.57),Art.WALNUT,true),Surface.WOOD,Cut.TABLE,Vector2i(0,2))
 art.cylinder(booth,Vector3(0.59,0.68,0),0.105,0.035,Art.BRASS)
 art.cylinder(booth,Vector3(0.59,0.83,0),0.023,0.28,Art.BRASS)
 var shade:=art.cylinder(booth,Vector3(0.59,1.01,0),0.143,0.16,Art.LAMP,0.088)
 var diffuser:StandardMaterial3D=art.material(Art.LAMP,true).duplicate()
 diffuser.emission_energy_multiplier=.61
 shade.material_override=diffuser
 for i in 10:
  var spoke:=Vector3(cos(i*TAU/10.),0,sin(i*TAU/10.))
  art.beam(shade,spoke*.143-Vector3.UP*.08,spoke*.088+Vector3.UP*.08,.0024,Art.BRASS)
 art.cylinder(shade,Vector3.DOWN*.08,.146,.009,Art.BRASS)
 art.cylinder(shade,Vector3.UP*.08,.091,.009,Art.BRASS)
 art.cylinder(shade,Vector3.UP*.094,.023,.023,Art.BRASS,.014)
 art.fixture_light(booth,Vector3(0.59,0.95,0),Vector3(0,0.63,0),Art.LAMP,0.55,1.5,55)
 art.label(booth,"05   –   08" if port else "01   –   04",Vector3(-0.62,0.62,0),-PI/2,13,Art.PAPER)


func build(room:Node3D,builder:ShipInterior,targets:Dictionary) -> void:
 art=builder
 freight_mount=mount(room,Vector3(-4.1,0,0.53),PI/2)
 art.box(freight_mount,Vector3(0,0.07,0),Vector3(2.0,0.14,1.45),Art.TRIM,true)
 for x in [-0.86,0.86]:
  art.box(freight_mount,Vector3(x,0.15,0),Vector3(0.07,0.04,1.36),Art.BRASS)
 targets["freight-pallet"]=freight_mount.to_global(Vector3(0,0.65,0.78))
 for i in BAY_LABELS.size():
  var key:String=BAY_LABELS.keys()[i]
  var base:=mount(room,Vector3((i-1)*3.05,0,-2.95),0)
  art.box(base,Vector3(0,0.065,0),Vector3(2.68,0.13,3.15),Art.TRIM,true)
  for side in [-1,1]:
   art.box(base,Vector3(side*1.18,0.15,0),Vector3(0.055,0.035,2.91),Art.BRASS)
   art.box(base,Vector3(side*0.72,0.21,-0.12),Vector3(0.14,0.23,2.4),Art.NIGHT)
  art.box(base,Vector3(0,0.44,1.57),Vector3(1.65,0.56,0.14),Art.NIGHT,true)
  art.label(base,BAY_LABELS[key].to_upper(),Vector3(0,0.50,1.65),0,23,Art.PAPER)
  targets[key]=base.to_global(Vector3(0,0.50,1.70))
  var rear:=Vector3(0,1.11,-1.66)
  art.box(base,rear,Vector3(2.68,2.19,0.12),Art.NIGHT,true)
  for slat in 7:
   art.box(base,Vector3(0,0.33+slat*0.24,-1.58),Vector3(2.38,0.18,0.05),Art.TRIM)
  for side in [-1,1]:
   art.box(base,Vector3(side*1.27,1.09,-1.51),Vector3(0.045,1.86,0.05),Art.SEA_GLASS,false,true)
  if i==0:buggy_mount=base
  if i==1:fighter_mount=base
  for side in [-1,1]:
   art.beam(base,Vector3(side*1.07,.24,-1.44),Vector3(side*1.07,.24,1.24),.037,Art.COPPER)
   for j in 4:
    art.box(base,Vector3(side*1.07,.286,j*.64-.98),Vector3(.06,.023,.25),Art.LAMP,false,true)
   art.tube(base,[Vector3(side*1.12,2.,-1.52),Vector3(side*1.01,1.30,-1.40),Vector3(side*.77,.69,-1.23)],.038,Art.BRASS)
 # Guidelights also delineate the centre cross-aisle in third person.
 for side in [-1,1]:
  for section in 4:
   art.box(room,Vector3((section-1.5)*1.34,0.012,side*0.45-0.36),Vector3(0.94,0.018,0.035),Art.SEA_GLASS,false,true)

func side_rail(base:Node3D,side:int,height:float) -> Node3D:
 var hinge:=mount(base,Vector3(side*.56,height,-.80),0)
 art.tube(hinge,[Vector3.ZERO,Vector3(0,.73,.30),Vector3(0,.73,.98),Vector3(0,0,1.41)],.045,Art.BRASS)
 return hinge

func buggy(base:Node3D,solid:=false,wheels:Array=[]) -> void:
 art.box(base,Vector3(0,0.75,0),Vector3(1.20,0.46,1.99),Art.ENAMEL,solid)
 art.box(base,Vector3(0,.64,-1.035),Vector3(1.37,.12,.13),Art.TRIM)
 for j in 5:
  art.box(base,Vector3((j-2)*.12,.83,-1.01),Vector3(.072,.14,.04),Art.NIGHT)
 art.tube(base,[Vector3(-.57,.67,-1.10),Vector3(-.40,.50,-1.12),Vector3(.40,.50,-1.12),Vector3(.57,.67,-1.10)],.039,Art.BRASS)
 art.box(base,Vector3(0,0.99,0.70),Vector3(1.32,0.16,0.65),Art.COPPER)
 art.box(base,Vector3(0,1.12,-0.31),Vector3(0.76,0.47,0.16),Art.WEAVE)
 art.box(base,Vector3(0,0.99,-0.06),Vector3(0.68,0.09,0.42),Art.WEAVE)
 art.beam(base,Vector3(0,0.95,0.43),Vector3(0,1.24,0.30),0.045,Art.NIGHT)
 art.tube(base,[Vector3(-0.19,1.30,0.30),Vector3(-0.16,1.20,0.29),Vector3(0.16,1.20,0.29),Vector3(0.19,1.30,0.30)],0.026,Art.NIGHT)
 for side in [-1,1]:
  art.box(base,Vector3(side*0.65,0.56,0),Vector3(0.28,0.08,0.77),Art.TRIM)
  art.box(base,Vector3(side*0.48,0.89,-1.01),Vector3(0.19,0.075,0.04),Color("#ff7964"),false,true)
  art.tube(base,[Vector3(side*.63,.84,1.12),Vector3(side*.69,.57,1.07),Vector3(side*.69,.5,.24)],.039,Art.NIGHT)
  art.box(base,Vector3(side*.59,.69,.05),Vector3(.09,.051,.61),Art.SEA_GLASS,false,true)
  for axle in [-0.78,0.73]:
   var pivot:=mount(base,Vector3(side*.75,.57,axle),0)
   wheels.append(pivot)
   var wheel=art.cylinder(pivot,Vector3.ZERO,0.39,0.26,Art.NIGHT)
   wheel.rotation.z=PI/2
   var hub=art.cylinder(pivot,Vector3(side*.14,0,0),0.19,0.035,Art.BRASS)
   hub.rotation.z=PI/2
   for i in 12:
    var angle:=i*TAU/12.0
    var tread=art.box(pivot,Vector3(0,0.385*cos(angle),0.385*sin(angle)),Vector3(0.275,0.025,0.075),Art.TRIM)
    tread.rotation.x=angle
  if solid:side_rail(base,side,.85)
  art.box(base,Vector3(side*0.47,0.94,1.045),Vector3(0.25,0.09,0.035),Art.LAMP,false,true)

func aerofoil(base:Node3D,outline:Array[Vector3],thickness:float,color:Color) -> void:
 # A solid tapered panel. Reverse reflected outlines so both wings face out.
 if (outline[1]-outline[0]).cross(outline[2]-outline[0]).y>0:outline.reverse()
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var drop:=Vector3.DOWN*thickness
 for i in range(1,outline.size()-1):
  for p in [outline[0],outline[i],outline[i+1],outline[0]+drop,outline[i+1]+drop,outline[i]+drop]:
   surface.add_vertex(p)
 for i in outline.size():
  var a:=outline[i]
  var b:=outline[(i+1)%outline.size()]
  for p in [a,a+drop,b,b,a+drop,b+drop]:surface.add_vertex(p)
 surface.generate_normals()
 var panel:=MeshInstance3D.new();panel.mesh=surface.commit()
 panel.material_override=art.material(color);base.add_child(panel)

func fighter(base:Node3D,solid:=true) -> void:
 aerofoil(base,[Vector3(0,0.77,1.42),Vector3(0.36,0.85,0.29),Vector3(0.40,0.86,-0.93),
  Vector3(0,0.82,-1.25),Vector3(-0.40,0.86,-0.93),Vector3(-0.36,0.85,0.29)],0.21,Art.PAPER)
 for side in [-1,1]:
  aerofoil(base,[Vector3(side*0.24,0.75,0.56),Vector3(side*1.31,0.65,-0.46),
   Vector3(side*1.24,0.66,-0.84),Vector3(side*0.26,0.77,-0.56)],0.085,Art.ENAMEL)
  var engine=art.cylinder(base,Vector3(side*0.47,0.76,-0.74),0.19,0.96,Art.TRIM,0.14)
  engine.rotation.x=PI/2
  var exhaust=art.cylinder(base,Vector3(side*0.47,0.76,-1.20),0.178,0.10,Art.COPPER)
  exhaust.rotation.x=PI/2
  for k in 3:
   var band=art.cylinder(base,Vector3(side*.47,.76,-1.09+k*.13),.20,.034,Art.BRASS)
   band.rotation.x=PI/2
  art.beam(base,Vector3(side*.47,.76,-1.248),Vector3(side*.47,.76,-1.27),.121,Art.SEA_GLASS)
  art.tube(base,[Vector3(side*.27,.835,.51),Vector3(side*1.28,.726,-.47),Vector3(side*1.21,.727,-.80)],.025,Art.BRASS)
  art.box(base,Vector3(side*1.24,.76,-.58),Vector3(.048,.035,.25),Art.SEA_GLASS,false,true)
  art.beam(base,Vector3(side*.24,.932,.35),Vector3(side*.025,.835,1.30),.024,Art.COPPER)
  var fin=art.box(base,Vector3(side*0.42,1.04,-0.89),Vector3(0.065,0.51,0.42),Art.ENAMEL)
  fin.rotation=Vector3(-0.49,0,-side*0.38)
 var glass:=SphereMesh.new();glass.radial_segments=20;glass.rings=10
 var canopy:=MeshInstance3D.new();canopy.mesh=glass;base.add_child(canopy)
 canopy.position=Vector3(0,0.86,0.02);canopy.scale=Vector3(0.54,0.51,1.29)
 canopy.material_override=art.material(Color("315565"))
 art.tube(base,[Vector3(-0.25,0.88,-0.22),Vector3(-0.19,1.04,-0.22),
  Vector3(0,1.10,-0.22),Vector3(0.19,1.04,-0.22),Vector3(0.25,0.88,-0.22)],0.023,Art.COPPER)
 art.box(base,Vector3(0,.69,0),Vector3(.62,.27,1.48),Art.NIGHT,solid)
 if solid:
  for side in [-1,1]:art.box(base,Vector3(side*.31,.36,-.17),Vector3(.12,.45,1.13),Art.TRIM)

func build_moving() -> void:
 rescue_seat=mount(saloon,Vector3(0.42,0,1.68),0)
 art.box(rescue_seat,Vector3(0,SEAT_TOP-0.05,0),Vector3(0.68,0.10,CUSHION_DEPTH),Art.SEA_GLASS)
 art.box(rescue_seat,Vector3(0,0.68,-0.27),Vector3(0.68,0.56,0.09),Art.ENAMEL)
 for x in [-0.26,0.26]:art.beam(rescue_seat,Vector3(x,0.12,-0.25),Vector3(x,0.34,0.2),0.025,Art.BRASS)
 rescue_seat.hide()
 parked_fighter=mount(fighter_mount,Vector3.ZERO,0);fighter(parked_fighter);art.batch_static(parked_fighter)
 parked_buggy=mount(buggy_mount,Vector3.ZERO,0);buggy(parked_buggy,true);art.batch_static(parked_buggy)
 for seat in seats:
  occupied.append(art.box(seat,Vector3(0,1.08,-0.21),Vector3(0.18,0.025,0.018),Art.LAMP,false,true))
 cases=Node3D.new()
 freight_mount.add_child(cases)
 for i in 4:
  var crate:=mount(cases,Vector3((i%2-0.5)*0.86,0.49,(floori(i/2.0)-0.5)*0.61),0)
  art.box(crate,Vector3.ZERO,Vector3(0.78,0.64,0.55),Art.ENAMEL)
  for x in [-0.25,0.25]:art.box(crate,Vector3(x,0,0),Vector3(0.052,0.66,0.57),Art.BRASS)
 art.batch_static(cases)

func sync(people:int,loaded:bool) -> void:
 for i in occupied.size():occupied[i].visible=BOARDING_ORDER.find(i)<people
 cases.visible=loaded
