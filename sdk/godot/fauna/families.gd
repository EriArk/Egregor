# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small ground populations share the same sites, food and safe edges as the
## herd. One resident pair per shelter, at most one dependent per pair.
const BURROW:=0
const NEST:=1
const MAX_PAIRS:=9
const GROWN:=15
const INHERIT:=8
const GATE:=1.32
const STRIDE:=8
var sites:={}
var homes:={}
var bound:={} # destination -> nursery
var serial:=0

func occupied(i:int)->bool:
 return homes.has(i) or bound.has(i)

func vacant(map,i:int)->bool:
 return sites.has(i) and not occupied(i) and not map.cells[i].kind and not map.cells[i].rest

func next_id()->int:
 while true:
  serial=serial%65535+1
  var used:=false
  for f in homes.values():
   if serial==f.parent or serial==f.young:used=true;break
  if not used:return serial
 return 0

static func pair(kind:int,founder:int)->Dictionary:
 return {"kind":kind,"parent":founder,"young":0,"age":0,"stores":9,"to":-1,"steps":0}

func quality(map,i:int,kind:int)->float:
 var cell:Dictionary=map.cells[i]
 var cover:float=cell.shade if kind==NEST else 1.-cell.shade
 var score:float=cell.food+.32*cover-.78*map.risk(i)+.07*cell.fate
 for j in map.links[i]:
  var other:Dictionary=map.cells[j]
  if other.kind==map.HIVE:score+=.13*other.pressure
  if other.kind==map.SILK:score-=(.34 if kind==NEST else .12)*other.pressure
 return score

func settle(map)->void:
 homes.clear();bound.clear();serial=0
 var count:=mini(4,maxi(2,sites.size()/10))
 for k in count:
  var kind:=k%2
  var best:=-1
  var high:=-INF
  for i in sites:
   if not vacant(map,i):continue
   # Allow for the first meal of the herd. A busy junction with many
   # paths is a poor nursery if adults will eat through the same grass.
   var value:=quality(map,i,kind)
   if i==map.source and i==map.destination:value-=.047*map.grazing*map.appetite+.28
   for j in map.links[i]:
    if vacant(map,j):value+=.25 if quality(map,j,kind)>.45 else .04
    if homes.has(j):value-=.38
   if value>high:best=i;high=value
  if best<0:break
  var family:=pair(kind,next_id())
  homes[best]=family
  if k<2 and map.cells[best].food>=.48:
   family.young=next_id()
   family.age=8 if kind==BURROW else 2

# A local meadow can repopulate an exhausted territory after it recovers.
func recruit(map,kind:int,origin:int)->bool:
 if kind not in [BURROW,NEST] or origin<0 or origin>=map.cells.size() or homes.size()+bound.size()>=MAX_PAIRS:return false
 var choices:Array=[origin]+map.links[origin].keys()
 var best:=-1
 var high:=.54
 for i in choices:
  if not vacant(map,i) or map.cells[i].food<.5:continue
  var value:=quality(map,i,kind)
  if value>high:best=i;high=value
 if best<0:return false
 homes[best]=pair(kind,next_id())
 return true

static func door(map,i:int)->Vector3:
 var at:Vector3=map.shelters[i]
 return at.move_toward(map.points[i],GATE)

static func duration(map,a:int,b:int)->int:
 # The surveyed edge is a straight horizontal crossing sampled for height.
 var distance:float=map.points[a].distance_to(map.points[b])+door(map,a).distance_to(map.points[a])+door(map,b).distance_to(map.points[b])
 return clampi(ceili(distance/(1.72*map.PERIOD)),1,255)

func crossing(map,i:int,seconds:float)->Vector3:
 var f:Dictionary=homes[i]
 var j:int=f.to
 var start:=door(map,i)
 var end:=door(map,j)
 var a:Vector3=map.points[i]
 var b:Vector3=map.points[j]
 var u:=clampf((f.steps+seconds/map.PERIOD)/duration(map,i,j),0.,1.)
 var left:float=u*(start.distance_to(a)+a.distance_to(b)+b.distance_to(end))
 if left<start.distance_to(a):return start.move_toward(a,left)
 left-=start.distance_to(a)
 if left<a.distance_to(b):return a.move_toward(b,left)
 return b.move_toward(end,left-a.distance_to(b))

func raise_young(map,i:int,f:Dictionary)->bool:
 var c:Dictionary=map.cells[i]
 var threat:float=map.risk(i)
 var food:float=c.food
 for j in map.links[i]:
  var neighbour:Dictionary=map.cells[j]
  if neighbour.kind==map.SILK:
   threat=maxf(threat,neighbour.pressure*(.8 if f.kind==NEST else .39))
  elif neighbour.kind==map.HIVE:food+=.13*neighbour.pressure
 # A hungry settlement stops raising a brood and eventually vacates its site.
 var safe:=food>=.34+threat*.34
 f.stores=clampi(f.stores+(1 if safe else -1),0,15)
 if f.stores==0:return false
 # Cut consumption when supplies are low. A web or a hungry herd can
 # still strip the meadow faster than it regrows.
 var meal:=.042 if f.young else .029
 c.food=maxf(0.,c.food-meal*(1. if safe else .34))
 if f.kind==NEST:
  # Seeds disperse towards open pasture. Raiders also thin young webs.
  for j in map.links[i]:
   var neighbour:Dictionary=map.cells[j]
   if neighbour.kind==map.SILK:neighbour.pressure=maxf(.01,neighbour.pressure-.021)
   elif neighbour.shade<.5:neighbour.food=minf(1.,neighbour.food+.009)
 elif i==map.source and i==map.destination:
  # Grass on an occupied pasture feeds both groups. The herd leaves earlier.
  map.grazing=maxf(0.,map.grazing-.8)
 # Parents can draw down their reserve to finish rearing a dependent.
 if (safe or (f.young and f.stores>=4)) and f.age<GROWN:
  if f.young:f.age+=1
  elif f.stores>=12:
   f.young=next_id();f.age=1;f.stores-=4
 return true

func turn(map)->void:
 if sites.is_empty():return
 var claims:={}
 var departed:=[]
 var founded:={}
 var waiting:=[]
 var order:=homes.keys()
 order.sort()
 for i in order:
  var f:Dictionary=homes[i]
  if f.to>=0:
   f.steps+=1
   if f.steps>=duration(map,i,f.to):
    founded[f.to]=pair(f.kind,f.young)
    f.to=-1;f.steps=0;f.young=0;f.age=0;f.stores=5
   continue
  if not raise_young(map,i,f):
   departed.append(i)
   continue
  if f.age<GROWN:continue
  waiting.append(i)
  var target:=-1
  var score:=.45
  for j in map.links[i]:
   if not vacant(map,j):continue
   var fit:=quality(map,j,f.kind)
   if fit>score:target=j;score=fit
  if target<0:continue
  # Competing young bid before anyone moves. The loser waits and forages.
  var bid:float=score+.048*f.stores
  if not claims.has(target) or bid>claims[target].bid:claims[target]={"from":i,"bid":bid}
 for i in departed:
  homes.erase(i);map.cells[i].rest=8
 for i in founded:
  bound.erase(i);homes[i]=founded[i]
 for j in claims:
  if homes.size()+bound.size()>=MAX_PAIRS:break
  var i:int=claims[j].from
  homes[i].to=j;homes[i].steps=0;bound[j]=i
 # Where there is no open territory a grown animal can inherit the
 # original shelter. Keep turnover bounded even after the island fills.
 for i in waiting:
  var f:Dictionary=homes[i]
  if f.to>=0:continue
  f.steps+=1
  if f.steps>=INHERIT:
   f.parent=f.young;f.young=0;f.age=0;f.steps=0
   f.stores=mini(8,f.stores)

func pack()->PackedByteArray:
 var row:=PackedByteArray([serial&255,serial>>8])
 var order:=homes.keys()
 order.sort()
 for i in order:
  var f:Dictionary=homes[i]
  row.append_array(PackedByteArray([i|(f.kind<<7),f.parent&255,f.parent>>8,f.young&255,f.young>>8,
   f.age|(f.stores<<4),f.to+1,f.steps]))
 return row

# Decode against the candidate cells before replacing any existing state.
func restore(map,row:PackedByteArray,offset:int)->bool:
 var pending:={}
 var targets:={}
 var ids:={}
 var length:=row.size()-offset-2
 if length<0 or length%STRIDE or length>STRIDE*MAX_PAIRS:return false
 for start in range(offset+2,row.size(),STRIDE):
  var i:=row[start]&127
  if not sites.has(i) or pending.has(i) or targets.has(i) or row[16+i*2]!=0:return false
  var f:=pair(row[start]>>7,row[start+1]+256*row[start+2])
  f.young=row[start+3]+256*row[start+4]
  f.age=row[start+5]&15;f.stores=row[start+5]>>4
  f.to=row[start+6]-1;f.steps=row[start+7]
  if not f.parent or not f.stores or bool(f.young)!=bool(f.age):return false
  for id in [f.parent,f.young]:
   if id and ids.has(id):return false
   ids[id]=true
  if f.to>=0:
   if f.age!=GROWN or not sites.has(f.to) or not map.links[i].has(f.to):return false
   if targets.has(f.to) or pending.has(f.to) or row[16+f.to*2] or f.steps>=duration(map,i,f.to):return false
   targets[f.to]=i
  elif f.steps>=INHERIT or (f.steps and f.age!=GROWN):return false
  pending[i]=f
 if pending.size()+targets.size()>MAX_PAIRS:return false
 homes=pending;bound=targets;serial=row[offset]+256*row[offset+1]
 return true
