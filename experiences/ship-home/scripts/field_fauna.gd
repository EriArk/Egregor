# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the nearest foraging ground needs animated bodies. Ship Home supplies
## climate, terrain and scan markers. The SDK owns appearance and behaviour.
const Habitat=preload("res://addons/avatar/fauna/habitat.gd")
const Species=preload("field_species.gd")
const Genome=preload("res://addons/avatar/fauna/genome.gd")
const Target=preload("scan_target.gd")
const Dig=preload("cluster_fields.gd")
const Ark=preload("ruin_ark.gd")
const LABELS=Species.LABELS
const RANGES={
 "fen":["spider","snake"],"orchard":["fox","crow"],"autumn":["crow","fox"],
 "reed":["snake","crow"],"prism":["spider","snake"],
 "steppe":["crow","snake"],"ember":["spider","crow"],
 "canopy":["fox","crow"],"reef":["fish","spider"]}
const COLORS={
 "fox":["e45739","ffda75"],"crow":["4b5092","ffe089"],
 "spider":["854976","83fff5"],"snake":["267972","ddff84"],"fish":["399bd6","ffa7de"]}
const Ranges=preload("wild_ranges.gd")
const RANGE_LIMIT=16
var ranges:Ranges
var territories:={}
var group:Habitat
var berth:=-1
var tier:=-1
var visits:=0
var wait:=0.
var grid_id:=""
var unavailable_sites:={}
var stocks:={}
var clock:=0.
var markers:Array[Marker3D]=[]
var pods:Array[MeshInstance3D]=[]
const LIMIT=36
var cut_serial:=0
var cut_lane:=-1
var cut_until:=0
var cut_events:={}
var journeys:=[]

func remember()->Dictionary:
 var data:=group.food.sample(clock,visits)
 data.life=group.ecology.pack()
 return data

# Save a bounded set of visited meadows with the character. No wall-clock
# offline rewards or touching untrusted paths from save keys.
func archive()->Dictionary:
 var records:=stocks.duplicate()
 if group:records[grid_id]=remember()
 while records.size()>LIMIT:records.erase(records.keys()[0])
 var result:={}
 for key:String in records:
  if not key.contains("/land/"):continue
  var data:Dictionary=records[key]
  var percent:=[]
  for n in data.stock:percent.append(roundi(100.*n))
  var bugs:=[]
  for n in data.insects:bugs.append(roundi(100.*n))
  result[key]=[percent,data.life,clampi(roundi(clock-data.time),0,300),bugs]
 return result

static func validated(source:Variant)->Dictionary:
 var result:={}
 if not source is Dictionary or source.size()>LIMIT:return result
 for key in source:
  var row:Variant=source[key]
  if not key is String or key.length()>128 or not key.contains("/land/"):continue
  if not row is Array or row.size()!=4 or not B.integers(row[0],7) or row[0].min()<0 or row[0].max()>100:continue
  if not B.integers(row[3],7) or row[3].min()<0 or row[3].max()>100:continue
  if not B.integers([row[2]],1) or row[2]<0 or row[2]>300:continue
  if Habitat.Ecology.valid(row[1],2,7) or Habitat.Ecology.valid(row[1],3,7):result[key]=row
 return result

func range_archive()->Dictionary:
 var records:=territories.duplicate()
 if ranges and ranges.initialized:records[ranges.model.key]=[ranges.model.snapshot(),clock]
 while records.size()>RANGE_LIMIT:records.erase(records.keys()[0])
 var result:={}
 for key in records:
  result[key]=[records[key][0],clampi(roundi(clock-records[key][1]),0,180)]
 return result

static func valid_ranges(source:Variant)->Dictionary:
 var result:={}
 if not source is Dictionary or source.size()>RANGE_LIMIT:return result
 for key in source:
  var row:Variant=source[key]
  if not key is String or key.length()>128 or not row is Array or row.size()!=2:continue
  if not row[0] is String or row[0].length()>336 or not B.integers([row[1]],1) or row[1]<0 or row[1]>180:continue
  result[key]=row
 return result

func load_archive(source:Dictionary,land:Dictionary={})->void:
 leave();stocks.clear();clock=0.;journeys.clear();territories.clear()
 for key in valid_ranges(land):territories[key]=[land[key][0],-float(land[key][1])]
 for key in validated(source):
  var row:Array=source[key]
  var stock:=PackedFloat32Array()
  for n in row[0]:stock.append(n*.01)
  var bugs:=PackedFloat32Array()
  for n in row[3]:bugs.append(n*.01)
  stocks[key]={"insects":bugs,"stock":stock,"life":row[1],"visits":0,"time":-float(row[2])}

static func near(a:String,b:String)->bool:
 if a==b or not a.contains("/land/") or a.get_slice("/land/",0)!=b.get_slice("/land/",0):return false
 var left:=a.get_slice("/land/",1)
 var right:=b.get_slice("/land/",1)
 return maxi(absi(int(left.get_slice("/",0))-int(right.get_slice("/",0))),absi(int(left.get_slice("/",1))-int(right.get_slice("/",1))))<=2

func disperse(authority:=false)->void:
 var eco=group.ecology
 if not grid_id.contains("/land/"):return
 for index in eco.departures:
  var species_key:String=group.animals[index].genes.key
  if authority and ranges and ranges.initialized:
   var kind:int=Species.SETTLERS[ranges.biome].find(species_key)
   if kind>=0:
    var m:=ranges.model
    var i:=m.closest(ranges.to_local(group.global_position),ranges.plan.pitch*1.24)
    if m.families.recruit(m,kind,i):continue
  if journeys.size()>=12:journeys.pop_front()
  journeys.append([grid_id,species_key,clock+150.])
 eco.departures.clear()

func settle()->void:
 var eco=group.ecology
 for row in journeys.duplicate():
  if row[2]<clock:journeys.erase(row);continue
  if eco.brood>=0 or not near(grid_id,row[0]):continue
  for i in group.animals.size():
   if group.animals[i].genes.key!=row[1] or eco.colony[i].away>0.:continue
   # A dispersing yearling joins a compatible family at the greenest site.
   var best:=0
   for k in group.sites.size():
    if group.food.patches[k].stock>group.food.patches[best].stock:best=k
   if group.food.patches[best].stock<.58:continue
   eco.brood=i;eco.growing=28.;eco.colony[i].den=best
   eco.colony[i].rest=60.
   journeys.erase(row)
   return

func clear()->void:
 if is_instance_valid(group):
  disperse()
  while stocks.size()>=LIMIT:stocks.erase(stocks.keys()[0])
  stocks[grid_id]=remember()
  group.free()
 cut_lane=-1;cut_events.clear()
 targets.clear();markers.clear();group=null;pods.clear();tier=-1;wait=0.;visits=0;grid_id=""

func leave()->void:
 clear();berth=-1;unavailable_sites.clear()
 if is_instance_valid(ranges):
  if ranges.initialized:
   territories.erase(ranges.model.key)
   while territories.size()>=RANGE_LIMIT:territories.erase(territories.keys()[0])
   territories[ranges.model.key]=[ranges.model.snapshot(),clock]
  ranges.free()
 ranges=null

static func species(biome:String,diet:String,site:="")->Array:
 var result:=[]
 var choices:Array=RANGES[biome]
 if biome in ["orchard","autumn","canopy"] and site.contains("/land/") and not site.ends_with("/0/0") and Genome.unit(site,"web")<.24:
  choices=["spider"]
 for kind:String in choices:
  var hue:=Color(COLORS[kind][0])
  if biome in ["ember","autumn"]:hue=hue.lerp(Color("fd8439"),.29)
  if biome in ["reef","prism"]:hue=hue.lerp(Color("22c5bd"),.29)
  result.append({"key":LABELS[kind],"rig":kind,"diet":diet,"cap":2,
   "pigment":hue,"light":Color(COLORS[kind][1]),"shy":1.85 if kind=="fox" else 1.44,
   "fitness":1.3 if result.is_empty() else 1.,"basal":.76,"motion":.32})
 if site.is_empty():return result
 # Keep a familiar resident at the dock. Farther afield choose a native
 # deterministically. Other slots go to different local body plans.
 var native:Dictionary=result[0 if site.ends_with("/0/0") or site.ends_with("/tier/0") else int(Genome.unit(site,"native")*result.size())]
 var pool:=Species.residents(biome,site,diet)
 native.fitness=1.31
 native.cap=1
 return [native]+pool

func make(parent:Node3D,origin:Vector3,points:Array[Vector3],key:String,biome:String,powered:bool,power:=0.)->void:
 group=Habitat.new()
 parent.add_child(group)
 group.position=origin
 grid_id=key
 var diet:="nectar" if powered else "seeds"
 var budget:=2.25+Genome.unit(key,"yield")*1.26
 var pool:=species(biome,diet,key)
 for spec in pool:spec.exposure=power
 group.populate(key,pool,diet,budget,points,3,0. if powered else .062,key.contains("/land/"))
 if stocks.has(key):
  var prior:Dictionary=stocks[key]
  if not prior.has("rates"):
   var sample:=group.food.sample(clock,visits)
   prior.rates=sample.rates;prior.hatch=sample.hatch
  group.food.resume(prior,clock,maxi(0,visits-prior.visits)*.044)
  if group.ecology.restore(prior.life):group.ecology.resume(clock-prior.time)
  stocks.erase(key)
 elif group.ecology.spider>=0 and key.contains("/land/"):
  for other:String in stocks:
   if near(key,other) and stocks[other].life[1]>=300:
    group.ecology.silk=1.2
    break
 settle()
 group.present(0.)
 for actor in group.animals:
  markers.append(Target.attach(actor,actor.genes.key,actor.focus_point()))
 # One shared mesh per patch. Stems emerge at different bearings,
 # but a reef bends together with the current, even on revisits.
 var bearing:float=Genome.unit(key,"rosette")*TAU
 var crop:=preload("forage_mesh.gd").plant(Color(COLORS[RANGES[biome][0]][1]),biome=="reef",biome)
 for p in points:
  var pod:=MeshInstance3D.new()
  pod.mesh=crop;pod.position=p
  pod.rotation.y=bearing+(.18*sin(pods.size()*2.4) if biome=="reef" else pods.size()*2.3999632)
  pod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  group.add_child(pod);pods.append(pod)

func nursery(ark:Ark,visitor:Vector3)->float:
 var nearby:=-1
 var local:=ark.frame.to_local(visitor)
 for i in ark.decks:
  var row:Dictionary=ark.biology.habitats[i]
  if not ark.live(i) or row.visits==0:continue
  var floor_at:Vector3=ark.nodes[ark.tier[i].nest].p
  if absf(local.y-floor_at.y)<9. and local.distance_to(floor_at)<(42. if tier==i else 33.):
   nearby=i;break
 if tier!=nearby:clear()
 if nearby<0:return 0.
 var row:Dictionary=ark.biology.habitats[nearby]
 if not group:
  tier=nearby;visits=row.visits
  var origin:Vector3=ark.nodes[ark.tier[tier].nest].p
  var points:Array[Vector3]=[]
  for x in [-4.,-2.4,0.,2.4,4.]:
   points.append(row.side*x-row.out*(1.75+.75*cos(x*1.4)))
  make(ark.frame,origin,points,ark.key+"/tier/"+str(tier),"reef" if ark.reef else "canopy",true)
 var charge:=maxi(0,row.visits-visits)*.044
 visits=row.visits
 return charge

# Use the actual ground collision, including the imported landing cut and
# terrain mesh. Keep the habitat clear of buildings, water and steep steps.
func ground(flight,point:Vector3)->Vector3:
 var top:Vector3=flight.to_global(point+Vector3.UP*38.)
 var ray:=PhysicsRayQueryParameters3D.create(top,flight.to_global(point-Vector3.UP*8.),flight.WALK_LAYER)
 var hit:Dictionary=flight.get_world_3d().direct_space_state.intersect_ray(ray)
 if hit.is_empty() or not hit.collider.is_in_group(&"island_ground"):return Vector3.INF
 var p:Vector3=flight.to_local(hit.position)
 if p.y<flight.GROUND_Y-.57 or hit.normal.y<.965:return Vector3.INF
 return p

func island(flight,dt:float,visitor:Vector3)->void:
 if group:
  if group.global_position.distance_squared_to(visitor)<32.*32.:return
  clear()
 wait-=dt
 if wait>0.:return
 wait=.55
 var id:int=flight.Regions.BERTH_CONTACT[berth]
 if not flight.climates.has(id):return
 var climate=flight.climates[id]
 if not RANGES.has(climate.id):return
 var dock:Vector3=flight.BERTHS[berth]+Vector3.UP*flight.GROUND_Y
 var local:Vector3=flight.to_local(visitor)-dock
 # The winding orchard ridge has narrow shelves between its streams.
 var pitch:=20. if climate.id=="orchard" else 30.
 var tile:=Vector2i(roundi(local.x/pitch),roundi(local.z/pitch))
 var key:String=climate.key+"/land/%d/%d"%[tile.x,tile.y]
 if unavailable_sites.has(key):return
 var anchor:=dock+Vector3(pitch*tile.x,0.,pitch*tile.y)
 var plan:Dictionary=flight.settlement_catalog.get(climate.key,{})
 var center:=Vector3.INF
 var points:Array[Vector3]=[]
 var normal:=Vector3.UP
 var angle:=TAU*Genome.unit(key,"meadow")
 # The landing pad and road network own the ground first. Probe a few
 # alternatives near the pad to find a connected patch with room for a visitor.
 var tries:=5 if tile==Vector2i.ZERO else (7 if pitch<30. else 3)
 for attempt in tries:
  var axis:=Vector3.LEFT.rotated(Vector3.UP,-.73+1.16*attempt)
  var candidate:=anchor+axis*(13.4 if tile==Vector2i.ZERO else (5. if attempt<3 else 8.))
  var flat:Vector2=Vector2(candidate.x-dock.x,candidate.z-dock.z)+flight.coast.PAD_FROM_CENTER
  if flight.Plan.occupied(plan,flat,4.):continue
  center=ground(flight,candidate)
  if not center.is_finite():continue
  # Accept gently sloping meadows, but reject steps, holes and ridges.
  # Check departures from the local ground plane, not sea-level height.
  points.clear()
  for j in 7:
   var ray:=Vector3.RIGHT.rotated(Vector3.UP,angle+j*TAU/7.)
   var p:=ground(flight,center+ray*2.85)
   if not p.is_finite() or absf(p.y-center.y)>.52:break
   points.append(p-center)
  if points.size()!=7:continue
  normal=Vector3.ZERO
  for j in 7:normal+=points[j].cross(points[(j+1)%7])
  normal=normal.normalized()
  if absf(normal.y)>.965 and points.all(func(q):return absf(q.dot(normal))<=.105):break
  points.clear()
 if not center.is_finite() or points.size()!=7:unavailable_sites[key]=true;return
 if center.distance_to(flight.to_local(visitor))>27.:return
 var power:=0.
 if ranges:
  var p:=center-ranges.position
  power=ranges.plan.exposure(Vector2(p.x,p.z),key)
 make(flight,center,points,key,climate.id,false,power)
 for actor in group.animals:
  actor.floor_up=normal if normal.y>0. else -normal

func excavation(dig:Dig,visitor:Vector3,dt:float)->float:
 var origin:Vector3=dig.nodes[dig.habitat].p
 if dig.frame.to_local(visitor).distance_to(origin)>(38. if group else 29.):
  if group:clear()
  return 0.
 if not group:make(dig.frame,origin,dig.food,dig.key+"/garden",dig.biome,false)
 return dt*.045 if dig.enabled[dig.nodes[dig.habitat].glyph] else 0.

func tick(home,dt:float,ark:Ark,dig:Dig=null)->void:
 var site:int=home.visit_berth()
 if site!=berth:leave();berth=site
 if site<0:return
 clock+=dt
 var visitor:Vector3=home.walker.global_position
 var bonus:=0.
 var shore=home.region_session.shore
 if dig:bonus=excavation(dig,visitor,dt)
 elif ark:bonus=nursery(ark,visitor)
 else:
  var f=home.flight
  var id:int=f.Regions.BERTH_CONTACT[site]
  if not ranges and f.climates.has(id) and f.climates[id].habitat_ready and Ranges.FAUNA.has(f.climates[id].id):
   ranges=Ranges.new()
   f.add_child(ranges)
   ranges.enter(f,id,territories,clock)
  island(f,dt,visitor)
  if ranges:ranges.tick(dt,visitor,group,shore if shore.site==site else null)
 if not group:return
 var point:=group.to_local(visitor)
 if shore.site==site and shore.grid_lead and shore.grid_lead!=shore.me and targets.size()==group.animals.size():
  smooth(dt)
 else:
  var visitors=[]
  if shore.site==site:
   for key in shore.actors:
    if key==shore.me:continue
    var pos:Vector3=shore.point(key)
    var row:Dictionary=shore.actors[key]
    var cut:Array=row.get("cut",[])
    if not cut.is_empty() and row.g==shore.grid() and pos.is_finite() and pos.distance_to(group.global_position)<29.:
     if cut_events.get(key,0)!=cut[0]:
      cut_events[key]=cut[0]
      group.ecology.cut(int(cut[1]))
    if pos.is_finite():visitors.append([group.to_local(pos),bool(int(shore.actors[key].p[0])&4)])
  group.step(dt,point,home.walker.velocity.length_squared()>5.,bonus,visitors)
  disperse(shore.site!=site or not shore.lead or shore.me==shore.lead)
 for child in [group.young,group.sibling]:
  if not is_instance_valid(child) or not child.visible:continue
  if not child.has_meta("juvenile_scan"):
   child.set_meta("juvenile_scan",Target.attach(child,child.genes.key,child.focus_point()))
  child.get_meta("juvenile_scan").position=child.focus_point()
 for i in markers.size():
  markers[i].position=group.animals[i].focus_point()
 for i in pods.size():
  var stock:float=group.food.patches[i].stock
  pods[i].scale=Vector3.ONE*(.43+.57*stock)

const B=preload("crown_bloom.gd")
const STATES=Habitat.Ecology.STATES
var targets:=[]

func shoot(start:Vector3,end:Vector3)->void:
 if ranges and ranges.shoot(start,end):return
 if not group:return
 var k:=group.ecology.intercept(group.to_local(start),group.to_local(end))
 if k<0:return
 cut_serial=1+cut_serial%60000;cut_lane=k;cut_until=Time.get_ticks_msec()+550
 group.ecology.cut(k)
 group.present(0.)

func snapshot()->Array:
 if not group:return []
 var result=[[]]
 for p in group.food.patches:result[0].append(roundi(p.stock*100))
 for p in group.food.patches:result[0].append(roundi(p.insects*100))
 for i in group.animals.size():
  var a=group.animals[i]
  var c=group.food.consumers[i]
  result.append(B.pack(a.position)+[roundi(wrapf(a.rotation.y,-PI,PI)*1000),STATES.find(c.state),c.meal,c.last,c.retreat,roundi(c.wait*100)])
 result.append(group.ecology.pack())
 return result

func follow(data:Array):
 if not group or data.size()!=2+group.animals.size():return
 var count=group.food.patches.size()
 if not B.integers(data[0],2*count):return
 for stock in data[0]:
  if stock<0 or stock>100:return
 for row in data.slice(1,-1):
  if not B.integers(row,9) or not B.Session.numbers(row.slice(0,4),4,6400):return
  if row[4]<0 or row[4]>=STATES.size() or row[8]<0 or row[8]>500:return
  if row[5]<-1 or row[6]<0 or row[7]<0 or row.slice(5,8).max()>=count:return
 if not group.ecology.restore(data[-1]):return
 targets.clear()
 for j in count:
  var p=group.food.patches[j]
  p.stock=data[0][j]*.01;p.insects=data[0][count+j]*.01;p.claim=-1
 for i in group.animals.size():
  var row=data[i+1]
  var a=group.animals[i]
  var c=group.food.consumers[i]
  c.state=STATES[int(row[4])];c.meal=int(row[5]);c.last=int(row[6]);c.retreat=int(row[7]);c.wait=row[8]*.01
  if c.meal>=0:group.food.patches[c.meal].claim=i
  a.visible=c.state!="Away"
  a.behavior=c.state
  targets.append([B.unpack(row),row[3]*.001])

func smooth(dt:float):
 for i in group.animals.size():
  var a=group.animals[i]
  var from:Vector3=a.position
  var to:Vector3=targets[i][0]
  var t=minf(1.,dt*12.)
  a.position=from.lerp(to,t) if from.distance_to(to)<1.75 else to
  a.rotation.y=lerp_angle(a.rotation.y,targets[i][1],t)
  a.animate(dt,from.distance_to(a.position))
 group.present(dt)
