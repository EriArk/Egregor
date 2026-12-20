# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Walking graph in station-local metres. The directory, guides and travellers use the same doors.
const West=preload("res://scripts/lantern/west.gd")
const Kit=preload("res://scripts/lantern/kit.gd")
const LIFT_EXIT:=Vector2(-2.91,17.88)
const ORRERY:=Vector2(.44,17.37)
const SALON_CENTER:=Vector2(-.965,17.327)
# Safe corners of the two upper aisles. The orrery and the lift shaft both
# obstruct straight sight lines from the telescope and the far tables.
const SALON_PATH=[LIFT_EXIT,Vector2(-4.48,17.88),Vector2(-4.48,14.5),Vector2(-1.34,14.5),
 Vector2(-1.34,17.88),Vector2(-1.34,15.79),Vector2(2.13,15.79),Vector2(2.13,19.03),Vector2(-1.34,19.03)]
const LIFT=preload("res://scripts/studio.gd").EXIT_CENTER
const POINTS=[LIFT,Vector2(0,7.6),Vector2(0,13.65),Vector2(0,18.86),Vector2(0,22.38),Vector2(2.70,22.38),
 Vector2(-4.1,18.86),Vector2(-9.3,18.86),Vector2(-12.65,18.86),Vector2(-12.65,16.68),Vector2(-9.3,21.04),Vector2(-12.65,24.05),Vector2(-13.25,26.72),Vector2(4.58,7.15)]
const EDGES=[[0,1],[1,2],[2,3],[3,4],[4,5],[3,6],[6,7],[7,8],[8,9],[7,10],[8,11],[11,12],[1,13]]
const STOPS={"berth":[0,"Ship lift"],"departures":[9,"Passenger lounge"],"port_service":[10,"Shipyard workshop"],"loading_bay":[5,"Freight warehouse"],"mess":[12,"Crew canteen"],"pier":[13,"Ferry pier 02"]}
const WING:=Rect2(-15.8,15.35,11.8,7.02)
const MESS:=Rect2(-15.8,22.36,5.50,6.0)
const STOVE:=Vector3(-13.25,0.77,27.49)
var graph:=AStar2D.new()
var salon:AStar2D
var last_upper:=false
var guide:MultiMeshInstance3D
var departure_board:Label3D
var destination:=""
var last_foot:=Vector2.INF

func _init() -> void:
 for i in POINTS.size():graph.add_point(i,POINTS[i])
 for edge:Array in EDGES:graph.connect_points(edge[0],edge[1])

func route(foot:Vector2,stop:String) -> PackedVector2Array:
 if salon and foot.x< -15.8:
  # Lead the pilot back through the music room arch, not through
  # the display board behind it. Keep both sides of the grand clear.
  var path:=PackedVector2Array([foot])
  if foot.y<17.74:
   var passage_x:=-22.17 if foot.x< -20.48 else -19.29
   if foot.y<15.98:path.append(Vector2(passage_x,minf(foot.y,15.21)))
   path.append(Vector2(passage_x,18.42))
  path.append(Vector2(clampf(path[-1].x,-22.28,-16.41),20.923))
  path.append(Vector2(-14.22,20.923))
  path.append_array(_ground_path(POINTS[8],stop))
  return path
 # The little rooms are reached from arrivals only. Snapping to the visually
 # nearest edge in the airlock would send the player through a solid wall.
 if salon and absf(foot.x)>1.85 and absf(foot.x)<4.2 and foot.y>9.5 and foot.y<13.48:
  var door_x:=2.96*signf(foot.x)
  var lead:=PackedVector2Array([foot])
  if foot.y<12.32 or (foot.y<12.75 and absf(foot.x-door_x)>.36):
   lead.append(Vector2(door_x,clampf(foot.y,12.32,12.5)))
  lead.append(Vector2(door_x,POINTS[2].y))
  lead.append_array(_ground_path(POINTS[2],stop))
  return lead
 return _ground_path(foot,stop)

func _ground_path(foot:Vector2,stop:String) -> PackedVector2Array:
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

func _window_aisle(foot:Vector2) -> PackedVector2Array:
 # The four quarters mirror each other. If the pilot squeezed behind a
 # table, take the gap by the window before crossing into the central aisle.
 var path:=PackedVector2Array([foot])
 var q:=foot-SALON_CENTER
 var side:=Vector2(-1. if q.x<0. else 1.,-1. if q.y<0. else 1.)
 var p:=q.abs()
 if p.y>4.44:
  if p.y>5.78 and p.x<3.86 and (p.x>1.075 or p.y>6.16):
   path.append(SALON_CENTER+side*Vector2(p.x,6.48))
   p.x=.886
   path.append(SALON_CENTER+side*Vector2(p.x,6.48))
  # Round the planter on whichever side the pilot approached it.
  elif p.x>4.576 and (p.x>5.06 or p.x-4.576>p.y-5.371):
   path.append(SALON_CENTER+side*Vector2(maxf(5.1,p.x),p.y))
   path.append(SALON_CENTER+side*Vector2(maxf(5.1,p.x),4.44))
  elif p.y>5.37 and p.x>=3.86:
   path.append(SALON_CENTER+side*Vector2(p.x,5.96))
   p.x=4.
   path.append(SALON_CENTER+side*Vector2(p.x,5.96))
  path.append(SALON_CENTER+side*Vector2(minf(4.,p.x),4.44))
 elif p.x>4.:
  if p.x>4.88 and p.y>1.32 and p.y<4.16:
   p.y=1.18 if p.y<2.75 else 4.36
   path.append(SALON_CENTER+side*Vector2(5.50,p.y))
  path.append(SALON_CENTER+side*Vector2(4.,p.y))
 return path

func _upper_path(foot:Vector2) -> PackedVector2Array:
 if foot.distance_to(Kit.SHAFT)<Kit.HALF_SHAFT:return PackedVector2Array([foot,LIFT_EXIT])
 var path:=_window_aisle(foot)
 foot=path[-1]
 var best:=PackedVector2Array([LIFT_EXIT])
 var cost:=INF
 # Pick the shortest clear approach from the current chair or instrument.
 for i in SALON_PATH.size():
  var p:Vector2=SALON_PATH[i]
  var shaft:=Geometry2D.get_closest_point_to_segment(Kit.SHAFT,foot,p)
  if shaft.distance_to(Kit.SHAFT)<minf(1.51,foot.distance_to(Kit.SHAFT))-.0001:continue
  var hub:=Geometry2D.get_closest_point_to_segment(ORRERY,foot,p)
  if hub.distance_to(ORRERY)<minf(1.28,foot.distance_to(ORRERY))-.0001:continue
  var section:=salon.get_point_path(i,0)
  var length:=foot.distance_to(p)
  for j in range(1,section.size()):length+=section[j-1].distance_to(section[j])
  if length>=cost:continue
  best=section;cost=length
 path.append_array(best)
 return path

func track(stop:String) -> void:
 destination=stop;last_foot=Vector2.INF
 if guide:guide.hide()

func guide_walk(local:Vector3) -> void:
 if destination=="":return
 var foot:=Vector2(local.x,local.z)
 var upper:=salon!=null and local.y>=2.9
 if not upper and salon and local.y>.16 and foot.distance_to(Kit.SHAFT)<1.18:
  if guide:guide.hide()
  last_foot=Vector2.INF
  return
 # Reaching the upper lift only finishes this leg. Keep the destination even
 # at the same x/z as a service counter until the pilot is back downstairs.
 if not upper and foot.distance_to(POINTS[STOPS[destination][0]])<0.78:track("");return
 if last_upper==upper and foot.distance_squared_to(last_foot)<0.25:return
 last_foot=foot;last_upper=upper
 if not guide:
  guide=MultiMeshInstance3D.new()
  var chip:=BoxMesh.new();chip.size=Vector3(0.11,0.025,0.32)
  var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("ffce78");chip.material=mat
  var mesh:=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D;mesh.mesh=chip;mesh.instance_count=64
  guide.multimesh=mesh;guide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(guide)
 var path:=_upper_path(foot) if upper else route(foot,destination)
 var height:=0.052+(Kit.SALON if upper else 0.)
 var count:=0
 for i in range(1,path.size()):
  var delta:=path[i]-path[i-1];var steps:=ceili(delta.length()/0.80)
  for j in steps:
   if count>=64:break
   var p:=path[i-1].lerp(path[i],(j+0.5)/steps)
   guide.multimesh.set_instance_transform(count,Transform3D(Basis(Vector3.UP,atan2(delta.x,delta.y)),Vector3(p.x,height,p.y)));count+=1
 guide.multimesh.visible_instance_count=count;guide.visible=count>0

func build(r,flight) -> void:
 # The other ports only instantiate the shared ground return trail.
 salon=AStar2D.new()
 for i in SALON_PATH.size():salon.add_point(i,SALON_PATH[i])
 for e:Array in [[0,1],[1,2],[2,3],[3,5],[5,4],[4,0],[5,6],[6,7],[7,8],[8,4],[8,0]]:
  salon.connect_points(e[0],e[1])
 West.build(self,r,flight)

func show_departure(world,run:Dictionary) -> void:
 var text:="Awaiting next service"
 if not run.is_empty():text="%s\n%d seats   /   boarding"%[world.R.CONTACTS[run.dest].name,run.seats]
 if run.get("public_pier",false):text="%s\nWillow  /  Pier 02"%world.R.CONTACTS[run.dest].name
 if departure_board.text!=text:departure_board.text=text
