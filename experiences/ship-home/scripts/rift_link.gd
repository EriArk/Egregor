# SPDX-License-Identifier: GPL-3.0-or-later
extends "crown_bloom.gd"
## Reuse Crown's input journal, charge limits, combo clock and spell codec.
## The visitor running this clearing has the actual island collision mesh.
var r
var open_id:=0
var invitations:={}
# Shore commands and walking poses arrive on separate streams. Give the
# matching position a brief chance to arrive without replaying the command.
const OPEN_GRACE_MS:=1400
var pending_opens:={}
var aims:={}
var ghosts:={}
var source:=""
var results:={}
var prior_hits:=0
var prior_kills:=0
var empty_time:=0.

func _at_floor(p:Vector3)->Vector3:
 return r.floor_at(p)

func reachable(a:Vector3,b:Vector3)->bool:
 return r.spell_path(a,b)

func weapon_allowed(key:String,feet:Vector3)->bool:
 return r.started and aims.has(key) and pilots.has(key) and feet.is_finite() and feet.length()<=r.RADIUS \
  and r.to_global(feet).distance_to(r.dock_point())>=9.

func weapon_body(id:int):
 return entities[id].actor

func weapon_radius(id:int)->float:
 return Authority.Path.Field.radius(entities[id].actor)

func weapon_hit(key:String,id:int,foe,effect:Dictionary)->void:
 var before:float=foe.pools.health+foe.pools.shield
 r.damage(foe,effect,key==r.link().me)
 if foe.pools.health+foe.pools.shield>=before:return
 record_hit(key,foe.pools.health<=0)
 if foe.pools.health<=0:entities.erase(id)

func weapon_sync(_id:int,foe)->void:
 if foe.warning_left<=0:foe.warning.hide()

func _gust_floor(p:Vector3)->Vector3:
 if p.length()>r.RADIUS or r.to_global(p).distance_to(r.dock_point())<9.:return Vector3.INF
 return r.floor_at(p)

func forget_visitor(key:String)->void:
 super.forget_visitor(key)
 results.erase(key)

func _hit(id:int,move:StringName,damage:float,freeze:=3.2)->void:
 var foe=entities[id].actor
 r.damage(foe,{"move":move,"power":damage,"freeze":freeze},source==r.link().me)
 record_hit(source,foe.pools.health<=0)
 if foe.pools.health<=0:entities.erase(id)
 elif foe.state.frozen>0:
  foe.warning.hide();foe.warning_left=0;foe.delay=1.

func record_hit(id:String,dead:bool):
 if not results.has(id):results[id]=[0,0]
 results[id][0]+=1
 if dead:results[id][1]+=1
 if id==r.link().me:
  prior_hits=results[id][0];prior_kills=results[id][1]

func _open_ready(id:String,request:int,now:int,eligible:bool,near_gate:bool)->bool:
 if request>invitations.get(id,0):
  invitations[id]=request
  pending_opens[id]=now+OPEN_GRACE_MS
 if not pending_opens.has(id):return false
 if not eligible or now>=pending_opens[id]:
  pending_opens.erase(id)
  return false
 if not near_gate or request!=invitations[id]:return false
 pending_opens.erase(id)
 return true

func players():
 var s=r.link()
 var now=Time.get_ticks_msec()
 pilots.clear();aims.clear()
 for id in s.actors:
  var a=s.actors[id]
  var flags=int(a.p[0])
  var world=s.point(id)
  var eligible=not r.started and r.rest<=0 and (flags&1)!=0 and not (flags&8)
  if not world.is_finite() or not (flags&1) or flags&8:
   _open_ready(id,int(a.p[2]),now,eligible,false)
   continue
  var relative=r.to_local(world)
  pilots[id]=relative
  if relative.length()<=r.RADIUS and world.distance_to(r.dock_point())>=9.:
   aims[id]=bool(flags&2)
  if _open_ready(id,int(a.p[2]),now,eligible,aims.has(id) and relative.length()<3.7):
   r.begin_wave()
 for id in actions.keys():
  if not s.actors.has(id):spells.erase(id)
 for id in invitations.keys():
  if not s.actors.has(id):
   invitations.erase(id);pending_opens.erase(id)

func closest(at:Vector3)->String:
 var best=""
 for id in aims:
  if not best or at.distance_squared_to(pilots[id])<at.distance_squared_to(pilots[best]):best=id
 return best

func drive(dt:float):
 var s=r.link()
 players()
 empty_time=empty_time+dt if aims.is_empty() else 0.
 elapsed+=minf(dt,.25)
 while elapsed>=STEP:
  elapsed-=STEP;tick+=1;serial=r.next_echo
  entities.clear()
  for foe in r.foes:entities[foe.id]={"actor":foe,"p":foe.visual.position}
  for key in pilots:
   source=key
   commands(key,pilots[key],s.actors[key].i)
  arms.step(self)
  entities.clear()
  fields.step()
  for id in spells.keys():
   var cast=spells[id]
   if not pilots.has(id) or not cast.maintains(pilots[id]+Vector3.UP,r.spell_path):
    spells.erase(id);continue
   r.resolve_cast(cast,fields,id==s.me,id)
   if cast.done:spells.erase(id)
 acknowledge(s.me)

func frame()->Dictionary:
 serial=r.next_echo
 var rows=[]
 var exact:=[]
 for foe in r.foes:
  rows.append([foe.id,int(foe.elder),maxi(1,roundi(foe.pools.health*100)),roundi(foe.pools.shield*100),
   roundi(foe.state.frozen*100),roundi(foe.state.marked*100),roundi(foe.delay*100),
   roundi(foe.warning_left*100),foe.blast,roundi(foe.phase*100)]+pack(foe.visual.position)+pack(foe.warning.position))
  if not arms.racks.is_empty():
   exact.append([maxi(1,roundi(foe.pools.health*10000)),roundi(foe.pools.shield*10000)] \
    +(pack(foe.gust_end) if foe.gust_end.is_finite() else []))
 var packet:={"s":snapshot(false),"v":[r.wave,roundi(r.intermission*100),roundi(r.rest*100)],"e":rows,
  "j":invitations.duplicate(),"u":results.duplicate(true)}
 if exact:packet.x=exact
 return Packet.compact(packet,3300) if arms.racks.size()>1 else packet

static func valid_foes(rows,stage:int,limit:int)->bool:
 if not rows is Array or rows.size()>([0,2,3][stage]):return false
 var ids={}
 for a in rows:
  if not integers(a,16) or a[0]<=0 or a[0]>limit or ids.has(int(a[0])):return false
  ids[int(a[0])]=true
  if a[1]<0 or a[1]>1 or (a[1] and stage!=2):return false
  if a[2]<0 or a[2]>(10500 if a[1] else 4800) or a[3]<0 or a[3]>(3200 if a[1] else 0):return false
  if a[4]<0 or a[4]>600 or a[5]<0 or a[5]>400 or absf(a[6])>1000000:return false
  if a[7]<0 or a[7]>145 or a[8]<0 or a[9]<0 or not Session.numbers(a.slice(10),6,3400):return false
 return true

func follow(data:Dictionary)->bool:
 data=Packet.expand(data)
 var v=data.get("v")
 var state=data.get("s")
 if not integers(v,3) or v[0]<0 or v[0]>2 or v[1]<0 or v[1]>136 or v[2]<0 or v[2]>1400:return false
 if not state is Dictionary or state.has("packed") or not integers(state.get("n"),5) or state.get("e")!=[] or state.get("o")!=[] or state.n[1]!=0 or state.n[2]!=0:return false
 if not valid_foes(data.get("e"),int(v[0]),int(state.n[0])):return false
 if not data.get("j") is Dictionary or data.j.size()>4:return false
 for id in data.j:
  if not id is String or id.length()>40 or not integers([data.j[id]],1):return false
 if not data.get("u") is Dictionary or data.u.size()>4:return false
 for id in data.u:
  var total=data.u[id]
  if not id is String or id.length()>40 or not integers(total,2) or total[1]<0 or total[1]>total[0] or total[1]>state.n[0]:return false
 var exact:Variant=data.get("x",[])
 if not exact is Array or (data.has("x") and (exact.size()!=data.e.size() or not state.has("arms"))):return false
 for i in exact.size():
  var entry:Variant=exact[i]
  var row:Array=data.e[i]
  if not (integers(entry,2) or integers(entry,5)) or entry[0]<=0 or entry[0]>(1050000 if row[1] else 480000):return false
  if entry[1]<0 or entry[1]>(320000 if row[1] else 0) or absf(entry[0]-100*row[2])>100 or absf(entry[1]-100*row[3])>51:return false
  if entry.size()==5 and (row[1] or unpack(entry.slice(2)).distance_to(unpack(row.slice(10,13)))>5.):return false
 if not restore(state):return false
 results=data.u
 var confirmed=results.get(r.link().me,[0,0])
 if v[0]!=r.wave and r.get("deeds"):r.deeds.follow(r,v,confirmed)
 if confirmed[0]>prior_hits:r.hit_flash=.17
 # The first frame of a rejoin is a baseline, never fresh kill credit.
 if confirmed[1]>prior_kills and (prior_hits>0 or sequence>0):r.pilot.vitals.restore(&"mana",4*mini(3,int(confirmed[1])-prior_kills))
 prior_hits=int(confirmed[0]);prior_kills=int(confirmed[1])
 pending_opens.clear()
 invitations=data.j;acknowledge(r.link().me)
 var was=r.started
 if was and not v[0]:
  if v[2]>0 and r.active_here():r.reward()
  r.clear_wave()
 r.wave=int(v[0]);r.started=r.wave>0;r.rest=v[2]*.01;r.intermission=v[1]*.01;r.next_echo=serial
 r.gate.visible=not r.started and r.rest<=0
 var old={}
 for foe in r.foes:old[foe.id]=foe
 ghosts.clear()
 for i in data.e.size():
  var a:Array=data.e[i]
  var id=int(a[0])
  var foe=old.get(id)
  var p=unpack(a.slice(10,13))
  if not foe:
   foe=r.make_echo(id,bool(a[1]),p)
   foe.blast=int(a[8])
  else:old.erase(id)
  var decrease=foe.pools.health+foe.pools.shield-(a[2]+a[3])*.01
  if decrease>.05:
   foe.amount=roundi(decrease);foe.hurt=.54
   r.fx.burst(foe.visual.global_position,r.FX.GOLD,5)
  ghosts[id]=p
  foe.pools.health=a[2]*.01;foe.pools.shield=a[3]*.01
  foe.gust_end=Vector3.INF
  if exact:
   foe.pools.health=exact[i][0]*.0001;foe.pools.shield=exact[i][1]*.0001
   if exact[i].size()==5:foe.gust_end=unpack(exact[i].slice(2))
  foe.state.frozen=a[4]*.01;foe.state.marked=a[5]*.01
  foe.delay=a[6]*.01;foe.phase=a[9]*.01
  foe.warning.position=unpack(a.slice(13))
  if a[8]>foe.blast and r.active_here():r.impact(foe)
  foe.blast=int(a[8])
  if a[7] and not foe.warning_left:r.fx.cue("warn")
  foe.warning_left=a[7]*.01
  foe.warning.visible=foe.warning_left>0
  foe.warning.scale=Vector3(r.BLAST,.65+foe.warning_left,r.BLAST)
 for foe in old.values():
  r.fx.ripple(foe.visual.global_position,1.04,r.FX.VIOLET)
  r.foes.erase(foe);foe.visual.queue_free();foe.warning.queue_free()
 return true

func show_frame(dt:float):
 confirmation.show(self,r,r.link().me)
 if r.link().lead!=r.link().me:
  for foe in r.foes:
   foe.hurt=maxf(0.,foe.hurt-dt)
   if ghosts.has(foe.id):foe.visual.position=foe.visual.position.lerp(ghosts[foe.id],minf(1.,dt*13.))
   r._face(foe.visual)
 r.display_spells(spells,dt)
 r.traces.draw(r,fields,r.clock)
