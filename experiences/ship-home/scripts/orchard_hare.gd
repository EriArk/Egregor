# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A grazing reedhare leaves time-stamped spoor as it crosses the meadow.
const SKU="reedhare"
const HIDE="Reedhare hide"
const SITE=1
const Region=preload("res://scripts/egregore_regions.gd")
const FEED=[Vector3(-6.55,0,16.3),Vector3(-13.96,0,16.1),Vector3(-10.1,0,12.94)]
const COVER=[Vector3(-12.4,0,12.4),Vector3(-6.9,0,12.24)]
const TRAILHEAD=Vector3(-7.81,0,6.5)
const TRACK_SPACING=1.7
const MAX_TRACKS=18
const TRACK_LIFE=105.0
enum State { GRAZE, FORAGE, FLEE, SHELTER }

class Track extends Node3D:
 var key:=""
 var stamp:=0.0
 var heading:=Vector3.ZERO
 var identified:=false

var home:Node
var animal:=Node3D.new()
var head:=Node3D.new()
var trail:=Node3D.new()
var prints:Array[Track]=[]
var tracks:Dictionary[String,Track]={}
var cover_nodes:Array[Node3D]=[]
var near_track:Track
var sequence:=0
var elapsed:=0.0
var day:=-1
var next_day_check:=0
var align_ground:=true
var state:=State.GRAZE
var feed_index:=0
var resting:=0.0
var foot:=Vector3.ZERO
var goal:=Vector3.ZERO
var last_print:=Vector3.ZERO

static func region_name() -> String:
 return Region.NAMES[Region.CONTACTS[Region.BERTH_CONTACT[SITE]].sector]

func configure(scene:Node) -> void:
 home=scene;add_child(trail);add_child(animal)
 preload("res://scripts/scan_target.gd").attach(animal,SKU,Vector3.UP*0.32)
 var mark:=Track.new();trail.add_child(mark)
 var soil:=Color("#684d39")
 for side in [-1,1]:
  var paw:=Vector3(side*0.12,0.023,side*0.05)
  home.garden.oval(mark,paw,Vector3(0.11,0.032,0.21),soil)
  home.garden.oval(mark,paw+Vector3(0,0,0.15),Vector3(0.07,0.026,0.07),soil)
 home.art.batch_static(mark)
 mark.hide();prints.append(mark)
 for i in range(1,MAX_TRACKS):
  var copy:=Track.new();trail.add_child(copy)
  for part in mark.get_children():copy.add_child(part.duplicate())
  copy.hide();prints.append(copy)
 for point:Vector3 in COVER:
  var reeds:=Node3D.new();add_child(reeds);reeds.position=point;cover_nodes.append(reeds)
  for i in 12:
   var angle:=i*2.4
   var base:=Vector3(cos(angle),0,sin(angle))*(0.55+0.12*cos(i))
   var stem:Node3D=home.garden.oval(reeds,base+Vector3.UP*0.28,Vector3(0.08,0.65+0.1*sin(i),0.07),Color("#7e9564"))
   stem.rotation.z=0.22*sin(angle)
   home.garden.oval(reeds,base+Vector3(-0.07*sin(angle),0.59,0),Vector3(0.07,0.18,0.07),Color("#ad8659"))
  home.art.batch_static(reeds)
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
 # Anchor tracks in the grove even when the visitor arrives with another
 # heading. Messages about tracks are already in this local frame.
 global_transform=home.flight.global_transform.translated_local(home.flight.BERTHS[SITE]+Vector3.UP*home.flight.GROUND_Y)
 reset_trail()

func reset_trail() -> void:
 day=home.garden.today();elapsed=0;state=State.GRAZE;resting=18.0
 feed_index=posmod(day,FEED.size());foot=FEED[feed_index];goal=foot
 tracks.clear();near_track=null
 for mark in prints:mark.hide()
 align_ground=true
 var shore=home.region_session.shore
 trail.visible=int(home.store.hunts.get(SKU,{}).get("last",-1))!=day
 if shore.lead and shore.site==SITE:trail.visible=not shore.work.blocked(shore.work.HUNT)
 if not shore.lead or shore.lead==shore.me:
  var herd:int=home.flight.avionics.world.life.town(Region.BERTH_CONTACT[SITE]).herd
  trail.visible=trail.visible and herd>0
  resting=maxf(5.,resting-float(12-herd))
 animal.visible=trail.visible

func ground(point:Vector3) -> Dictionary:
 var at:=to_global(point)
 var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*6,at+Vector3.DOWN*9,home.flight.WALK_LAYER)
 return get_world_3d().direct_space_state.intersect_ray(query)

func ground_at(point:Vector3) -> Vector3:
 var hit:=ground(point)
 return to_local(hit.position) if not hit.is_empty() else point

func leave_track(point:Vector3,direction:Vector3,stamp:float) -> void:
 var mark:=prints[sequence%prints.size()]
 tracks.erase(mark.key);sequence+=1;mark.key="track-%d"%sequence
 var hit:=ground(point)
 var normal:Vector3=global_basis.inverse()*hit.get("normal",Vector3.UP)
 mark.position=to_local(hit.position) if not hit.is_empty() else point
 mark.heading=direction.normalized()
 mark.basis=Basis.looking_at(-mark.heading.slide(normal).normalized(),normal)
 mark.stamp=stamp;mark.identified=false;tracks[mark.key]=mark;mark.show()
 last_print=point

func begin_move(destination:Vector3,mode:State) -> void:
 goal=destination;state=mode
 leave_track(foot,foot.direction_to(goal),elapsed)

func spook(source:=Vector3.INF) -> void:
 if not is_visible_in_tree() or not animal.visible or state==State.FLEE:return
 var shore=home.region_session.shore
 if shore.site==SITE and shore.lead and shore.lead!=shore.me:
  shore.fright+=1;return
 var refuge:Vector3=COVER[0]
 var player:=to_local(source if source.is_finite() else home.walker.global_position)
 # Pick cover away from the disturbance and don't circle back to the same clump.
 for point:Vector3 in COVER:
  if point.distance_to(foot)>1 and (refuge.distance_to(foot)<=1 or point.distance_squared_to(player)>refuge.distance_squared_to(player)):
   refuge=point
 begin_move(refuge,State.FLEE)
 home.notify(preload("game_language.gd").t("A reedhare got away. Look for fresh tracks in the reeds.","field-tools"))

func tick(delta:float) -> void:
 if not visible:return
 if Time.get_ticks_msec()>=next_day_check:
  next_day_check=Time.get_ticks_msec()+1000
  if day!=home.garden.today() or (not trail.visible and not home.region_session.shore.lead and int(home.store.hunts.get(SKU,{}).get("last",-1))!=day and home.flight.avionics.world.life.town(Region.BERTH_CONTACT[SITE]).herd>0):reset_trail()
 if align_ground:
  align_ground=false
  for i in COVER.size():cover_nodes[i].position=ground_at(COVER[i])
  animal.position=ground_at(foot)
  if animal.visible:
   var direction:=TRAILHEAD.direction_to(foot)
   for i in ceili(TRAILHEAD.distance_to(foot)/TRACK_SPACING):
    leave_track(TRAILHEAD+direction*i*TRACK_SPACING,direction,-(TRAILHEAD.distance_to(foot)-i*TRACK_SPACING)/0.8)
 if not animal.visible:return
 var shore=home.region_session.shore
 if shore.site==SITE and shore.lead and shore.lead!=shore.me:
  animal.position=animal.position.lerp(destination,minf(1.,delta*13.))
  return
 elapsed+=delta
 while not tracks.is_empty():
  var oldest:Track=prints[(sequence-tracks.size())%prints.size()]
  if track_age(oldest)<TRACK_LIFE:break
  oldest.hide();tracks.erase(oldest.key)
 var distance:=animal.global_position.distance_to(home.walker.global_position)
 var speed:Vector3=home.walker.velocity
 if distance<4.5 and Vector2(speed.x,speed.z).length()>2.15:spook()
 if state in [State.GRAZE,State.SHELTER]:
  resting-=delta
  head.rotation.x=-0.20 if distance<=3 else 0.24+0.22*sin(elapsed*2.0)
  if resting>0:return
  feed_index=(feed_index+1)%FEED.size()
  begin_move(FEED[feed_index],State.FORAGE)
 var fleeing:=state==State.FLEE
 var heading:=foot.direction_to(goal)
 foot=foot.move_toward(goal,delta*(4.3 if fleeing else 0.78))
 animal.position=ground_at(foot)+Vector3.UP*absf(sin(elapsed*(17 if fleeing else 6)))*(0.15 if fleeing else 0.055)
 animal.rotation.y=atan2(-heading.x,-heading.z);head.rotation.x=-0.14
 if foot.distance_to(last_print)>=TRACK_SPACING:leave_track(foot,heading,elapsed)
 if foot.is_equal_approx(goal):
  state=State.SHELTER if fleeing else State.GRAZE
  resting=12.0 if fleeing else 20.0
  animal.position=ground_at(foot)

func track_age(mark:Track) -> float:return elapsed-mark.stamp

func track_reading(mark:Track,camera:Camera3D) -> String:
 var age:=track_age(mark)
 var freshness:="Fresh" if age<16 else ("Recent" if age<48 else "Old")
 var world_heading:=global_basis*mark.heading
 var bearing:=Vector2(world_heading.dot(camera.global_basis.x),-world_heading.dot(camera.global_basis.z.slide(Vector3.UP).normalized()))
 var sector:=posmod(roundi(atan2(bearing.x,bearing.y)/(PI/4)),8)
 return "Reedhare · %s · %s"%[freshness,["↑ Ahead","↗ Ahead right","→ Right","↘ Back right","↓ Behind","↙ Back left","← Left","↖ Ahead left"][sector]]

func prompt() -> String:
 near_track=null
 if not visible or not animal.visible:return ""
 var player:Vector3=home.walker.global_position
 if state!=State.FLEE and player.distance_to(target())<2.2:
  if home.store.hare_note!="" and int(home.store.hunts.get(SKU,{}).get("last",-1))!=day:return "hare_catch"
  if home.kit.slot!=1:return "hare_observe"
 if home.kit.slot==1:return ""
 var closest:=1.45*1.45
 for mark:Track in tracks.values():
  var distance:=mark.global_position.distance_squared_to(player)
  if distance<closest and track_age(mark)<TRACK_LIFE:
   closest=distance;near_track=mark
 return "hare_tracks" if near_track!=null else ""

func target() -> Vector3:return animal.global_position+Vector3.UP*0.32

func interact(authorized:=false) -> void:
 match prompt():
  "hare_tracks","hare_observe":home.kit.select_slot(1)
  "hare_catch":
   var work=home.region_session.shore.work
   if not authorized and not work.request(work.HUNT):return
   if not work.confirm(work.HUNT):return
   var problem:String=home.keep_sample(SKU,day)
   if problem!="":home.notify(problem);return
   work.finish(work.HUNT);reset_trail();home.notify(preload("game_language.gd").t("The reedhare hide and steak are safely aboard.","field-tools"))

const B=preload("crown_bloom.gd")
var destination:=Vector3.ZERO

func snapshot()->Array:
 if not animal.visible:return []
 var steps=[]
 for n in range(sequence-tracks.size(),sequence):
  var mark=prints[n%MAX_TRACKS]
  steps.append(B.pack(mark.position)+[roundi(atan2(mark.heading.x,mark.heading.z)*1000),roundi(track_age(mark)*10)])
 return [[sequence,state,feed_index,roundi(resting*100),roundi(animal.rotation.y*1000),roundi(head.rotation.x*1000)]+B.pack(animal.position)+B.pack(goal),steps]

func follow(data:Array):
 if data.size()!=2 or not B.integers(data[0],12) or not data[1] is Array or data[1].size()>MAX_TRACKS:return
 var a=data[0]
 if a[0]<data[1].size() or a[1]<0 or a[1]>State.SHELTER or a[2]<0 or a[2]>=FEED.size() or absf(a[3])>2200:return
 if not B.Session.numbers(a.slice(4),8,4000):return
 for mark in data[1]:
  if not B.integers(mark,5) or not B.Session.numbers(mark,5,4000):return
 if home.region_session.shore.work.blocked(3):return
 var changed=state!=int(a[1])
 align_ground=false;animal.show();trail.show()
 sequence=int(a[0]);state=int(a[1]);feed_index=int(a[2]);resting=a[3]*.01
 animal.rotation.y=a[4]*.001;head.rotation.x=a[5]*.001
 destination=B.unpack(a.slice(6,9));goal=B.unpack(a.slice(9));foot=destination;foot.y=0.
 if animal.position.distance_to(destination)>1.2:animal.position=destination
 if changed and state==State.FLEE:home.notify(preload("game_language.gd").t("A reedhare got away. Look for fresh tracks in the reeds.","field-tools"))
 var index=sequence-data[1].size()
 tracks.clear();near_track=null
 for mark in prints:mark.hide()
 for row in data[1]:
  var mark=prints[index%MAX_TRACKS]
  index+=1
  var key="track-%d"%index
  var at=B.unpack(row)
  if mark.key!=key or mark.position.distance_to(at)>.05:
   mark.identified=false;mark.key=key;mark.position=at
   mark.heading=Vector3(sin(row[3]*.001),0,cos(row[3]*.001))
   var normal:Vector3=global_basis.inverse()*ground(at).get("normal",Vector3.UP)
   mark.basis=Basis.looking_at(-mark.heading.slide(normal).normalized(),normal)
  mark.stamp=elapsed-row[4]*.1;tracks[key]=mark;mark.show()
  last_print=at;last_print.y=0.
