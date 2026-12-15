# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One engagement per patrol. A room host picks from live flight poses only.
## No replicated hull, inventory or damage verdict. Every helm can still evade.
const Wire=preload("res://addons/avatar/world_session.gd")
const R=preload("egregore_regions.gd")
const SWEEP:=6.
var focus:=""
var delay:=0.
var age:=SWEEP
var turn:=0
var recipient:=""
var heard:=0
var bearing:=Vector3.ZERO
var interest:Dictionary={}
var last_sector:=-1

func reset():
 focus="";recipient="";delay=0.;age=SWEEP;turn=0;heard=0
 interest.clear();last_sector=-1

func challenge(peer:String,amount:float):
 interest[peer]=minf(100.,interest.get(peer,0.)+amount)

func offset(id:int,ahead:float)->Vector3:
 var t:=clampf((age+ahead)/SWEEP,0.,1.)
 if t<=0. or t>=1.:return Vector3.ZERO
 var arc:=sin(PI*t)
 var side:=-1. if turn%2 else 1.
 # Jackal breaks sideways, Warden rises and returns to the same patrol leg.
 var path:=Vector3(46.*side,8.*sin(TAU*t),-20.*cos(PI*t)) if id==R.JACKAL else Vector3(11.*side,21.,13.*sin(TAU*t))
 return path*arc*arc

func packet()->Array:
 return [focus,roundi(delay*1000),turn,recipient,roundi(age*1000),roundi(bearing.x),roundi(bearing.y),roundi(bearing.z)]

static func valid(row)->bool:
 if not row is Array or row.size()!=8:return false
 for i in [0,3]:
  if not row[i] is String or row[i].length()>64:return false
 if not Wire.numbers([row[1],row[2],row[4],row[5],row[6],row[7]],6,10000000):return false
 for i in [1,2,4,5,6,7]:
  if row[i]!=int(row[i]):return false
 return row[1]>=0 and row[1]<=12000 and row[2]>=0 and row[4]>=0 and row[4]<=6000 and absf(row[5])<=41000 and absf(row[6])<=41000 and absf(row[7])<=41000

func restore(a,row:Array,me:String):
 focus=row[0];delay=row[1]*.001;turn=int(row[2]);recipient=row[3];age=row[4]*.001
 bearing=Vector3(row[5],row[6],row[7])
 signal_helm(a,me)

func signal_helm(a,me:String):
 a.retaliation=delay if focus==me else 0.
 if turn<=heard:return
 heard=turn
 if recipient!=me or me.is_empty() or age>=a.WARNING_TIME or a.disabled_time>0 or a.hostile_id<0:return
 if not available(a):return
 var origin:Vector3=R.ORIGINS[a.sector]+bearing
 if origin.distance_to(a.f.location)>570.:return
 a.incoming=a.WARNING_TIME-age
 a.incoming_from=origin
 a.evade_point=a.f.location
 a.say("Incoming  ·  Evade or intercept")

static func available(a)->bool:
 return a.f.mode==a.f.Mode.FLYING and not a.f.remote_helm and not a.cruise and a.charge<=0 and a.transit<=0

func step(a,dt:float,me:String,pilots:Dictionary):
 if last_sector>=0 and last_sector!=a.sector:reset()
 last_sector=a.sector
 age=minf(SWEEP,age+dt)
 if a.hostile_id<0 or a.disabled_time>0:
  interest.clear();delay=0.;focus="";a.retaliation=0.;return
 if available(a):pilots[me]=a.f.location
 var enemy:Vector3=a.position_of(a.hostile_id)
 var pirate:bool=a.hostile_id==R.JACKAL or a.raid.active(a)
 var best:=""
 var score:=-1.
 for peer in interest.keys():
  if not pilots.has(peer):interest.erase(peer)
 for peer:String in pilots:
  var gap:=enemy.distance_to(pilots[peer])
  if gap>520.:
   interest.erase(peer)
   continue
  if pirate and gap<400. and not interest.has(peer):interest[peer]=1.
  if not interest.has(peer):continue
  var weight:float=interest[peer]+(1.-gap/520.)*9.
  if weight>score:
   score=weight;best=peer
 if best=="":
  delay=0.;focus="";a.retaliation=0.;a.pirate_warning=false;return
 if focus=="":
  delay=5. if pirate else .8
 if not interest.has(focus) or delay>1.6:
  focus=best
 if pirate and interest.has(me) and not a.pirate_warning:
  a.pirate_warning=true;a.say("Pirate closing  ·  Fight or break away" if a.raid.active(a) else "Ash Jackal · Turn away from the convoy.")
 delay=maxf(0.,delay-dt)
 if delay<=0.:
  turn+=1;recipient=focus;age=0.;bearing=enemy-R.ORIGINS[a.sector]
  interest[focus]*=.24
  delay=(8. if pirate else 12.)-(1.5 if a.npc_shield<=35 else 0.)
 signal_helm(a,me)
