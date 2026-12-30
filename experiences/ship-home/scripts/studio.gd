# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Fixed furnishings share the hull batches. Moving parts are added afterwards.
const Art = preload("res://scripts/interior.gd")
const Surface=Art.Finish.Surface
const Cut=Art.Finish.Cut
const INK = Color("283d47")
const MINT = Color("86e4cf")
const CERAMIC = Color("e8d4ba")
# Port workshop and the two independent instruments on the centreline desk.
const PRINTER_POS=Vector3(-4.98,0,0.76)
const REFINERY_POS=Vector3(-4.78,0,1.94)
const DESK_POS=Vector3(0,0,-1.52)
const COMPUTER_POS=DESK_POS+Vector3(-.445,0,0)
const RECEIVER_POS=DESK_POS+Vector3(.465,0,0)
var scope:Node3D
var frequency_cursor:MeshInstance3D
var radio_light:=preload("radio_indicator.gd").new()
var machines=preload("res://scripts/machinery.gd").new()
var refinery:Node3D
var terminal:Node3D
var mission_deck=preload("res://scripts/mission_deck.gd").new()
var service_lights:Array[Light3D]=[]
var service=preload("res://scripts/service_racks.gd").new()
var art: ShipInterior
var printer: Node3D
var toolhead: Node3D
var species_plates:Dictionary={}
const SHELF_POS=Vector3(-1.53,1.095,5.42)
var display_model:Node3D
var display_sku:=""
var aquarium: Node3D
var water:=ShaderMaterial.new()
var fish: Array[Node3D] = []
const DYE_SLOTS = ["sea-glass","rose-gold","aurora","oxide","saffron","moonstone"]
var dye_inserts:Dictionary={}
var booth: Node3D
var bed_niche:Node3D
const EXIT_CENTER:=Vector2(0.56,1.14)
const EXIT_RADIUS:=0.73
const AMBER:=Color("efb868")
var exit_lift:AnimatableBody3D
var dock_gate:=preload("lift_assembly.gd").new()
var deck_gate:=preload("lift_assembly.gd").new()
var suspension:=Node3D.new()
var lift: AnimatableBody3D
var drape: ShaderMaterial
var time := 0.0
var scan := 0.0

func module(pos: Vector3, yaw: float) -> Node3D:
 var node := Node3D.new()
 node.position = pos
 node.rotation.y = yaw
 add_child(node)
 return node

func ring(parent: Node3D, pos: Vector3, r: float, wire: float, color: Color, glow := false) -> MeshInstance3D:
 var path: Array[Vector3] = []
 for i in 65:
  var angle := TAU*i/64
  path.append(pos + Vector3(cos(angle)*r,0,sin(angle)*r))
 return art.tube(parent,path,wire,color,glow)

func oval(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
 var mesh := MeshInstance3D.new()
 var sphere := SphereMesh.new()
 sphere.radius=0.5; sphere.height=1.0; sphere.radial_segments=16; sphere.rings=8
 mesh.mesh=sphere; mesh.scale=size; mesh.position=pos
 mesh.material_override=art.material(color); parent.add_child(mesh)
 return mesh

func build_fixed(builder: ShipInterior,staged:=false) -> void:
 art=builder
 berth()
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 printer=module(PRINTER_POS,1.74)
 printer.scale=Vector3.ONE*0.79
 art.box(printer,Vector3(0,0.43,0),Vector3(1.13,0.85,0.76),INK,true)
 art.box(printer,Vector3(0,0.86,0),Vector3(1.36,0.10,0.89),CERAMIC)
 art.cylinder(printer,Vector3(0,0.94,0),0.36,0.055,Art.TRIM)
 ring(printer,Vector3(0,0.975,0),0.30,0.012,MINT,true)
 for x in [-0.53,0.53]:
  art.box(printer,Vector3(x,1.25,-0.29),Vector3(0.095,0.72,0.16),CERAMIC)
  art.beam(printer,Vector3(x,1.58,-0.29),Vector3(x,1.58,0.29),0.032,Art.BRASS)
 for i in 5:
  art.box(printer,Vector3(-0.40+0.068*i,0.39,0.387),Vector3(0.027,0.22,0.02),Art.BRASS)
 var spool=art.cylinder(printer,Vector3(0.51,0.43,0.14),0.14,0.18,Color("b7774e"));spool.rotation.z=PI/2
 var chassis=art.box(printer,Vector3(-0.20,1.10,-0.32),Vector3(0.39,0.20,0.045),INK)
 for i in 3:
  art.box(chassis,Vector3(-0.04,0.05-0.044*i,0.03),Vector3(0.22-0.04*i,0.013,0.008),MINT,false,true)
 art.beam(printer,Vector3(-0.53,1.56,0.01),Vector3(0.53,1.56,0.01),0.034,Art.BRASS)
 var glass=art.box(printer,Vector3(0,0.77,0.411),Vector3(0.79,0.15,0.032),Art.TRIM)
 art.box(glass,Vector3(-0.12,0,0.023),Vector3(0.42,0.029,0.008),MINT,false,true)
 for x in [0.18,0.25,0.32]:
  art.box(glass,Vector3(x,0,0.024),Vector3(0.026,0.04,0.009),Art.BRASS)
 art.bezel(printer,Vector3(0,0.49,0.391),Vector2(0.99,0.68),0.16,0.053,Art.COPPER)
 art.finishes.apply(art.faceplate(printer,Vector3(0.12,0.51,0.397),Vector2(0.41,0.30),0.065,Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
 for i in 4:
  art.faceplate(printer,Vector3(0.13,0.59-i*0.049,0.406),Vector2(0.27-i*0.033,0.014),0.006,MINT,i==0)
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 build_refinery()
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 build_computer()
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 tank()
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 booth=module(Art.BOOTH,-2.6)
 booth.scale=Vector3.ONE*Art.BOOTH_SCALE
 art.cylinder(booth,Vector3(0,0.037,0),0.82,0.074,INK)
 ring(booth,Vector3(0,0.078,0),0.70,0.012,MINT,true)
 ring(booth,Vector3(0,2.08,0),0.79,0.051,Art.ENAMEL)
 ring(booth,Vector3(0,2.109,0),0.79,0.015,Art.COPPER)
 ring(booth,Vector3(0,2.052,0),0.775,0.012,MINT,true)
 for x in [-0.37,0.37]:
  art.beam(booth,Vector3(x,0,-0.67),Vector3(x,2.08,-0.67),0.035,Art.TRIM)
 # Cartridge magazine on the outer rail, clear of the curtain and entrance.
 art.finishes.apply(art.box(booth,Vector3(0.84,0.61,0.03),Vector3(0.31,1.10,0.24),Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
 art.bezel(booth,Vector3(0.84,0.88,0.161),Vector2(0.29,0.47),0.045,0.012,Art.COPPER)
 for i in DYE_SLOTS.size():
  var socket:=dye_socket_position(i)
  art.faceplate(booth,socket,Vector2(0.087,0.10),0.018,INK)
 machines.cabin(self,refinery)
 if staged and art.build_slice_due():await art.yield_build(get_tree())
 mission_deck.build_saloon(self,art)
 lower_deck()

func dye_socket_position(index:int) -> Vector3:
 return Vector3(0.84+(index%2-0.5)*0.12,1.02-floori(index/2.0)*0.14,0.167)

func sync_dye_block(inventory:Dictionary) -> void:
 for key in dye_inserts:
  var insert:MeshInstance3D=dye_inserts[key]
  insert.visible=key in inventory.get("dye_block",[])
  if insert.visible:
   var spec:Dictionary=inventory.get("colors",{}).get(key,{})
   insert.material_override=art.material(Color.from_string(spec.get("hex",""),MINT),true)

func build_refinery() -> void:
 var unit:=module(REFINERY_POS,1.74);refinery=unit
 art.finishes.apply(art.box(unit,Vector3(0,0.34,0),Vector3(0.83,0.68,0.64),Art.ENAMEL,true),Surface.ALLOY,Cut.LACQUER)
 art.finishes.apply(art.box(unit,Vector3(0,0.68,0),Vector3(0.89,0.08,0.70),Art.WALNUT),Surface.WOOD,Cut.PLAIN,Vector2i(0,2))
 # A flared feed hopper narrows into the brass throat above the fill chamber.
 art.cylinder(unit,Vector3(-0.11,0.85,-0.05),0.12,0.28,Art.COPPER,0.29)
 ring(unit,Vector3(-0.11,1.005,-0.05),0.28,0.024,CERAMIC)
 art.cylinder(unit,Vector3(-0.11,1.001,-0.05),0.257,0.014,INK)
 for i in 5:
  var x:float=(i-2)*0.079
  var half:=sqrt(0.24*0.24-x*x)
  art.beam(unit,Vector3(x-0.11,1.013,-0.05-half),Vector3(x-0.11,1.013,-0.05+half),0.010,Art.BRASS)
 art.cylinder(unit,Vector3(0.27,0.92,-0.17),0.075,0.42,Art.TRIM)
 art.tube(unit,[Vector3(0.27,1.12,-0.17),Vector3(0.27,1.18,-0.17),Vector3(0.12,1.18,-0.17),Vector3(0.08,1.04,-0.17)],0.023,Art.COPPER)
 art.faceplate(unit,Vector3(0,0.38,0.327),Vector2(0.68,0.39),0.06,INK)
 art.bezel(unit,Vector3(0,0.38,0.333),Vector2(0.69,0.40),0.06,0.018,Art.COPPER)
 art.box(unit,Vector3(0,0.29,0.379),Vector3(0.40,0.12,0.12),CERAMIC)
 art.box(unit,Vector3(0,0.29,0.443),Vector3(0.24,0.068,0.012),Art.BRASS)

func build_computer() -> void:
 var base:=module(DESK_POS,0)
 terminal=module(COMPUTER_POS,0)
 # Both instruments share a pressure casting, a single rolled sill and one
 # service spine. The narrow waist keeps the floor at either end clear.
 art.formed_shell(base,[Vector4(.01,.59,-.32,.29),Vector4(.067,.55,-.3,.26),Vector4(.094,.43,-.25,.21)],Art.TRIM)
 art.formed_shell(base,[Vector4(.094,.43,-.25,.21),Vector4(.109,.39,-.24,.19)],Art.BRASS)
 art.formed_shell(base,[Vector4(.109,.39,-.24,.19),Vector4(.25,.28,-.21,.14),Vector4(.39,.31,-.21,.14),Vector4(.57,.73,-.27,.235),Vector4(.634,.88,-.31,.31)],Art.ENAMEL)
 art.box(base,Vector3(0,.36,-.045),Vector3(.55,.68,.338),INK,true)
 art.vent(base,Vector3(0,.315,.146),Vector2(.448,.169),5,0,Art.COPPER)
 for side in [-1,1]:
  art.tube(base,[Vector3(.36*side,.112,.149),Vector3(.253*side,.249,.094),Vector3(.279*side,.381,.095),Vector3(.70*side,.57,.182)],.012,Art.BRASS)
  art.box(base,Vector3(.38*side,.059,.267),Vector3(.17,.009,.008),MINT,false,true)
 art.box(base,Vector3(0,.642,0),Vector3(1.8,.077,.62),Art.TRIM,true)
 var ledge:=Node3D.new()
 base.add_child(ledge);ledge.position.y=.715;ledge.rotation.x=-PI/2
 art.veneer_case(ledge,Vector3.ZERO,Vector2(1.98,.794),.08,.178)
 art.bezel(ledge,Vector3.BACK*.002,Vector2(1.946,.759),.16,.011,Art.BRASS)
 art.faceplate(ledge,Vector3.BACK*.004,Vector2(1.91,.726),.147,Art.TRIM)
 art.faceplate(ledge,Vector3.BACK*.006,Vector2(1.874,.69),.137,Art.ENAMEL)
 # The keyboard and radio presets are flush pads on the same palm rest.
 for side in [-1,1]:
  var x:float=side*.454
  art.faceplate(ledge,Vector3(x,-.203,.009),Vector2(.815,.226),.065,Art.NIGHT)
  art.bezel(ledge,Vector3(x,-.203,.011),Vector2(.82,.231),.061,.008,Art.COPPER)
 for row in 3:
  for col in 11:
   if row==2 and col in [4,5,6]:continue
   var wide:=row==2 and col==3
   var t:=CERAMIC if row<2 else Art.BRASS
   var x:float=-.776+(col+(1.5 if wide else 0.))*.064
   art.box(ledge,Vector3(x,-.145-row*.055,.015),Vector3(.244 if wide else .053,.043,.012),t)
 for i in 6:
  var x:=.284+i*.06
  art.box(ledge,Vector3(x,-.191,.016),Vector3(.048,.072,.013),Art.PAPER if i<5 else Art.COPPER)
  art.box(ledge,Vector3(x,-.251,.012),Vector3(.033,.007,.003),MINT,false,i==0)
 for x in [.163,.738]:
  var at:=Vector3(x,-.199,.011)
  art.faceplate(ledge,at,Vector2(.165,.165),.082,INK)
  art.bezel(ledge,at+Vector3.BACK*.003,Vector2(.15,.15),.075,.007,Art.BRASS)
  art.cylinder(ledge,at+Vector3.BACK*.015,.054,.031,Art.TRIM).rotation.x=PI/2
  art.box(ledge,at+Vector3(0,.035,.031),Vector3(.007,.032,.004),AMBER,false,true)
  for i in 13:
   var angle:float=-2.25+i*.375
   art.box(ledge,at+Vector3(.064*sin(angle),.064*cos(angle),.003),Vector3(.004,.009,.003),MINT,false,i%3==0).rotation.z=-angle
 # Sloped continuous instrument glass with a layered brass reveal.
 var fascia:=Node3D.new()
 base.add_child(fascia);fascia.position=Vector3(0,.928,-.082);fascia.rotation.x=-.56
 art.veneer_case(fascia,Vector3.ZERO,Vector2(1.92,.55),.13,.136)
 art.bezel(fascia,Vector3.BACK*.002,Vector2(1.894,.526),.123,.013,Art.BRASS)
 art.faceplate(fascia,Vector3.BACK*.005,Vector2(1.86,.498),.111,Art.PAPER)
 art.faceplate(fascia,Vector3.BACK*.008,Vector2(1.812,.453),.093,Art.ENAMEL)
 for side in [-1,1]:
  var x:float=side*.441
  art.faceplate(fascia,Vector3(x,0,.011),Vector2(.846,.412),.079,INK)
  art.bezel(fascia,Vector3(x,0,.013),Vector2(.846,.412),.079,.009,Art.COPPER)
  art.faceplate(fascia,Vector3(x,0,.016),Vector2(.812,.378),.064,Color("0b2229"))
  art.box(fascia,Vector3(.13*side,.174,.02),Vector3(.067,.009,.003),MINT,false,true)
 Art.Trim.original_visuals(base)
 machines.monitor=Node3D.new()
 fascia.add_child(machines.monitor);machines.monitor.position=Vector3(-.441,.011,-.067)
 var screen:Node3D=machines.monitor
 art.label(screen,"SHIP SYSTEMS",Vector3(0,.117,.09),0,13,MINT)
 for i in 3:
  art.label(screen,["SYS","ENG","WEP"][i],Vector3(-.265,.025-i*.078,.09),0,12,Art.PAPER)
  art.box(screen,Vector3(.088,.025-i*.078,.088),Vector3(.47,.028,.004),Art.TRIM)
 scope=Node3D.new();fascia.add_child(scope);scope.position=Vector3(.441,0,.022)
 art.label(scope,"SIGNALS",Vector3(0,.126,.001),0,13,MINT)
 for i in 47:
  var x:float=(i-23)*.015
  var h:float=.013+.135*exp(-pow((i-16)/2.35,2))+.078*exp(-pow((i-34)/3.,2))+.02*absf(sin(1.7*i))
  art.box(scope,Vector3(x,-.089+h*.5,0),Vector3(.008,h,.004),AMBER if i in [15,16,17] else MINT,false,true)
  if i%2==1:art.box(scope,Vector3(x,-.126,0),Vector3(.003,.02 if i%6==5 else .009,.004),Art.BRASS)
 var back:=Node3D.new()
 fascia.add_child(back);back.rotation.y=PI;back.position.z=-.133
 art.faceplate(back,Vector3.ZERO,Vector2(1.869,.5),.113,Art.ENAMEL)
 for side in [-1,1]:art.vent(back,Vector3(.52*side,0,.005),Vector2(.61,.228),6)
 art.label(back,"SYS   /   01",Vector3(0,0,.006),0,14,CERAMIC)
 Art.Trim.original_visuals(back)
 Art.Trim.mark(art.box(base,Vector3(0,.655,.394),Vector3(1.57,.012,.01),MINT,false,true),Art.Trim.HAULER)
 art.wayfarer.mount(base,"_desk",.46)

func berth() -> void:
 var bay:=module(Vector3(0,0,5.67),PI)
 bed_niche=bay
 art.rest_anchor(bay,"bed",Vector3(-0.68,0.78,0.04),Vector3(0,0,1.05))
 # The mattress sits inside a deep lined recess with a continuous outer fascia.
 art.box(bay,Vector3(0,1.05,-0.53),Vector3(3.75,2.08,0.14),INK,true)
 art.box(bay,Vector3(0,0.175,0),Vector3(3.74,0.35,1.03),Art.WOOD,true)
 art.box(bay,Vector3(0,1.96,0),Vector3(3.74,0.22,1.07),CERAMIC,true)
 for side in [-1,1]:
  art.box(bay,Vector3(side*1.25,1.23,0),Vector3(0.10,1.40,1.0),CERAMIC,true)
  art.box(bay,Vector3(side*1.82,1.18,0),Vector3(0.09,1.53,1.0),CERAMIC,true)
  for y in [0.65,1.07,1.50]:
   art.finishes.apply(art.box(bay,Vector3(side*1.53,y,0.08),Vector3(0.47,0.045,0.80),Art.WALNUT),Surface.WOOD,Cut.PLAIN,Vector2i(0,2))
   art.box(bay,Vector3(side*1.53,y-0.024,0.37),Vector3(0.39,0.012,0.016),Color("ffce81"),false,true)
 # Continue the aft liner up to the overhead and out into the curved hull.
 # In local space +Z faces the room; both cheek panels follow its taper.
 for side in [-1,1]:
  var wing:=Node3D.new();bay.add_child(wing)
  wing.position=Vector3(side*1.86,0,0.46);wing.rotation.y=-side*0.63
  art.box(wing,Vector3(side*0.56,1.11,0),Vector3(1.15,2.20,0.14),CERAMIC,true)
  art.box(wing,Vector3(side*0.56,0.24,0.085),Vector3(1.15,0.44,0.05),Art.WOOD)
  var grille:=Vector3(side*0.56,1.12,0.111)
  art.veneer_case(wing,grille,Vector2(0.92,1.03),0.051,0.14)
  art.faceplate(wing,grille+Vector3.BACK*0.003,Vector2(0.79,0.88),0.105,Art.WEAVE)
  art.bezel(wing,grille+Vector3.BACK*0.005,Vector2(0.80,0.89),0.108,0.012,Art.BRASS)
  if side<0:
   # A single shielded wall sconce washes the textile next to the shelving.
   var sconce:=Vector3(side*0.56,1.70,0.16)
   art.faceplate(wing,sconce,Vector2(0.34,0.16),0.061,Art.BRASS)
   art.box(wing,sconce+Vector3(0,0.007,0.059),Vector3(0.29,0.086,0.126),Art.ENAMEL)
   art.box(wing,sconce+Vector3(0,-0.039,0.068),Vector3(0.234,0.015,0.088),Art.LAMP,false,true)
   art.fixture_light(wing,sconce+Vector3(0,-0.052,0.135),grille+Vector3(0,0.09,0.0),Color("ffbd83"),1.30,1.55,62)
  art.finishes.apply(art.box(bay,Vector3(side*0.85,0.17,0.525),Vector3(1.61,0.28,0.036),Art.WALNUT),Surface.WOOD,Cut.PLAIN)
  art.finishes.apply(art.box(bay,Vector3(side*0.85,0.26,0.552),Vector3(0.57,0.024,0.024),Art.BRASS),Surface.ALLOY,Cut.PLAIN)
 # A single fitted lintel meets the rising roof over the central recess.
 var fascia: Array[Vector3]=[Vector3(-1.87,2.02,0.48),Vector3(1.87,2.02,0.48)]
 for i in 25:
  var x:float=1.87-3.74*i/24
  fascia.append(Vector3(x,2.52-0.069*x*x,0.48))
 art.panel(bay,fascia,CERAMIC)
 art.box(bay,Vector3(0,0.44,0.04),Vector3(2.36,0.20,0.92),CERAMIC)
 var quilt_color:=Color("638f89")
 # One continuous quilt drapes over the front of the berth. Quilted channels
 # and a rolled hem give a soft silhouette at handheld resolutions.
 var quilt:=SurfaceTool.new();quilt.begin(Mesh.PRIMITIVE_TRIANGLES)
 var profile: Array[Vector2]=[Vector2(-0.38,0.556),Vector2(-0.14,0.58),Vector2(0.18,0.59),Vector2(0.43,0.57),Vector2(0.50,0.546),Vector2(0.52,0.50),Vector2(0.52,0.42)]
 for col in 56:
  for row in profile.size()-1:
   for uv in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
    var u:float=(col+uv.x)/56.0;var v:Vector2=profile[row+uv.y]
    var fold:=0.027*sin(PI*7*u)*sin(PI*7*u)
    quilt.set_smooth_group(0)
    quilt.add_vertex(Vector3(-1.17+1.72*u,v.y+fold,v.x+fold*0.16))
 quilt.generate_normals()
 var cover:=MeshInstance3D.new();cover.mesh=quilt.commit()
 cover.material_override=art.material(quilt_color);bay.add_child(cover)
 art.finishes.apply(cover,Surface.FABRIC,Cut.QUILT,Vector2i(0,2))
 for x in [-1.09,-1.035]:
  var trim:Array[Vector3]=[]
  for v in profile:trim.append(Vector3(x,v.y+0.025,v.x+0.004))
  art.tube(bay,trim,0.008,Art.BRASS)
 var pillow=oval(bay,Vector3(0.83,0.62,0.025),Vector3(0.65,0.22,0.78),Color("eed5ae"))
 pillow.rotation.z=-0.12
 art.beam(bay,Vector3(1.13,1.33,-0.35),Vector3(1.04,1.48,-0.18),0.026,Art.BRASS)
 oval(bay,Vector3(1.04,1.47,-0.16),Vector3(0.17,0.11,0.15),CERAMIC)
 var diffuser:=oval(bay,Vector3(1.04,1.423,-0.16),Vector3(0.128,0.033,0.11),Art.LAMP)
 diffuser.material_override=art.material(Art.LAMP,true)
 art.fixture_light(bay,Vector3(1.03,1.40,-0.14),Vector3(0.32,0.71,0.23),Color("ffb96c"),1.55,2.15,53)
 art.strip_lamp(bay,Vector3(0,1.82,-0.22),1.96)
 # The cast front lip surrounds a panoramic enamel landscape at the back of the alcove.
 art.bezel(bay,Vector3(0,1.27,0.525),Vector2(2.65,1.53),0.30,0.14,Art.ENAMEL)
 art.bezel(bay,Vector3(0,1.27,0.552),Vector2(2.43,1.31),0.205,0.021,Art.BRASS)
 var landscape:=art.enamel_print(bay,preload("res://assets/cabin/echo-orchard.svg"),Vector2(2.31,0.81))
 landscape.position=Vector3(0,1.34,-0.423)
 art.finishes.apply(art.faceplate(bay,Vector3(0,0.89,-0.386),Vector2(2.26,0.23),0.075,Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
 for side in [-1,1]:
  art.bezel(bay,Vector3(side*1.53,1.25,0.505),Vector2(0.59,1.44),0.15,0.045,Art.COPPER)
 # A small ceramic fox inlay sits above the recess.
 for side in [-1,1]:
  var cheek:Array[Vector3]=[Vector3(0,2.16,0.50),Vector3(side*0.155,2.26,0.50),
   Vector3(side*0.074,2.29,0.50),Vector3(0,2.275,0.50)]
  var ear:Array[Vector3]=[Vector3(side*0.078,2.298,0.50),Vector3(side*0.155,2.267,0.50),Vector3(side*0.17,2.366,0.50)]
  if side<0:cheek.reverse();ear.reverse()
  art.panel(bay,cheek,Art.ENAMEL if side==1 else Art.COPPER);art.panel(bay,ear,Art.COPPER)


func tank() -> void:
 aquarium=module(Vector3(4.76,0,1.68),-1.83)
 var spill:Vector3=aquarium.transform*Vector3(0,0,1.12)
 var along:Vector3=aquarium.basis.x
 art.deck_finish.set_shader_parameter("tank_spill",Vector4(spill.x,spill.z,along.x,along.z))
 var width:=2.75
 art.box(aquarium,Vector3(0,0.33,0),Vector3(width,0.66,0.76),Art.TRIM,true)
 art.box(aquarium,Vector3(0,1.20,-0.32),Vector3(width,1.14,0.09),Color("17545c"))
 art.box(aquarium,Vector3(0,1.79,0),Vector3(width,0.11,0.77),CERAMIC)
 art.box(aquarium,Vector3(0,0.70,0),Vector3(width,0.10,0.76),Art.BRASS)
 art.bezel(aquarium,Vector3(0,1.23,0.378),Vector2(2.80,1.18),0.18,0.068,Art.ENAMEL)
 art.bezel(aquarium,Vector3(0,1.23,0.385),Vector2(2.68,1.06),0.13,0.015,Art.BRASS)
 for side in [-1,1]:
  art.finishes.apply(art.faceplate(aquarium,Vector3(side*0.66,0.35,0.388),Vector2(1.20,0.44),0.09,Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
  art.box(aquarium,Vector3(side*1.34,1.23,0),Vector3(0.07,1.07,0.73),Art.TRIM)
 art.box(aquarium,Vector3(0,1.72,0),Vector3(2.52,0.027,0.48),MINT,false,true)
 art.box(aquarium,Vector3(0,0.78,0),Vector3(2.59,0.09,0.65),Color("ba9e70"))
 preload("res://scripts/aquarium_garden.gd").new().plant(aquarium)
 # An opaque underwater backdrop catches light behind the existing swimmers.
 var backdrop:=MeshInstance3D.new();var water_panel:=QuadMesh.new();water_panel.size=Vector2(2.64,1.03)
 water.shader=preload("res://shaders/aquarium_water.gdshader");backdrop.material_override=water
 backdrop.mesh=water_panel;backdrop.position=Vector3(0,1.23,-0.263);aquarium.add_child(backdrop)
 var pane:=MeshInstance3D.new()
 var sheet:=QuadMesh.new();sheet.size=Vector2(2.62,1.04)
 pane.mesh=sheet;pane.position=Vector3(0,1.24,.359)
 pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 art.tank_glass.shader=preload("res://shaders/cabin_glazing.gdshader")
 art.tank_glass.set_shader_parameter("tank",true)
 pane.material_override=art.tank_glass;aquarium.add_child(pane)
 art.tank_light=art.fixture_light(aquarium,Vector3(0,1.47,0.405),Vector3(0,0,1.12),Color("74d6d7"),1.55,2.9,60)
 # Include the front glazing in solid collision without an opaque front panel.
 var block:=CollisionShape3D.new()
 var bounds:=BoxShape3D.new();bounds.size=Vector3(width,1.78,0.77)
 var body:=StaticBody3D.new();aquarium.add_child(body);body.add_child(block)
 block.shape=bounds;block.position.y=0.89

# Powder coated panels catch the continuous mint rail. Store the broad
# gradient and occlusion in vertices, keeping the room free of extra lights.
func bulkhead(room:Node3D,radius:float) -> void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var heights:=[.19,.23,.48,1.65,1.89,1.926,2.005,2.17,2.40,2.43]
 var tones:=[.15,.33,.70,.76,1.,.56,.55,.79,.58,.25]
 var half:=radius*tan(PI/40)-.022
 var widths:=[-half,-half+.037,half-.037,half]
 for i in 40:
  var a:=TAU*(i+.5)/40
  var inward:=Basis(Vector3.UP,a+PI)
  var origin:Vector3=-inward.z*(radius-.061)
  for col in 3:
   for row in heights.size()-1:
    if row==5:continue
    for pair in [Vector2i.ZERO,Vector2i.ONE,Vector2i.RIGHT,Vector2i.ZERO,Vector2i.DOWN,Vector2i.ONE]:
     var u:int=col+pair.x;var v:int=row+pair.y
     var edge:bool=u==0 or u==3 or v in [0,5,6,9]
     var x:float=widths[u];var y:float=heights[v]
     var tint:=Color(.52,.86,1.) if v in [4,5,6] else Color.WHITE
     st.set_color(tint*tones[v]*(.52 if edge else 1.)*(.70 if i%5==0 else 1.))
     st.set_uv(Vector2(x*1.6,y*6.))
     st.set_normal(inward.z)
     st.add_vertex(origin+inward*Vector3(x,y,.003 if edge else .016))
  if i%2==0:
   var base:=Node3D.new();room.add_child(base);base.basis=inward;base.position=origin
   art.vent(base,Vector3(0,2.207,.027),Vector2(.63,.247),4,0,Art.TRIM)
 var mesh:=MeshInstance3D.new();mesh.mesh=st.commit()
 mesh.material_override=art.brushed(Color("67828b"));room.add_child(mesh)

func lower_deck() -> void:
 var room:=module(Vector3(0,Art.LOWER_Y,0.55),0)
 var radius:=6.40
 # Cut the second shaft through the service floor. The original lift still
 # comes to rest on the opposite side of this room.
 var opening:=Vector3(EXIT_CENTER.x-room.position.x,0,EXIT_CENTER.y-room.position.z)
 var floor_surface:=SurfaceTool.new();floor_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 64:
  var a:=TAU*i/64;var b:=TAU*(i+1)/64
  var edge_a:=Vector3(cos(a),0,sin(a))*radius;var edge_b:=Vector3(cos(b),0,sin(b))*radius
  var lip_a:=opening+(edge_a-opening).normalized()*EXIT_RADIUS
  var lip_b:=opening+(edge_b-opening).normalized()*EXIT_RADIUS
  for point in [lip_a,edge_b,lip_b,lip_a,edge_a,edge_b]:
   floor_surface.set_normal(Vector3.UP);floor_surface.add_vertex(point)
  for point in [lip_b,edge_b,lip_a,edge_b,edge_a,lip_a]:
   floor_surface.set_normal(Vector3.DOWN);floor_surface.add_vertex(point+Vector3.DOWN*0.14)
  for point in [lip_a,lip_b,lip_b+Vector3.DOWN*0.14,lip_a,lip_b+Vector3.DOWN*0.14,lip_a+Vector3.DOWN*0.14]:
   floor_surface.set_normal((opening-Vector3(point.x,0,point.z)).normalized());floor_surface.add_vertex(point)
 # Close the outer shoulder where this deck extends beyond the studio above it.
  var ceiling_a:=Vector3(Art.HULL_RADII.x*cos(a),2.50,Art.HULL_RADII.y*sin(a)+Art.HULL_CENTER.y-room.position.z)
  var ceiling_b:=Vector3(Art.HULL_RADII.x*cos(b),2.50,Art.HULL_RADII.y*sin(b)+Art.HULL_CENTER.y-room.position.z)
  for point in [ceiling_a,ceiling_b,edge_b+Vector3.UP*2.50,ceiling_a,edge_b+Vector3.UP*2.50,edge_a+Vector3.UP*2.50]:
   floor_surface.set_normal(Vector3.DOWN);floor_surface.add_vertex(point)
 var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=floor_surface.commit()
 floor_mesh.name="ServiceFloor"
 art.service_finish.shader=Art.Trim.WORK_DECK
 art.service_finish.set_shader_parameter("grain",art.grain_texture(false))
 art.service_finish.set_shader_parameter("origin",room.position)
 floor_mesh.material_override=art.service_finish
 room.add_child(floor_mesh);floor_mesh.create_trimesh_collision()
 ring(room,opening+Vector3.UP*0.014,EXIT_RADIUS+0.026,0.024,Art.BRASS)
 var signpost:=module(Vector3(EXIT_CENTER.x+0.48,Art.LOWER_Y,EXIT_CENTER.y-0.65),-0.58)
 art.box(signpost,Vector3(0,0.69,0),Vector3(0.075,1.38,0.075),Art.TRIM,true)
 art.box(signpost,Vector3(0,1.35,0),Vector3(0.67,0.24,0.075),INK)
 art.label(signpost,"DOCK LIFT",Vector3(0,1.35,0.043),0,25,AMBER)
 for i in 40:
  var a:=TAU*(i+0.5)/40
  var radial:=Vector3(sin(a),0,cos(a))
  var panel=art.box(room,radial*radius+Vector3.UP*1.27,Vector3(2.0*radius*tan(PI/40)+0.035,2.54,0.11),Color("52666a") if i%5 else INK,true)
  panel.rotation.y=a
 bulkhead(room,radius)
 for i in 8:
  var angle:=TAU*i/8
  var radial:=Vector3(sin(angle),0,cos(angle))
  var rib=art.box(room,radial*(radius-0.10)+Vector3.UP*1.27,Vector3(0.11,2.44,0.12),INK)
  rib.rotation.y=angle
  var light_bar=art.box(room,radial*(radius-0.18)+Vector3.UP*1.73,Vector3(0.036,0.32,0.022),Color("e2b57d"),false,true)
  light_bar.rotation.y=angle

 service.build_fixed(room,art,radius)
 mission_deck.build(room,art,service.targets)
 machines.lower(self,room,service.targets)
 # Four recessed inspection covers correspond to the four gravity emitters.
 for i in 4:
  var angle:=deg_to_rad([34,109,251,326][i])
  var radial:=Vector3(sin(angle),0,cos(angle))
  var bay:=Node3D.new();room.add_child(bay);bay.position=radial*(radius-0.14);bay.rotation.y=angle+PI
  art.faceplate(bay,Vector3(0,1.13,0),Vector2(1.35,1.43),0.22,Art.NIGHT)
  art.bezel(bay,Vector3(0,1.13,0.009),Vector2(1.35,1.43),0.22,0.052,Art.COPPER)
  art.finishes.apply(art.faceplate(bay,Vector3(-0.16,1.22,0.024),Vector2(0.80,0.86),0.17,Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
  var port:=Node3D.new();port.position=Vector3(-0.16,1.23,0.054);port.rotation.x=PI/2;bay.add_child(port)
  art.cylinder(port,Vector3.ZERO,0.30,0.042,Art.NIGHT)
  ring(port,Vector3.UP*0.028,0.256,0.016,Art.BRASS)
  machines.emitter_hubs.append(port)
  ring(port,Vector3.UP*0.030,0.173,0.009,Art.ENAMEL)
  oval(port,Vector3.UP*0.032,Vector3(0.22,0.06,0.22),Color("418482"))
  for k in 5:
   art.faceplate(bay,Vector3(0.40,1.47-k*0.093,0.028),Vector2(0.18,0.037),0.015,Art.BRASS if k==0 else Color("556e70"))
  art.faceplate(bay,Vector3(0,0.60,0.027),Vector2(0.76,0.047),0.020,Art.ENAMEL)
 for i in 16:
  var trim:Array[Vector3]=[]
  for j in 9:
   var a:float=TAU*(i+0.12+0.76*j/8.0)/16
   trim.append(Vector3(sin(a)*2.17,0.010,cos(a)*2.17))
  # Both lift thresholds remain clear.
  var p:=Vector2(trim[4].x+room.position.x,trim[4].z+room.position.z)
  if p.distance_to(EXIT_CENTER)>0.99 and p.distance_to(Art.LIFT)>1.08:
   art.tube(room,trim,0.011,Art.BRASS)
 for y in [0.14,1.96,2.46]:
  ring(room,Vector3.UP*y,radius-0.09,0.022,MINT if y==1.96 else Art.BRASS,y==1.96)
 # Shallow seams in the light rail share existing static material batches.
 # They stop before the curved shoulder and clear the lift aperture.
 for side in [-1.,1.]:
  for i in range(-4,5):
   var z:=i*1.13
   if side<0. and absf(z+room.position.z-Art.LIFT.y)<Art.SHAFT_RADIUS+.08:continue
   var span:=sqrt(5.76*5.76-z*z)-.95
   art.box(room,Vector3(side*(.95+span*.5),2.497,z),Vector3(span,.024,.029),INK)
  var end:=2.15 if side<0. else 4.21
  art.box(room,Vector3(side*.948,2.486,(end-5.34)*.5),Vector3(.034,.041,5.34+end),INK)
 var light:=OmniLight3D.new();room.add_child(light)
 light.position.y=2.15;light.light_color=Color("a7cde5");light.light_energy=.26;light.omni_range=5.9
 for z in [-3.3,3.5]:
  var task_light:=OmniLight3D.new();room.add_child(task_light)
  task_light.position=Vector3(0,2.26,z);task_light.light_color=MINT if z<0 else AMBER
  art.work_lamps.append(task_light)
  task_light.light_energy=ShipInterior.WORK_KEY;task_light.omni_range=4.44
  # Recessed bus bars and a ribbed diffuser over each service pool.
  art.box(room,Vector3(0,2.45,z),Vector3(1.94,.078,.36),INK)
  for side in [-1.,1.]:
   art.box(room,Vector3(0,2.401,z+side*.139),Vector3(1.79,.028,.024),Art.BRASS)
   art.box(room,Vector3(side*.869,2.394,z),Vector3(.054,.035,.307),Art.COPPER)
  var diffuser=art.box(room,Vector3(0,2.402,z),Vector3(1.61,.027,.174),MINT if z<0 else AMBER,false,true)
  # Keep the diffuser independent of instrument markings of the same colour.
  diffuser.material_override=diffuser.material_override.duplicate()
  art.diffusers.append(diffuser.material_override)
  for rib in range(-3,4):
   art.box(room,Vector3(.212*rib,2.383,z),Vector3(.012,.021,.25),INK)
 preload("res://scripts/wayfarer_engine.gd").new().build(art,self,room)
 for lamp:Light3D in room.find_children("*","Light3D",true,false):service_lights.append(lamp)
 Art.Trim.mark(ring(self,Vector3(Art.LIFT.x,0.015,Art.LIFT.y),Art.SHAFT_RADIUS+0.035,0.029,Art.BRASS),Art.Trim.HAULER)

func set_exit_height(height:float) -> void:
 exit_lift.position.y=height
 suspension.scale.y=maxf(0.005,Art.LOWER_Y-height)

var readers:Dictionary={}
var offline_panels:Dictionary={}

func sync_devices(slots) -> void:
 for id in readers:readers[id].sync(slots.online(id))
 for id in offline_panels:offline_panels[id].visible=not slots.online(id)
 scope.visible=slots.online("radio-scanner")
 machines.monitor.visible=slots.online("computer")

func mount_reader(id:String,parent:Node3D,at:Vector3) -> Node3D:
 var reader:=preload("cargo_reader.gd").new()
 reader.copy_from(service.reader,parent,at)
 readers[id]=reader
 return reader.slot

func fit_readers() -> void:
 mount_reader("workbench",printer,Vector3(.19,.274,.396))
 mount_reader("refinery",refinery,Vector3(0,.477,.353))
 mount_reader("wardrobe",booth,Vector3(.84,.365,.157)).rotation.z=PI/2
 mount_reader("computer",self,DESK_POS+Vector3(-.454,.60,.322))
 mount_reader("radio-scanner",self,DESK_POS+Vector3(.454,.60,.322))
 # The desk artwork is batched into the cabin. Cover just the unpowered
 # glass, leaving the other instrument and the shared desk trim intact.
 for id in ["computer","radio-scanner"]:
  var cover:=Node3D.new()
  scope.get_parent().add_child(cover)
  cover.position=Vector3(-.441 if id=="computer" else .441,0,.033)
  art.faceplate(cover,Vector3.ZERO,Vector2(.812,.378),.064,Color("0b2229"))
  art.label(cover,"OFFLINE",Vector3(0,0,.008),0,13,AMBER)
  offline_panels[id]=cover;cover.hide()
 for key in machines.panels:
  var pos:=Vector3(0,.105,.828)
  if key.ends_with("-drive"):pos=Vector3(0,.519,.355)
  elif key=="switchboard":pos=Vector3(0,.205,.284)
  elif key=="fuel-loop":pos=Vector3(0,.282,.226)
  mount_reader(key,machines.panels[key],pos)
 mount_reader("buggy-bay",mission_deck.buggy_mount,Vector3(.51,.314,1.651))
 mount_reader("fighter-bay",mission_deck.fighter_mount,Vector3(.51,.314,1.651))

func build_moving(dock:Node3D) -> void:
 add_child(radio_light);radio_light.position=DESK_POS+Vector3(.441,1.238,-.287)
 radio_light.build(art,dock.flight)
 frequency_cursor=art.box(scope,Vector3(0,-.021,.005),Vector3(.004,.207,.004),Art.LAMP,false,true)
 machines.moving(dock)
 service.build_payloads()
 fit_readers()
 mission_deck.build_moving()
 var species_ids:=["glassfin","loach"]
 for i in species_ids.size():
  var plate:=Node3D.new();aquarium.add_child(plate);plate.position=Vector3((2*i-1)*0.66,0.35,0.404)
  art.faceplate(plate,Vector3.ZERO,Vector2(1.02,0.27),0.055,Art.BRASS)
  art.label(plate,"ECHO ORCHARD",Vector3(0,0.065,0.012),0,12,Art.TRIM)
  art.label(plate,preload("res://scripts/shore_catch.gd").SPECIES[species_ids[i]][0],Vector3(0,-0.046,0.012),0,23,Art.NIGHT)
  species_plates[species_ids[i]]=plate;plate.hide()
 lift=AnimatableBody3D.new();lift.sync_to_physics=false;add_child(lift)
 lift.position=Vector3(Art.LIFT.x,0,Art.LIFT.y)
 art.cylinder(lift,Vector3.DOWN*0.077,0.836,0.15,INK)
 for i in 9:
  var z:float=(i-4)*0.114
  art.box(lift,Vector3(0,0.006,z),Vector3(0.79-absf(z)*0.58,0.009,0.024),Art.TRIM)
 for x in [-0.48,0.48]:
  art.box(lift,Vector3(x,0.008,0),Vector3(0.035,0.012,0.46),Art.BRASS)
 ring(lift,Vector3.UP*0.004,0.74,0.012,MINT,true)
 var collision:=CollisionShape3D.new();var disk:=CylinderShape3D.new()
 disk.radius=0.838;disk.height=0.15;collision.shape=disk;collision.position.y=-0.075;lift.add_child(collision)
 exit_lift=AnimatableBody3D.new();exit_lift.sync_to_physics=false;exit_lift.collision_layer=1|preload("res://scripts/ship_exterior.gd").HULL_COLLISION
 exit_lift.position=Vector3(EXIT_CENTER.x,Art.LOWER_Y,EXIT_CENTER.y);dock.add_child(exit_lift)
 art.cylinder(exit_lift,Vector3.DOWN*0.069,EXIT_RADIUS-0.009,0.14,INK)
 ring(exit_lift,Vector3.UP*0.006,0.61,0.018,AMBER,true)
 for z in [-0.21,0.08]:
  art.tube(exit_lift,[Vector3(-0.21,0.012,z+0.095),Vector3(0,0.012,z-0.04),Vector3(0.21,0.012,z+0.095)],0.021,AMBER,true)
 for side in [-1,1]:
  var post=art.box(exit_lift,Vector3(side*0.56,0.41,0.20),Vector3(0.06,0.82,0.07),INK)
  art.box(post,Vector3(0,0.38,0),Vector3(0.077,0.055,0.085),AMBER,false,true)
  art.beam(exit_lift,Vector3(side*0.56,0.78,0.2),Vector3(side*0.56,0.78,-0.20),0.030,Art.BRASS)
 suspension.position=exit_lift.position;dock.add_child(suspension)
 for side in [-1,1]:
  art.cylinder(suspension,Vector3(side*0.56,-0.5,0.20),0.042,1.0,Art.BRASS)
  art.cylinder(suspension,Vector3(side*0.56,-0.18,0.20),0.060,0.36,INK)
 set_exit_height(Art.LOWER_Y)
 var lamp:=OmniLight3D.new();exit_lift.add_child(lamp);service_lights.append(lamp);lamp.position.y=1.7
 lamp.light_color=AMBER;lamp.light_energy=0.65;lamp.omni_range=3.4
 var pad:=CylinderShape3D.new();pad.radius=EXIT_RADIUS-0.009;pad.height=0.14
 var shape:=CollisionShape3D.new();shape.shape=pad;shape.position.y=-0.07;exit_lift.add_child(shape)
 deck_gate.fit(art,lift,0.,Art.LOWER_Y,Art.SHAFT_RADIUS,MINT,false)
 dock_gate.suspension=suspension
 dock_gate.fit(art,exit_lift,Art.LOWER_Y,preload("egregore_flight.gd").GROUND_Y,EXIT_RADIUS,AMBER,true)
 var exterior=preload("ship_exterior.gd")
 for part:GeometryInstance3D in suspension.find_children("*","GeometryInstance3D",true,false):
  part.layers=exterior.CABIN_LAYER|exterior.OWNER_HULL_LAYER
 toolhead=Node3D.new();printer.add_child(toolhead)
 art.box(toolhead,Vector3(0,1.49,0.01),Vector3(0.20,0.15,0.17),Art.TRIM)
 art.cylinder(toolhead,Vector3(0,1.36,0.01),0.022,0.12,Art.BRASS,0.065)
 var probe=art.cylinder(toolhead,Vector3(0,1.13,0.01),0.006,0.30,MINT)
 probe.name="ScanBeam";probe.material_override=art.material(MINT,true);probe.hide()
 for i in DYE_SLOTS.size():
  var insert:=art.box(booth,dye_socket_position(i)+Vector3(0,0,0.024),Vector3(0.068,0.085,0.05),CERAMIC)
  insert.hide();dye_inserts[DYE_SLOTS[i]]=insert
 drape=ShaderMaterial.new();drape.shader=preload("res://shaders/drape.gdshader")
 for side in [-1,1]:
  var surface:=PlaneMesh.new();surface.size=Vector2.ONE;surface.subdivide_width=63;surface.subdivide_depth=1
  var curtain:=MeshInstance3D.new();curtain.mesh=surface;curtain.material_override=drape
  curtain.custom_aabb=AABB(Vector3(-0.86,0,-0.86),Vector3(1.72,2.15,1.72))
  curtain.scale.x=side;booth.add_child(curtain)
 preload("res://scripts/wayfarer_engine.gd").new().moving(self)

func show_specimen(result:Dictionary) -> void:
 var sku:String=result.get("sku","")
 if sku==display_sku:return
 display_sku=sku
 if is_instance_valid(display_model):
  remove_child(display_model);display_model.queue_free();display_model=null
 if sku.is_empty():return
 display_model=Node3D.new();add_child(display_model);display_model.position=SHELF_POS
 var mount:=display_model
 art.cylinder(mount,Vector3.UP*0.014,0.135,0.028,Art.BRASS)
 if result.result_type=="keepsake":
  var copy:=preload("bazaar_stamp/keepsake.gd").place(mount)
  copy.position.y=.028
  copy.rotation.y=PI
  return
 if result.result_type=="plant":
  const Garden=preload("res://scripts/botanical_garden.gd")
  var leaf:=Color("639079")
  var tip:=Vector3(0.028,0.254,-0.018)
  art.cylinder(mount,Vector3.UP*0.071,0.05,0.086,Art.SEA_GLASS,0.035)
  art.cylinder(mount,Vector3.UP*0.116,0.037,0.008,Art.BRASS)
  art.beam(mount,Vector3.UP*0.115,tip,0.005,leaf)
  for side in [-1,1]:
   var blade:=oval(mount,Vector3(side*0.029,0.174+side*0.015,0),Vector3(0.032,0.091,0.024),leaf)
   blade.rotation.z=-side*0.81
  var face:=Node3D.new();mount.add_child(face);face.position=tip;face.scale=Vector3.ONE*0.34
  face.rotation.x=-1.1
  Garden.flower_head(face,Garden.PLANTS.find(sku),true)
 else:
  const Ore=preload("res://scripts/ore_outcrop.gd")
  var stone:=MeshInstance3D.new();mount.add_child(stone)
  var tint:=Color("944e38") if sku=="bauxite" else Color("3f5061")
  stone.mesh=Ore.specimen_mesh(tint)
  var mineral:=StandardMaterial3D.new();mineral.vertex_color_use_as_albedo=true
  stone.material_override=mineral
  stone.position=Vector3(0,0.031,0);stone.rotation.y=PI+0.29;stone.scale=Vector3(0.087,0.15,0.145)
  var trace:=Color("f3bc85") if sku=="bauxite" else Color("adc2db")
  for i in range(1,Ore.SEAM.size()):
   var a:Vector2=Ore.SEAM[i-1];var b:Vector2=Ore.SEAM[i]
   art.beam(mount,stone.transform*Vector3(a.x,a.y,0.316),stone.transform*Vector3(b.x,b.y,0.316),0.003,trace)
 art.batch_static(mount)

func set_fish(stock:Array) -> void:
 # Keep each swimmer across inventory refreshes so a receipt does not rebuild the tank.
 var previous:Dictionary={}
 for node in fish:previous[node.name]=node
 fish.clear()
 for record:Dictionary in stock:
  if record.place!="tank":continue
  var key:=StringName("Fish_"+str(record.id))
  if previous.has(key):
   fish.append(previous[key]);previous.erase(key)
  else:fish.append(make_fish(aquarium,record))
 for node in previous.values():
  aquarium.remove_child(node);node.queue_free()

func make_fish(parent:Node3D,record:Dictionary) -> Node3D:
 var swimmer:=Node3D.new();parent.add_child(swimmer)
 var catch_data=preload("res://scripts/shore_catch.gd")
 var color:Color=catch_data.tint(record)
 preload("res://scripts/scan_target.gd").attach(swimmer,record.species)
 swimmer.name="Fish_"+str(record.id)
 swimmer.scale=Vector3.ONE*(0.55+0.018*catch_data.length_cm(record))
 preload("res://scripts/reef_fish.gd").mount(swimmer,record.species,color)
 return swimmer

func animate(delta: float) -> void:
 time+=delta
 if radio_light.is_inside_tree():radio_light.tick(delta,time)
 if frequency_cursor:frequency_cursor.position.x=.344*sin(time*1.4)
 water.set_shader_parameter("phase",fmod(time*0.38,TAU))
 for i in fish.size():
  # Pair opposite swimmers in each lane, keeping the two crossings at different depths.
  var lane:=i%4
  var phase:float=time*(.31+.022*lane)+lane*1.57+PI*(i/4)
  var span:float=.86-.035*lane
  fish[i].position=Vector3(sin(phase)*span,1.047+.135*lane+.017*sin(phase*2+i),.049+.114*cos(phase))
  fish[i].rotation.y=atan2(.114*sin(phase),span*cos(phase))
  fish[i].rotation.z=.046*cos(phase*2+i)
 toolhead.get_node("ScanBeam").visible=scan>0 or machines.printing
 if scan>0:
  scan=maxf(0,scan-delta)
  toolhead.position.x=0.38*sin((2.4-scan)*TAU/2.4)
 elif machines.printing:toolhead.position.x=0.26*sin(time*2.1)
 else:toolhead.position.x=move_toward(toolhead.position.x,0.0,delta*0.6)
