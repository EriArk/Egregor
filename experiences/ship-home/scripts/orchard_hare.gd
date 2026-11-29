# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A short walking trail on the level ground beside the orchard landing pad.
const SKU="reedhare"
const HIDE="Reedhare hide"
const SITE=1
const Region=preload("res://scripts/egregore_regions.gd")
const TRAIL=[Vector3(-6,0,9),Vector3(-8,0,12),Vector3(-6,0,15)]
const NEST=Vector3(-5,0,18)
var home:Node
var animal:=Node3D.new()
var head:=Node3D.new()
var trail:=Node3D.new()
var prints:Array[Node3D]=[]
var step:=0
var elapsed:=0.0
var startled:=0.0
var nest:=NEST
var align_ground:=true
var day:=-1
var next_day_check:=0

static func region_name() -> String:
 return Region.NAMES[Region.CONTACTS[Region.BERTH_CONTACT[SITE]].sector]

func configure(scene:Node) -> void:
 home=scene;add_child(trail);add_child(animal)
 var sand:=Color("#bd9674")
 for point:Vector3 in TRAIL:
  var mark:=Node3D.new();trail.add_child(mark);mark.position=point;prints.append(mark)
  for i in 3:
   for side in [-1,1]:
    var paw:=Vector3(side*0.10-i*0.20,0.035,i*0.34+side*0.07)
    home.garden.oval(mark,paw,Vector3(0.12,0.045,0.22),sand.darkened(0.52))
  home.art.batch_static(mark)
 var body:=Node3D.new();animal.add_child(body)
 var fur:=Color("#bf8961")
 home.garden.oval(body,Vector3(0,0.32,0),Vector3(0.51,0.51,0.83),fur)
 for side in [-1,1]:
  home.garden.oval(body,Vector3(side*0.19,0.17,0.15),Vector3(0.26,0.32,0.40),fur.darkened(0.12))
  home.garden.oval(body,Vector3(side*0.13,0.12,-0.29),Vector3(0.10,0.20,0.16),fur)
 home.garden.oval(body,Vector3(0,0.38,0.42),Vector3.ONE*0.21,Color("#efe4c9"))
 home.art.batch_static(body)
 animal.add_child(head);head.position=Vector3(0,0.46,-0.30)
 home.garden.oval(head,Vector3.ZERO,Vector3(0.37,0.35,0.37),fur.lightened(0.12))
 for side in [-1,1]:
  var ear:Node3D=home.garden.oval(head,Vector3(side*0.09,0.29,0.03),Vector3(0.10,0.39,0.085),fur)
  ear.rotation.z=-side*0.23
  home.garden.oval(head,Vector3(side*0.153,0.035,-0.09),Vector3.ONE*0.065,Color("#202726"))
 home.art.batch_static(head)
 hide()

func set_site(site:int) -> void:
 visible=site==SITE
 if not visible:return
 global_position=home.flight.to_global(home.flight.BERTHS[SITE]+Vector3.UP*home.flight.GROUND_Y)
 reset_trail()

func reset_trail() -> void:
 day=home.garden.today();step=0;startled=0.0
 var available:=int(home.store.hunts.get(SKU,{}).get("last",-1))!=day
 align_ground=true
 trail.visible=available;animal.visible=false;animal.position=nest
 for mark in prints:mark.visible=available

func ground_at(point:Vector3) -> Vector3:
 var at:=to_global(point)
 var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*5,at+Vector3.DOWN*8,home.flight.WALK_LAYER)
 var hit:=get_world_3d().direct_space_state.intersect_ray(query)
 return to_local(hit.position) if not hit.is_empty() else point

func tick(delta:float) -> void:
 if not visible:return
 if Time.get_ticks_msec()>=next_day_check:
  next_day_check=Time.get_ticks_msec()+1000
  if day!=home.garden.today():reset_trail()
 if align_ground:
  for i in prints.size():prints[i].position=ground_at(TRAIL[i])
  nest=ground_at(NEST);animal.position=nest;align_ground=false
 if not animal.visible:return
 elapsed+=delta
 var speed:Vector3=home.walker.velocity
 var distance:=animal.global_position.distance_to(home.walker.global_position)
 if startled<=0 and distance<5.2 and Vector2(speed.x,speed.z).length()>2.15:
  startled=2.8;home.notify("Spooked! Wait quietly for the reedhare.")
 if startled>0:
  startled=maxf(0,startled-delta)
  if startled==0 and home.message.begins_with("Spooked!"):home.message_time=0
  animal.position=ground_at(NEST+Vector3(-2,0,2)*sin(PI*startled/2.8))+Vector3.UP*absf(sin(startled*12))*0.18
  animal.rotation.y=2.36 if startled>1.4 else -0.78
 else:
  animal.position=nest;animal.rotation.y=-0.65
  head.rotation.x=0.23+0.22*sin(elapsed*2) if distance>3.0 else -0.20

func prompt() -> String:
 if not visible or not trail.visible or startled>0:return ""
 if home.walker.global_position.distance_to(target())>2.2:return ""
 if step<TRAIL.size():return "hare_tracks"
 return "hare_catch" if home.store.hare_note!="" else "hare_observe"

func target() -> Vector3:
 return prints[step].global_position if step<prints.size() else animal.global_position+Vector3.UP*0.32

func interact() -> void:
 match prompt():
  "hare_tracks":
   prints[step].hide();step+=1
   animal.visible=step==prints.size()
   home.notify("A reedhare. Approach slowly." if animal.visible else "Fresh tracks lead farther into the grass.")
  "hare_observe":home.kit.select_slot(1)
  "hare_catch":
   var problem:String=home.keep_sample(SKU,day)
   if problem!="":home.notify(problem);return
   reset_trail();home.notify("Reedhare hide + steak · hunt saved")
