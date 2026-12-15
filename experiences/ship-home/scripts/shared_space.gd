# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Replicate legs, not transforms. Private contracts and cargo stay with their owner.
const Wire=preload("res://addons/avatar/world_session.gd")
const Director=preload("region_director.gd")
const R=preload("egregore_regions.gd")
const DAMAGE=[25,34,48,9,14]
const DELAY=[150,415,700,200,440]
var region
var lanes:Dictionary={}
var stamp:=-1
var source:=""
var remote_sector:=-1
var serial:=0
var signal_hit:Array=[]
var expires:=0
var seen:Dictionary={}
var flash:Array=[]
var flash_until:=0
var shown:=[]
var guest_stamp:=-1

func bind(session):
 region=session
 region.flight.avionics.sky=self

func reset():
 lanes.clear();seen.clear();signal_hit=[];flash=[];shown=[]
 remote_sector=-1;stamp=-1;guest_stamp=-1;source=""

func follower()->bool:
 var n=region.link
 return n.admitted and n.linked and not n.legacy and not n.releasing and not n.is_host() and region.sector==region.flight.avionics.sector

func current()->bool:
 return remote_sector==region.flight.avionics.sector and Time.get_ticks_msec()-stamp<2200 and (follower() or region.ship.crew.bridge.guest)

func sample()->Array:
 var a=region.flight.avionics
 var legs:=[]
 for id in Director.FLEET.keys()+Director.RESPONDERS:
  if R.CONTACTS[id].sector!=a.sector:continue
  if current() and lanes.has(id):
   var copy:Array=lanes[id].duplicate()
   copy[4]+=Time.get_ticks_msec()-stamp
   legs.append(copy)
  else:
   var s=a.world.vessel(id)
   var phase:=1 if a.world.underway(id) else (2 if s.phase=="service" else 0)
   # A vessel waiting without a departure has no leg duration.
   legs.append([id,s.site,s.to,phase,roundi((a.world.now+a.world.fraction-s.start)*1000),maxi(0,s.until-s.start)])
 return [a.sector,roundi(a.npc_shield),roundi(a.disabled_time*1000),legs,flash if Time.get_ticks_msec()<flash_until else []]

static func valid(frame,sector:int)->bool:
 if not frame is Array or frame.size()!=5 or not Wire.numbers(frame.slice(0,3),3,30000):return false
 if frame[0]!=sector or frame[1]<0 or frame[1]>100 or frame[2]<0 or sector<0 or sector>=R.ORIGINS.size():return false
 if not frame[3] is Array or frame[3].size()>16:return false
 var ids:={}
 for row in frame[3]:
  if not Wire.numbers(row,6,1e12):return false
  for value in row:
   if int(value)!=value:return false
  var id:=int(row[0])
  if ids.has(id) or not (Director.FLEET.has(id) or id in Director.RESPONDERS) or R.CONTACTS[id].sector!=sector:return false
  ids[id]=true
  for port in [int(row[1]),int(row[2])]:
   if not Director.PORTS.has(port) or R.CONTACTS[port].sector!=sector:return false
  if row[3]<0 or row[3]>2 or row[5]<0 or row[5]>86400:return false
 return frame[4]==[] or valid_event(frame[4])

func apply(frame):
 var a=region.flight.avionics
 var was_active:bool=a.disabled_time<=0
 var was_shielded:bool=a.npc_shield>0.
 lanes.clear()
 for row in frame[3]:lanes[int(row[0])]=row
 stamp=Time.get_ticks_msec();remote_sector=int(frame[0])
 a.npc_shield=frame[1];a.disabled_time=frame[2]*.001
 if a.disabled_time>0 and a.hostile_id>=0:
  a.retaliation=0;a.lock_id=-1;a.seeker=0
  if was_active and not region.ship.crew.bridge.guest:
   a.debris[a.sector]=a.position_of(a.hostile_id)
   if a.hostile_id==R.JACKAL:a.world.pirate_quiet_until=a.world.now+ceili(a.disabled_time)
   a.say(a.CATALOG[a.hostile_id].name+" disabled")
 if frame[4]!=[] and shown!=frame[4]:
  shown=frame[4].duplicate();replay(shown,int(was_shielded))

func has(id:int)->bool:return current() and lanes.has(id)

func position(id:int,offset:float)->Vector3:
 var w=region.flight.avionics.world
 var row=lanes[id]
 var t:float=(row[4]+clampi(Time.get_ticks_msec()-stamp,0,550))*.001+offset
 return w.leg_position(id,int(row[1]),int(row[2]),int(row[3]),t,row[5])

func event(kind:int,point:Vector3)->Array:
 serial=posmod(serial,10000000)+1
 var p:Vector3=point-R.ORIGINS[region.flight.avionics.sector]
 return [serial,kind,roundi(p.x*10),roundi(p.y*10),roundi(p.z*10)]

static func valid_event(e)->bool:
 if not Wire.numbers(e,5,10000000):return false
 for n in e:
  if int(n)!=n:return false
 return e[0]>0 and e[1]>=0 and e[1]<DAMAGE.size() and absf(e[2])<=410000 and absf(e[3])<=410000 and absf(e[4])<=410000

func strike(amount:float,origin:Vector3)->bool:
 var kind:=DAMAGE.find(int(amount))
 if kind<0:return false
 if follower():
  signal_hit=event(kind,origin);expires=Time.get_ticks_msec()+650
  return true
 if not region.ship.crew.bridge.guest:
  replay(event(kind,origin))
 return false

func replay(e:Array,prior:int=-1):
 flash=e;flash_until=Time.get_ticks_msec()+410
 var a=region.flight.avionics
 if a.hostile_id<0:return
 var start:Vector3=R.ORIGINS[a.sector]+Vector3(e[2],e[3],e[4])*.1
 var end:Vector3=a.position_of(a.hostile_id)
 if start.distance_to(end)>800 or region.flight.location.distance_to(end)>1400:return
 a.impact_arc(start,end,int(e[1]),a.npc_shield>0. if prior<0 else prior==1)

# A follower requests a pursuit. The host places it at the last fresh pose,
# never at coordinates supplied by the request.
func call_pursuit():
 serial+=1;signal_hit=[serial,region.sector];expires=Time.get_ticks_msec()+950

static func valid_call(row,sector:int)->bool:
 return Wire.numbers(row,2,1e9) and row[0]>0 and row[0]==int(row[0]) and row[1]==sector and sector!=1

func pursuit(peer:String,row:Array,pose:Array,now:int):
 var a=region.flight.avionics
 if not valid_call(row,a.sector) or pose.size()!=11 or pose[0]!=1:return
 var last:Array=seen.get(peer,[0,0])
 if row[0]<=last[0]:return
 seen[peer]=[row[0],last[1]]
 if a.raid.active(a) or a.raid.grace>0. or a.disabled_time>0. or a.world.pirate_quiet_until>a.world.now:return
 var p:=Vector3(pose[1],pose[2],pose[3])
 if p.length()>R.FLIGHT_RADIUS-400.:return
 var q:=Quaternion(pose[4],pose[5],pose[6],pose[7]).normalized()
 a.raid.spawn(a,R.ORIGINS[a.sector]+p,Basis(q))
 a.raid.grace=115.

func visual():
 if signal_hit and Time.get_ticks_msec()<expires:return signal_hit
 return null

func receive(peer:String,e:Array,pose:Array,now:int):
 var a=region.flight.avionics
 if a.hostile_id<0 or not valid_event(e) or pose.size()!=11 or pose[0]!=1:return
 var last:Array=seen.get(peer,[0,0])
 if e[0]<=last[0]:return
 seen[peer]=[e[0],last[1]]
 if now<last[1] or a.disabled_time>0:return
 var origin:=Vector3(e[2],e[3],e[4])*.1
 var kind:=int(e[1])
 if origin.distance_to(Vector3(pose[1],pose[2],pose[3]))>(12020. if kind>=3 else 110.):return
 origin+=R.ORIGINS[a.sector]
 if origin.distance_to(a.position_of(a.hostile_id))>[545,530,680,425,335][kind]:return
 seen[peer][1]=now+DELAY[kind]
 replay(event(kind,origin))
 a.resolve_hostile(DAMAGE[kind],false)
 if a.disabled_time<=0:a.watch.challenge(peer,DAMAGE[kind])

func networked()->bool:
 var n=region.link
 return n.admitted and n.linked and not n.releasing and not n.legacy and region.sector==region.flight.avionics.sector

func pilot()->String:
 return region.link.visit if networked() else "solo"

func update(dt:=0.):
 var n=region.link
 if region.ship.crew.bridge.guest:return
 var key=str(n.generation)+"/"+str(region.sector)+"/"+n.instance
 if source!=key:
  if source!="":
   reset();region.flight.avionics.watch.reset()
  source=key
 if not networked():return
 var a=region.flight.avionics
 if not n.is_host():
  a.watch.age=minf(a.watch.SWEEP,a.watch.age+dt)
  return
 var now:=Time.get_ticks_msec()
 var pilots:={}
 for id in n.poses:
  var pos:Array=n.poses[id]
  if pos.size()==11 and pos[0]==1 and n.members.has(id) and now-n.last_seen.get(id,0)<750:
   pilots[id]=R.ORIGINS[a.sector]+Vector3(pos[1],pos[2],pos[3])
 a.watch.step(a,dt,n.visit,pilots)
 for id in seen.keys():
  if not n.members.has(id):seen.erase(id)
 for id in n.visuals:
  if n.members.has(id) and n.poses.has(id) and now-n.last_seen.get(id,0)<750:
   if n.visuals[id].size()==5:receive(id,n.visuals[id],n.poses[id],now)
   elif n.visuals[id].size()==2:pursuit(id,n.visuals[id],n.poses[id],now)

# Only the captain joins the public room. Guests see nearby pilots through that link.
func cabin()->Dictionary:
 var n=region.link
 var result={"watch":region.flight.avionics.watch.packet(),"sky":sample(),"time":region.flight.avionics.orbit_time,"peers":[]}
 var a=region.flight.avionics
 if a.raid.active(a):result.raid=a.raid.packet(a)
 for peer in n.poses:
  var pose:Array=n.poses[peer]
  if pose[0]==1 and n.members.has(peer) and result.peers.size()<3:
   result.peers.append([str(n.members[peer]).left(32),pose])
 return result

func valid_cabin(data,sector:int)->bool:
 if not data is Dictionary or not valid(data.get("sky"),sector) or not Wire.numbers([data.get("time")],1,1e12):return false
 if not region.flight.avionics.raid.valid(data.get("raid",[])):return false
 if data.has("watch") and not region.flight.avionics.watch.valid(data.watch):return false
 if not data.get("peers") is Array or data.peers.size()>3:return false
 for pair in data.peers:
  if not pair is Array or pair.size()!=2 or not pair[0] is String or pair[0].length()>32:return false
  if not region._valid(pair[1]) or pair[1][0]!=1:return false
 return true

func aboard(data:Dictionary,tick:int):
 if guest_stamp==tick:return
 guest_stamp=tick
 var a=region.flight.avionics
 a.orbit_time=data.time
 a.raid.restore(a,data.get("raid",[]))
 apply(data.sky)
 if data.has("watch"):a.watch.restore(a,data.watch,"")
 var poses:={};var names:={};var times:={}
 for pair in data.peers:
  var key:="relay"+str(poses.size())
  poses[key]=pair[1];names[key]=pair[0];times[key]=stamp
 region.flight.traffic.sync_pilots(poses,names,times)
 a.refresh_bodies()
