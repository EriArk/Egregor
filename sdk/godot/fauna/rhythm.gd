# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A field observation, never an independent clock. The host supplies the
## local hour and the same front used by the sky. No scene nodes or RNG.
const NOCTURNAL=["owl","fox","moth","tassel","spore","bell"]
const DELICATE=["bee","swift","moth","darter","chick","kite"]
const BLOOMS=["sun-cup","moon-lace","rain-bell"]
var hour:=12.
var day:=1.
var rain:=0.
var cloud:=0.
var wind:=Vector2.ZERO
var heat:=0.
var moisture:=1.
var blooms:=Vector3.ZERO
var hunter:=""
var worker:=""
var spring:=-1
var bower:=-1
var to_water:=PackedInt32Array()
var to_shade:=PackedInt32Array()

static func light_at(hour_of_day:float)->float:
 return smoothstep(-.24,.27,sin((hour_of_day-6.)*TAU/24.))

func observe(local_hour:float,cover:float,shower:float,breeze:Vector2,arid:bool)->void:
 hour=local_hour;cloud=cover;rain=shower;wind=breeze
 day=light_at(hour)
 heat=maxf(0.,sin((hour-7.)*TAU/24.))*(1.-.48*cloud)+(.14 if arid else 0.)
 moisture=clampf(.93+.34*rain-.39*heat,.52,1.22)
 blooms=Vector3(day*(1.-smoothstep(.51,.92,cloud)),(1.-day)*(1.-.72*rain),smoothstep(.05,.72,rain))

func rest(rig:String)->String:
 if rig=="fish" or rig=="spider":return ""
 if rain>.43 and rig in DELICATE:return "Sheltering"
 if rig in NOCTURNAL:
  if day>.76:return "Sleeping"
 elif day<.18 and rig not in ["orb","gill","wader"]:return "Sleeping"
 if heat>.9 and rig in ["skink","sail","frill","beetle"]:return "Sheltering"
 return ""

func workers()->float:
 if not rest(worker).is_empty():return .13
 return .38+.62*maxf(blooms.x,maxf(blooms.y,blooms.z))

func activity()->String:
 if rain>.52:return "Sheltering"
 if hour>=21. or hour<4.6:return "Sleeping"
 if heat>.67:return "Drinking"
 return ""

# Survey only the connected range. Stable ties and the original terrain
# (not mutable food or colony pressure) keep landmarks fixed after a rejoin.
func survey(m)->void:
 if m.natal<0:return
 var range_ids:Array[int]=m.component(m.natal)
 var low:=INF
 for i in range_ids:
  var score:float=m.points[i].y+.45*m.cells[i].shade+8.*m.cells[i].get("grade",0.)
  if m.cells[i].kind in [m.SILK,m.DEN]:score+=100.
  if score<low:low=score;spring=i
 var high:=-INF
 for i in range_ids:
  if i==spring:continue
  var score:float=m.cells[i].shade+.04*m.links[i].size()-m.cells[i].get("grade",0.)
  if m.cells[i].kind in [m.SILK,m.DEN]:score-=100.
  if score>high:high=score;bower=i
 to_water=distances(m,spring)
 to_shade=distances(m,bower)

static func distances(m,goal:int)->PackedInt32Array:
 var hops:=PackedInt32Array()
 hops.resize(m.points.size());hops.fill(-1)
 if goal<0:return hops
 var queue:Array[int]=[goal]
 hops[goal]=0
 var index:=0
 while index<queue.size():
  var i:=queue[index];index+=1
  for j in m.links[i]:
   if hops[j]>=0:continue
   hops[j]=hops[i]+1
   queue.append(j)
 return hops

func pause(m)->String:
 if m.flight>0. or m.source<0 or m.source!=m.destination:return ""
 var need:=activity()
 if need=="" or m.source!=(spring if need=="Drinking" else bower):return ""
 return need

func travel(m)->int:
 var need:=activity()
 if need=="" or m.flight>0.:return -1
 var hops:=to_water if need=="Drinking" else to_shade
 var best:=-1
 var danger:=INF
 for j in m.links[m.source]:
  if hops[j]>=hops[m.source] or hops[j]<0:continue
  var risk:float=m.risk(j)
  if risk<danger:best=j;danger=risk
 return best
