# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A reservation opens a local activity. Only its normal success path writes
## to the owner's journal. There is deliberately no "give item" RPC.
const B=preload("crown_bloom.gd")
const Garden=preload("botanical_garden.gd")
const Mine=preload("ore_outcrop.gd")
const PLANT=1
const ORE=2
const HUNT=3
const GAME=4
const REGROW_MS=45000
const LEASE_MS=1800
const IDLE_MS=90000
var h
var locks:={}
var seen:={}
var reserved:={}
var kind:=0
var serial:=0
var until:=0
var granted:=false
var done:=false
var progress:=0

static func valid(row)->bool:
 return B.integers(row,3) and row[0]>=0 and row[1]>=0 and (row[1]<=3 or (row[1]==GAME and row[2]<=0)) and row[2]>=-1 and row[2]<=5

static func valid_result(rows)->bool:
 if not rows is Array or rows.size()>4:return false
 for v in rows:
  if not v is Array or v.size()!=4 or not v[0] is String or v[0].length()>40 or not valid(v.slice(1)):return false
 return true

static func allowed(berth:int,slot:int)->bool:
 if slot==GAME:
  var region=preload("egregore_regions.gd")
  return berth>=0 and berth<region.BERTH_CONTACT.size() and region.ISLANDS.has(region.BERTH_CONTACT[berth])
 return (slot==PLANT and berth in Garden.SITES) or (slot==ORE and berth in Mine.SITES) or (slot==HUNT and berth==1)

func reset():
 locks.clear();seen.clear()

func expire(now:int,online:Dictionary):
 for key in locks.keys():
  var lock=locks[key]
  var owner=lock[0]
  if now>=lock[4] or (owner and now>=lock[5]) or (owner and (not online.has(owner) or online[owner].b!=key.x or int(online[owner].w[0])!=lock[1] or int(online[owner].w[1])!=lock[2])):
   locks.erase(key)
 for id in seen.keys():
  if id not in online:seen.erase(id)

func assign(berth:int,rows:Dictionary,now:int)->Array:
 for id in rows:
  var w=rows[id].w
  var slot=int(w[1])
  if not allowed(berth,slot) or not w[0]:continue
  var key=Vector2i(berth,slot)
  if not locks.has(key):
   if w[2]!=0 or w[0]<=seen.get(id,0):continue
   seen[id]=int(w[0]);locks[key]=[id,int(w[0]),slot,0,now+LEASE_MS,now+IDLE_MS]
  var lock=locks[key]
  if lock[0]!=id or lock[1]!=w[0]:continue
  if w[2]==-1:
   locks[key]=["",lock[1],slot,-1,now+REGROW_MS]
   if slot==GAME:locks[key].append(id)
  else:
   if lock[3]!=int(w[2]):lock[5]=now+IDLE_MS
   lock[3]=int(w[2]);lock[4]=now+LEASE_MS
 var result=[]
 for key in locks:
  if key.x!=berth:continue
  var row=locks[key].slice(0,4)
  if key.y==GAME and row[3]<0:row[0]=locks[key][5]
  result.append(row)
 return result

func leave():
 if granted and not done:
  if kind==PLANT:h.garden.close()
  if kind==ORE:h.mine.close()
 kind=0;granted=false;done=false;reserved.clear()

func input()->Array:
 if not kind:return [serial,0,0]
 if done:return [serial,kind,-1]
 if granted:
  if kind==ORE and h.mine.active:progress=h.mine.cut
  elif kind==PLANT and h.garden.active:progress=0 if not h.garden.picked else int(h.garden.picked[0])+1
  else:kind=0;granted=false;progress=0
 return [serial,kind,progress]

func request(slot:int)->bool:
 var shore=h.region_session.shore
 if not shore.net or shore.site<0:return true
 if kind:return false
 if slot in reserved:
  h.notify("Recovering · try again shortly" if reserved[slot][3]<0 else "In use by another explorer")
  return false
 serial+=1;kind=slot;progress=0;until=Time.get_ticks_msec()+3000
 return false

func confirm(slot:int)->bool:
 return not h.region_session.shore.net or h.region_session.shore.site<0 or (kind==slot and granted and not done and Time.get_ticks_msec()<until)

func finish(slot:int):
 if kind==slot and granted:done=true

func apply(rows:Array):
 var next={}
 for row in rows:next[int(row[2])]=row
 var old=reserved;reserved=next
 if old!=next:
  if blocked(GAME) and (not old.has(GAME) or old[GAME]!=next[GAME]):
   h.kit.hunt.mirror(h,next[GAME][0])
  if h.mine.visible and not h.mine.active:
   h.mine.sync_deposit()
   var count=next.get(ORE,["",0,0,0])[3]
   for i in mini(h.mine.deposits.size() if count<0 else int(count),h.mine.deposits.size()):h.mine.deposits[i].hide()
  if h.garden.visible and not h.garden.active:
   h.garden.prepare_flowers()
   var mark=next.get(PLANT,["",0,0,0])[3]
   for index in h.garden.ripe:
    if mark<0 or mark==index+1:h.garden.blossoms[index].hide()
  if h.hare.visible and blocked(HUNT)!=(HUNT in old and old[HUNT][3]<0):h.hare.reset_trail()
 if not kind:return
 var entry=next.get(kind,[])
 if entry and entry[3]>=0 and entry[0]==h.region_session.shore.me and entry[1]==serial:
  until=Time.get_ticks_msec()+LEASE_MS
  if granted:return
  if not h.kit.available():kind=0;return
  granted=true
  var at=h.walker.global_position
  if kind==PLANT and h.garden.visible and at.distance_to(h.garden.global_position)<2.6:h.garden.open(true)
  elif kind==ORE and h.mine.visible and at.distance_to(h.mine.global_position)<3.:h.mine.open(true)
  elif kind==GAME:h.kit.hunt.collect(h)
  elif kind==HUNT and h.hare.prompt()=="hare_catch":h.hare.interact(true)
  else:kind=0;granted=false
 elif entry or granted:
  if not done:
   if granted and kind==PLANT:h.garden.close()
   if granted and kind==ORE:h.mine.close()
   h.notify("Reservation expired · try again" if granted else "Already in use · try again shortly")
  granted=false;done=false;kind=0

func blocked(slot:int)->bool:
 return slot in reserved and reserved[slot][3]<0
