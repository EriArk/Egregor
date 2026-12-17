# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Seasonal visitors. A departure at the source is followed by a travelling
## window, two stops in connected habitat and a quiet period. No world names,
## models, wall clock or pilot discovery flags belong in the simulation.
const Gene=preload("genome.gd")
const Ecology=preload("ecology.gd")
const PERIOD:=96
const CROSSING:=26
const RIGS:=["kite","bell","orb","spore","kite","orb","spore","bell"]
const STEPS:=24 # One step per four seconds.
const LENGTH:=STEPS*8
const CLEAR:=0
const CAUGHT:=1
const SAVED:=2
const LOST:=3
var index:=-1
var first:=-1
var second:=-1
var fate:=CLEAR

static func departure(now:float)->int:
 return posmod(floori(now/PERIOD),RIGS.size())

func family()->int:
 return index/STEPS if index>=0 else -1

func phase()->int:
 return index%STEPS

func roost()->int:
 if phase()>=3 and phase()<9:return first
 if phase()>=13 and phase()<19:return second
 return -1

func role()->String:
 return Ecology.ROLES[RIGS[family()]] if index>=0 else ""

func airborne()->bool:
 return first>=0 and phase()<22

static func travel(key:String)->int:
 return CROSSING+4*floori(Gene.unit(key,"flight-time")*13.)

func seed(map,seconds:float)->void:
 var next:=posmod(floori((seconds-travel(map.key))/map.PERIOD),LENGTH)
 if index>=0 and next/STEPS==family():
  # Do not select a different path when a save is reopened mid-flight.
  while index<next:turn(map)
  return
 index=next;pick(map)

func pick(map)->void:
 first=-1;second=-1;fate=CLEAR
 var job:=role()
 var best:=-INF
 for i in map.cells.size():
  if map.links[i].is_empty():continue
  var c:Dictionary=map.cells[i]
  # The strongest current is not necessarily the best feeding site.
  var score:float=.72*c.flux+Gene.unit(map.key+"/wind/"+str(family()),str(i))*.38
  match job:
   "mycelium":score+=c.shade*.49
   "condenser":score+=.71*(1.-c.food)
   "nurse":score+=.82 if c.kind==map.HIVE else .0
   "disperser":score+=.51*c.food+(.45 if c.kind==map.HIVE else .0)
  if c.kind==map.SILK and job in ["disperser","mycelium"]:score+=.48
  if score>best:first=i;best=score
 if first<0:return
 best=-INF
 for j in map.links[first]:
  var c:Dictionary=map.cells[j]
  var score:float=1.-c.food+.34*c.flux-.32*map.risk(j)
  if job=="nurse" and c.kind==map.HIVE:score+=.63
  if score>best:second=j;best=score

func release(cell:int)->void:
 if fate==CAUGHT and first==cell:fate=SAVED

func turn(map)->void:
 if index<0:return
 index=(index+1)%LENGTH
 if phase()==0:pick(map)
 if first<0:return
 var c:Dictionary=map.cells[first]
 if phase()==3 and c.kind==map.SILK and c.pressure>.36 and role() in ["mycelium","disperser"]:
  fate=CAUGHT
 if fate==CAUGHT:
  if c.kind!=map.SILK:fate=SAVED
  elif phase()==9:
   fate=LOST
   c.pressure=minf(1.,c.pressure+.23)
 if phase()==5 or phase()==15:feed(map,roost())

# Travellers transfer matter once per stop. The presence of a camera, a
# second player or a close-up meadow cannot trigger a second delivery.
func feed(map,at:int)->void:
 var c:Dictionary=map.cells[at]
 var share:=.5 if fate in [LOST,CAUGHT] else 1.
 match role():
  "condenser":
   c.food=minf(1.,c.food+.31)
   for j in map.links[at]:map.cells[j].food=minf(1.,map.cells[j].food+.094)
  "nurse":
   if c.kind==map.HIVE:c.pressure=minf(1.,c.pressure+.27)
   if c.kind==map.NONE:c.rest=maxi(0,c.rest-3)
   c.food=minf(1.,c.food+.11)
  "disperser":
   if at==first:c.food=maxf(0.,c.food-.12)
   else:
    c.food=minf(1.,c.food+.36*share)
    if c.kind==map.NONE and c.rest==0 and not map.families.occupied(at) and c.food>.65 and map.shelters[at].is_finite() and fate!=LOST:
     for j in map.links[at]:
      if map.cells[j].kind==map.HIVE and map.cells[j].pressure>.6:
       c.kind=map.HIVE;c.pressure=.24;map.cells[j].pressure-=.12
       break
  "mycelium":
   c.food=minf(1.,c.food+.28*share)
   if c.kind==map.DEN:c.pressure=maxf(.08,c.pressure-.12*share)
   for j in map.links[at]:
    if map.cells[j].kind==map.HIVE:map.cells[j].pressure=minf(1.,map.cells[j].pressure+.12*share)

func influence(eco)->void:
 match role():
  "nurse":
   if eco.brood>=0:eco.growing=minf(47.9,eco.growing+2.5)
   eco.cover=minf(1.,eco.cover+.055)
  "mycelium":
   eco.humus=minf(1.,eco.humus+.064);eco.cover=minf(1.,eco.cover+.034)
  "disperser":eco.pollen=minf(1.,eco.pollen+.11)
  "condenser":
   for p in eco.food.patches:p.stock=minf(1.,p.stock+.052)

func pack()->PackedByteArray:
 return PackedByteArray([index+1,first+1,second+1,fate])

func valid(map,row:PackedByteArray)->bool:
 if row.size()!=4 or row[0]>LENGTH or row[3]>LOST:return false
 var a:=row[1]-1
 var b:=row[2]-1
 if a<0:return b<0 and row[3]==CLEAR
 if not row[0] or a>=map.cells.size() or not map.links[a].has(b):return false
 var step:=(row[0]-1)%STEPS
 if row[3]!=CLEAR:
  if RIGS[(row[0]-1)/STEPS] not in ["spore","kite"] or step<3:return false
  if row[3]==LOST and step<9 or row[3]==CAUGHT and step>=9:return false
 return true

func restore(row:PackedByteArray)->void:
 index=row[0]-1;first=row[1]-1;second=row[2]-1;fate=row[3]
