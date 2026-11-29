# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Landing collar, interlocked vestibule, main hall and aft workroom.
const Art=preload("res://scripts/interior.gd")
const LOCKS=[9.35,13.0]
const HEIGHT:=3.85
const WALL=Color("ced1bd")
const FRAME=Color("364f55")
const FLOOR=Color("4c6263")
const GLOW=Color("f7ca8e")
static var PORTS:Dictionary={
 0:["LANTERN STATION","ARRIVALS","DISPATCH",Color("50918b")],
 2:["PRISM ANCHORAGE","CHART ROOM","SIGNAL OFFICE",Color("827b9f")],
 4:["CINDER ANCHORAGE","CREW HALL","SERVICE SHOP",Color("a76a4d")],
 6:["LANTERN BIOSTATION","LIVE COLLECTION","SAMPLE LAB",Color("468d80")],
 7:["WAYFARER HOUSE","WAYFINDERS’ HALL","CHART LOFT",Color("637d9d")],
 8:["CINDER EXCHANGE","FREIGHT RECEIVING","ASSAY ROOM",Color("b4764b")]}.merged(R.frontier.rooms)
const ROUTES={7:14,8:20}
const R=preload("res://scripts/egregore_regions.gd")
const STAFF={
 0:{"name":"Delegate Sola","model":"Kimono_Female","contact":R.ENVOY,"report":"Our envoy is running the Lantern passage.","color":Color("85b9a6")},
 7:{"name":"Scout Ivo","model":"Casual_Female","contact":R.PATHFINDER,"report":"Threadrunner is surveying the atoll.","color":Color("778fb6")},
 8:{"name":"Factor Orin","model":"OldClassy_Male","contact":R.HAULER,"report":"Hail Marigold for the convoy destination.","color":Color("b98966")}
}
const STAFF_POST:=Vector3(-1.86,0,15.72)
var survey_desk:=Vector3.INF
var resident:Node3D
var service_title:=""
const SERVICE_COUNTER:=Vector3(-1.48,1.14,11.72)
const DEPARTURES:=Vector3(1.48,1.18,11.18)
const ROUTE_DESK:=Vector3(0,1.15,24.65)
var art:ShipInterior
var port:int
var doors:Array=[]
var openings:Array[float]=[0,0]
var lamps:Array[SpotLight3D]=[]

func block(at:Vector3,size:Vector3,tint:Color,solid:=false,glow:=false,scan_through:=false) -> MeshInstance3D:
 var mesh:=art.box(self,at,size,tint,false,glow)
 if solid:
  var body:=StaticBody3D.new();body.collision_layer=8;body.collision_mask=0
  if scan_through:body.add_to_group(&"scanner_glass")
  var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box
  body.add_child(shape);body.position=at;add_child(body)
 return mesh

func light(at:Vector3,aim:Vector3,color:Color,energy:float,reach:float) -> void:
 var lamp:=art.fixture_light(self,at,aim,color,energy,reach,65);lamp.visible=false;lamps.append(lamp)

func bulkhead(z:float,width:float,opening:float,title:String) -> void:
 var wing:=(width-opening)*0.5
 for side in [-1,1]:
  block(Vector3(side*(opening+wing)*0.5,HEIGHT/2,z),Vector3(wing,HEIGHT,0.32),WALL,true)
  block(Vector3(side*(opening*0.5+0.10),1.33,z),Vector3(0.20,2.66,0.41),FRAME)
 block(Vector3(0,3.22,z),Vector3(opening,1.26,0.34),FRAME,true)
 for side in [-1,1]:
  art.label(self,title,Vector3(0,2.97,z+side*0.18),PI if side<0 else 0.0,28,Art.PAPER)

func build(flight,index:int) -> void:
 port=index;art=flight.art
 var accent:Color=PORTS[port][3]
 block(Vector3(0,-0.24,17.25),Vector3(8.4,0.48,18.6),FLOOR,true)
 block(Vector3(0,-0.13,8.22),Vector3(3.3,0.26,2.5),FLOOR,true)
 block(Vector3(0,HEIGHT+0.07,19.80),Vector3(8.48,0.33,13.68),accent,true)
 block(Vector3(0,HEIGHT+0.02,11.15),Vector3(3.76,0.29,4.03),FRAME,true)
 bulkhead(LOCKS[0],3.66,1.96,"AIRLOCK");bulkhead(LOCKS[1],8.36,1.96,PORTS[port][1])
 bulkhead(20.72,8.36,2.17,PORTS[port][2])
 block(Vector3(0,HEIGHT/2,26.42),Vector3(8.40,HEIGHT,0.24),WALL,true)
 for side in [-1,1]:
  block(Vector3(side*1.77,HEIGHT/2,11.16),Vector3(0.23,HEIGHT,3.67),WALL,true)
  block(Vector3(side*1.636,1.18,11.16),Vector3(0.040,0.18,3.64),accent)
  for z in [15.02,18.86,23.60]:
   var span:=3.84 if z<20 else 5.84
   var x:float=side*4.09
   block(Vector3(x,0.50,z),Vector3(0.28,1.0,span),WALL,true)
   block(Vector3(x,3.31,z),Vector3(0.28,1.08,span),WALL,true)
   for edge in [-1,1]:
    block(Vector3(x,1.88,z+edge*(span/2-0.34)),Vector3(0.29,1.80,0.70),WALL,true)
   var window:=block(Vector3(x,1.88,z),Vector3(0.13,1.80,span-1.30),Art.SEA_GLASS,true,false,true)
   var glass:=StandardMaterial3D.new();glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   glass.albedo_color=Color(0.27,0.53,0.58,0.18);glass.roughness=0.18
   window.mesh=window.mesh.duplicate();window.mesh.surface_set_material(0,glass);window.material_override=null
   for y in [1.0,2.77]:
    block(Vector3(x,y,z),Vector3(0.42,0.13,span),Art.BRASS)
  for z in [13.1,16.96,20.72,26.38]:
   block(Vector3(side*3.91,1.91,z),Vector3(0.26,3.82,0.19),FRAME)
  block(Vector3(side*3.72,3.58,19.8),Vector3(0.34,0.27,13.3),FRAME)
  block(Vector3(side*3.61,3.42,19.8),Vector3(0.08,0.04,13.1),GLOW,false,true)
  block(Vector3(side*1.32,0.013,10.35),Vector3(0.052,0.024,4.9),GLOW,false,true)
  for z in [14.2,18.5,23.7]:
   block(Vector3(side*4.23,2.0,z),Vector3(0.23,4.10,0.20),accent)
 for z in [11.1,15.5,19.4,23.9]:
  block(Vector3(0,3.72,z),Vector3(1.4,0.12,0.32),FRAME)
  block(Vector3(0,3.64,z),Vector3(1.15,0.045,0.21),GLOW,false,true)
 light(Vector3(0,3.6,15),Vector3(0,1.0,16),Color("ffe4bf"),2.3,6)
 light(Vector3(0,3.6,24),Vector3(0,0.9,23),Color("cce8e5"),2.3,6)
 # Blast collar at the dock mouth and chamfered shoulders over the pressure doors.
 for side in [-1,1]:
  var jamb:=block(Vector3(side*1.62,1.79,9.1),Vector3(0.38,3.6,0.32),FRAME)
  jamb.rotation.z=-side*0.065
  block(Vector3(side*1.62,1.52,8.92),Vector3(0.09,1.62,0.04),GLOW,false,true)
  var shoulder:=block(Vector3(side*3.90,3.81,19.72),Vector3(1.05,0.55,13.68),accent)
  shoulder.rotation.z=-side*0.48
  for z in [14.0,18.6,23.2]:
   var strap:=block(Vector3(side*3.85,3.95,z),Vector3(1.17,0.51,0.15),FRAME)
   strap.rotation.z=shoulder.rotation.z
  # Layered recessed heat exchangers run down either side of the aft module.
  block(Vector3(side*4.58,1.05,24.10),Vector3(1.09,1.48,3.94),FRAME)
  for fin in 10:
   block(Vector3(side*4.86,1.11,22.43+fin*0.365),Vector3(1.10,1.51,0.10),accent)
 block(Vector3(0,3.89,9.12),Vector3(3.61,0.26,0.49),FRAME)
 art.label(self,PORTS[port][0],Vector3(0,3.55,9.173),PI,36,FRAME)
 # Upper equipment fairings and a rear mast break up the pressure hull silhouette.
 for side in [-1,1]:
  art.beam(self,Vector3(side*2.60,4.1,14.0),Vector3(side*2.60,4.1,25),0.30,FRAME)
  for z in [15,20,24]:block(Vector3(side*2.6,4.17,z),Vector3(0.84,0.42,0.2),Art.BRASS)
 art.cylinder(self,Vector3(-2.65,4.56,25),0.42,1.08,FRAME,0.19)
 art.beam(self,Vector3(-2.65,5,25),Vector3(-2.65,7.2,25),0.075,Art.COPPER)
 art.cylinder(self,Vector3(-2.65,7.23,25),0.11,0.16,GLOW)
 block(Vector3(0,3.52,12.78),Vector3(6.0,0.66,0.28),accent)
 art.label(self,PORTS[port][0],Vector3(0,3.53,12.62),PI,62,Art.PAPER)
 flight.solid(position+Vector3(0,1.9,19.8),Vector3(8.42,4.4,13.8))
 flight.solid(position+Vector3(0,1.9,11.15),Vector3(3.68,4.0,3.7))
 block(DEPARTURES,Vector3(0.22,0.66,1.24),FRAME)
 block(DEPARTURES+Vector3.LEFT*0.12,Vector3(0.04,0.53,1.07),Color("234744"))
 art.label(self,"DEPARTURES",DEPARTURES+Vector3(-0.15,0.06,0),-PI/2,26,Art.PAPER)
 var service:Dictionary=flight.avionics.world.port_service(R.BERTH_CONTACT[port])
 if not service.is_empty():
  service_title=service.title
  block(SERVICE_COUNTER,Vector3(0.22,0.64,1.35),FRAME)
  block(SERVICE_COUNTER+Vector3.RIGHT*0.12,Vector3(0.04,0.52,1.22),Color("204441"))
  art.label(self,"OPERATIONS",SERVICE_COUNTER+Vector3.RIGHT*0.15,PI/2,28,Art.PAPER)
 match port:
  6:pass # Biostation mounts its own live collection and sample lab.
  7:wayfinder_hall(flight)
  8:freight_exchange(flight)
  _:
   if R.frontier.rooms.has(port):survey_lab()
   else:fit_port(accent)

 if R.BERTH_CONTACT[port] in R.GATE_CONTACT:fit_fuel_platform()
 for brief:Array in flight.avionics.world.survey.BRIEFS.values():
  if brief[0]==R.BERTH_CONTACT[port]:
   if R.frontier.rooms.has(port):survey_desk=ROUTE_DESK
   else:fit_survey_counter()
   break

# Service wing outside the starboard hall windows. Leave the pad and doors clear.
func fit_fuel_platform() -> void:
 block(Vector3(6.45,-0.25,17.2),Vector3(4.8,0.5,6.0),FRAME,true)
 for z in [15.8,18.6]:
  var base:=Vector3(6.9,0,z)
  art.cylinder(self,base+Vector3.UP*1.5,1.12,3.0,Art.BRASS)
  art.cylinder(self,base+Vector3.UP*3.28,1.12,0.56,FRAME,0.48)
  for y in [0.48,2.65]:
   art.cylinder(self,base+Vector3.UP*y,1.16,0.14,Art.SEA_GLASS)
  art.beam(self,base+Vector3.UP*3.65,Vector3(4.44,3.65,z),0.12,Art.BRASS)
 block(Vector3(6.45,0.5,14.25),Vector3(3.9,0.63,0.16),FRAME)
 art.label(self,"FUEL  /  TRANSFER",Vector3(6.45,0.52,14.15),PI,32,Art.PAPER)

func fit_survey_counter() -> void:
 survey_desk=Vector3(3.44,1.16,14.86)
 block(survey_desk,Vector3(0.55,0.86,1.45),FRAME,true)
 block(survey_desk+Vector3(-0.295,0.06,0),Vector3(0.044,0.54,1.13),Color("183842"))
 for row in 3:
  block(survey_desk+Vector3(-0.325,-0.07+0.13*row,0),Vector3(0.023,0.034,0.76-0.15*row),Art.SEA_GLASS,false,true)
 art.label(self,"SURVEYS",survey_desk+Vector3(-0.32,0.63,0),-PI/2,28,Art.PAPER)

func survey_lab() -> void:
 fit_port(Color("558b9c"))
 # Relief slices and the three receiver heads identify the hydrography desk.
 for i in 5:
  var y:=1.25+i*0.09
  art.scope_arc(self,Vector3(-0.8,y,24.75),0.74-i*0.105,0,TAU,Art.SEA_GLASS,0.025)
 for i in 3:
  var x:=0.45+0.4*i
  art.beam(self,Vector3(x,1.18,24.8),Vector3(x,1.68,24.8),0.05,Art.BRASS)
  art.cylinder(self,Vector3(x,1.70,24.8),0.15,0.08,Art.SEA_GLASS)
 art.label(self,"SURVEY CONTRACTS",Vector3(0,0.78,24.22),PI,28,Art.PAPER)

func fit_port(accent:Color) -> void:
 # An arrivals bench, plotting table or repair bench gives each port a different workspace.
 for side in [-1,1]:
  block(Vector3(side*3.19,0.42,18.2),Vector3(0.86,0.80,2.8),accent,true)
  block(Vector3(side*3.60,0.9,18.2),Vector3(0.16,1.0,2.8),Art.WALNUT)
 block(Vector3(0,0.55,24.9),Vector3(3.8,1.1,1.12),FRAME,true)
 block(Vector3(0,1.14,24.9),Vector3(4.0,0.10,1.30),Art.WOOD)
 if port==2:
  for i in 3:
   art.scope_arc(self,Vector3(0,1.28+i*0.09,24.9),0.25+i*0.22,0,TAU,Art.SEA_GLASS,0.018)
 elif port==4:
  art.beam(self,Vector3(-0.87,1.45,24.9),Vector3(0.87,1.45,24.9),0.27,Art.COPPER)
  for x in [-0.64,0.64]:block(Vector3(x,1.28,24.9),Vector3(0.18,0.24,0.65),accent)
 else:
  for i in 4:block(Vector3(-1.1+i*0.72,1.43,24.94),Vector3(0.52,0.48,0.50),Art.WALNUT)
 art.label(self,PORTS[port][2],Vector3(0,2.42,26.27),PI,51,FRAME)

func wayfinder_hall(flight) -> void:
 preload("res://scripts/scan_target.gd").attach(self,"orrery",ROUTE_DESK+Vector3(0,0.38,0.2))
 # The sextant above the loft can be recognised from the pad.
 var gimbal:=Node3D.new();add_child(gimbal);gimbal.position=Vector3(0,7.1,21.5)
 gimbal.rotation.z=0.48
 for angle in [0,PI/2]:
  var yoke:=Node3D.new();gimbal.add_child(yoke);yoke.rotation.x=PI/2;yoke.rotation.y=angle
  art.scope_arc(yoke,Vector3.ZERO,3.2,0,TAU,Art.BRASS,0.12)
 art.beam(gimbal,Vector3(0,-1.2,-2.9),Vector3(0,1.2,2.9),0.58,FRAME)
 art.cylinder(self,Vector3(0,4.48,21.5),1.45,0.72,FRAME,0.9)
 flight.solid(position+gimbal.position,Vector3(6.6,6.6,6.6))
 for side in [-1,1]:
  var x:float=side*2.65
  block(Vector3(x,0.42,18.05),Vector3(1.55,0.84,1.55),FRAME,true)
  art.cylinder(self,Vector3(x,0.92,18.05),0.48,0.14,Art.BRASS)
  for foot in [-1,1]:
   art.beam(self,Vector3(x+foot*0.37,0.94,18.05),Vector3(x+foot*0.22,1.67,18.08),0.080,Art.BRASS)
  art.beam(self,Vector3(x-0.31,1.67,18.08),Vector3(x+0.31,1.67,18.08),0.13,Art.COPPER)
  art.beam(self,Vector3(x-0.68*side,1.21,17.24),Vector3(x-0.43*side,1.40,17.52),0.11,Art.BRASS)
  art.beam(self,Vector3(x-0.48*side,1.37,17.48),Vector3(x+0.50*side,2.06,18.68),0.24,FRAME)
  art.beam(self,Vector3(x,1.72,18.08),Vector3(x+0.55*side,2.10,18.74),0.29,Art.COPPER)
  art.beam(self,Vector3(x+0.53*side,2.08,18.72),Vector3(x+0.58*side,2.13,18.78),0.25,Art.SEA_GLASS,true)
 # A physical orrery sits on a brass rim above the plotting desk.
 block(Vector3(0,0.55,24.9),Vector3(3.6,1.1,1.36),FRAME,true)
 block(ROUTE_DESK+Vector3.BACK*0.25,Vector3(3.75,0.11,1.50),Art.WALNUT)
 for i in 3:
  var radius:=0.28+i*0.24
  art.scope_arc(self,Vector3(0,1.32+i*0.10,24.9),radius,0,TAU,Art.BRASS,0.018)
  art.cylinder(self,Vector3(cos(i*1.9)*radius,1.37+i*0.10,24.9+sin(i*1.9)*radius),0.07,0.13,Art.SEA_GLASS)
 # Plot real regional positions on the wall behind the desk, viewed towards +Z.
 var frame:=Vector3(0,2.16,26.18)
 block(frame,Vector3(4.8,1.76,0.14),Art.BRASS)
 block(frame+Vector3.FORWARD*0.08,Vector3(4.64,1.61,0.04),Color("16353e"))
 var stations:Dictionary={}
 for contact:int in flight.Regions.BERTH_CONTACT:
  var entry:Dictionary=flight.Regions.CONTACTS[contact]
  if entry.sector!=1:continue
  var p:Vector3=entry.p
  var mark:=frame+Vector3(1.68-p.x*0.000141,0.05+p.z*0.000073,-0.12)
  stations[contact]=mark
  block(mark,Vector3(0.09,0.09,0.04),Art.SEA_GLASS,false,true).rotation.z=PI/4 if entry.kind=="station" else 0.0
 art.beam(self,stations[16],stations[14],0.017,GLOW,true)
 art.label(self,"PRISM SHOAL",frame+Vector3(0,0.55,-0.12),PI,31,Art.PAPER)
 var distance:String=flight.Regions.range_text(flight.BERTHS[port].distance_to(flight.BERTHS[flight.Regions.CONTACTS[ROUTES[port]].site]))
 art.label(self,"GLASS ATOLL   /   "+distance,Vector3(0,0.72,24.20),PI,27,Art.PAPER)

func freight_exchange(flight) -> void:
 preload("res://scripts/scan_target.gd").attach(self,"core-scanner",ROUTE_DESK+Vector3(0,0.38,0.2))
 # The loading gantry straddles the aft hull. Its boom stays clear of arrivals.
 for side in [-1,1]:
  var x:float=side*5.65
  block(Vector3(x,2.8,21.3),Vector3(0.56,10.2,0.68),FRAME)
  art.beam(self,Vector3(x,-1,16.8),Vector3(x,6.6,21.3),0.28,Art.COPPER)
  flight.solid(position+Vector3(x,2.8,20.4),Vector3(0.8,10.2,3.2))
 block(Vector3(0,7.88,21.3),Vector3(12.1,0.71,0.76),Art.COPPER)
 flight.solid(position+Vector3(0,7.88,21.3),Vector3(12.1,0.71,0.76))
 for side in [-1,1]:
  var x:float=side*2.96
  for y in [0.16,1.44,2.73]:
   block(Vector3(x,y,17.4),Vector3(1.23,0.13,3.68),FRAME)
  # One simple solid for the full rack leaves the middle aisle open.
  for z in [15.63,19.17]:
   block(Vector3(x,1.4,z),Vector3(1.27,2.8,0.11),Art.BRASS)
  block(Vector3(x,0.21,17.4),Vector3(1.25,0.42,3.68),FRAME,true)
  for row in 2:
   for bay in 3:
    var at:=Vector3(x,0.74+row*1.28,16.3+bay*1.10)
    block(at,Vector3(1.05,0.96,0.94),Color("ac805e") if row==0 else Color("687d7c"),true)
    block(at+Vector3(-side*0.54,0,0),Vector3(0.035,0.26,0.51),Art.PAPER)
 block(Vector3(0,0.54,24.9),Vector3(3.5,1.08,1.38),FRAME,true)
 block(ROUTE_DESK+Vector3.BACK*0.25,Vector3(3.67,0.12,1.49),Art.BRASS)
 art.cylinder(self,Vector3(-0.65,1.29,24.9),0.48,0.15,FRAME)
 art.cylinder(self,Vector3(-0.65,1.49,24.9),0.24,0.35,Art.COPPER,0.13)
 for x in [0.03,0.99]:block(Vector3(x,1.66,24.91),Vector3(0.11,0.90,0.58),FRAME)
 block(Vector3(0.51,2.09,24.91),Vector3(1.1,0.12,0.58),FRAME)
 block(Vector3(0.51,2.01,24.90),Vector3(0.81,0.04,0.35),Art.SEA_GLASS,false,true)
 # Core library. The cut ends reveal metal bands in samples under the strip lamps.
 for row in 2:
  var y:=1.66+row*0.57
  block(Vector3(-1.72,y-0.13,25.95),Vector3(2.10,0.09,0.65),FRAME)
  for i in 5:
   var core:=Vector3(-2.46+i*0.36,y,25.91)
   art.beam(self,core+Vector3.BACK*0.24,core+Vector3.FORWARD*0.29,0.13,Art.COPPER if row==0 else FRAME)
   art.beam(self,core+Vector3.FORWARD*0.25,core+Vector3.FORWARD*0.28,0.137,Art.BRASS)
 block(Vector3(1.55,2.08,26.12),Vector3(1.72,1.06,0.16),FRAME)
 art.label(self,"CORE SAMPLES",Vector3(1.55,2.37,26.02),PI,27,Art.PAPER)
 for row in 2:
  art.label(self,["FE  /  MAGNETITE","AL  /  BAUXITE"][row],Vector3(1.55,2.09-row*0.25,26.02),PI,21,Art.SEA_GLASS)
 art.label(self,"KILN CALDERA  /  ORE RECEIVING",Vector3(0,2.99,26.25),PI,42,FRAME)
 art.label(self,"CORE SCANNER",Vector3(0.68,0.71,24.20),PI,26,Art.PAPER)

# Only the station the captain is visiting instantiates scheduled travellers.
var crew_groups:Dictionary={}
var crew_second:=-1

func clear_teams() -> void:
 for group:Node3D in crew_groups.values():
  group.hide();group.queue_free()
 crew_groups.clear();crew_second=-1

func sync_teams(world,force:=false) -> void:
 if not force and crew_second==world.now:return
 crew_second=world.now
 var site:int=R.BERTH_CONTACT[port]
 var waiting:Dictionary=world.Service.offer(world,site)
 set_team("waiting",waiting if waiting.get("shift",false) else {})
 var assigned:Dictionary=world.duty.get(str(site),{})
 if assigned.is_empty():
  set_team("working",{})
 else:
  var run:Dictionary=world.Service.departure(assigned.origin,assigned.slot*world.Service.SHIFT)
  run.title=world.port_service(site).title+" crew"
  set_team("working",run)
  for actor in crew_groups["working"].get_children():
   if (world.now+5*actor.get_index())%17==0:
    var anim:AnimationPlayer=actor.get_meta("animator")
    if anim.has_animation("PickUp"):
     anim.play("PickUp",0.18);anim.queue("Idle")

func set_team(role:String,run:Dictionary) -> void:
 var group:Node3D=crew_groups.get(role)
 if group!=null:
  if group.get_meta("run")==run.get("id",""):return
  group.hide();group.queue_free();crew_groups.erase(role)
 if run.is_empty():return
 group=Node3D.new();add_child(group);crew_groups[role]=group;group.set_meta("run",run.id)
 for i in int(run.seats):
  var person:=preload("res://scripts/passenger_service.gd").member(run.id,run.title,i)
  var actor:=Node3D.new();group.add_child(actor);actor.set_meta("traveller",person.id)
  if role=="waiting":
   actor.position=Vector3(-0.9+(i%2)*1.12,0,14.45+floori(i/2.0)*1.10)
   actor.rotation.y=-0.6 if i%2 else 0.55
  else:
   actor.position=Vector3(-1.40+(i%3)*1.24,0,23.15-floori(i/3.0)*1.05)
   actor.rotation.y=0.18 if i%2 else -0.25
  var cast=preload("res://scripts/port_resident.gd")
  cast.dress(actor,person.model,person.uniform,cast.PASSENGER_HEIGHT)
  if role=="working":actor.set_meta("animator",actor.find_child("AnimationPlayer",true,false))

func crew_on_duty(on:bool) -> void:
 if not STAFF.has(port):return
 if resident==null:
  if not on:return
  resident=Node3D.new();resident.position=STAFF_POST;resident.rotation.y=PI-0.32;add_child(resident)
  preload("res://scripts/port_resident.gd").dress(resident,STAFF[port].model,STAFF[port].color)
 resident.visible=on
 resident.process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# Walk along the clear centre aisle between arrivals and the actual work counter.
# The timetable is derived from regional time and survives leaving the building.
func staff_round(clock:float) -> void:
 if not is_instance_valid(resident) or not resident.visible:return
 var cycle:=fposmod(clock,180.0)
 var work:=Vector3(0.3,0,23.25)
 var aisle:=Vector3(0.3,0,16.4)
 var foot:Vector3
 if cycle<60 or cycle>=156:foot=STAFF_POST
 elif cycle<63:foot=STAFF_POST.lerp(aisle,(cycle-60)/3)
 elif cycle<70:foot=aisle.lerp(work,(cycle-63)/7)
 elif cycle<146:foot=work
 elif cycle<153:foot=work.lerp(aisle,(cycle-146)/7)
 else:foot=aisle.lerp(STAFF_POST,(cycle-153)/3)
 var delta:=foot-resident.position
 if delta.length_squared()>0.000001:resident.rotation.y=atan2(delta.x,delta.z)
 resident.position=foot
 if foot==work:resident.rotation.y=0
 elif foot==STAFF_POST:resident.rotation.y=PI-0.32

func mount_doors() -> void:
 for z in LOCKS:
  var leaves:Array[AnimatableBody3D]=[]
  for side in [-1,1]:
   var leaf:=AnimatableBody3D.new();leaf.sync_to_physics=false;leaf.collision_layer=8;leaf.collision_mask=0
   leaf.position=Vector3(side*0.49,1.30,z);add_child(leaf)
   var shape:=CollisionShape3D.new();var panel:=BoxShape3D.new();panel.size=Vector3(0.98,2.6,0.14)
   shape.shape=panel;leaf.add_child(shape)
   art.box(leaf,Vector3.ZERO,panel.size,Art.ENAMEL)
   for face in [-1,1]:
    art.box(leaf,Vector3(-side*0.38,0,face*0.076),Vector3(0.035,2.14,0.013),Art.BRASS)
    art.box(leaf,Vector3(0,0.45,face*0.076),Vector3(0.59,0.09,0.016),Art.SEA_GLASS,false,true)
   art.batch_static(leaf);leaves.append(leaf)
  doors.append(leaves)

func cycle_lock(dt:float,walk_local:Vector3) -> void:
 var in_range:=absf(walk_local.x)<1.56 and absf(walk_local.y)<1.1
 for i in LOCKS.size():
  var near:=in_range and absf(walk_local.z-float(LOCKS[i]))<1.57
  var amount:=move_toward(openings[i],1.0 if near and openings[1-i]==0 else 0.0,dt*2.7)
  if amount==openings[i]:continue
  openings[i]=amount
  for j in 2:doors[i][j].position.x=(2*j-1)*(0.49+amount*1.06)
