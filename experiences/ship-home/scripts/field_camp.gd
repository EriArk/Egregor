# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Search=preload("res://scripts/action_planner.gd")
const Trip=preload("res://scripts/field_expedition.gd")
const Service=preload("res://scripts/passenger_service.gd")
const Resident=preload("res://scripts/port_resident.gd")
const Target=preload("res://scripts/scan_target.gd")
const Badges=preload("expedition_duty/badges.gd")
const Reaction=preload("field_meals/reaction.gd")
const DESK:=Vector3(0,0.72,0.65)
# Sand must be on the camp side of the district quay railing, clear of its scan ray.
const SITES:=[Vector3(-1.8,0,7.4),Vector3(2.38,0,.51),Vector3(-4.7,0,-1.5)]
const HUES:=[Color("#56bbb7"),Color("#de9760"),Color("#eed06e")]
var markers:Array[Node3D]=[]
var people:Node3D
var crew:=""
var _meal:Reaction

func _ready() -> void:
 set_process(false)

# Explicitly triggered by a successful order only. sync never starts a meal.
func serve(home,team:String,dishes:Array) -> void:
 if not is_inside_tree() or not is_visible_in_tree():return
 if _meal:
  if _meal.current(self,home):return
  _end_meal()
 var reaction:=Reaction.new()
 if reaction.prepare(self,home,team,dishes):
  _meal=reaction
  set_process(true)

func serving() -> bool:
 return _meal!=null

func _process(dt:float) -> void:
 if _meal and not _meal.step(self,dt):_end_meal()

func _end_meal() -> void:
 if not _meal:return
 set_process(false)
 _meal.clear()
 _meal=null

func _notification(what:int) -> void:
 if what==NOTIFICATION_VISIBILITY_CHANGED and _meal and not is_visible_in_tree():_end_meal()

func _exit_tree() -> void:
 _end_meal()

static func field_case(art,parent,at:Vector3) -> Node3D:
 var node:=Node3D.new();parent.add_child(node);node.position=at
 art.box(node,Vector3.UP*0.16,Vector3(0.72,0.32,0.40),Color("#284850"))
 for x:float in [-0.24,0.24]:
  art.box(node,Vector3(x,0.17,0),Vector3(0.05,0.35,0.42),art.BRASS)
 art.beam(node,Vector3(-0.12,0.41,0),Vector3(0.12,0.41,0),0.024,art.WALNUT)
 for x:float in [-0.12,0.12]:art.beam(node,Vector3(x,0.31,0),Vector3(x,0.41,0),0.018,art.BRASS)
 art.label(node,"FIELD  /  02",Vector3(0,0.18,0.205),0,16,art.PAPER)
 return node

func build(home) -> void:
 var art=home.art
 people=Node3D.new();add_child(people)
 # Keep the furnished camp out of startup and of uncommissioned visits.
 var lab:Node3D=load("res://assets/pier03/camp/lab.scn").instantiate()
 add_child(lab)
 var field:=preload("res://assets/pier03/ferry/field.res")
 var paint:=ShaderMaterial.new()
 paint.shader=preload("res://assets/pier03/ferry/paint.gdshader")
 paint.set_shader_parameter("field",field)
 var fabric:=ShaderMaterial.new()
 fabric.shader=preload("res://assets/pier03/camp/canvas.gdshader")
 fabric.set_shader_parameter("field",field)
 var glass:=StandardMaterial3D.new()
 glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glass.albedo_color=Color(.52,.85,.91,.18)
 glass.roughness=.09
 glass.metallic=.22
 for part:MeshInstance3D in lab.find_children("*","MeshInstance3D",true,false):
  part.material_override=glass if part.name.ends_with("Glass") else fabric if part.name==&"Canvas" else paint
  part.visibility_range_end=100. if part.get_parent()==lab else 55.
 var lamp:=OmniLight3D.new()
 lamp.light_color=Color("ffcc89")
 lamp.light_energy=.89
 lamp.omni_range=2.31
 lamp.light_specular=.32
 lamp.distance_fade_enabled=true
 lamp.distance_fade_begin=17.
 lamp.distance_fade_length=9.
 lamp.position=Vector3(0,1.86,.596)
 lab.add_child(lamp)
 art.label(lab,"ECHO ORCHARD   /   FIELD LAB",Vector3(0,1.69,-1.299),0,24,art.PAPER)
 for at:Vector3 in [DESK+Vector3(-.42,.05,-.062),Vector3(1.39,.017,-1.03),Vector3(1.39,.374,-1.03)]:
  art.label(lab,"FIELD  /  02",at+Vector3(0,.153,.226),0,12,art.PAPER)
 for i in SITES.size():
  var stand:Node3D=lab.get_node("Sample%d"%i)
  stand.position=SITES[i]
  for angle:float in [0,PI]:
   art.label(stand,Trip.LABELS[i].to_upper(),Vector3(0,.89,-.065+.053*cos(angle)),angle,16,art.PAPER)
  markers.append(Target.attach(stand,Trip.KEYS[i],Vector3.UP*.57))

func sync(home) -> void:
 var e:Dictionary=home.flight.avionics.world.expedition
 var inland:bool=e.has("rover")
 position=home.flight.BERTHS[1]+Vector3.UP*home.flight.GROUND_Y+home.flight.coast.SURVEY_FLAT if inland else preload("pier03/plan.gd").camp(home.flight)
 visible=home.outside and home.visit_berth()==1 and e.get("phase") in ["field","packed"] and (not inland or e.rover.cargo in ["sampling","samples","camped"])
 if _meal and not _meal.current(self,home):_end_meal()
 if not visible:return
 if markers.is_empty():build(home)
 for i in markers.size():markers[i].get_parent().visible=bool(int(e.need)&(1<<i))
 var id:=Trip.team_id(e)
 if crew==id:
  Badges.refresh(self,e)
  return
 crew=id
 for child in people.get_children():people.remove_child(child);child.queue_free()
 for i in Trip.PEOPLE:
  var actor:=Node3D.new();people.add_child(actor)
  actor.position=Vector3(-0.8 if i==0 else 1.18,0,1.34 if i==0 else -0.1)
  actor.rotation.y=2.5 if i==0 else -0.8
  var person:=Service.member(id,Trip.TITLE,i)
  actor.set_meta("traveller",person.id);Resident.dress(actor,person.model,person.uniform,Resident.PASSENGER_HEIGHT)
 Badges.refresh(self,e)

func at_desk(home) -> bool:
 return visible and to_local(home.walker.global_position).distance_to(DESK)<1.9

# Build a field itinerary from the readings the lab requested and those already taken.
# The cost includes the walk back to the case desk after the last instrument.
static func survey_plan(position_in_camp:Vector3,need:int,samples:int) -> Array:
 var desk:=SITES.size()
 var start:=desk+1
 var points:=SITES.duplicate()
 points.append(DESK);points.append(position_in_camp)
 var ops:Array=[]
 for i in SITES.size():
  var bit:=1<<i
  if (need & bit) and not (samples & bit):
   ops.append(Search.work(i,0,bit,["scan",i]))
 for at in points.size():
  for to in desk+1:
   if at==to:continue
   if to!=desk and ((need & ~samples) & (1<<to))==0:continue
   ops.append(Search.travel(at,to,points[at].distance_to(points[to]),"walk"))
 var sealed:=1<<SITES.size()
 ops.append(Search.work(desk,need,sealed,["pack",desk]))
 return Search.plan(Vector2i(start,samples),desk,sealed,ops).get("actions",[])
