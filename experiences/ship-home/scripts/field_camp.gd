# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Search=preload("res://scripts/action_planner.gd")
const Trip=preload("res://scripts/field_expedition.gd")
const Service=preload("res://scripts/passenger_service.gd")
const Resident=preload("res://scripts/port_resident.gd")
const Target=preload("res://scripts/scan_target.gd")
const DESK:=Vector3(0,0.72,0.65)
# Sand must be on the camp side of the district quay railing, clear of its scan ray.
const SITES:=[Vector3(-1.8,0,7.4),Vector3(2.38,0,.51),Vector3(-4.7,0,-1.5)]
const HUES:=[Color("#56bbb7"),Color("#de9760"),Color("#eed06e")]
var markers:Array[Node3D]=[]
var people:Node3D
var crew:=""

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
 var shade:=Color("#387f77")
 for side:float in [-1,1]:
  var roof=art.box(self,Vector3(side*0.88,1.89,0),Vector3(1.83,0.07,2.95),shade)
  roof.rotation.z=-side*0.23
  for z:float in [-1.37,1.37]:
   art.beam(self,Vector3(side*1.72,0,z),Vector3(side*1.72,1.70,z),0.035,art.BRASS)
 var floor_color:=Color("#8d735b")
 for i in 12:
  art.box(self,Vector3((i-5.5)*0.30,-0.055,-0.05),Vector3(0.29,0.1,3.12),floor_color)
 art.box(self,DESK,Vector3(1.9,0.09,0.67),art.WALNUT)
 for x:float in [-0.8,0.8]:art.box(self,Vector3(x,0.34,DESK.z),Vector3(0.10,0.68,0.46),art.TRIM)
 field_case(art,self,DESK+Vector3(-0.42,0.05,0))
 # Case bench, slide reader and the radio mast travel with the researchers.
 var instrument:=DESK+Vector3(0.46,0.09,0)
 art.box(self,instrument,Vector3(0.49,0.13,0.36),art.TRIM)
 art.box(self,instrument+Vector3(0,0.16,-0.09),Vector3(0.47,0.26,0.06),art.WALNUT)
 art.box(self,instrument+Vector3(0,0.17,-0.05),Vector3(0.38,0.17,0.018),Color("#80cfba"))
 for i in 4:
  art.box(self,instrument+Vector3(-0.12+0.08*i,0.075,0.09),Vector3(0.054,0.015,0.05),art.BRASS)
 for i in 3:
  art.cylinder(self,Vector3(-0.88+i*0.14,0.82,0.91),0.045,0.14,HUES[i])
 var rack:=Vector3(1.46,0,-1.08)
 field_case(art,self,rack);field_case(art,self,rack+Vector3.UP*0.35)
 art.beam(self,rack+Vector3.RIGHT*0.39,rack+Vector3(0.39,2.34,0),0.025,art.BRASS)
 art.beam(self,rack+Vector3(-0.11,2.13,0),rack+Vector3(0.74,2.29,0),0.018,art.TRIM)
 for side:float in [-1,1]:
  art.beam(self,Vector3(side*1.7,1.68,-1.35),Vector3(side*2.10,0,-1.78),0.012,art.WALNUT)
 art.box(self,Vector3(0,1.69,-1.36),Vector3(2.4,0.27,0.06),art.TRIM)
 art.label(self,"ECHO ORCHARD   /   FIELD LAB",Vector3(0,1.69,-1.32),0,24,art.PAPER)
 art.batch_static(self)
 for i in SITES.size():
  var stand:=Node3D.new();add_child(stand);stand.position=SITES[i]
  art.cylinder(stand,Vector3.UP*0.18,0.09,0.36,art.BRASS)
  art.box(stand,Vector3.UP*0.40,Vector3(0.46,0.09,0.35),art.TRIM)
  art.cylinder(stand,Vector3.UP*0.57,0.075,0.26,HUES[i])
  art.cylinder(stand,Vector3.UP*0.72,0.085,0.045,art.BRASS)
  art.box(stand,Vector3(0,0.89,-0.065),Vector3(0.75,0.13,0.055),art.TRIM)
  for angle:float in [0,PI]:
   art.label(stand,Trip.LABELS[i].to_upper(),Vector3(0,0.89,-0.065+0.032*cos(angle)),angle,16,art.PAPER)
  art.batch_static(stand)
  markers.append(Target.attach(stand,Trip.KEYS[i],Vector3.UP*0.57))

func sync(home) -> void:
 var e:Dictionary=home.flight.avionics.world.expedition
 var inland:bool=e.has("rover")
 position=home.flight.BERTHS[1]+Vector3.UP*home.flight.GROUND_Y+home.flight.coast.SURVEY_FLAT if inland else home.flight.fishing_spots[1]+Vector3(2.4,0,-8)
 visible=home.outside and home.visit_berth()==1 and e.get("phase") in ["field","packed"] and (not inland or e.rover.cargo in ["sampling","samples","camped"])
 if not visible:return
 if markers.is_empty():build(home)
 for i in markers.size():markers[i].get_parent().visible=bool(int(e.need)&(1<<i))
 var id:=Trip.team_id(e)
 if crew==id:return
 crew=id
 for child in people.get_children():people.remove_child(child);child.queue_free()
 for i in Trip.PEOPLE:
  var actor:=Node3D.new();people.add_child(actor)
  actor.position=Vector3(-0.8 if i==0 else 1.18,0,1.34 if i==0 else -0.1)
  actor.rotation.y=2.5 if i==0 else -0.8
  var person:=Service.member(id,Trip.TITLE,i)
  actor.set_meta("traveller",person.id);Resident.dress(actor,person.model,person.uniform,Resident.PASSENGER_HEIGHT)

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
