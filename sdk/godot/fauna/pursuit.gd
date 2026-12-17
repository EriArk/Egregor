# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One hunting party per island. Dens take turns, so all peers reconstruct
## the same outing from a single edge, the island clock and the den list.
const Family=preload("families.gd")
enum Strategy { RAIDER, SWOOP, COIL }
var strategy:=Strategy.COIL
const PERIOD:=16
const FULL:=120
const BROOD:=60
var den:=-1
var target:=-1
var raid:=false
var fed:=false
var stock:=FULL
var guard:=false # local players within reach, refreshed by the island leader
var path:=PackedVector3Array()
var length:=0.

func size()->int:
 # The breeding adult and a dependent always survive.
 return 2+stock/BROOD

func harvest(m)->bool:
 if stock<FULL or m.source<0:return false
 stock=BROOD
 m.flight=4.
 return true

static func owner(m,beat:int,row:=PackedByteArray())->int:
 var choices:=[]
 for i in m.cells.size():
  var kind:int=m.cells[i].kind if row.is_empty() else row[16+2*i]>>6
  if kind==m.DEN and m.families.sites.has(i) and not m.links[i].is_empty():choices.append(i)
 return -1 if choices.is_empty() else int(choices[(beat/PERIOD)%choices.size()])

func trace(m,origin:int,dest:int,nursery:bool)->void:
 den=origin;target=dest;raid=nursery;fed=false;guard=false
 path.clear();length=0.
 if den<0:return
 path.append(Family.door(m,den))
 path.append_array(m.links[den][target])
 if raid:path.append(m.shelters[target].move_toward(m.points[target],2.16))
 for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])

func choose(m)->void:
 var home:=owner(m,m.beat)
 if home<0:
  trace(m,-1,-1,false)
  return
 var pick:=-1
 var high:=-INF
 for i in m.links[home]:
  var c:Dictionary=m.cells[i]
  var score:float=c.food*.4+c.shade*.43+fposmod(c.fate*13.+float(m.beat/PERIOD)*.37,1.)*.66
  # Raiders smell stores, owls patrol webs and snakes wait for traffic.
  if m.families.homes.has(i):score+=1.18 if strategy==Strategy.RAIDER else .87
  if c.kind==m.HIVE:score+=c.pressure*(1.05 if strategy==Strategy.RAIDER else .34)
  if c.kind==m.SILK:score+=c.pressure*(1.25 if strategy==Strategy.SWOOP else .62)
  if m.destination==i or m.source==i:
   var eta:float=(m.length-m.travelled)/1.28
   score+=1.82 if eta>18. and m.destination==i else .53
  elif strategy==Strategy.COIL and m.links[i].has(m.destination):score+=1.34
  elif m.links[i].has(m.destination):score+=.51
  if score>high:pick=i;high=score
 trace(m,home,pick,m.families.homes.has(pick))

func time(m)->float:
 return float(m.beat%PERIOD)*m.PERIOD+m.since

func distance_at(t:float)->float:
 var hide:=maxf(0.,length-4.6)
 if t<24.:return hide*clampf((t-4.)/20.,0.,1.)
 if t<40.:return lerpf(hide,length,smoothstep(33.9,35.7,t))
 return length*clampf((64.-t)/24.,0.,1.)

func along(d:float)->Vector3:
 if den<0:return Vector3.INF
 for i in range(1,path.size()):
  var gap:=path[i-1].distance_to(path[i])
  if d<=gap:return path[i-1].move_toward(path[i],maxf(0.,d))
  d-=gap
 return path[-1]

func state(t:float)->String:
 if t<4.:return "Resting"
 if t<24.:return "Stalking"
 if t<33.9:return "Ambushing"
 if t<36.:return "Pouncing"
 if t<40.:return "Feeding" if fed else "Repelled"
 return "Returning"

func danger(m,i:int)->bool:
 return i==target and m.beat%PERIOD in [6,7,8,9]

func resolve(m)->void:
 var cell:Dictionary=m.cells[den]
 var prey:Dictionary=m.cells[target]
 var nest:Dictionary=m.families.homes.get(target,{})
 var near:bool=m.source>=0 and path[-1].distance_to(m.along(m.travelled))<4.25
 if near:
  # A startled herd outruns the strike. The adult takes the outside line.
  if not guard and m.flight<=0. and stock>=BROOD and (prey.shade>.24 or strategy==Strategy.COIL):
   stock-=BROOD;fed=true
  m.flight=4.
 elif raid and nest and nest.to<0:
  # Parents with stores can stand guard. Hungry pairs risk losing their
  # cache, interrupting rearing until the pasture feeds them again.
  if not guard:
   fed=nest.stores<7
   nest.stores=maxi(1,nest.stores-(4 if fed else 2))
 elif prey.kind==m.SILK:
  prey.pressure=maxf(.01,prey.pressure-(.42 if strategy==Strategy.SWOOP else .24))
  fed=true
 elif prey.kind==m.HIVE and prey.pressure>.32:
  # Pick off workers. A weak hive attracts fewer hunters and can recover.
  prey.pressure-=.19 if strategy==Strategy.RAIDER else .09
  fed=true
 elif not prey.kind and not nest and prey.food>.65 and cell.pressure<.65:
  # After failed sorties, forage for grubs in an undisturbed pasture.
  # Compete for biomass without inventing a kill or removing a calf.
  prey.food-=.21
  fed=true
 cell.pressure=clampf(cell.pressure+(.22 if fed else -.092),.19,1.)

func turn(m)->void:
 if stock<FULL and m.source>=0:
  var pasture:Dictionary=m.cells[m.source]
  if pasture.food>=.4 and m.flight<=0. and m.risk(m.source)<.6:
   stock+=1
 var phase:int=m.beat%PERIOD
 if phase==0:trace(m,-1,-1,false)
 elif phase==1 and (not m.rhythm or m.rhythm.rest(m.rhythm.hunter)==""):choose(m)
 elif phase==9 and den>=0:resolve(m)

func pack()->PackedByteArray:
 return PackedByteArray([target+1+(128 if raid else 0),stock+(128 if fed else 0)])

# Version 4 adds two bytes after the variable-length family block.
# Validate against the incoming graph before mutating either subsystem.
func valid(m,row:PackedByteArray)->bool:
 var dest:=(row[-2]&127)-1
 var phase:=(row[3]+256*row[4])%PERIOD
 if (row[-1]&127)>FULL or (row[-1]>=128 and phase<9):return false
 if dest<0:return row[-2]==0 and row[-1]<128
 if not phase or (row[-2]>=128 and not m.families.sites.has(dest)):return false
 var home:=owner(m,row[3]+256*row[4],row)
 return home>=0 and m.links[home].has(dest)

func restore(m,row:PackedByteArray)->void:
 if row[0]<4:
  trace(m,-1,-1,false);stock=FULL
  return
 var dest:=(row[-2]&127)-1
 trace(m,owner(m,m.beat) if dest>=0 else -1,dest,row[-2]>=128)
 stock=row[-1]&127;fed=row[-1]>=128
