# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local renderer for a connected island. A single island leader advances
## the graph even when the players stand in different detailed meadows.
const Flock=preload("current_flock.gd")
var flock:=Flock.new()
var shower:=preload("field_rain.gd").new()
var refuges:=preload("field_refuges.gd").new()
var tracks:=preload("field_tracks.gd").new()
var families:=preload("field_nurseries.gd").new()
var season_time:=0.
const Biome=preload("island_biome.gd")
var climate:Biome
var weather:Biome.Weather
var next_front:=0
var forecast_at:=-INF
var raining:=false
var rhythm:=Biome.Rhythm.new()
const Planner=preload("range_planner.gd")
const T=Planner.Territory
const Colony=preload("res://addons/avatar/fauna/colony.gd")
const Animal=preload("res://addons/avatar/fauna/animal.gd")
const Species=preload("field_species.gd")
const Marker=preload("scan_target.gd")
const Gene=preload("res://addons/avatar/fauna/genome.gd")
const FAUNA={
 # Herd, insect colony and den owner.
 "orchard":["pearpuff","petal-bee","duskbrush"],
 "autumn":["bracken-fawn","silk-lantern","acorn-owl"],
 "reed":["rushback","rain-darner","rush-knot"],
 "steppe":["crag-curl","drum-scarab","sand-crown"],
 "ember":["kiln-ram","forge-bee","coal-knot"],
 "prism":["quartz-prong","shard-darner","lens-owl"],
 "fen":["bog-puff","ghost-silk","thorn-knot"]}
const HOMES=["","Web forest","Brood hive","Hunter den"]
var plan:=Planner.new()
var model:T=plan.map
var biome:String
var tint:Color
var clock:=0.
var refresh:=0.
var seed_state:=""
var pending:=""
var return_time:=0.
var built:={}
var herd:Array[Animal]=[]
var residents:Array[Animal]=[]
var prey:Animal
var trapped_at:=-1
const RETURN_TIME:=2.1
var escape:=0.
var freed_at:=Vector3.ZERO
var den:=-1
var contact:=-1
var struck:=[]
var last_hit:=0
var strike_until:=0
var applied:={}
var last_beat:=-1
var render_queue:=true
var initialized:=false

func enter(f,id:int,archive:Dictionary,now:float)->void:
 contact=id
 add_child(flock)
 add_child(shower);shower.hide()
 season_time=f.avionics.world.now+f.avionics.world.fraction
 climate=f.climates[id]
 weather=Biome.Weather.new(climate.tile_seed,climate.id)
 climate.observe(rhythm,f.avionics.orbit_time,weather)
 model.rhythm=rhythm
 biome=climate.id;tint=Color(climate.recipe.leaf)
 var predator:String=FAUNA[biome][2]
 rhythm.worker=Species.KINDS[FAUNA[biome][1]][1]
 rhythm.hunter="fox" if predator=="duskbrush" else Species.KINDS[predator][1]
 if predator=="duskbrush":model.hunt.strategy=model.hunt.Strategy.RAIDER
 elif predator.ends_with("-owl"):model.hunt.strategy=model.hunt.Strategy.SWOOP
 position=f.BERTHS[f.Regions.CONTACTS[id].site]+f.ISLAND_CENTER
 plan.setup(f,id)
 if archive.has(model.key):
  var data:Array=archive[model.key]
  seed_state=data[0]
  return_time=maxf(0.,now-data[1])

func animal(key:String,home:String,index:int,power:float,size:float)->Animal:
 var spec:Dictionary
 var scene:PackedScene
 if key in ["duskbrush","dew-weaver"]:
  var fox:=key=="duskbrush"
  var rig:="fox" if fox else "spider"
  spec={"key":key,"rig":rig,"pigment":Color("df5638" if fox else "7d4779"),
   "light":Color("ffd984" if fox else "84fae2"),"diet":"insects"}
  scene=load("res://addons/avatar/fauna/models/"+rig+".scn")
 else:spec=Species.specimen(key,"seeds")
 spec.exposure=power
 var dna:=Gene.create(spec,home,index)
 dna.body.growth*=size
 var body:=Animal.new()
 add_child(body)
 body.configure(dna,scene)
 body.set_meta("aim",Marker.attach(body,key,body.focus_point()))
 return body

func align_animal(body:Animal,p:Vector3,delta:float,speed:float,yaw:float,state:String)->void:
 var before:=body.position
 var flat:=Vector2(p.x,p.z)
 var current:=Vector2(before.x,before.z)
 var fresh:=not body.visible or current.distance_squared_to(flat)>9.
 if not fresh:flat=current.move_toward(flat,delta*speed)
 var ground:=plan.floor_height(flat)
 if not is_finite(ground):body.hide();return
 body.position=Vector3(flat.x,ground,flat.y)
 body.rotation.y=yaw if fresh else rotate_toward(body.rotation.y,yaw,delta*5.)
 body.show();body.behavior=state
 body.animate(delta,0. if fresh else before.distance_to(body.position))
 body.get_meta("aim").position=body.focus_point()

func motion(dt:float,visitor:Vector3)->void:
 if model.source<0:return
 var at:=model.along(model.travelled)
 if visitor.distance_squared_to(at)>pow(54. if herd.is_empty() else 64.,2.):
  retire(herd);return
 var count:=model.hunt.size()
 while herd.size()>count:
  var removed:Animal=herd.pop_at(1) if herd[1].get_meta("adult") else herd.pop_back()
  removed.free()
 if herd.size()>1 and count<4 and herd[1].get_meta("adult"):
  var extra:Animal=herd.pop_at(1)
  extra.free()
 if herd.size()<count:
  var slot:=1 if count==4 and herd.size()>1 and not herd[1].get_meta("adult") else herd.size()
  var calf:=slot>0 and (slot!=1 or count!=4)
  var n:=slot+int(calf and count<4)
  var body:=animal(FAUNA[biome][0],model.key+"/herd",n,model.cells[model.natal].flux,.65 if calf else 1.)
  body.set_meta("adult",not calf)
  body.hide();herd.insert(slot,body)
 var running:=model.flight>0.
 var threat:=Vector3.INF
 if model.hunt.den>=0:threat=model.hunt.along(model.hunt.distance_at(model.hunt.time(model)))-at
 var walking:=model.source!=model.destination
 var stop:=rhythm.pause(model)
 var heading:=(model.along(model.travelled+.48)-model.along(model.travelled-.48)).normalized()
 for i in herd.size():
  var p:=at
  var yaw:=float(i)*1.9
  if walking:
   var gap:=model.travelled-(i/2)*1.14+(.19 if i%2 else 0.)
   p=model.along(gap)+heading*minf(gap,0.)
   p+=heading.cross(Vector3.UP)*(.39 if i%2 else -.39)
   yaw=atan2(heading.x,heading.z)
  else:
   p+=Vector3.BACK.rotated(Vector3.UP,yaw)*(1.27 if i!=3 else .65)
  var state:="Fleeing" if running and walking else "Migrating" if walking else "Feeding"
  if stop!="":
   state=stop
   if stop in ["Sleeping","Sheltering"]:
    # A close family group under the centre of the leaves.
    var angle:float=[.17,3.53,1.98,5.11][i]
    p=at+Vector3.BACK.rotated(Vector3.UP,angle)*(.84 if herd[i].get_meta("adult") else .59)
    yaw=angle+(.38 if i%2 else -.45)
   if stop=="Drinking":
    yaw=.67+i*PI*.5
    p=at+Vector3.BACK.rotated(Vector3.UP,yaw)*(1.21 if herd[i].get_meta("adult") else 1.09)
    yaw+=PI
  if not walking and threat.length_squared()<49.:
   yaw=atan2(threat.x,threat.z)
   var adult:bool=herd[i].get_meta("adult")
   p=at+Vector3(.51 if i%2 else -.51,0.,.94 if adult else -.62).rotated(Vector3.UP,yaw)
   state="Guarding" if adult else "Sheltering"
  align_animal(herd[i],p,dt,3.54 if running else 1.48,yaw,state)

func retire(actors:Array)->void:
 for a in actors:a.free()
 actors.clear()

func spawn(i:int)->void:
 var state:=model.cells[i]
 var anchor:=model.shelters[i]
 anchor.y=plan.floor_height(Vector2(anchor.x,anchor.z))
 var nest:=Colony.new()
 nest.position=anchor
 nest.rotation.y=state.fate*TAU
 if state.kind==T.DEN:
  var opening:=model.points[i]-anchor
  nest.rotation.y=atan2(opening.x,opening.z)
 add_child(nest)
 var trees:=PackedVector3Array()
 if state.kind==T.SILK:
  var nearby_trees=plan.trees(Vector2(anchor.x,anchor.z),9.)
  if plan.square:nearby_trees=get_parent().climates[contact].trunks
  for trunk:Vector3 in nearby_trees:
   trees.append(nest.basis.inverse()*(trunk-anchor))
 var stage:=2 if state.pressure>=.69 else 1
 nest.build(model.key+str(i),state.kind,stage,tint,trees)
 var id:String="dew-weaver" if state.kind==T.SILK else FAUNA[biome][state.kind-1]
 var mark=Marker.attach(nest,id,nest.anchor)
 mark.observation=HOMES[state.kind]
 nest.set_meta("scan",mark)
 built[i]=nest

func nearby(visitor:Vector3)->void:
 var candidates:=[]
 for i in model.cells.size():
  if model.cells[i].kind and model.shelters[i].distance_squared_to(visitor)<58.*58.:candidates.append(i)
 candidates.sort_custom(func(a,b):return visitor.distance_squared_to(model.shelters[a])<visitor.distance_squared_to(model.shelters[b]))
 if candidates.size()>6:
  var snare:=model.migration
  if snare.fate==snare.CAUGHT and snare.first in candidates and candidates.find(snare.first)>=6:
   candidates[5]=snare.first
  candidates.resize(6)
 for i in built.keys():
  var c:=model.cells[int(i)]
  var old:Colony=built[i]
  if i not in candidates or old.kind!=c.kind or (old.kind!=T.DEN and old.stage!=(2 if c.pressure>=.69 else 1)):
   old.free();built.erase(i)
   if i==den:den=-1;retire(residents)
 render_queue=false
 for i in candidates:
  if not built.has(i):
   spawn(i);render_queue=true;break
 var closest:int=candidates[0] if candidates and visitor.distance_squared_to(model.shelters[candidates[0]])<31.*31. else -1
 # A rescue takes priority over a closer decorative colony.
 var crossing:=model.migration
 if crossing.fate==crossing.CAUGHT and crossing.first in candidates and visitor.distance_to(model.shelters[crossing.first])<31.:
  closest=crossing.first
 if closest!=den:
  retire(residents);den=closest

# The first weaver travels along a radial thread. A live catch hangs in
# the next web. Both use the very same plane that pulse shots intersect.
func cling(body:Animal,nest:Colony,lane:int,dt:float,spider:bool)->void:
 var line:=nest.lanes[lane]
 var side:Vector3=(line[1]-line[0]).normalized()
 var out:=side.cross(Vector3.UP).normalized()
 var at:=nest.hubs[lane]
 if out.dot(at)<0.:out=-out
 if spider:
  var old:=body.position
  at=at.lerp(line[0],.34+.28*sin(clock*.94))
  body.position=nest.transform*at
  var up:=out.cross(side).normalized()
  var forward:=up.rotated(out,clock*.75)
  body.basis=nest.basis*Basis(out.cross(forward),out,forward)
  body.animate(dt,old.distance_to(body.position) if body.visible else 0.)
  body.behavior="Weaving"
 else:
  var d:=nest.basis*out
  body.rotation=Vector3(.12*sin(7.*clock),atan2(d.x,d.z),.33*sin(clock*5.))
  body.behavior="Snared";body.animate(dt,0.)
  body.position=nest.transform*(at+out*.104)-body.basis*body.focus_point()
 body.ground.hide();body.show()
 body.get_meta("aim").position=body.focus_point()

func catch_or_release(dt:float)->void:
 if prey:
  if trapped_at>=0 and model.cells[trapped_at].kind==T.NONE and model.cells[trapped_at].rest>8:
   trapped_at=-1;escape=RETURN_TIME;freed_at=prey.position
  if escape>0.:
   escape-=dt
   prey.behavior="Escaped"
   prey.position+=(prey.basis.z*2.15+Vector3.UP*1.16)*dt
   prey.animate(dt,dt*2.)
   prey.scale=Vector3.ONE*clampf(escape*2.,.01,1.)
   if escape<=0.:prey.free();prey=null
   return
  if trapped_at!=den or not built.has(den) or not model.snared(den):
   prey.free();prey=null;trapped_at=-1
 if den<0 or not built.has(den) or not model.snared(den):return
 var flow:=model.migration
 var rare:=flow.fate==flow.CAUGHT and flow.first==den
 var expected:String=Species.ARRIVALS[flow.family()] if rare else FAUNA[biome][1]
 if prey and prey.genes.key!=expected:
  prey.free();prey=null
 if not prey:
  trapped_at=den
  if rare:
   prey=Flock.migrant(flow.family(),2)
   add_child(prey)
  else:prey=animal(FAUNA[biome][1],model.key+"/silk",den,model.cells[den].flux,.91)
 cling(prey,built[den],1,dt,false)

func inhabitants(dt:float)->void:
 if den<0 or not built.has(den):return
 var nest:Colony=built[den]
 if den==model.hunt.den:
  retire(residents)
  return
 var c:=model.cells[den]
 var home:=model.key+"/nest/"+str(den)
 var count:=3 if nest.kind==T.HIVE else 2 if nest.kind==T.SILK else 1
 if residents.size()<count:
  var i:=residents.size()
  var size:float=[1.,1.46,1.95,1.25][nest.kind]
  var key:String="dew-weaver" if nest.kind==T.SILK else FAUNA[biome][nest.kind-1]
  var body:=animal(key,home,i,c.flux,size*(1.-.14*i))
  body.hide();residents.append(body)
 for i in residents.size():
  var body:=residents[i]
  var time:=clock*.74+i*TAU/count+.14*sin(clock*(.3+.1*i))
  var state:="Foraging"
  var offset:=Vector3.ZERO
  var yaw:=time+PI*.5
  match nest.kind:
   T.HIVE:
    var flyer:bool=body.genes.rig in Animal.Form.AIR
    var dist:=1.93 if flyer else 1.73
    offset=Vector3(sin(time)*dist,0.,cos(time)*dist)
    state="Pollinating" if flyer else "Recycling"
    var resting:=rhythm.rest(body.genes.rig)
    if resting!="":
     state=resting;yaw=PI+(i-1)*.84
     offset=Vector3(-sin(yaw),0.,-cos(yaw))*1.16
   T.SILK:
    if i==0:
     cling(body,nest,0,dt,true)
     continue
    offset=Vector3(sin(time),0.,cos(time))*(1.13+.18*sin(time*2.))
    state="Weaving"
   T.DEN:
    offset=nest.gate;yaw=.47*sin(time);state="Resting"
    if rhythm.rest(rhythm.hunter)!="":
     state="Sleeping";yaw=.24
    elif model.source>=0:
     var to:=nest.basis.inverse()*(model.along(model.travelled)-nest.position)
     if to.length()<9.:
      state="Hunting";offset=to.limit_length(2.18);yaw=atan2(to.x,to.z)
  var p:=nest.position+nest.basis*offset
  align_animal(body,p,dt,2.22 if state=="Hunting" else 1.84,yaw+nest.rotation.y,state)

# Exchange matter and population pressure with the existing 7-site close-up.
func couple(group,lead:bool)->void:
 if not lead or not group or model.beat==last_beat:return
 last_beat=model.beat
 var active:=model.closest(to_local(group.global_position),plan.pitch*1.24)
 if active<0:return
 var cell:=model.cells[active]
 var eco=group.ecology
 if model.migration.roost()==active:model.migration.influence(eco)
 if cell.kind==T.SILK and eco.spider>=0 and eco.pause<=0. and eco.colony[eco.spider].away<=0.:
  eco.silk=maxf(eco.silk,cell.pressure*2.6)
 if cell.kind==T.HIVE:eco.pollen=minf(1.,eco.pollen+cell.pressure*.29*rhythm.workers())
 if cell.kind==T.DEN and eco.webs()>0:eco.cut(eco.webs()-1)
 for patch in group.food.patches:
  patch.stock=clampf(patch.stock+(cell.food-.52)*.092,0.,1.)
 cell.food=clampf(cell.food+eco.pollen*.06+eco.humus*.04,0.,1.)
 if cell.kind==T.NONE and active not in [rhythm.spring,rhythm.bower] and not model.families.occupied(active) and model.shelters[active].is_finite() and cell.rest==0 and eco.webs()>=3:
  cell.kind=T.SILK;cell.pressure=.45
 elif cell.kind==T.SILK and eco.spider>=0 and eco.colony[eco.spider].away>0.:
  model.disturb(active)

func forecast()->int:
 var now:float=get_parent().avionics.orbit_time
 if now<forecast_at or now-forecast_at>=1. or raining!=(rhythm.rain>.08):
  forecast_at=now;raining=rhythm.rain>.08
  next_front=weather.change_in(now)
 return next_front

func tick(dt:float,at:Vector3,group,shore)->void:
 var now:float=get_parent().avionics.orbit_time
 climate.observe(rhythm,now,weather)
 if group:group.ecology.rhythm=rhythm
 if not initialized:
  plan.work()
  if not plan.ready:return
  if model.natal>=0:
   var spec:=Species.specimen(FAUNA[biome][0],"seeds")
   spec.exposure=model.cells[model.natal].flux
   for i in 4:
    var genes:=Gene.create(spec,model.key+"/herd",i)
    match genes.get("strain",""):
     "Aurora":model.alert_distance=6.1
     "Comet":model.appetite-=.0625
  if seed_state and model.accept(seed_state):
   # Sample the last three minutes in weather order, even across midnight.
   var left:=minf(180.,return_time)
   while left>.00001:
    var step:=minf(T.PERIOD,left)
    climate.observe(rhythm,now-left+step*.5,weather)
    model.advance(step)
    left-=step
   climate.observe(rhythm,now,weather)
  model.migration.seed(model,season_time)
  initialized=true
 var visitor:=to_local(at)
 var lead:bool=not shore or not shore.lead or shore.lead==shore.me
 if pending:
  if not lead and model.accept(pending):refresh=0.;families.refresh=0.
  pending=""
 model.hunt.guard=false
 if lead:
  tracks.sense(self,visitor)
  if shore:
   for id in shore.actors:
    if id==shore.me:continue
    var who:Vector3=shore.point(id)
    if who.is_finite():tracks.sense(self,to_local(who))
 model.advance(dt)
 clock=model.beat*T.PERIOD+model.since
 if lead:
  if model.source>=0 and visitor.distance_squared_to(model.along(model.travelled))<model.alert_distance*model.alert_distance:model.flight=3.4
  if shore:
   for id in shore.actors:
    if id==shore.me:continue
    var point:Vector3=shore.point(id)
    if not point.is_finite():continue
    if model.source>=0 and to_local(point).distance_to(model.along(model.travelled))<model.alert_distance:model.flight=3.4
    var event:Array=shore.actors[id].get("silk",[])
    if event.is_empty() or applied.get(id,0)==event[0] or event[1]>=model.cells.size():continue
    applied[id]=event[0]
    if to_local(point).distance_to(model.shelters[int(event[1])])<35.:model.disturb(int(event[1]))
 couple(group,lead)
 refresh-=dt
 if render_queue or refresh<=0.:
  nearby(visitor);refresh=.38
 shower.follow(self,get_parent().shafts.detail,now)
 refuges.step(self,dt,visitor)
 motion(dt,visitor)
 inhabitants(dt)
 catch_or_release(dt)
 flock.island(dt,self,visitor)
 tracks.step(self,dt,visitor)
 families.step(self,dt,visitor)

func signal_point()->Vector3:
 var route:=model.migration
 if route.fate==route.CAUGHT:
  if prey and trapped_at==route.first:return prey.get_meta("aim").global_position
  return to_global(model.shelters[route.first]+Vector3.UP)
 return to_global(flock.nearby) if flock.nearby.is_finite() else Vector3.INF

func shoot(start:Vector3,end:Vector3)->bool:
 var hit:=-1
 var distance:=INF
 for id in built:
  var nest:Colony=built[id]
  if nest.kind!=T.SILK or model.cells[id].kind!=T.SILK:continue
  var d:=nest.hit(nest.to_local(start),nest.to_local(end))
  if d<distance:distance=d;hit=id
 if hit<0:return false
 model.disturb(hit);refresh=0.
 last_hit=last_hit%60000+1;struck=[last_hit,hit];strike_until=Time.get_ticks_msec()+550
 return true
