# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Render only nearby homes. Genetics, travel and births survive culling.
const Family=preload("res://addons/avatar/fauna/families.gd")
const Lodge=preload("res://addons/avatar/fauna/nursery.gd")
const Marker=preload("scan_target.gd")
const Species=preload("field_species.gd")
const T=preload("res://addons/avatar/fauna/territory.gd")
var lodges:={}
var actors:={}
var chosen:={}
var refresh:=0.
var beat:=-1
var active:=-1

func label(f:Dictionary)->String:
 if f.to>=0:return "Young settling nearby"
 if f.stores<=4:return "Short of food"
 if not f.young:return "Gathering food"
 if f.kind==Family.NEST and f.age<4:return "Incubating"
 if f.age==Family.GROWN:return "Holding territory" if f.steps>=5 else "Seeking territory"
 return "Raising young"

func nearby(land,visitor:Vector3)->void:
 var m:T=land.model
 var homes:=m.families.homes
 var close:=[]
 active=-1
 for i in homes:
  if visitor.distance_squared_to(m.shelters[i])<51.*51.:close.append(i)
 close.sort_custom(func(a,b):return visitor.distance_squared_to(m.shelters[a])<visitor.distance_squared_to(m.shelters[b]))
 if close.size()>3:close.resize(3)
 for i in lodges.keys():
  var old:Lodge=lodges[i]
  if i not in close or old.founder!=homes[i].parent or old.stage!=int(homes[i].kind==Family.NEST and homes[i].age in [1,2,3]):
   old.free();lodges.erase(i)
 for i in close:
  var f:Dictionary=homes[i]
  if not lodges.has(i):
   var lodge:=Lodge.new()
   land.add_child(lodge)
   lodge.position=m.shelters[i]
   var forward:=m.points[i]-lodge.position
   lodge.rotation.y=atan2(forward.x,forward.z)
   lodge.grow(m.key+"/lodge/"+str(i),f,land.tint)
   var key:String=Species.SETTLERS[land.biome][f.kind]
   lodge.set_meta("aim",Marker.attach(lodge,key,lodge.anchor))
   lodges[i]=lodge
  var mark=lodges[i].get_meta("aim")
  mark.observation=("Burrow" if f.kind==Family.BURROW else "Nest")+" · "+("Stand guard nearby" if m.hunt.raid and m.hunt.danger(m,i) else label(f))
 if close and visitor.distance_squared_to(m.shelters[close[0]])<32.*32.:active=close[0]

func member(land,f:Dictionary,id:int,mate:int):
 var token:=id*2+mate
 chosen[token]=true
 var key:String=Species.SETTLERS[land.biome][f.kind]
 if actors.has(token) and actors[token].genes.key!=key:
  actors[token].free();actors.erase(token)
 if not actors.has(token):
  # The new founder retains its coat and proportions on the next plot.
  var animal=land.animal(key,land.model.key+"/family/"+str(id),mate,0.,1.)
  animal.hide()
  actors[token]=animal
 return actors[token]

func at_home(land,dt:float,visitor:Vector3)->void:
 var m:T=land.model
 var f:Dictionary=m.families.homes[active]
 var lodge:Lodge=lodges[active]
 var near:=visitor.distance_to(lodge.position)<3.6
 var attack:=m.hunt.raid and m.hunt.danger(m,active)
 var warn:=attack or near or m.risk(active)>.4
 var time:float=land.clock*.68+f.parent
 var rearing:bool=f.young and f.to<0
 for n in 2:
  var adult=member(land,f,f.parent,n)
  var side:=1. if n else -1.
  var guard:=warn or (rearing and n==0)
  var phase:=time+n*PI
  var offset:=Vector3(side*(1.11+.33*sin(phase)),0.,1.46+.5*cos(phase))
  var yaw:=lodge.rotation.y+atan2(side*.33*cos(phase),-.5*sin(phase))
  var behaviour:="Feeding"
  if guard:
   offset=Vector3(.75*side,0.,1.29+.1*sin(phase))
   var delta:=visitor-(lodge.transform*offset)
   yaw=atan2(delta.x,delta.z) if near else lodge.rotation.y+.45*sin(phase)
   if attack:
    offset=Vector3(.51*side,0.,1.65)
    yaw=lodge.rotation.y
   behaviour="Guarding" if warn else label(f)
  elif land.rhythm.rest(adult.genes.rig)!="":
   behaviour=land.rhythm.rest(adult.genes.rig)
   offset=Vector3(.64*side,0.,.98)
   yaw=lodge.rotation.y-side*.35
  land.align_animal(adult,lodge.transform*offset,dt,2.2,yaw,behaviour)
 if not rearing or lodge.stage:return
 var child=member(land,f,f.young,0)
 var age:float=minf(1.,(f.age+m.since/m.PERIOD)/Family.GROWN)
 child.scale=Vector3.ONE*(.39+.61*age*age)
 var p:=lodge.gate
 var state:="Growing"
 if warn:state="Sheltering"
 elif land.rhythm.rest(child.genes.rig)!="":state=land.rhythm.rest(child.genes.rig)
 elif f.age==Family.GROWN:state=label(f)
 if f.kind==Family.NEST and f.age<10:
  var local:=p+Vector3(.15*sin(time),0.,.045*cos(time))
  child.position=lodge.transform*local
  child.rotation.y=lodge.rotation.y+sin(time)*.63
  child.behavior=state;child.show();child.ground.hide();child.animate(dt,0.)
  child.get_meta("aim").position=child.focus_point()
 else:
  p=Vector3(.39*sin(time),0.,1.67+.32*cos(time))
  if warn or state in ["Sleeping","Sheltering"]:p=Vector3(0.,0.,1.05)
  if f.kind==Family.NEST and f.age==10 and m.since<.9:
   var u:=smoothstep(0.,.9,m.since)
   var start:=lodge.transform*lodge.gate
   var end:=lodge.transform*p
   end.y=land.plan.floor_height(Vector2(end.x,end.z))
   child.position=start.lerp(end,u)+Vector3.UP*sin(PI*u)*.37
   child.rotation.y=lodge.rotation.y
   child.behavior="Fledging";child.show();child.ground.hide();child.animate(dt,dt*1.6)
   child.get_meta("aim").position=child.focus_point()
   return
  child.ground.show()
  land.align_animal(child,lodge.transform*p,dt,1.85,lodge.rotation.y+.91*cos(time),state)

func step(land,dt:float,visitor:Vector3)->void:
 var m:T=land.model
 refresh-=dt
 if refresh<=0. or beat!=m.beat or (active>=0 and not m.families.homes.has(active)):
  beat=m.beat;refresh=.34
  nearby(land,visitor)
 chosen.clear()
 if active>=0:at_home(land,dt,visitor)
 for i in m.families.bound.values():
  var p:=m.families.crossing(m,i,m.since)
  if visitor.distance_squared_to(p)>36.*36.:continue
  var f:Dictionary=m.families.homes[i]
  var traveller=member(land,f,f.young,0)
  var delta:=m.families.crossing(m,i,m.since+.15)-p
  traveller.scale=Vector3.ONE;traveller.ground.show()
  land.align_animal(traveller,p,dt,2.,atan2(delta.x,delta.z),"Seeking a home")
 for token in actors.keys():
  if not chosen.has(token):
   actors[token].free();actors.erase(token)
