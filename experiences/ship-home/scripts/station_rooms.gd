# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Landing collar, interlocked vestibule, main hall and aft workroom.
const Ports=preload("res://scripts/anchorages/port.gd")
const Cabins=preload("res://scripts/anchorages/rooms.gd")
const Hall=preload("res://scripts/lantern/hall.gd")
const People=preload("res://scripts/lantern/people.gd")
var people:People
const Observatory=preload("res://scripts/lantern/observatory.gd")
var observatory:Observatory
const DISPATCH:=Vector3(1.88,.75,20.20)
const Art=preload("res://scripts/interior.gd")
const Resident=preload("res://scripts/port_resident.gd")
const LOCKS=[9.35,13.0]
const HEIGHT:=3.85
const HATCH_HEIGHT:=1.92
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
 8:["CINDER EXCHANGE","FREIGHT RECEIVING","ASSAY ROOM",Color("b4764b")]}.merged(R.frontier.rooms).merged(R.nearshore.rooms)
const ROUTES={7:14,8:20}
const R=preload("res://scripts/egregore_regions.gd")
const STAFF={
 0:{"name":"Delegate Sola","model":"Kimono_Female","contact":R.ENVOY,"report":"Waiting for Vesper Envoy? Here’s the last word we had from the ship.","color":Color("85b9a6")},
 7:{"name":"Scout Ivo","model":"Casual_Female","contact":R.PATHFINDER,"report":"I like to keep tabs on Threadrunner. Want a look at the latest reading?","color":Color("778fb6")},
 8:{"name":"Factor Orin","model":"OldClassy_Male","contact":R.HAULER,"report":"Before you count on a delivery, check where Marigold Hauler is headed.","color":Color("b98966")}
}
const STAFF_POST:=Vector3(-1.86,0,15.72)
const LANTERN_POST:=Vector3(-1.60,0,15.72)
var survey_desk:=Vector3.INF
class Delegate extends Node3D:
 var attention:=preload("conversations/portrait.gd").Attention.new()
 var last_round:=-1.
 var delay:=0.

 func holding_chat(hold:bool)->void:
  if not hold:attention.release(self)

 func face_captain(point:Vector3)->void:
  attention.face(self,get_parent_node_3d().to_local(point))

 # Pause this person's walk only. Rejoin the regional clock at a shared
 # stop, never by jumping from the post across the aisle to the bench.
 func round_time(clock:float)->float:
  if clock<last_round:delay=0.
  if last_round>=0. and attention.busy():delay+=maxf(0.,clock-last_round)
  last_round=clock
  var local:=fposmod(clock-delay,180.)
  var now:=fposmod(clock,180.)
  var same_post:=(local<60. or local>=156.) and (now<60. or now>=156.)
  var same_bench:=local>=70. and local<146. and now>=70. and now<146.
  if same_post or same_bench:delay=0.
  return local

var resident:Delegate
var foundry:Node3D
const Workbench=preload("res://scripts/station_work.gd")
var workbench:Workbench
var service_title:=""
const SERVICE_COUNTER:=Vector3(-1.48,0.89,11.72)
const LOADING_BAY:=Vector3(3.46,0.92,22.38)
var crate_bodies:Array[MeshInstance3D]=[]
var crate_seals:Array[MeshInstance3D]=[]
const DEPARTURES:=Vector3(1.48,0.89,11.18)
const BENCH_FLOOR:=Vector3(0,0,24.40)
const BENCH_SCALE:=0.58
const ROUTE_DESK:=BENCH_FLOOR+Vector3(0,1.15,-0.25)*BENCH_SCALE
var art:ShipInterior
var concourse:Node3D
var port:int
var doors:Array=[]
var openings:Array[float]=[0,0]
var lamps:Array[SpotLight3D]=[]

func block(at:Vector3,size:Vector3,tint:Color,solid:=false,glow:=false,scan_through:=false) -> MeshInstance3D:
 return fixture_block(self,at,size,tint,solid,glow,scan_through)

func fixture_block(parent:Node3D,at:Vector3,size:Vector3,tint:Color,solid:=false,glow:=false,scan_through:=false) -> MeshInstance3D:
 var mesh:=art.box(parent,at,size,tint,false,glow)
 if solid:
  var body:=StaticBody3D.new();body.collision_layer=8;body.collision_mask=0
  if scan_through:body.add_to_group(&"scanner_glass")
  var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box
  body.add_child(shape);body.position=at;parent.add_child(body)
 return mesh

func light(at:Vector3,aim:Vector3,color:Color,energy:float,reach:float) -> void:
 var lamp:=art.fixture_light(self,at,aim,color,energy,reach,65);lamp.visible=false;lamps.append(lamp)

func bulkhead(z:float,width:float,opening:float,title:String) -> void:
 var wing:=(width-opening)*0.5
 for side in [-1,1]:
  block(Vector3(side*(opening+wing)*0.5,HEIGHT/2,z),Vector3(wing,HEIGHT,0.32),WALL,true)
  block(Vector3(side*(opening*0.5+0.10),HATCH_HEIGHT/2,z),Vector3(0.20,HATCH_HEIGHT,0.41),FRAME)
 block(Vector3(0,(HEIGHT+HATCH_HEIGHT)/2,z),Vector3(opening,HEIGHT-HATCH_HEIGHT,0.34),FRAME,true)
 for side in [-1,1]:
  art.label(self,title,Vector3(0,HATCH_HEIGHT+0.22,z+side*0.18),PI if side<0 else 0.0,28,Art.PAPER)

# Visible fittings share cabin materials, and are merged by batch_static.
# Keep the walking surface and the two moving airlock doors independent.
func deck_finish(accent:Color,ceiling:float) -> void:
 for side:float in [-1,1]:
  # Recessed lamp housings and the conduit returning to the airlock.
  var y0:=ceiling-.07
  block(Vector3(side*.858,y0,16.89),Vector3(.142,.084,7.19),Art.NIGHT)
  block(Vector3(side*.821,y0-.044,16.89),Vector3(.032,.018,7.09),Art.COPPER)
  for z0 in [14.02,16.96,19.98]:
   block(Vector3(side*1.781,y0-.036,z0),Vector3(1.82,.122,.16),FRAME)
   block(Vector3(side*1.82,y0-.096,z0),Vector3(1.53,.038,.079),accent)
   block(Vector3(side*3.478,y0-.197,z0),Vector3(.86,.242,.214),Art.NIGHT).rotation.z=-side*.56
   block(Vector3(side*3.478,y0-.292,z0),Vector3(.61,.051,.221),Art.COPPER).rotation.z=-side*.56
  for z0 in [15.5,19.4]:
   block(Vector3(side*1.93,y0-.023,z0),Vector3(1.28,.078,1.86),Art.NIGHT)
   block(Vector3(side*1.93,y0-.057,z0),Vector3(1.18,.034,1.73),FRAME)
   for fin in 7:
    block(Vector3(side*1.93,y0-.081,z0+(fin-3)*.205),Vector3(1.046,.031,.102),Art.NIGHT)
   block(Vector3(side*1.39,y0-.085,z0),Vector3(.024,.019,1.47),Art.SEA_GLASS,false,true)
  var rail:=side*1.09
  block(Vector3(rail,.006,19.71),Vector3(.115,.01,12.96),Art.NIGHT)
  block(Vector3(rail,.013,19.71),Vector3(.032,.006,12.96),accent.lightened(.28))
  for seam in 9:
   var z:=13.42+seam*1.51
   block(Vector3(side*.505,.004,z),Vector3(1.006,.007,.018),FRAME)
   block(Vector3(side*2.57,.004,z),Vector3(2.82,.007,.018),FRAME)
   block(Vector3(rail,.016,z),Vector3(.07,.008,.165),Art.SEA_GLASS,false,true)
  for passage in [[11.16,3.28,2.51,.98],[16.91,7.22,ceiling,2.79],[23.58,5.22,2.80,2.79]]:
   var z:float=passage[0];var span:float=passage[1]
   var y:float=passage[2]-.116;var x:float=side*passage[3]
   block(Vector3(x,y,z),Vector3(.39,.14,span),Art.NIGHT)
   block(Vector3(x+side*.105,y-.074,z),Vector3(.042,.016,span-.11),Art.SEA_GLASS,false,true)
   block(Vector3(x-side*.091,y-.063,z),Vector3(.117,.068,span),Art.COPPER)
   for offset:float in [-.42,0,.42]:
    block(Vector3(x,y-.07,z+span*offset),Vector3(.46,.112,.107),FRAME)
   for offset:float in [-.25,.25]:
    block(Vector3(x*.52,y+.042,z+span*offset),Vector3(absf(x)*.79,.065,.076),FRAME)
  # Chamfered access covers and ventilation cassettes are flush with the sill.
  # Place their face towards the room, including the reverse side of dispatch.
  for z in [13.24,20.49,20.95]:
   var normal:float=-1. if z<20.72 and z>14 else 1.
   var cx:=side*2.644
   block(Vector3(cx,1.17,z),Vector3(2.11,1.657,.092),Art.NIGHT)
   block(Vector3(cx,1.17,z+normal*.044),Vector3(2.014,1.575,.038),Art.PAPER)
   block(Vector3(cx,1.72,z+normal*.064),Vector3(2.01,.157,.018),accent)
   block(Vector3(cx,.727,z+normal*.064),Vector3(1.75,.499,.032),FRAME)
   for j in 5:
    block(Vector3(cx,.547+j*.088,z+normal*.078),Vector3(1.64,.024,.035),Art.NIGHT)
   for edge:float in [-1,1]:
    var x:=cx+edge*.92
    block(Vector3(x,1.237,z+normal*.056),Vector3(.061,.35,.05),Art.BRASS)
    var bevel:=block(Vector3(cx+edge*.935,1.883,z+normal*.066),Vector3(.26,.16,.047),Art.NIGHT)
    bevel.rotation.z=-edge*PI*.25
   block(Vector3(cx-side*.55,1.457,z+normal*.064),Vector3(.53,.119,.023),Art.NIGHT)
   block(Vector3(cx-side*.667,1.457,z+normal*.079),Vector3(.194,.039,.015),GLOW,false,true)
   block(Vector3(side*1.033,2.358,z),Vector3(.44,.133,.22),Art.NIGHT).rotation.z=side*.80
   block(Vector3(side*.552,2.49,z),Vector3(.81,.058,.14),Art.COPPER)
   var jamb:=Vector3(side*1.34,1.01,z)
   block(jamb,Vector3(.21,2.02,.12),Art.NIGHT)
   block(jamb,Vector3(.085,1.30,.134),accent)
   for i in 3:
    block(jamb+Vector3.UP*(.53-.144*i),Vector3(.096,.062,.15),Art.SEA_GLASS,false,true)
   block(Vector3(side*2.72,.16,z),Vector3(2.55,.27,.09),FRAME)
   block(Vector3(side*2.72,.296,z),Vector3(2.55,.032,.104),Art.BRASS)
   for i in 6:
    block(Vector3(side*(1.85+i*.154),2.19,z),Vector3(.085,.165,.073),accent).rotation.z=-side*.43
  # Groove the sill beneath the panoramic windows; keep the concourse entrance open.
  for z in [15.02,18.86,23.60]:
   if port==0 and side<0 and z==18.86:continue
   var span:=3.52 if z<21 else 5.33
   block(Vector3(side*3.79,.317,z),Vector3(.09,.42,span),FRAME)
   block(Vector3(side*3.705,.55,z),Vector3(.23,.081,span),Art.COPPER)
   for j in 4:
    block(Vector3(side*3.738,.312,z+span*(j-1.5)*.245),Vector3(.052,.286,span*.215),accent.darkened(.31))

func pressure_hull(flight,index:int) -> void:
 port=index;art=flight.art
 if port==0 or Ports.supports(port):return # Authored shells own their door frames.
 var accent:Color=PORTS[port][3]
 var deck:=block(Vector3(0,-0.24,17.25),Vector3(8.4,0.48,18.6),FLOOR,true)
 var plates:=ShaderMaterial.new()
 plates.shader=preload("res://shaders/port_deck.gdshader")
 plates.set_shader_parameter("stripe",accent)
 plates.set_shader_parameter("grain",preload("field_noise.gd").texture())
 deck.material_override=plates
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
   if port==0 and side==-1 and z==18.86:continue # Sealed connection to the west concourse.
   var span:=3.84 if z<20 else 5.84
   var x:float=side*4.09
   block(Vector3(x,0.34,z),Vector3(0.28,0.68,span),WALL,true)
   block(Vector3(x,3.31,z),Vector3(0.28,1.08,span),WALL,true)
   for edge in [-1,1]:
    block(Vector3(x,1.725,z+edge*(span/2-0.34)),Vector3(0.29,2.09,0.70),WALL,true)
   var window:=block(Vector3(x,1.725,z),Vector3(0.13,2.09,span-1.30),Art.SEA_GLASS,true,false,true)
   var glass:=StandardMaterial3D.new();glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   glass.albedo_color=Color(0.27,0.53,0.58,0.18);glass.roughness=0.18
   window.mesh=window.mesh.duplicate();window.mesh.surface_set_material(0,glass);window.material_override=null
   for y in [0.68,2.77]:
    block(Vector3(x,y,z),Vector3(0.42,0.13,span),Art.BRASS)
  for z in [13.1,16.96,20.72,26.38]:
   block(Vector3(side*3.91,1.91,z),Vector3(0.26,3.82,0.19),FRAME)
  block(Vector3(side*3.72,2.56,19.8),Vector3(0.34,0.27,13.3),FRAME)
  block(Vector3(side*3.61,2.40,19.8),Vector3(0.08,0.04,13.1),GLOW,false,true)
  block(Vector3(side*1.32,0.013,10.35),Vector3(0.052,0.024,4.9),GLOW,false,true)
  for z in [14.2,18.5,23.7]:
   block(Vector3(side*4.23,2.0,z),Vector3(0.23,4.10,0.20),accent)

func fit_deck(flight) -> void:
 if Ports.supports(port):
  Cabins.fit_deck(self,flight)
  return
 if port==0:
  flight.solid(position+Vector3(0,1.16,17.94),Vector3(8.42,3.04,17.46))
  Hall.build(self,flight)
  observatory=Observatory.new();add_child(observatory);observatory.setup(self,flight.lantern_apron)
  return
 var accent:Color=PORTS[port][3]
 # A service plenum above the occupied deck retains the outer pressure hull.
 # Freight racks need the full receiving-hall clearance.
 var hall_ceiling:=3.30 if port==8 else 2.64
 deck_finish(accent,hall_ceiling)
 block(Vector3(0,2.51,11.16),Vector3(3.47,0.12,3.68),WALL,true)
 block(Vector3(0,hall_ceiling,16.9),Vector3(8.00,0.12,7.64),WALL,true)
 block(Vector3(0,2.80,23.57),Vector3(8.00,0.12,5.66),WALL,true)
 for z in [11.1,15.5,19.4,23.9]:
  var y:=2.51 if z<13 else (hall_ceiling if z<21 else 2.80)
  block(Vector3(0,y-0.10,z),Vector3(1.4,0.12,0.32),FRAME)
  block(Vector3(0,y-0.18,z),Vector3(1.15,0.045,0.21),GLOW,false,true)
 light(Vector3(-.58,hall_ceiling-0.20,15),Vector3(.23,1.0,16),Color("ffdbac"),2.75,6)
 light(Vector3(.5,2.58,24),Vector3(-.27,0.9,23),Color("a8e8ed"),2.7,6)
 light(Vector3(2.19,2.54,19.36),Vector3(1.46,.85,19.62),Color("ffbe88"),1.74,3.68)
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
 block(Vector3(0,2.23,12.78),Vector3(3.48,0.48,0.28),accent)
 art.label(self,PORTS[port][0],Vector3(0,2.24,12.62),PI,38,Art.PAPER)
 flight.solid(position+Vector3(0,1.9,19.8),Vector3(8.42,4.4,13.8))
 flight.solid(position+Vector3(0,1.9,11.15),Vector3(3.68,4.0,3.7))

func fit_hall(flight) -> void:
 if Ports.supports(port):
  Cabins.fit_hall(self,flight)
  return
 if port==0:
  people=People.new()
  add_child(people)
  people.prepare()
  return
 var accent:Color=PORTS[port][3]
 block(DEPARTURES,Vector3(0.22,0.66,1.24),FRAME)
 block(DEPARTURES+Vector3.LEFT*0.12,Vector3(0.04,0.53,1.07),Color("234744"))
 art.label(self,"DEPARTURES",DEPARTURES+Vector3(-0.15,0.06,0),-PI/2,26,Art.PAPER)
 # A two-tier warehouse rack in the aft room, at the residents’ working height.
 for y in [0.12,0.58]:
  block(Vector3(3.62,y,22.38),Vector3(0.70,0.08,2.34),FRAME)
 for end in [-1,1]:
  block(Vector3(3.62,0.52,22.38+1.16*end),Vector3(0.7,1.04,0.07),FRAME,true)
 var body:=StaticBody3D.new();body.collision_layer=8;body.collision_mask=0
 var shape:=CollisionShape3D.new();var bounds:=BoxShape3D.new();bounds.size=Vector3(0.68,1.02,2.3)
 shape.shape=bounds;body.add_child(shape);body.position=Vector3(3.62,0.51,22.38);add_child(body)
 block(LOADING_BAY+Vector3(0.08,0.20,0),Vector3(0.50,0.22,2.39),FRAME)
 art.label(self,"FREIGHT  /  DISPATCH",LOADING_BAY+Vector3(-0.18,0.20,0),-PI/2,29,Art.PAPER)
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

func fit_services(flight) -> void:
 var accent:Color=PORTS[port][3]
 workbench=Workbench.new()
 add_child(workbench);workbench.build(port,art,accent)
 if port==0:
  concourse=preload("res://scripts/lantern_concourse.gd").new()
  add_child(concourse);concourse.build(self,flight)
  return
 if R.BERTH_CONTACT[port] in R.GATE_CONTACT and not Ports.supports(port):fit_fuel_platform()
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
 survey_desk=Vector3(3.44,0.82,14.86)
 block(survey_desk,Vector3(0.55,0.86,1.45),FRAME,true)
 block(survey_desk+Vector3(-0.295,0.06,0),Vector3(0.044,0.54,1.13),Color("183842"))
 for row in 3:
  block(survey_desk+Vector3(-0.325,-0.07+0.13*row,0),Vector3(0.023,0.034,0.76-0.15*row),Art.SEA_GLASS,false,true)
 art.label(self,"SURVEYS",survey_desk+Vector3(-0.32,0.45,0),-PI/2,28,Art.PAPER)

func survey_lab() -> void:
 if not Ports.supports(port):fit_port(Color("558b9c"))
 # Relief slices and the three receiver heads identify the hydrography desk.
 var bench:=art.fixture_mount(self,BENCH_FLOOR,BENCH_SCALE)
 for i in 5:
  var y:=1.25+i*0.09
  art.scope_arc(bench,Vector3(-0.8,y,-0.15),0.74-i*0.105,0,TAU,Art.SEA_GLASS,0.025)
 for i in 3:
  var x:=0.45+0.4*i
  art.beam(bench,Vector3(x,1.18,-0.1),Vector3(x,1.68,-0.1),0.05,Art.BRASS)
  art.cylinder(bench,Vector3(x,1.70,-0.1),0.15,0.08,Art.SEA_GLASS)
 art.label(bench,"SURVEY CONTRACTS",Vector3(0,0.78,-0.68),PI,28,Art.PAPER)

func fit_port(accent:Color) -> void:
 # An arrivals bench, plotting table or repair bench gives each port a different workspace.
 for side in [-1,1]:
  if port==0 and side==-1:continue
  block(Vector3(side*3.46,0.18,18.2),Vector3(0.52,0.36,2.13),Art.NIGHT,true)
  block(Vector3(side*3.72,0.54,18.2),Vector3(0.12,0.68,2.13),Art.WALNUT)
  for j in 3:
   var z:=18.2+(j-1)*.69
   block(Vector3(side*3.445,.381,z),Vector3(.528,.102,.656),accent)
   block(Vector3(side*3.629,.606,z),Vector3(.08,.355,.647),accent).rotation.z=-side*.12
   block(Vector3(side*3.593,.736,z),Vector3(.062,.025,.54),Art.BRASS)
  for z in [17.17,19.23]:
   block(Vector3(side*3.454,.445,z),Vector3(.53,.22,.063),Art.WALNUT)
  block(Vector3(side*3.191,.121,18.2),Vector3(.021,.021,1.97),GLOW,false,true)
 var bench:=art.fixture_mount(self,BENCH_FLOOR,BENCH_SCALE)
 fixture_block(bench,Vector3(0,0.55,0.0),Vector3(3.8,1.1,1.12),FRAME,true)
 fixture_block(bench,Vector3(0,1.14,0.0),Vector3(4.0,0.10,1.30),Art.WOOD,true)
 if R.CONTACTS[R.BERTH_CONTACT[port]].get("shipyard",false):
  foundry=preload("foundry_bench.gd").new()
  bench.add_child(foundry);foundry.build(art,accent)
 elif port==2:
  for i in 3:
   art.scope_arc(bench,Vector3(0,1.28+i*0.09,0.0),0.25+i*0.22,0,TAU,Art.SEA_GLASS,0.018)
 elif port==4:
  art.beam(bench,Vector3(-0.87,1.45,0.0),Vector3(0.87,1.45,0.0),0.27,Art.COPPER)
  for x in [-0.64,0.64]:fixture_block(bench,Vector3(x,1.28,0.0),Vector3(0.18,0.24,0.65),accent)
 else:
  for i in 4:fixture_block(bench,Vector3(-1.1+i*0.72,1.43,0.04),Vector3(0.52,0.48,0.50),Art.WALNUT)
 art.label(self,PORTS[port][2],Vector3(0,2.42,26.27),PI,51,FRAME)

func wayfinder_hall(flight) -> void:
 preload("res://scripts/scan_target.gd").attach(self,"orrery",BENCH_FLOOR+Vector3(0,1.53,0)*BENCH_SCALE)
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
  var tripod:=art.fixture_mount(self,Vector3(x,0,18.05),0.60)
  fixture_block(tripod,Vector3(0,0.42,0.0),Vector3(1.55,0.84,1.55),FRAME,true)
  art.cylinder(tripod,Vector3(0,0.92,0.0),0.48,0.14,Art.BRASS)
  for foot in [-1,1]:
   art.beam(tripod,Vector3(foot*0.37,0.94,0.0),Vector3(foot*0.22,1.67,0.03),0.080,Art.BRASS)
  art.beam(tripod,Vector3(-0.31,1.67,0.03),Vector3(0.31,1.67,0.03),0.13,Art.COPPER)
  art.beam(tripod,Vector3(-0.68*side,1.21,-0.81),Vector3(-0.43*side,1.40,-0.53),0.11,Art.BRASS)
  art.beam(tripod,Vector3(-0.48*side,1.37,-0.57),Vector3(0.50*side,2.06,0.63),0.24,FRAME)
  art.beam(tripod,Vector3(0,1.72,0.03),Vector3(0.55*side,2.10,0.69),0.29,Art.COPPER)
  art.beam(tripod,Vector3(0.53*side,2.08,0.67),Vector3(0.58*side,2.13,0.73),0.25,Art.SEA_GLASS,true)
 # A physical orrery sits on a brass rim above the plotting desk.
 var bench:=art.fixture_mount(self,BENCH_FLOOR,BENCH_SCALE)
 fixture_block(bench,Vector3(0,0.55,0.0),Vector3(3.6,1.1,1.36),FRAME,true)
 fixture_block(bench,Vector3.UP*1.15,Vector3(3.75,0.11,1.50),Art.WALNUT,true)
 for i in 3:
  var radius:=0.28+i*0.24
  art.scope_arc(bench,Vector3(0,1.32+i*0.10,0.0),radius,0,TAU,Art.BRASS,0.018)
  art.cylinder(bench,Vector3(cos(i*1.9)*radius,1.37+i*0.10,0.0+sin(i*1.9)*radius),0.07,0.13,Art.SEA_GLASS)
 # Plot real regional positions on the wall behind the desk, viewed towards +Z.
 var frame:=Vector3(0,1.51,26.18)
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
 art.label(self,"GLASS ATOLL   /   "+distance,BENCH_FLOOR+Vector3(0,0.72,-0.69)*BENCH_SCALE,PI,18,Art.PAPER)

func freight_exchange(flight) -> void:
 preload("res://scripts/scan_target.gd").attach(self,"core-scanner",BENCH_FLOOR+Vector3(0.51,1.63,0)*BENCH_SCALE)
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
 var bench:=art.fixture_mount(self,BENCH_FLOOR,BENCH_SCALE)
 fixture_block(bench,Vector3(0,0.54,0.0),Vector3(3.5,1.08,1.38),FRAME,true)
 fixture_block(bench,Vector3.UP*1.15,Vector3(3.67,0.12,1.49),Art.BRASS,true)
 art.cylinder(bench,Vector3(-0.65,1.29,0.0),0.48,0.15,FRAME)
 art.cylinder(bench,Vector3(-0.65,1.49,0.0),0.24,0.35,Art.COPPER,0.13)
 for x in [0.03,0.99]:fixture_block(bench,Vector3(x,1.66,0.01),Vector3(0.11,0.90,0.58),FRAME)
 fixture_block(bench,Vector3(0.51,2.09,0.01),Vector3(1.1,0.12,0.58),FRAME)
 fixture_block(bench,Vector3(0.51,2.01,24.90),Vector3(0.81,0.04,0.35),Art.SEA_GLASS,false,true)
 # Core library. The cut ends reveal metal bands in samples under the strip lamps.
 for row in 2:
  var y:=0.89+row*0.33
  block(Vector3(-1.72,y-0.13,25.95),Vector3(2.10,0.09,0.65),FRAME)
  for i in 5:
   var core:=Vector3(-2.46+i*0.36,y,25.91)
   art.beam(self,core+Vector3.BACK*0.24,core+Vector3.FORWARD*0.29,0.13,Art.COPPER if row==0 else FRAME)
   art.beam(self,core+Vector3.FORWARD*0.25,core+Vector3.FORWARD*0.28,0.137,Art.BRASS)
 block(Vector3(1.55,1.16,26.12),Vector3(1.72,1.06,0.16),FRAME)
 art.label(self,"CORE SAMPLES",Vector3(1.55,1.45,26.02),PI,27,Art.PAPER)
 for row in 2:
  art.label(self,["FE  /  MAGNETITE","AL  /  BAUXITE"][row],Vector3(1.55,1.17-row*0.25,26.02),PI,21,Art.SEA_GLASS)
 art.label(self,"KILN CALDERA  /  ORE RECEIVING",Vector3(0,2.50,26.25),PI,42,FRAME)
 art.label(self,"CORE SCANNER",BENCH_FLOOR+Vector3(0.68,0.71,-0.70)*BENCH_SCALE,PI,18,Art.PAPER)

# Only the station the captain is visiting instantiates scheduled travellers.
var crew_groups:Dictionary={}
var crew_second:=-1

func freight_point(foot:Vector3) -> Vector3:
 if port==0 and foot.z<20.58 and foot.x>.66:return DISPATCH
 var panel:Vector3=workbench.transform*workbench.PANEL
 return panel if foot.distance_squared_to(panel)<foot.distance_squared_to(LOADING_BAY) else LOADING_BAY

func desk_point(id:String,foot:Vector3) -> Vector3:
 var kiosk:=SERVICE_COUNTER if id=="port_service" else DEPARTURES
 # The second copy of the timetable is on the harbourmaster's desk. The
 # pressure walls separate both side rooms from the two vestibule kiosks.
 if port==0 and foot.z<13.20 and absf(foot.x)>1.84:
  if foot.x>0. and id=="departures":return Vector3(3.02,0.87,10.36)
  return Vector3.INF
 if concourse:
  var stop:Vector2=concourse.POINTS[concourse.STOPS[id][0]]
  var counter:=Vector3(stop.x,0.82,stop.y+(0.8 if id=="port_service" else -0.67))
  if foot.distance_squared_to(counter)<foot.distance_squared_to(kiosk):return counter
 return kiosk

func release_team(group:Node3D) -> void:
 group.hide()
 # Drop the per-passenger colour overrides while the mesh is still valid.
 # Queued destruction can otherwise leave a stale material in the render queue.
 for piece:MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
  for i in piece.get_surface_override_material_count():piece.set_surface_override_material(i,null)
 group.queue_free()

func clear_teams() -> void:
 for group:Node3D in crew_groups.values():release_team(group)
 crew_groups.clear();crew_second=-1

func sync_teams(world,force:=false) -> void:
 if not force and crew_second==world.now:return
 crew_second=world.now
 if port==0:Hall.refresh(self,world)
 var site:int=R.BERTH_CONTACT[port]
 if site==15:preload("linden_people/connection.gd").sync(self,world)
 sync_freight(world,site)
 var waiting:Dictionary=world.Service.Terms.waiting(world,site)
 if waiting.is_empty():
  waiting=world.Service.candidate(world,site)
  if not world.Service.rides_public(world,waiting):waiting=world.Service.preview(world,site)
  elif not waiting.is_empty():waiting.public_pier=true
 if concourse:concourse.show_departure(world,waiting)
 set_team("waiting",waiting if concourse or waiting.get("shift",false) or waiting.has("due") else {})
 var assigned:Dictionary=world.duty.get(str(site),{})
 var visitor:Dictionary=world.transit.present(site)
 if assigned.is_empty() and visitor.is_empty():
  set_team("working",{})
 else:
  var run:Dictionary
  if not assigned.is_empty():
   run=world.Service.departure(assigned.origin,assigned.slot*world.Service.SHIFT)
   run.title=world.port_service(site).title+" crew"
  else:
   assigned=visitor
   run={"id":world.transit.person_id(visitor),"title":world.transit.role(world,site),"seats":1,"visitor":visitor}
  set_team("working",run)
  if concourse:
   crew_groups["working"].set_meta("arrived",assigned.until-world.Service.SHIFT)
  for actor in crew_groups["working"].get_children():
   if concourse and not actor.position.is_equal_approx(actor.get_meta("post")):continue
   if (world.now+5*actor.get_index())%17==0:
    var anim:AnimationPlayer=actor.get_meta("animator")
    if anim.has_animation("PickUp"):
     anim.play("PickUp",0.18);anim.queue("Idle")

# Eight cases represent up to four units each. Amber seals mark committed stock.
func sync_freight(world,site:int) -> void:
 var good:int=world.PORTS[site][0]
 var stock:int=world.ports[str(site)].stock[good]
 var reserved:int=world.reserved_exports(site,good)
 workbench.stock(stock,reserved)
 if foundry:foundry.sync(world.ports[str(site)],world.now)
 if crate_bodies.is_empty():
  var tint:Color=[Color("ad8261"),Color("748d9d"),Color("67938a")][good]
  for i in 8:
   var at:=Vector3(3.54,0.33+0.46*(i/4),21.57+0.54*(i%4))
   if port==0 or Ports.supports(port):
    var wrap:=preload("res://scripts/lantern/kit.gd").mount(self,"detail/_stock",86.)
    wrap.position=at
    var seal:=preload("res://scripts/lantern/kit.gd").mount(wrap,"detail/_seal",55.)
    seal.position=Vector3(-.223,-.069,.097)
    crate_bodies.append(wrap);crate_seals.append(seal)
    continue
   crate_bodies.append(block(at,Vector3(0.43,0.34,0.47),tint))
   var case_body:=crate_bodies.back() as MeshInstance3D
   art.box(case_body,Vector3(0,0.158,0),Vector3(0.46,0.045,0.49),FRAME)
   art.box(case_body,Vector3(-0.218,0.045,0),Vector3(0.025,0.052,0.19),Art.BRASS)
   crate_seals.append(art.box(case_body,Vector3(-0.223,-0.069,0.093),Vector3(0.022,0.055,0.12),GLOW,false))
 for i in crate_bodies.size():
  crate_bodies[i].visible=i*world.LOT<stock
  crate_seals[i].visible=i*world.LOT<reserved and crate_bodies[i].visible

func set_team(role:String,run:Dictionary) -> void:
 var group:Node3D=crew_groups.get(role)
 if group!=null:
  if group.get_meta("run")==run.get("id",""):return
  release_team(group);crew_groups.erase(role)
 if run.is_empty():return
 group=Node3D.new();add_child(group);crew_groups[role]=group;group.set_meta("run",run.id)
 for i in int(run.seats):
  var person:=preload("res://scripts/passenger_service.gd").member(run.id,run.title,i)
  if run.has("visitor"):person=preload("res://scripts/transit_exchange.gd").member(run.visitor)
  var actor:=Node3D.new();group.add_child(actor);actor.set_meta("traveller",person.id)
  if concourse:
   var end:Vector2=concourse.POINTS[9 if role=="waiting" else 10]
   end.x+=(i%2-0.5)*1.2
   end.y+=floori(i/2.0)*0.68*(1 if role=="waiting" else -1)
   actor.position=Vector3(end.x,0,end.y);actor.rotation.y=PI if role=="waiting" else 0.0
   actor.set_meta("post",actor.position)
   if role=="working":
    var path:PackedVector2Array=concourse.route(concourse.POINTS[2],"port_service")
    path.append(end);actor.set_meta("approach",path)
    var lunch:PackedVector2Array=concourse.route(end,"mess")
    # A different spot at the mess counter for each member of the group.
    lunch.append(lunch[-1]+Vector2((i%2-0.5)*0.85,-0.48*floori(i/2.0)))
    actor.set_meta("to_mess",lunch);var back:=lunch.duplicate();back.reverse();actor.set_meta("to_work",back)
  elif role=="waiting":
   actor.position=Vector3(-0.9+(i%2)*1.12,0,14.45+floori(i/2.0)*1.10)
   actor.rotation.y=-0.6 if i%2 else 0.55
  else:
   var x:float=[-0.76,0.86,0.0][i%3] if port==6 else -0.76+(i%3)*0.79
   var bench_z:=23.44 if port==6 else BENCH_FLOOR.z-0.79
   actor.position=Vector3(x,0,bench_z-floori(i/3.0)*0.86)
   actor.rotation.y=0.18 if i%2 else -0.25
  Resident.dress(actor,person.model,person.uniform,Resident.PASSENGER_HEIGHT)
  if role=="working":actor.set_meta("animator",actor.find_child("AnimationPlayer",true,false))

func crew_on_duty(on:bool) -> void:
 workbench.worker.duty(on)
 if people:people.duty(on)
 if observatory:observatory.duty(on)
 if not STAFF.has(port):return
 if resident==null:
  if not on:return
  resident=Delegate.new();resident.position=LANTERN_POST if port==0 else STAFF_POST;resident.rotation.y=PI-0.32;add_child(resident)
  Resident.dress(resident,STAFF[port].model,STAFF[port].color,
   Resident.STAFF_HEIGHT,"station/%d/contact"%port)
 resident.visible=on
 if not on:
  resident.delay=0.;resident.last_round=-1.
 resident.process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# Walk along the clear centre aisle between arrivals and the actual work counter.
# The timetable is derived from regional time and survives leaving the building.
func staff_round(clock:float) -> void:
 workbench.animate(clock)
 if people:people.animate(clock)
 if concourse and crew_groups.has("working"):
  var group:Node3D=crew_groups["working"]
  for actor:Node3D in group.get_children():
   walk_to_shift(actor,clock-group.get_meta("arrived")-1.05*actor.get_index())
 if not is_instance_valid(resident) or not resident.visible:return
 var cycle:=resident.round_time(clock)
 if resident.attention.busy():return
 var work:=Vector3(0.3,0,BENCH_FLOOR.z-0.84)
 var aisle:=Vector3(0.3,0,16.4)
 var foot:Vector3
 var post:=LANTERN_POST if port==0 else STAFF_POST
 if cycle<60 or cycle>=156:foot=post
 elif cycle<63:foot=post.lerp(aisle,(cycle-60)/3)
 elif cycle<70:foot=aisle.lerp(work,(cycle-63)/7)
 elif cycle<146:foot=work
 elif cycle<153:foot=work.lerp(aisle,(cycle-146)/7)
 else:foot=aisle.lerp(post,(cycle-153)/3)
 var delta:=foot-resident.position
 if delta.length_squared()>0.000001:resident.rotation.y=atan2(delta.x,delta.z)
 resident.position=foot
 if foot==work:resident.rotation.y=0
 elif foot==post:resident.rotation.y=PI-0.32

func walk_to_shift(actor:Node3D,age:float) -> void:
 var post:Vector3=actor.get_meta("post")
 var break_at:=210.0+28.0*actor.get_index()
 var path:PackedVector2Array
 if age<35:path=actor.get_meta("approach")
 elif age<break_at or age>=break_at+105:
  if not actor.position.is_equal_approx(post):
   actor.position=post;actor.rotation.y=0;actor.get_meta("animator").play("Idle",0.2)
  return
 elif age<break_at+75:path=actor.get_meta("to_mess");age-=break_at
 else:path=actor.get_meta("to_work");age-=break_at+75
 var remaining:=maxf(age,0)*1.05
 var anim:AnimationPlayer=actor.get_meta("animator")
 for i in range(1,path.size()):
  var leg:=path[i]-path[i-1]
  if remaining>=leg.length():remaining-=leg.length();continue
  var foot:=path[i-1]+leg.normalized()*remaining
  actor.position=Vector3(foot.x,0,foot.y);actor.rotation.y=atan2(leg.x,leg.y)
  var clip:="Walk" if age>0 else "Idle"
  if anim.current_animation!=clip:anim.play(clip,0.15)
  return
 if anim.current_animation=="Walk":anim.play("Idle",0.2)
 actor.position=Vector3(path[-1].x,0,path[-1].y);actor.rotation.y=0

func mount_doors() -> void:
 for z in LOCKS:
  var leaves:Array[AnimatableBody3D]=[]
  for side in [-1,1]:
   var leaf:=AnimatableBody3D.new();leaf.sync_to_physics=false;leaf.collision_layer=8;leaf.collision_mask=0
   leaf.position=Vector3(side*0.49,HATCH_HEIGHT/2,z);add_child(leaf)
   var shape:=CollisionShape3D.new();var panel:=BoxShape3D.new();panel.size=Vector3(0.98,HATCH_HEIGHT,0.14)
   shape.shape=panel;leaf.add_child(shape)
   if port==0 or Ports.supports(port):
    Hall.door(leaf,side)
    leaves.append(leaf)
    continue
   art.box(leaf,Vector3.ZERO,panel.size,Art.ENAMEL)
   for face in [-1,1]:
    art.box(leaf,Vector3(-side*0.38,0,face*0.076),Vector3(0.035,HATCH_HEIGHT-0.28,0.013),Art.BRASS)
    art.box(leaf,Vector3(0,0.17,face*0.076),Vector3(0.59,0.09,0.016),Art.SEA_GLASS,false,true)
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

# All collars share the same two locks. Only Lantern has the extra concourse.
var departure_guide:Node3D
var guided_order:=""
var automatic_trail:=false

func clear_departure() -> void:
 if guided_order=="":return
 if automatic_trail and departure_guide.destination=="berth":departure_guide.track("")
 automatic_trail=false;guided_order=""

func guide_departure(local:Vector3,order:String) -> void:
 if guided_order!=order:
  clear_departure()
  if order!="":
   if not departure_guide:
    departure_guide=concourse
    if not departure_guide:
     departure_guide=preload("lantern_concourse.gd").new()
     add_child(departure_guide)
   guided_order=order
   if departure_guide.destination=="":
    departure_guide.track("berth");automatic_trail=true
 if departure_guide and departure_guide.destination!="berth":automatic_trail=false
 if concourse:concourse.guide_walk(local)
 elif departure_guide:departure_guide.guide_walk(local)
