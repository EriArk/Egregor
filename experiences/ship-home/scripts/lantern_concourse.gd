# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Walking graph in station-local metres. The directory, guides and travellers use the same doors.
const Art=preload("res://scripts/interior.gd")
const LIFT=preload("res://scripts/studio.gd").EXIT_CENTER
const POINTS=[LIFT,Vector2(0,7.6),Vector2(0,13.65),Vector2(0,18.86),Vector2(0,22.38),Vector2(2.70,22.38),
 Vector2(-4.1,18.86),Vector2(-9.3,18.86),Vector2(-12.65,18.86),Vector2(-12.65,16.68),Vector2(-9.3,21.04),Vector2(-12.65,24.05),Vector2(-13.25,26.72),Vector2(4.58,7.15)]
const EDGES=[[0,1],[1,2],[2,3],[3,4],[4,5],[3,6],[6,7],[7,8],[8,9],[7,10],[8,11],[11,12],[1,13]]
const STOPS={"berth":[0,"Ship lift"],"departures":[9,"Passenger lounge"],"port_service":[10,"Shipyard workshop"],"loading_bay":[5,"Freight warehouse"],"mess":[12,"Crew canteen"],"pier":[13,"Ferry pier 02"]}
const WING:=Rect2(-15.8,15.35,11.8,7.02)
const MESS:=Rect2(-15.8,22.36,5.50,6.0)
const STOVE:=Vector3(-13.25,0.77,27.49)
var graph:=AStar2D.new()
var guide:MultiMeshInstance3D
var departure_board:Label3D
var destination:=""
var last_foot:=Vector2.INF

func _init() -> void:
 for i in POINTS.size():graph.add_point(i,POINTS[i])
 for edge:Array in EDGES:graph.connect_points(edge[0],edge[1])

func route(foot:Vector2,stop:String) -> PackedVector2Array:
 # Across the canteen wall the workshop is closer in a straight line. Attach
 # the pedestrian to a corridor on the same side before finding a path.
 var snap:=Vector2.ZERO;var nearest:=INF
 for edge:Array in EDGES:
  var candidate:=Geometry2D.get_closest_point_to_segment(foot,POINTS[edge[0]],POINTS[edge[1]])
  if MESS.has_point(foot)!=MESS.has_point(candidate):continue
  var gap:=foot.distance_squared_to(candidate)
  if gap<nearest:nearest=gap;snap=candidate
 var end:int=STOPS[stop][0]
 var best:=PackedVector2Array()
 var cost:=INF
 for edge:Array in EDGES:
  if Geometry2D.get_closest_point_to_segment(snap,POINTS[edge[0]],POINTS[edge[1]]).distance_squared_to(snap)>0.0001:continue
  for node:int in edge:
   var path:=graph.get_point_path(node,end)
   var distance:=snap.distance_to(path[0])
   for i in range(1,path.size()):distance+=path[i-1].distance_to(path[i])
   if distance>=cost:continue
   cost=distance;best=path
 var result:=PackedVector2Array([foot])
 if foot.distance_to(snap)>0.05:result.append(snap)
 for step:Vector2 in best:
  if result[-1].distance_to(step)>0.05:result.append(step)
 return result

func track(stop:String) -> void:
 destination=stop;last_foot=Vector2.INF
 if guide:guide.hide()

func guide_walk(local:Vector3) -> void:
 if destination=="":return
 var foot:=Vector2(local.x,local.z)
 if foot.distance_to(POINTS[STOPS[destination][0]])<0.78:track("");return
 if foot.distance_squared_to(last_foot)<0.25:return
 last_foot=foot
 if not guide:
  guide=MultiMeshInstance3D.new()
  var chip:=BoxMesh.new();chip.size=Vector3(0.11,0.025,0.32)
  var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("ffce78");chip.material=mat
  var mesh:=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D;mesh.mesh=chip;mesh.instance_count=64
  guide.multimesh=mesh;guide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(guide)
 var path:=route(foot,destination);var count:=0
 for i in range(1,path.size()):
  var delta:=path[i]-path[i-1];var steps:=ceili(delta.length()/0.80)
  for j in steps:
   if count>=64:break
   var p:=path[i-1].lerp(path[i],(j+0.5)/steps)
   guide.multimesh.set_instance_transform(count,Transform3D(Basis(Vector3.UP,atan2(delta.x,delta.y)),Vector3(p.x,0.052,p.y)));count+=1
 guide.multimesh.visible_instance_count=count;guide.visible=count>0

func build(r,flight) -> void:
 var trim:=Color("335557");var timber:=Color("995e43");var cream:=Color("dad5be");var brass:=Art.BRASS
 r.block(Vector3(-9.9,-0.15,18.86),Vector3(11.82,0.30,7.02),Color("58706d"),true)
 r.block(Vector3(-9.9,2.6,18.86),Vector3(11.82,0.18,7.02),trim,true)
 r.block(Vector3(-15.81,1.28,18.86),Vector3(0.18,2.56,7.03),cream,true)
 for z in [15.36,22.36]:
  var spans:Array=[[ -15.8,-4.0]] if z<18 else [[-15.8,-13.78],[-11.52,-4.0]]
  for span:Array in spans:
   var x:float=(span[0]+span[1])/2;var width:float=span[1]-span[0]
   r.block(Vector3(x,0.45,z),Vector3(width,0.9,0.20),trim,true)
   r.block(Vector3(x,2.24,z),Vector3(width,0.68,0.20),cream,true)
   var pane=r.block(Vector3(x,1.4,z),Vector3(width,1.0,0.10),cream,true,false,true)
   var glass:=StandardMaterial3D.new();glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.albedo_color=Color(0.21,0.45,0.42,0.27)
   pane.mesh=pane.mesh.duplicate();pane.mesh.surface_set_material(0,glass);pane.material_override=null
   for edge in [-1,1]:r.block(Vector3(x+edge*(width/2-0.08),1.4,z),Vector3(0.12,1.1,0.21),brass)
 for z in [16.35,21.37]:r.block(Vector3(-4.13,1.28,z),Vector3(0.24,2.56,2.06),cream,true)
 for x in [-13.8,-9.5,-5.8]:r.block(Vector3(x,2.47,18.86),Vector3(1.62,0.06,0.24),r.GLOW,false,true)
 for x in [-14.8,-11.1]:
  r.block(Vector3(x,0.22,16.11),Vector3(1.48,0.39,0.61),Color("537c73"),true)
  r.block(Vector3(x,0.52,15.86),Vector3(1.51,0.48,0.13),timber,true)
 r.block(Vector3(-12.65,0.49,15.99),Vector3(0.91,0.94,0.34),trim,true)
 r.art.label(r,"DEPARTURES",Vector3(-12.65,0.69,16.18),0,22,Art.PAPER)
 r.block(Vector3(-9.3,0.35,21.88),Vector3(3.4,0.70,0.72),trim,true)
 r.block(Vector3(-9.3,0.73,21.88),Vector3(3.48,0.07,0.78),timber,true)
 for i in 4:
  r.art.cylinder(r,Vector3(-10.62+i*0.32,0.85,21.93),0.105,0.18,brass)
 r.block(Vector3(-8.30,0.96,21.97),Vector3(0.78,0.42,0.13),trim)
 r.art.label(r,"WORK ORDERS",Vector3(-8.3,0.97,21.89),PI,19,Art.PAPER)
 r.art.label(r,"PASSENGER LOUNGE",Vector3(-12.65,2.2,15.48),0,38,trim)
 r.art.label(r,"SHIPYARD  /  WORKSHOP",Vector3(-9.3,2.20,22.24),PI,35,trim)
 r.block(Vector3(-4.08,2.29,18.86),Vector3(0.24,0.44,2.92),trim)
 r.art.label(r,"LOUNGE   /   WORKSHOP",Vector3(-3.94,2.29,18.86),PI/2,24,Art.PAPER)
 r.art.label(r,"BERTH 01   /   FREIGHT",Vector3(-4.22,2.29,18.86),-PI/2,25,Art.PAPER)
 for z in [18.03,19.69]:r.block(Vector3(-9.55,0.014,z),Vector3(10.7,0.018,0.045),brass)
 r.light(Vector3(-12,2.45,17.4),Vector3(-12,0,16.1),Color("ffe1a8"),2.2,5)
 r.light(Vector3(-9.1,2.41,20.1),Vector3(-9.1,0,21.9),Color("bae6de"),2.1,5)
 flight.solid(r.position+Vector3(-9.9,1.22,18.86),Vector3(11.8,2.85,7.02))
 # Rail-station timetable and baggage at the far end of the public corridor.
 r.block(Vector3(-15.65,1.39,17.89),Vector3(0.22,1.18,3.62),Art.WALNUT)
 r.block(Vector3(-15.51,1.39,17.89),Vector3(0.07,0.99,3.43),trim)
 r.art.label(r,"LANTERN    /    DEPARTURES",Vector3(-15.46,1.70,17.89),PI/2,26,Art.PAPER)
 departure_board=Label3D.new();departure_board.position=Vector3(-15.45,1.33,17.89);departure_board.rotation.y=PI/2
 departure_board.pixel_size=0.0036;departure_board.font_size=24;departure_board.outline_size=0;departure_board.modulate=Color("f8cd81")
 add_child(departure_board)
 for i in 3:
  var at:=Vector3(-15.17,0.24,19.9+i*0.47)
  r.block(at,Vector3(0.42,0.48,0.4),[timber,Color("638883"),brass][i],true)
  r.block(at+Vector3.UP*0.25,Vector3(0.14,0.06,0.07),trim)
 # Bench vise, tool drawers and suspended task lighting along the working face.
 r.block(Vector3(-9.20,0.84,21.89),Vector3(0.49,0.11,0.35),brass)
 for dx in [-0.11,0.11]:r.block(Vector3(-9.20+dx,0.97,21.9),Vector3(0.09,0.17,0.25),trim)
 for x in [-10.55,-9.92,-9.29]:
  r.block(Vector3(x,0.42,21.50),Vector3(0.56,0.30,0.034),timber)
  r.block(Vector3(x,0.48,21.465),Vector3(0.26,0.034,0.035),brass)
 for x in [-10.45,-8.3]:r.art.beam(r,Vector3(x,2.48,21.45),Vector3(x,2.04,21.45),0.026,brass)
 r.block(Vector3(-9.38,2.02,21.44),Vector3(2.30,0.13,0.25),trim)
 r.block(Vector3(-9.38,1.94,21.44),Vector3(2.15,0.032,0.19),r.GLOW,false,true)
 build_canteen(r,flight)

func build_canteen(r,flight) -> void:
 var wall:=Color("d6c8a9");var spruce:=Color("436c60");var timber:=Color("996f4c")
 r.block(Vector3(-13.05,-0.15,25.36),Vector3(5.52,0.30,6.05),Color("79685b"),true)
 r.block(Vector3(-13.05,2.46,25.36),Vector3(5.58,0.18,6.06),spruce,true)
 for x in [-15.79,-10.31]:r.block(Vector3(x,1.19,25.36),Vector3(0.16,2.38,6.03),wall,true)
 r.block(Vector3(-13.04,1.19,28.32),Vector3(5.55,2.38,0.16),wall,true)
 r.block(Vector3(-12.65,2.22,22.36),Vector3(2.36,0.41,0.23),spruce)
 r.art.label(r,"CREW CANTEEN",Vector3(-12.65,2.22,22.23),PI,26,Art.PAPER)
 r.block(STOVE+Vector3(0,-0.43,0),Vector3(3.2,0.69,0.85),spruce,true)
 r.block(STOVE,Vector3(3.28,0.09,0.91),timber,true)
 for x in [-14.12,-13.65]:
  r.art.cylinder(r,Vector3(x,0.88,27.49),0.18,0.14,Art.BRASS)
  r.art.cylinder(r,Vector3(x,0.976,27.49),0.18,0.052,Art.ENAMEL)
 r.block(Vector3(-12.13,0.88,27.52),Vector3(0.46,0.22,0.43),Art.ENAMEL)
 r.block(Vector3(-13.3,1.30,28.12),Vector3(3.9,0.08,0.28),timber)
 for i in 8:r.art.cylinder(r,Vector3(-14.63+i*0.34,1.43,28.07),0.09,0.18,[Art.ENAMEL,spruce,timber][i%3])
 for z in [24.15,25.84]:
  r.block(Vector3(-14.97,0.51,z),Vector3(1.11,0.075,0.69),timber,true)
  r.block(Vector3(-14.97,0.24,z),Vector3(0.21,0.48,0.29),spruce,true)
  for offset in [-0.52,0.52]:r.block(Vector3(-15.07,0.19,z+offset),Vector3(0.90,0.36,0.32),spruce,true)
 r.block(Vector3(-13.05,2.31,25.26),Vector3(1.36,0.10,0.23),r.GLOW,false,true)
 r.light(Vector3(-13.3,2.23,25.6),Vector3(-13.5,0,26.1),Color("ffdfb5"),2.1,5)
 flight.solid(r.position+Vector3(-13.05,1.16,25.36),Vector3(5.50,2.70,6.0))
 # Reachable tray, splashback, ribbed cupboard fronts and a softly lit serving rail.
 r.block(Vector3(-13.10,1.01,28.14),Vector3(3.8,0.45,0.06),spruce)
 for x in [-14.37,-13.66,-12.95,-12.24]:
  r.block(Vector3(x,0.41,27.05),Vector3(0.61,0.48,0.045),timber)
  r.block(Vector3(x+0.16,0.51,27.016),Vector3(0.13,0.035,0.040),Art.BRASS)
 for i in 3:
  r.art.cylinder(r,Vector3(-14.96,0.575+i*0.025,25.86),0.16,0.025,Art.ENAMEL)
 for z in [24.0,26.45]:
  r.art.cylinder(r,Vector3(-15.30,1.81,z),0.22,0.13,Art.BRASS)
  r.art.cylinder(r,Vector3(-15.30,1.72,z),0.19,0.07,r.GLOW)
 r.art.label(r,"GALLEY",Vector3(-13.16,1.76,28.19),PI,38,spruce)

func show_departure(world,run:Dictionary) -> void:
 var text:="Awaiting next service"
 if not run.is_empty():text="%s\n%d seats   /   boarding"%[world.R.CONTACTS[run.dest].name,run.seats]
 if run.get("public_pier",false):text="%s\nWillow  /  Pier 02"%world.R.CONTACTS[run.dest].name
 if departure_board.text!=text:departure_board.text=text
