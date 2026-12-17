# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An island is a small graph of pastures. Coordinates and validated walking
## tracks are generated locally. Only the changing cells and herd are shared.
const Gene=preload("genome.gd")
const LIMIT:=80
const PERIOD:=4.
const NONE:=0
const SILK:=1
const HIVE:=2
const DEN:=3
const VERSION:=4
const Rhythm=preload("rhythm.gd")
var rhythm:Rhythm
var hunt:=preload("pursuit.gd").new()
var families:=preload("families.gd").new()
var migration:=preload("migration.gd").new()
var key:String
var points:=PackedVector3Array()
var shelters:=PackedVector3Array()
var links:Array[Dictionary]=[]
var cells:Array[Dictionary]=[]
var route:=PackedVector3Array()
var natal:=-1
var source:=-1
var destination:=-1
var previous:=-1
var travelled:=0.
var length:=0.
var grazing:=0.
var appetite:=1.
var alert_distance:=4.3
var flight:=0.
var beat:=0
var since:=0.
var visits:=0
var signature:=0

func add(p:Vector3,habitat:float,field:float)->int:
 var i:=points.size()
 var identity:=key+"/"+str(i)
 points.append(p);shelters.append(p)
 links.append({})
 cells.append({"shade":habitat,"flux":field,"food":.48+.5*Gene.unit(identity,"feed"),
  "fate":Gene.unit(identity,"territory"),"pressure":0.,"kind":NONE,"rest":0})
 return i

func join(a:int,b:int,path:PackedVector3Array)->void:
 links[a][b]=path
 var back:=path.duplicate()
 back.reverse()
 links[b][a]=back

func closest(p:Vector3,limit:=INF)->int:
 var radius:=limit*limit
 var best:=-1
 for i in points.size():
  var d:=points[i].distance_squared_to(p)
  if d<radius:radius=d;best=i
 return best

func component(start:int)->Array[int]:
 var result:Array[int]=[start]
 var at:=0
 while at<result.size():
  for j in links[result[at]]:
   if not result.has(j):result.append(j)
  at+=1
 return result

func found(kind:int,count:int,habitat:Array[int])->void:
 for n in count:
  var pick:=-1
  var score:=-INF
  for i in habitat:
   var cell:=cells[i]
   if cell.kind!=NONE:continue
   var bias:float=cell.shade if kind==SILK else cell.food if kind==HIVE else 1.-cell.shade
   var s:float=bias+Gene.unit(key+"/settle/"+str(kind),str(i))*.52+minf(4.,links[i].size())*.17
   for j in links[i]:
    if cells[j].kind==kind:s-=1.8
   if s>score:pick=i;score=s
  if pick<0:return
  cells[pick].kind=kind;cells[pick].pressure=.83

func begin(wooded:bool)->void:
 var pool:Array[int]=[]
 var best:Array[int]=[]
 for i in points.size():pool.append(i)
 while not pool.is_empty():
  var group:=component(pool[0])
  if group.size()>best.size():best=group
  for j in group:pool.erase(j)
 # Never seed the caravan on an isolated ledge.
 if best.size()>=2:
  source=best[0]
  for i in best:
   if links[i].size()>links[source].size():source=i
  natal=source;destination=source;grazing=5.
 var eligible:Array[int]=[]
 for i in points.size():
  if not links[i].is_empty() and shelters[i].is_finite():eligible.append(i)
 if wooded:found(SILK,maxi(1,eligible.size()/13),eligible)
 found(HIVE,maxi(1,eligible.size()/12),eligible)
 # Prefer the same connected ground as the herd for the first hunter.
 # Existing islands restore their original colony cells from the snapshot.
 var native:Array[int]=[]
 for i in best:
  if families.sites.has(i) and not cells[i].kind:native.append(i)
 if native:found(DEN,1,native)
 found(DEN,maxi(1,eligible.size()/18)-int(not native.is_empty()),eligible)
 if rhythm:rhythm.survey(self)
 var shape:=key
 for i in points.size():
  shape+=str(links[i].keys())+str(points[i].snappedf(.01))+str(shelters[i].is_finite())
 signature=shape.hash()&0xffff

func transit(a:int,b:int)->void:
 source=a;destination=b;travelled=0.;length=0.
 route=links[a][b]
 for i in range(1,route.size()):length+=route[i-1].distance_to(route[i])

func along(distance:float)->Vector3:
 if source<0:return Vector3.INF
 if destination==source or distance<=0.:return points[source]
 for i in range(1,route.size()):
  var gap:=route[i-1].distance_to(route[i])
  if distance<=gap:return route[i-1].lerp(route[i],distance/maxf(.0001,gap))
  distance-=gap
 return points[destination]

func risk(i:int)->float:
 var c:=cells[i]
 var danger:float=c.pressure if c.kind==DEN or c.kind==SILK else 0.
 for j in links[i]:
  if cells[j].kind==DEN:danger=maxf(danger,cells[j].pressure*.57)
 return danger

func depart()->void:
 if rhythm:
  var next:=rhythm.travel(self)
  if next>=0:transit(source,next);return
 var best:=-1
 var score:=-INF
 for j in links[source]:
  var c:=cells[j]
  var rank:float=c.food-risk(j)*.65+(.12 if c.kind==HIVE else 0.)+c.fate*.03
  if previous==j and links[source].size()>1:rank-=.8
  if rank>score:score=rank;best=j
 if best>=0:transit(source,best)

func march(dt:float)->void:
 if source<0:return
 if source==destination:
  var danger:=risk(source)
  grazing=maxf(0.,grazing-dt)
  if danger>.6:flight=4.
  if rhythm and rhythm.pause(self)!="":return
  cells[source].food=maxf(0.,cells[source].food-dt*.047*appetite*(.5+.125*hunt.size()))
  if grazing<=0. or flight>0. or cells[source].food<.18:depart()
 else:
  if length-travelled<6. and cells[destination].kind==DEN:flight=4.
  travelled+=dt*(3.42 if flight>0. else 1.28)
  if travelled>=length:
   visits+=1;previous=source;source=destination
   grazing=5.+cells[source].food*7.;route=PackedVector3Array();travelled=0.;length=0.
 flight=maxf(0.,flight-dt)

# Each forest has a staggered hunting cycle. The model pays for trapped
# workers even if neither end of the link is in rendering distance.
func snared(i:int)->bool:
 return (i==migration.first and migration.fate==migration.CAUGHT) or holding(cells[i])

func holding(c:Dictionary)->bool:
 return c.kind==SILK and c.pressure>=.46 and (beat+int(7*c.fate))%7<4

func disturb(i:int)->void:
 if i<0 or i>=cells.size() or cells[i].kind!=SILK:return
 if snared(i):
  for j in links[i]:
   if cells[j].kind==HIVE:cells[j].pressure=minf(1.,cells[j].pressure+.12)
 migration.release(i)
 cells[i].kind=NONE;cells[i].pressure=0.;cells[i].rest=18

func pollinating()->bool:
 if not rhythm or rhythm.worker=="beetle" or rhythm.rest(rhythm.worker)!="":return false
 for c in cells:
  if c.kind==HIVE and c.pressure>=.12:return true
 return false

func pulse()->void:
 beat=(beat+1)%65536
 var growth:=rhythm.moisture if rhythm else 1.
 var flights:=rhythm.workers() if rhythm else 1.
 var pollinated:=pollinating()
 var arrivals:={}
 # All neighbours see the same occupants, independent of iteration order.
 var before:=cells.duplicate(true)
 var counts:=[0,0,0,0]
 for c in cells:counts[c.kind]+=1
 for i in cells.size():
  var c:=cells[i]
  var predator:=0.
  var workers:=0.
  var web:=0.
  var sibling:=0
  for j in links[i]:
   var adj:Dictionary=before[j]
   if adj.kind==DEN:predator=maxf(predator,adj.pressure)
   if adj.kind==HIVE:workers=maxf(workers,adj.pressure)
   if adj.kind==SILK:web=maxf(web,adj.pressure*(1. if holding(adj) else .48))
   if adj.kind==c.kind:sibling+=1
  # Litter, pollination, shadow and competition. Only empty adjoining
  # sites can be colonised, and a new site cannot spread on this turn.
  var nectar:=0.
  if pollinated and i in [rhythm.spring,rhythm.bower]:
   nectar=.031*maxf(rhythm.blooms.x,rhythm.blooms.y)
  c.food=clampf(c.food+nectar+.024*growth+.042*workers*flights-.025*web+(.029 if c.kind==HIVE else -.039 if c.kind==SILK else 0.),0.,1.)
  if c.rest>0:c.rest-=1
  if c.kind==NONE:continue
  var change:=0.
  match c.kind:
   SILK:change=.015+.068*c.shade+.047*workers-.14*predator-.058*(1.-c.food)
   HIVE:change=.063*c.food*flights-.13*web-.012
   DEN:change=.084*web+.005-.01*maxi(0,sibling-1)
  c.pressure=clampf(c.pressure+change,0.,1.)
  # The patrol rotates over fixed den addresses, even in a lean season.
  if c.kind==DEN:c.pressure=maxf(.08,c.pressure)
  if c.pressure<.06:
   c.kind=NONE;c.rest=8;c.pressure=0.;continue
  if c.pressure<.9 or c.kind==DEN or counts[c.kind]*3>=cells.size():continue
  var best:=-1
  var high:=-INF
  for j in links[i]:
   var target:Dictionary=before[j]
   # Hooves keep the approaches to watering and resting sites clear of webs.
   if rhythm and c.kind==SILK and j in [rhythm.spring,rhythm.bower]:continue
   if not shelters[j].is_finite() or target.rest or target.kind or arrivals.has(j) or families.occupied(j):continue
   var rank:float=(target.shade if c.kind==SILK else target.food)+.21*target.fate
   if rank>high:high=rank;best=j
  if best>=0:
   arrivals[best]=c.kind;counts[c.kind]+=1;c.pressure-=.27
 for j in arrivals:
  cells[j].kind=arrivals[j];cells[j].pressure=.36

 hunt.turn(self)
 migration.turn(self)
 families.turn(self)

func advance(dt:float)->void:
 # Catch up at most three minutes of active island time. No per-animal
 # physics or wall-clock progression for unloaded islands.
 var left:=clampf(dt,0.,180.)
 while left>.00001:
  var step:=minf(left,minf(.5,PERIOD-since))
  march(step)
  left-=step;since+=step
  if since>=PERIOD-.00001:since=0.;pulse()

func snapshot()->String:
 var row:=PackedByteArray([VERSION,signature&255,signature>>8,beat&255,beat>>8,
  source+1,destination+1,previous+1,roundi(grazing*10),roundi(flight*10),roundi(since*10),
  roundi(250.*travelled/maxf(.001,length))])
 row.append_array(migration.pack())
 # Rest applies to empty sites only. Occupied sites use the same six
 # low bits for pressure. 80 cells and 9 lineages fit in 336 base64 bytes.
 for c in cells:
  row.append((int(c.kind)<<6)|(roundi(c.pressure*63.) if c.kind else int(c.rest)))
  row.append(roundi(c.food*255.))
 row.append_array(families.pack())
 row.append_array(hunt.pack())
 return Marshalls.raw_to_base64(row)

func accept(data:String)->bool:
 if data.is_empty() or data.length()>336 or data.length()%4:return false
 for i in data.length():
  var ch:=data.unicode_at(i)
  if ch==61 and i>=data.length()-2:continue
  if ch!=43 and ch!=47 and (ch<48 or ch>57) and (ch<65 or ch>90) and (ch<97 or ch>122):return false
 var row:=Marshalls.base64_to_raw(data)
 if Marshalls.raw_to_base64(row)!=data:return false
 if row.size()<12 or row[0] not in [1,2,3,VERSION] or row[1]+256*row[2]!=signature:return false
 var legacy:=row[0]==1
 var offset:=12 if legacy else 16
 var stride:=3 if legacy else 2
 var end:=offset+cells.size()*stride
 if row.size()<end or (row[0]<3 and row.size()!=end):return false
 var season:=PackedByteArray([0,0,0,0]) if legacy else row.slice(12,16)
 if not migration.valid(self,season):return false
 var a:=row[5]-1
 var b:=row[6]-1
 var old:=row[7]-1
 if a>=cells.size() or b>=cells.size() or old>=cells.size():return false
 if (source<0)!=(a<0) or (a<0 and b!=-1):return false
 if a>=0 and (links[a].is_empty() or (a!=b and not links[a].has(b))):return false
 if row[8]>120 or row[9]>40 or row[10]>40 or row[11]>250:return false
 for i in cells.size():
  var start:=offset+stride*i
  var kind:=row[start]>>6
  if kind and not shelters[i].is_finite():return false
  if legacy and row[start+2]>18 or not legacy and not kind and row[start]>18:return false
  if season[3]==migration.CAUGHT and i==season[1]-1 and kind!=SILK:return false
 var households:=row
 if row[0]==VERSION:
  if row.size()<end+4 or not hunt.valid(self,row):return false
  households=row.slice(0,row.size()-2)
 if row[0]>=3 and not families.restore(self,households,end):return false
 migration.restore(season)
 beat=row[3]+256*row[4];previous=old;grazing=row[8]*.1;flight=row[9]*.1;since=row[10]*.1
 source=a;destination=b;route=PackedVector3Array();length=0.;travelled=0.
 if a!=b:
  transit(a,b);travelled=length*row[11]/250.
 for i in cells.size():
  var c:=cells[i]
  var start:=offset+stride*i
  c.kind=row[start]>>6;c.pressure=(row[start]&63)/63. if c.kind else 0.
  c.food=row[start+1]/255.;c.rest=row[start+2] if legacy else (0 if c.kind else row[start])
 if row[0]<3:families.settle(self)
 hunt.restore(self,row)
 return true
