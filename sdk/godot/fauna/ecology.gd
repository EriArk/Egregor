# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local food chains. All distances are in habitat space. Only the authority
## runs decisions. A peer receives small integers, never meshes or rewards.
const Food=preload("food_web.gd")
const Form=preload("wild_form.gd")
const Gene=preload("genome.gd")
const ROLES={
 "fox":"stalker","crow":"raider","snake":"ambush","spider":"weaver","fish":"filter",
 "hare":"grazer","stag":"browser","shell":"gardener","ram":"grazer",
 "skink":"pouncer","sail":"basker","gill":"filter","frill":"pouncer",
 "coil":"ambush","hood":"ambush","horn":"burrower","tassel":"burrower",
 "bee":"pollinator","moth":"pollinator","beetle":"recycler","darter":"interceptor",
 "chick":"sower","wader":"raider","swift":"interceptor","owl":"stalker",
 "spore":"mycelium","orb":"condenser","bell":"nurse","kite":"disperser"}
const HUNTERS=["stalker","ambush","burrower","pouncer","interceptor","raider"]
const STATES=["Foraging","Resting","Feeding","Fleeing","Weaving","Snared","Hunting","Ambushing","Nesting","Migrating","Away","Escaped","Sleeping","Sheltering"]
const Rhythm=preload("rhythm.gd")
var rhythm:Rhythm
const LANES=[[2,5],[0,4],[1,3],[4,6]]
const REFUGE=24.
var food:Food
var lanes:Array[PackedVector3Array]=[]
var colony:=[]
var silk:=0.
var pollen:=0.
var humus:=0.
var cover:=0.
var age:=0.
var spider:=-1
var brood:=-1
var growing:=0.
var pause:=0.
var next_decision:=0.
var prey_taken:=0
var catches:=0
var departures:Array[int]=[]
var clusters:=false

func setup(web:Food,meadow:bool)->void:
 clusters=meadow
 food=web
 for i in food.consumers.size():
  var genes:Dictionary=food.consumers[i].genes
  var role:String=ROLES[genes.rig]
  if role=="weaver":spider=i
  if meadow and (role in HUNTERS or role=="weaver"):food.consumers[i].resource="insects"
  colony.append({"role":role,"wing":genes.rig in Form.AIR or genes.rig=="fish",
   "size":genes.body.growth,"alternate":genes.get("alternate",false),
   "bias":Gene.unit(genes.identity,"niche"),"away":0.,"safe":0.,"net":-1,"snare":0.,
   "target":-1,"ready":0.,"meals":0,"rest":0.,"den":i,"goal":i,"hunger":0.})
 if meadow and spider>=0 and food.patches.size()==7:
  for pair in LANES:
   lanes.append(PackedVector3Array([food.patches[pair[0]].point,food.patches[pair[1]].point]))

func webs()->int:
 return mini(lanes.size(),floori(silk))

func rate()->float:
 return clampf(1.+pollen*.65+humus*.46-silk*.115,.42,2.)*(rhythm.moisture if rhythm else 1.)

func tick(dt:float)->void:
 age+=dt
 next_decision-=dt
 pause=maxf(0.,pause-dt)
 pollen=maxf(0.,pollen-dt*.016)
 humus=maxf(0.,humus-dt*.009)
 cover=maxf(0.,cover-dt*.005)
 if brood>=0:
  growing+=dt*(.74+cover*.65)
  if growing>=48. or colony[brood].away>0.:
   if growing>=48.:disperse(brood)
   brood=-1;growing=0.
 if not lanes.is_empty():
  var weaver:Dictionary=colony[spider]
  if pause<=0. and weaver.away<=0.:
   # The first web can live on small insects. More sheets require prey.
   if silk<1.:silk=minf(1.,silk+dt*.06)
   else:silk=maxf(1.,silk-dt*.009)
  elif weaver.away>0.:silk=maxf(0.,silk-dt*.08)
 for i in colony.size():
  var m:Dictionary=colony[i]
  m.away=maxf(0.,m.away-dt)
  m.ready=maxf(0.,m.ready-dt)
  m.rest=maxf(0.,m.rest-dt)
  m.safe=maxf(0.,m.safe-dt)
  if m.away<=0.:
   if resting(i)!="":m.hunger=maxf(0.,m.hunger-.4*dt)
   else:m.hunger+=dt
  if m.target>=0 and m.role!="weaver" and m.hunger>12.:
   m.target=-1;m.ready=6.
  if m.net>=0:
   m.snare-=dt
   if m.snare<=0. or m.net>=webs():release(i)

func disperse(i:int)->void:
 if clusters and departures.size()<6:departures.append(i)

func roam(i:int)->bool:
 # Bees cross-pollinate, seed carriers and grazers periodically switch
 # sides. Most snakes stay near their previous feeding place.
 if not clusters:return false
 var m:Dictionary=colony[i]
 var c:=food.consumers[i]
 if m.role in ["ambush","burrower","weaver"]:return false
 if m.hunger>9.:return true
 var interval:=2 if m.wing or m.role in ["sower","browser"] else (3 if m.alternate else 4)
 return (int(c.visits)+i)%interval==interval-1

func feed(i:int,patch:int)->void:
 if not clusters:return
 var m:Dictionary=colony[i]
 m.hunger=0.;m.meals+=1
 var p:Dictionary=food.patches[patch]
 var amount:float=.22+.1*m.bias
 var neighbour:Dictionary=food.patches[(patch+(3 if m.alternate else 2))%food.patches.size()]
 match m.role:
  "pollinator":
   pollen=minf(1.,pollen+amount*1.6)
   neighbour.insects=minf(1.,neighbour.insects+amount*.55)
  "gardener","sower","disperser","browser":
   cover=minf(1.,cover+amount)
   neighbour.stock=minf(1.,neighbour.stock+amount)
  "recycler","mycelium","filter":
   humus=minf(1.,humus+amount*1.6)
   if m.role=="mycelium":cover=minf(1.,cover+amount)
   if m.role=="filter":pollen=minf(1.,pollen+amount*.5)
  "grazer","basker":
   p.stock=maxf(0.,p.stock-amount)
   humus=minf(1.,humus+amount*.7)
  "nurse","condenser":
   cover=minf(1.,cover+amount*1.5)
   for q in food.patches:q.stock=minf(1.,q.stock+amount*.31)
  "weaver":
   if pause<=0. and not lanes.is_empty() and silk<1.:silk=minf(1.,silk+.19)
  "raider":
   if silk>1.:
    silk=maxf(1.,silk-.28)
    for j in colony.size():
     if colony[j].net>=webs():release(j)
 if clusters and m.meals>=3 and brood<0 and m.rest<=0. and (m.role!="weaver" or silk>=1.):
  brood=i;growing=0.;m.meals=0;m.rest=72.;m.den=patch

func edible(hunter:Dictionary,victim:Dictionary)->bool:
 match hunter.role:
  "stalker":return victim.role in ["grazer","sower","pouncer","burrower","ambush"] and victim.size<hunter.size*1.24
  "ambush","burrower":return not victim.wing and victim.role in ["grazer","sower","pouncer","recycler","weaver"]
  "pouncer","raider":return victim.role in ["weaver","pollinator","recycler","interceptor"]
  "interceptor":return victim.wing and victim.role in ["pollinator","mycelium","disperser"]
 return false

func release(i:int)->void:
 var m:Dictionary=colony[i]
 m.net=-1;m.snare=0.;m.safe=12.
 var c:=food.consumers[i]
 # A sharp retreat is visible even when the cut lands halfway between
 # decisions. Leave the animal enough time to get clear of the next sheet.
 c.retreat=int(c.last)
 c.state="Escaped";c.wait=1.22
 if spider>=0 and colony[spider].target==i:colony[spider].target=-1

func cut(index:int)->void:
 if index<0 or index>=webs():return
 silk=float(index)+.12;pause=31.
 for i in colony.size():
  if colony[i].net>=index:release(i)

func depart(i:int,seconds:float)->void:
 food.release(i)
 var m:Dictionary=colony[i]
 if m.net>=0:release(i)
 if brood==i:brood=-1;growing=0.
 m.away=seconds;m.safe=seconds+8.;m.hunger=0.;m.target=-1;m.meals=0
 if i==spider:cut(0)
 var c:=food.consumers[i]
 c.state="Away";c.wait=0.
 for member in colony:
  if member.target==i:member.target=-1

func resting(i:int)->String:
 if not rhythm or not clusters or age<12.:return ""
 return rhythm.rest(food.consumers[i].genes.rig)

func decide(actors:Array)->void:
 if next_decision>0.:return
 next_decision=.12
 # Give a newly occupied patch one foraging circuit before the first hunt.
 if not clusters or age<12.:return
 var busy:=false
 for i in colony.size():
  var m:Dictionary=colony[i]
  if m.net>=0:
   busy=true
   if colony[spider].away<=0. and colony[spider].ready<.01:colony[spider].target=i
  if m.away>0. or m.net>=0:continue
  var c:=food.consumers[i]
  if c.state in ["Fleeing","Escaped"] and c.wait>0.:m.target=-1;continue
  if resting(i)!="":m.target=-1;continue
  var at:Vector3=actors[i].position
  if m.role in HUNTERS and m.ready<=0. and m.net<0 and m.hunger>2.:
   var best:=3.9 if m.role not in ["ambush","burrower"] else 1.6
   for j in colony.size():
    var victim:Dictionary=colony[j]
    if j==i or victim.safe>0. or victim.net>=0 or victim.away>0. or not edible(m,victim):continue
    var distance:=at.distance_to(actors[j].position)
    if distance<best:best=distance;m.target=j
  if m.target>=0:
   var j:int=m.target
   if colony[j].away>0. or (i!=spider and colony[j].net>=0):m.target=-1;continue
   if at.distance_to(actors[j].position)<.44:
    if i==spider:
     if colony[j].net<0:m.target=-1;continue
     silk=minf(4.85,silk+1.24)
    if i!=spider and colony[j].safe>0.:m.target=-1;continue
    prey_taken+=1
    depart(j,REFUGE+8.*colony[j].bias)
    food.release(i);m.ready=14.;c.state="Feeding";c.wait=2.
    feed(i,c.last)
  if m.hunger>18. and m.target<0 and m.net<0:
   if c.state=="Migrating" and at.distance_to(food.patches[m.goal].point)<.3:
    disperse(i);depart(i,14.)
   elif c.state!="Migrating":
    m.goal=(int(c.last)+3)%food.patches.size()
    c.state="Migrating";food.release(i)
 if busy or webs()==0 or colony[spider].away>0.:return
 for i in colony.size():
  var m:Dictionary=colony[i]
  if i==spider or m.safe>0. or m.away>0. or m.role in ["raider","nurse"]:continue
  for k in webs():
   var line:=lanes[k]
   var point:=Geometry3D.get_closest_point_to_segment(actors[i].position,line[0],line[1])
   if point.distance_to(actors[i].position)>.16:continue
   # The outer anchors at food sites are dry guy-lines, never traps.
   if minf(point.distance_to(line[0]),point.distance_to(line[1]))<.49:continue
   if m.size>1.32 or (m.role=="grazer" and m.size>1.1):
    cut(k);m.safe=8.;break
   catches+=1;m.net=k;m.target=-1
   m.snare=(4.7 if m.wing else 3.7)-m.bias*.9
   food.release(i);food.release(spider)
   if colony[spider].ready<.01:colony[spider].target=i
   food.consumers[i].wait=0.
   return

func steer(i:int,actors:Array)->Vector3:
 var m:Dictionary=colony[i]
 var c:=food.consumers[i]
 var at:Vector3=actors[i].position
 if m.away>0.:c.state="Away";return at
 if m.net>=0:c.state="Snared";return at
 if not clusters or age<12. or (c.state in ["Fleeing","Escaped"] and c.wait>0.):return Vector3.INF
 var shelter:=resting(i)
 if shelter!="":
  m.target=-1;food.release(i);c.wait=0.
  var goal:Vector3=food.patches[m.den].point
  c.state=shelter if at.distance_squared_to(goal)<.04 else "Migrating"
  return goal
 if c.state in ["Sleeping","Sheltering"]:c.state="Foraging"
 if m.target>=0:
  food.release(i);c.state="Hunting";c.wait=0.
  return actors[m.target].position
 if c.state=="Migrating":return food.patches[m.goal].point
 if c.wait>0.:return Vector3.INF
 if brood==i and growing<3.:
  food.release(i);c.state="Nesting";return food.patches[m.den].point
 if m.role in ["ambush","burrower"] and m.hunger<5.:
  c.state="Ambushing";return at
 if i==spider and pause<=0. and not lanes.is_empty() and m.hunger<5.5:
  food.release(i);c.state="Weaving";return lanes[mini(webs(),lanes.size()-1)][0]
 return Vector3.INF

# One bounded row fits inside the existing shore delta, including all timers
# required to continue after a change of leader. Keep wire and save identical.
const HEAD=[3600,485,100,100,100,3,480,310]
const BODY=[320,410,4,65,3,140,3,720,15,15,190]
func pack()->Array:
 var row:=[mini(3600,roundi(age*10)),floori(silk*100+.00001),roundi(pollen*100),roundi(humus*100),roundi(cover*100),brood+1,roundi(growing*10),roundi(pause*10)]
 for m in colony:
  row.append_array([roundi(m.away*10),roundi(m.safe*10),m.net+1 if m.net<webs() else 0,roundi(m.snare*10),m.target+1,
   roundi(m.ready*10),mini(3,m.meals),roundi(m.rest*10),m.den,m.goal,mini(190,roundi(m.hunger*10))])
 return row

static func valid(row:Variant,n:int,points:int=16)->bool:
 if not row is Array or n<1 or n>3 or row.size()!=HEAD.size()+n*BODY.size():return false
 for k in row.size():
  var v:Variant=row[k]
  var limit:int=HEAD[k] if k<HEAD.size() else BODY[(k-HEAD.size())%BODY.size()]
  if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v) or v<0 or v>limit or int(v)!=v:return false
 if row[5]>n:return false
 for i in n:
  var at:=HEAD.size()+i*BODY.size()
  if row[at+4]>n or row[at+4]==i+1 or row[at+8]>=points or row[at+9]>=points:return false
 return true

func restore(row:Variant)->bool:
 if not valid(row,colony.size(),food.patches.size()):return false
 if lanes.is_empty() and row[1]>0:return false
 for i in colony.size():
  var net:int=row[HEAD.size()+i*BODY.size()+2]
  if net>mini(lanes.size(),floori(row[1]*.01)) or (net>0 and i==spider):return false
 age=row[0]*.1;silk=row[1]*.01;pollen=row[2]*.01;humus=row[3]*.01;cover=row[4]*.01
 brood=int(row[5])-1;growing=row[6]*.1;pause=row[7]*.1
 for i in colony.size():
  var at:=HEAD.size()+i*BODY.size()
  var m:Dictionary=colony[i]
  m.away=row[at]*.1;m.safe=row[at+1]*.1;m.net=int(row[at+2])-1;m.snare=row[at+3]*.1;m.target=int(row[at+4])-1
  m.ready=row[at+5]*.1;m.meals=int(row[at+6]);m.rest=row[at+7]*.1
  m.den=int(row[at+8]);m.goal=int(row[at+9]);m.hunger=row[at+10]*.1
 return true

func projected_silk(seconds:float)->float:
 if spider<0 or lanes.is_empty():return 0.
 var time:=maxf(0.,minf(seconds,180.)-maxf(pause,colony[spider].away))
 if time<=0.:return silk
 var hunters:=0
 var forage:=0.
 for m in colony:
  if edible(m,colony[spider]):hunters+=1
 for patch in food.patches:forage+=float(patch.insects)/food.patches.size()
 # Mature colonies occupy neighbouring branches if there is a supply
 # of flying insects. Visiting raiders keep even a mature clearing open.
 if hunters>0:return maxf(0.,silk-time*.021*hunters)
 var sheets:=silk
 if sheets<1.:
  var initial:=minf(time,(1.-sheets)/.06)
  sheets+=initial*.06;time-=initial
  if time<=0.:return sheets
 return clampf(sheets+time*(forage-.32)*.025,1.,4.85)

func resume(seconds:float)->void:
 if seconds<=0.:return
 # Coarse competition while unloaded, with no scripted kills or loot.
 var spread:=projected_silk(seconds)
 for m in colony:
  m.target=-1
  m.hunger=0.
 tick(minf(seconds,180.))
 silk=spread
 for m in colony:m.hunger=minf(3.,m.hunger)
 for i in colony.size():
  if colony[i].net>=0:release(i)

func intercept(start:Vector3,end:Vector3)->int:
 var closest:=INF
 var hit:=-1
 for k in webs():
  var lane:=lanes[k]
  var axis:=lane[1]-lane[0]
  var plane:=Plane(axis.cross(Vector3.UP).normalized(),lane[0])
  var point:Variant=plane.intersects_segment(start,end)
  if point==null:continue
  var t:float=Vector2(point.x-lane[0].x,point.z-lane[0].z).dot(Vector2(axis.x,axis.z))/Vector2(axis.x,axis.z).length_squared()
  if t<0. or t>1.:continue
  var height:float=point.y-lane[0].lerp(lane[1],t).y
  if height<0. or height>1.95:continue
  var d:=start.distance_squared_to(point)
  if d<closest:closest=d;hit=k
 return hit
