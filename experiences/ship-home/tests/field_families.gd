# SPDX-License-Identifier: GPL-3.0-or-later
extends "territories.gd"
## Survey real generated islands, follow a dispersing yearling and then
## move out of sight. The occupancy model must outlive the visual actors.
const Family=preload("res://addons/avatar/fauna/families.gd")
var inspected:={}
var journeys:=0
var received:=0
var young:=0

func run()->void:
 await prepare_islands()
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site);h.store.berth=site;h._outside(true)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  var wild:Wild=h.wildlife
  wild.tick(h,.016,null)
  wild.ranges.plan.work(2000000)
  wild.tick(h,.016,null)
  survey(wild.ranges)
  if site==1:repopulation(wild.ranges)
  h._outside(false)
 check(visited==10 and journeys>=8 and inspected.size()>=12,"Diverse populations and reachable homes")
 print("FIELD FAMILIES ",visited," islands / ",inspected.size()," species / ",journeys," tracked / ",received," new homes / ",young," young / max ",payload," bytes · ","PASS" if errors.is_empty() else str(errors).left(450))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func survey(land:Ranges)->void:
 var m:=land.model
 var clan:=m.families
 var view=land.families
 visited+=1
 var start:=m.snapshot()
 var first:={}
 for i in clan.homes:
  var family:Dictionary=clan.homes[i]
  if first.has(family.kind):continue
  first[family.kind]=i
  var focus:=m.shelters[i]
  check(land.plan.approach(i) and m.cells[i].kind==T.NONE,"Surveyed doorway")
  var at:=land.to_global(focus+Vector3.UP*6.)
  land.tick(.41,at,null,null)
  var lodge=view.lodges[i]
  var key:String=Ranges.Species.SETTLERS[land.biome][family.kind]
  inspected[key]=true
  check(lodge.get_meta("aim").key==key and view.actors.size()<=3,"Nest marker and nearby residents")
  var adult=view.actors[family.parent*2]
  check(adult.genes.key==key and adult.visible,"Local family species")
  land.tick(.05,land.to_global(focus+Vector3.UP*2.),null,null)
  check(adult.behavior=="Guarding","Parent reacts to pilot")
  if family.kind==Family.NEST and family.age==2:
   check(lodge.stage==1 and not view.actors.has(family.young*2),"Egg before hatch")
   m.advance(8.);land.tick(.05,at,null,null)
   if family.age>=4:
    check(view.lodges[i].stage==0 and view.actors.has(family.young*2),"Chick takes egg's place")
 check(first.size()==2,"Two shelter types on "+m.key)
 check(m.accept(start),"Reset island")
 var follow:=true
 var moving:={}
 for step in 90:
  m.advance(4.)
  for j in moving.keys():
   if clan.bound.has(j):continue
   check(clan.homes.has(j) and clan.homes[j].parent==moving[j],"One arrival per claim")
   moving.erase(j);received+=1
  for i in clan.homes:
   var f0:Dictionary=clan.homes[i]
   check(m.cells[i].kind==T.NONE and not m.cells[i].rest,"No overlapping colonies")
   if f0.age==1:young+=1
   if f0.to<0:continue
   check(m.links[i].has(f0.to) and clan.bound[f0.to]==i and not clan.homes.has(f0.to),"No double bookings")
   moving[f0.to]=f0.young
   if follow:
    follow=false
    track(land,i)
  var encoded:=m.snapshot()
  payload=maxi(payload,encoded.length())
  check(encoded.length()<=336 and m.accept(encoded) and m.snapshot()==encoded,"Compact family roundtrip")
 var away:=land.to_global(Vector3.UP*190.)
 land.tick(.55,away,null,null)
 check(view.lodges.is_empty() and view.actors.is_empty(),"Cull all distant nurseries")

func track(land:Ranges,i:int)->void:
 var m:=land.model
 var clan:=m.families
 var kin:Dictionary=clan.homes[i]
 var id:int=kin.young*2
 var target:int=kin.to
 var at:=land.to_global(clan.crossing(m,i,m.since)+Vector3.UP*6.)
 var start:=m.snapshot()
 exchange(land,start,at)
 var actors:=land.families.actors
 check(actors.has(id) and actors[id].behavior=="Seeking a home","Traveller after rejoin")
 var genes:Dictionary=actors[id].genes
 var last:Vector3=actors[id].position
 for step in clan.duration(m,i,target)*10:
  var goal:=clan.crossing(m,i,m.since) if clan.bound.has(target) else m.shelters[target]
  land.tick(.4,land.to_global(goal+Vector3.UP*5.),null,null)
  check(actors.has(id),"Traveller in sight")
  if not actors.has(id):break
  var p:Vector3=actors[id].position
  check(p.is_finite() and p.distance_to(last)<1.3,"Connected walking path")
  last=p
 check(clan.homes.has(target) and actors.has(id) and actors[id].genes==genes,"Same founder after settling")
 check(m.accept(start),"Restore census clock")
 journeys+=1

func repopulation(land:Ranges)->void:
 # Let one real meadow disperse a local species towards an empty site.
 var colony:=Wild.new()
 colony.ranges=land
 var m:=land.model
 var points:Array[Vector3]=[]
 for j in 7:points.append(Vector3.RIGHT.rotated(Vector3.UP,TAU*j/7.)*2.85)
 var at:int=m.families.sites.keys()[0]
 m.families.homes.clear();m.families.bound.clear()
 m.cells[at].food=1.;m.cells[at].kind=T.NONE;m.cells[at].rest=0
 var reached:=false
 for trial in 16:
  var key:=m.key+"/land/1/"+str(trial)
  colony.make(land,m.points[at],points,key,land.biome,false)
  for j in colony.group.animals.size():
   var species:String=colony.group.animals[j].genes.key
   if species not in Ranges.Species.SETTLERS[land.biome]:continue
   var eco=colony.group.ecology
   eco.disperse(j);colony.disperse(false)
   check(m.families.homes.is_empty() and colony.journeys.size()==1,"Guest cannot claim a home")
   colony.journeys.clear()
   eco.disperse(j);colony.disperse(true)
   reached=m.families.homes.size()==1 and colony.journeys.is_empty()
   break
  colony.clear()
  if reached:break
 colony.ranges=null
 check(reached,"One departure from a local meadow settles once")
