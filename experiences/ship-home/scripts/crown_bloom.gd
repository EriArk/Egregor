# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The room host simulates Crown even when flying elsewhere in Lantern Reach.
## Positions are relative to the island centre. Nothing here grants account currency.
const R=preload("res://scripts/egregore_regions.gd")
const Coast=preload("res://scripts/island_coast.gd")
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const CAST:=8
var spells:={}
var fields:=Spell.Fields.new()
var wand_ready:={}
const Combat=preload("res://addons/avatar/character_combat.gd")
const Session=preload("res://addons/avatar/world_session.gd")
const Fen=preload("res://scripts/fen_layout.gd")
const Lodge=preload("res://scripts/crown_plan.gd")
const SITE:=12
const GOAL:=5
const CAP:=12
const MAX_FOES:=12
const PAD:=Coast.PAD_FROM_CENTER
const STEP:=.05
const MOVES:=[&"pulse",&"surge",&"prism",&"crescent",&"breaker",&"fall",&"arc",&"frost"]
const RANGE:=[18.,26.,18.,3.,3.,4.5,20.,8.]
const TIP:=1.3
const WARN:=1.45
const COLORS:=[Color("ff839d"),Color("b999ff"),Color("6ceef6")]
const SAP:=[&"health",&"mana",&"shield"]
const NAMES:=["Nectar","Pollen","Resin"]
const SAMPLES:=["sunbell","tideflower","starbloom","bauxite","magnetite"]
var coast:=Coast.new()
var terrain:Array=R.ISLANDS[R.BERTH_CONTACT[SITE]]
var entities:={}
var actions:={}
var opened:Array=[]
var serial:=0
var kills:=0
var harvested:=0
var buds:=0
var delay:=0.
var elapsed:=0.
var pending:Array=[]
var sequence:=0
var pilots:={}
var nearby:={}
var claimed:={}
var tick:=0

static func primary(id:int) -> int:return (id+floori(id/6.))%3

static func xz(p:Vector3) -> Vector2:return Vector2(p.x,p.z)

func floor_point(flat:Vector2) -> Vector3:
 var h:=coast.shore_height(flat,terrain[0],terrain[1],terrain[2])
 return Vector3(flat.x,h,flat.y)

static func safe(p:Vector2) -> bool:
 return Lodge.reserved(p) or p.distance_to(PAD)<14. or Rect2(-25,16,26,32).has_point(p)

func spot(near:Vector3,flower:bool) -> Vector3:
 Fen.generate(coast,terrain)
 for i in 60:
  var radius:=9.+i%5*2.5+floorf(i/5.)*(4. if flower else .6)
  var flat:=xz(near)+Vector2.RIGHT.rotated((serial*3+i)*2.39996)*radius
  if safe(flat) or Fen.obstruction(flat,3.4 if flower else 1.1).is_finite():continue
  var pos:=floor_point(flat)
  if not pos.is_finite():continue
  if absf(pos.y-near.y)>radius*.62+3.:continue
  if flower:
   var good:=true
   for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
    if absf(floor_point(flat+dir*2.).y-pos.y)>1.08:good=false;break
   if not good:continue
  var taken:=false
  for e in entities.values():
   if (flower and e.kind!=2):continue
   if flat.distance_to(xz(e.p))<(12. if flower else 2.5):taken=true;break
  if not taken:return pos
 return Vector3.INF

static func health(kind:int) -> int:
 return [48,112,56][kind]

func spawn(near:Vector3,flower:bool) -> bool:
 var point:=spot(near,flower)
 if not point.is_finite():return false
 serial+=1
 var interval:=6 if point.y<35. else 3
 var kind:=2 if flower else (1 if serial%interval==0 else 0)
 if flower:buds+=1
 entities[serial]={"kind":kind,"p":point+Vector3.UP*(TIP if flower else 1.1),
  "hp":float(health(kind)),"frost":0.,"mark":0.,"delay":1.4+serial%4*.65,
  "warning":0.,"aim":Vector3.ZERO,"blast":0}
 return true

# One short reliable intent per cast. Only the host resolves damage, target
# count, range, combo and cooldown. A lost packet repeats the same serial.
func intend(id:int,effect:Dictionary) -> void:
 if not effect.has("intent"):
  if pending.size()>=3:return
  sequence+=1
  effect.intent=[sequence,MOVES.find(effect.move)]
  pending.append(effect.intent)
 if effect.intent.size()<2+MAX_FOES+CAP and not effect.intent.slice(2).has(id):
  effect.intent.append(id)

# A wand sends direction, shape and charge, including casts onto empty ground.
# Never take a list of contacts from a peer. Resolve the path in the host clock.
func request_spell(cast:Spell) -> void:
 sequence+=1
 pending.append([sequence,CAST,cast.form,cast.element,cast.charge,cast.target]+pack(cast.end-cast.start))

static func valid_spell(cmd:Array) -> bool:
 return cmd.size()==9 and cmd[2]>=0 and cmd[2]<Spell.FORMS.size() and cmd[3]>=0 and cmd[3]<Spell.Fields.NAMES.size() and cmd[4]>=0 and cmd[4]<=100 and cmd[5]>=0 and (cmd[5]==0 or cmd[2]==Spell.Form.LINK) and unpack(cmd.slice(6)).length()<=Spell.reach(int(cmd[2]),int(cmd[4]))+.02

static func valid_input(data:Variant) -> bool:
 if not data is Array or data.is_empty() or data.size()>2 or data[0] not in [0,1,2,0.0,1.0,2.0]:return false
 var prev:=0
 for cmd in data.slice(1):
  if not cmd is Array or cmd.size()<3 or cmd.size()>2+CAP+MAX_FOES:return false
  if not integers(cmd,cmd.size()) or cmd[0]<=prev or cmd[1]<0 or cmd[1]>CAST:return false
  if data[0]!=1 or (cmd[1]<3 and cmd.size()!=3):return false
  if cmd[1]==CAST:return valid_spell(cmd)
  for target in cmd.slice(2):
   if target<=0:return false
  prev=int(cmd[0])
 return true

func input(active:bool) -> Array:
 # Leave space for four simultaneous area casts in the 8 KiB host frame.
 return [1]+pending.slice(0,1) if active else [0]

func acknowledge(key:String) -> void:
 if not actions.has(key):return
 var last:int=actions[key][0]
 while not pending.is_empty() and pending.front()[0]<=last:pending.pop_front()
 sequence=maxi(sequence,last)

# The shared rift overrides this with its own scene ray.
func reachable(a:Vector3,b:Vector3) -> bool:
 return _open_path(a,b)

func commands(key:String,origin:Vector3,data:Array) -> void:
 # Last processed sequence, recovery, arc, frost, combo count and expiry in ticks.
 if not actions.has(key):actions[key]=[0,0,0,0,0,0]
 var a:Array=actions[key]
 for cmd in data.slice(1):
  if cmd[0]<=a[0]:continue
  if a[1]>tick:return
  a[0]=int(cmd[0])
  var index:=int(cmd[1])
  if index==CAST:
   if not valid_spell(cmd) or cmd[5]>serial or tick<wand_ready.get(key,0):continue
   wand_ready[key]=tick+ceili(Combat.MOVES.channel.recast/STEP)
   a[1]=tick+ceili(Combat.MOVES.channel.delay/STEP)
   a[4]=0
   spells[key]=Spell.new(cmd[2],cmd[3],cmd[4],origin+Vector3.UP,unpack(cmd.slice(6)),cmd[5])
   continue
  var move:StringName=MOVES[index]
  var spec:Dictionary=Combat.MOVES[move]
  if index>=6:
   if a[index-4]>tick:continue
   a[index-4]=tick+ceili(spec.recast/STEP)
  a[4]=(int(a[4])%3+1 if tick<a[5] else 1) if index==3 else 0
  a[5]=tick+21
  a[1]=tick+ceili((.46 if a[4]==3 else spec.delay)/STEP)
  var targets:={}
  var first:=Vector3.INF
  for i in range(2,cmd.size()):
   # A late Arc cannot promote a secondary if its original target is gone or hidden.
   var hop:=index==6 and i>2
   if hop and not first.is_finite():break
   var id:=int(cmd[i])
   if targets.has(id) or not entities.has(id) or id>serial:continue
   targets[id]=true
   var e:Dictionary=entities[id]
   if hop:
    if e.p.distance_to(first)>9.:continue
   elif e.p.distance_to(origin+Vector3.UP*.8)>RANGE[index]+.65:continue
   if not reachable(first if hop else origin+Vector3.UP*.94,e.p):continue
   if index==6 and not hop:first=e.p
   _hit(id,move,spec.power*(1.75 if a[4]==3 else 1.))
   if index<=2:break
  # New growth cannot be broken by the same area hit that seeded it.
  while buds<CAP and (buds+harvested+1)*GOAL<=kills:
   if not spawn(origin,true):break

func _hit(id:int,move:StringName,damage:float,freeze:=3.2) -> void:
 var e:Dictionary=entities[id]
 if move==&"prism":e.mark=4.
 elif move==&"frost" and e.kind!=2:
  e.frost=maxf(e.frost,freeze);e.warning=0.;e.delay=1.
 elif e.mark>0 and move in [&"arc",&"breaker",&"surge",&"fall"]:
  damage*=2.;e.mark=0.
 e.hp-=damage
 if e.hp<=0:
  entities.erase(id)
  if e.kind==2:
   buds-=1;harvested+=1
   var winners:=[]
   for peer in nearby:
    if e.p.distance_to(nearby[peer])<=36.:winners.append(peer)
   opened.append([id,pack(e.p),winners,tick])
   if opened.size()>CAP:opened.pop_front()
  else:kills+=1

func _open_path(a:Vector3,b:Vector3) -> bool:
 if not a.is_finite() or not b.is_finite():return false
 # A new host can receive an intent before spawning anything or visiting Crown.
 if Fen.cells.is_empty():Fen.generate(coast,terrain)
 if Fen.blocks(a,b):return false
 # Keep the surface tolerance for low traces and centimetre-packed casts.
 var start:=xz(a)
 var finish:=xz(b)
 var steps:=ceili(start.distance_to(finish)/.35)
 if steps==0:return minf(a.y,b.y)>=floor_point(start).y-.06
 for i in steps+1:
  var t:=float(i)/steps
  if lerpf(a.y,b.y,t)<floor_point(start.lerp(finish,t)).y-.06:return false
 return true

func _at_floor(p:Vector3) -> Vector3:
 return floor_point(xz(p))

func _gust_floor(p:Vector3) -> Vector3:
 if safe(xz(p)) or Fen.obstruction(xz(p),.68).is_finite():return Vector3.INF
 return _at_floor(p)

# Fields.stride has no sight callback. Keep its height band and strongest
# slow, tracing only a footprint that can still change this moth's stride.
func _root_stride(p:Vector3) -> float:
 var speed:=1.
 for bed in fields.beds:
  var slow:float=Spell.Fields.EFFECTS[bed.kind].get("slow",1.)
  if slow>=speed:continue
  var delta:Vector3=p-bed.p
  if delta.y<-.1 or delta.y>2. or not Spell.Fields.contains(bed,delta):continue
  if _open_path(bed.p,p):speed=slow
 return speed

func _step_spells() -> void:
 fields.step()
 if spells.is_empty():return
 var points:={}
 for id in entities:points[id]=entities[id].p
 for key in spells.keys():
  var cast:Spell=spells[key]
  if not pilots.has(key) or not cast.maintains(pilots[key]+Vector3.UP,_open_path):
   spells.erase(key);continue
  var contacts:=cast.advance(points,_open_path)
  if cast.landed:cast.element=fields.settle(cast.element,cast.point,_at_floor,_open_path,cast.footprint())
  for id in contacts:
   var e:Dictionary=entities[id]
   var effect:=cast.resolve(e.frost)
   _hit(id,effect.move,effect.power,effect.get("freeze",0.))
   if not entities.has(id):points.erase(id);continue
   if e.kind==2:continue
   if effect.has("thaw"):e.frost=0.
   if effect.has("freeze"):e.frost=maxf(e.frost,effect.freeze)
   if effect.has("freeze") or effect.has("interrupt"):
    e.warning=0.;e.delay=effect.get("interrupt",1.)
   if effect.has("push"):
    e.p=cast.displace(e.p,_gust_floor,_open_path)
    points[id]=e.p
  if cast.done:spells.erase(key)

func advance(dt:float,poses:Dictionary) -> void:
 pilots.clear();nearby.clear()
 for key in poses:
  var pose:Array=poses[key]
  if pose.size()!=8 or pose[0]!=2 or pose[1]!=SITE or pose[7][0]==0:continue
  var p:=Vector3(pose[2],pose[3],pose[4])-R.ISLAND_OFFSET
  var ground:=floor_point(xz(p))
  if not ground.is_finite() or absf(p.y-ground.y)>=22:continue
  nearby[key]=p
  if pose[7][0]==1:pilots[key]=p
 if pilots.is_empty():spells.clear();fields.beds.clear();return
 elapsed+=minf(.25,dt)
 while elapsed>=STEP:
  elapsed-=STEP;tick+=1
  for key in actions.keys():
   if not poses.has(key):actions.erase(key);wand_ready.erase(key)
  for key in pilots:commands(key,pilots[key],poses[key][7])
  _step_spells()
  simulate()

func simulate() -> void:
 var active:=[]
 for p in pilots.values():
  if not safe(xz(p)):active.append(p)
 delay-=STEP
 if active.is_empty():return
 if Fen.cells.is_empty():Fen.generate(coast,terrain)
 if tick%20==0 and buds<CAP and (buds+harvested+1)*GOAL<=kills:spawn(active[0],true)
 if delay<=0 and entities.size()-buds<mini(MAX_FOES,2+2*active.size()):
  var focus:Vector3=active[0]
  var least:=MAX_FOES+1
  for p:Vector3 in active:
   var near:=0
   for other in entities.values():
    if other.kind!=2 and p.distance_squared_to(other.p)<32.*32.:near+=1
   if near<least:focus=p;least=near
  spawn(focus,false);delay=1.55/active.size()
 for id in entities.keys():
  var e:Dictionary=entities[id]
  e.mark=maxf(0.,e.mark-STEP)
  if e.kind==2:continue
  if e.frost>0:e.frost=maxf(0.,e.frost-STEP);continue
  if e.warning>0:
   e.warning=maxf(0.,e.warning-STEP)
   if e.warning==0:e.blast=tick;e.delay=3.2 if e.kind else 4.4
   continue
  var focus:Vector3=active[0]
  for p:Vector3 in active:
   if p.distance_squared_to(e.p)<focus.distance_squared_to(e.p):focus=p
  var gap:=xz(focus).distance_to(xz(e.p))
  if gap>55:entities.erase(id);continue
  var dir:=xz(e.p).direction_to(xz(focus))
  var speed:=clampf(gap-(2.5 if e.kind else 1.7),-1.,2.55)
  var stride:=STEP*_root_stride(e.p)
  for spell:Spell in spells.values():
   if spell.binds(id):stride*=.45;break
  var next:=xz(e.p)+(dir*speed+dir.orthogonal()*sin(tick*.073+id)*.86)*stride
  var obstacle:=Fen.obstruction(next,.68)
  if obstacle.is_finite():
   var out:=xz(obstacle).direction_to(xz(e.p))
   var tangent:=out.orthogonal()
   if tangent.dot(dir)<0:tangent=-tangent
   next=xz(e.p)+(out*.43+tangent*1.87)*stride
  var ground:=floor_point(next)
  if not ground.is_finite() or safe(next) or absf(ground.y+1.1-e.p.y)>.57:
   if tick%40==0:entities.erase(id)
   continue
  e.p=ground+Vector3.UP*(1.1+.16*sin(tick*.1+id))
  e.delay=maxf(0.,e.delay-STEP)
  if e.delay==0 and gap<10.:
   var foot:=floor_point(xz(focus))
   if absf(foot.y-focus.y)<.5:
    if reachable(focus+Vector3.UP*.94,e.p):
     e.aim=foot+Vector3.UP*.11;e.warning=WARN
    else:e.delay=.2 # Keep circling without tracing a blocked windup every tick.

static func pack(v:Vector3) -> Array:return [roundi(v.x*100),roundi(v.y*100),roundi(v.z*100)]
static func unpack(v:Array) -> Vector3:return Vector3(v[0],v[1],v[2])*.01
static func integers(v:Variant,count:int) -> bool:
 if not Session.numbers(v,count,2147483647):return false
 for n in v:
  if n!=int(n):return false
 return true

func snapshot() -> Dictionary:
 var rows:=[]
 for id in entities:
  var e:Dictionary=entities[id]
  rows.append([id,e.kind,roundi(e.hp*2),roundi(e.frost*100),roundi(e.mark*100),
   roundi(e.delay*100),roundi(e.warning*100),e.blast]+pack(e.p)+pack(e.aim))
 var frame:={"n":[serial,kills,harvested,tick,roundi(maxf(0.,delay)*100)],"e":rows,"a":actions.duplicate(true),"o":opened.duplicate(true)}
 if not fields.beds.is_empty():
  frame.beds=[]
  for bed in fields.beds:
   var shape:Vector2=bed.get("shape",Vector2.ZERO)
   frame.beds.append([bed.kind,bed.left]+pack(bed.p)+[roundi(shape.x*100),roundi(shape.y*100)])
 if not wand_ready.is_empty():frame.ready=wand_ready.duplicate()
 if not spells.is_empty():
  frame.w={}
  for key in spells:
   var cast:Spell=spells[key]
   frame.w[key]=[cast.form,cast.element,cast.charge,cast.target,cast.age,cast.arrival]+pack(cast.start)+pack(cast.end-cast.start)+pack(cast.point)+cast.hits
 return frame

func restore(state:Variant) -> bool:
 if not state is Dictionary or not integers(state.get("n"),5):return false
 for n in state.n:
  if n<0:return false
 if state.n[1]>state.n[0] or state.n[2]*GOAL>state.n[1] or state.n[4]>200:return false
 if not state.get("e") is Array or state.e.size()>MAX_FOES+CAP:return false
 if not state.get("a") is Dictionary or state.a.size()>4:return false
 if not state.get("o") is Array or state.o.size()>CAP:return false
 var next:={}
 var flowers:=0
 for row in state.e:
  if not integers(row,14) or row[0]<=0 or row[0]>state.n[0] or next.has(int(row[0])):return false
  var kind:=int(row[1])
  if kind<0 or kind>2 or row[2]<=0 or row[2]>health(kind)*2:return false
  if row[6]<0 or row[6]>145 or row[7]<0 or row[7]>state.n[3] or not Session.numbers(row.slice(8),6,58000):return false
  if row[3]<0 or row[3]>320 or row[4]<0 or row[4]>400 or row[5]<0 or row[5]>450:return false
  if kind==2:flowers+=1
  next[int(row[0])]={"kind":kind,"hp":row[2]*.5,"frost":row[3]*.01,"mark":row[4]*.01,
   "delay":row[5]*.01,"warning":row[6]*.01,"blast":int(row[7]),"p":unpack(row.slice(8,11)),"aim":unpack(row.slice(11))}
 if flowers>CAP or next.size()-flowers>MAX_FOES or (flowers+state.n[2])*GOAL>state.n[1]:return false
 for key in state.a:
  if not key is String or key.length()>40 or not integers(state.a[key],6):return false
 var ready:Variant=state.get("ready",{})
 if not ready is Dictionary or ready.size()>4:return false
 for key in ready:
  if not state.a.has(key) or not integers([ready[key]],1) or ready[key]<0 or ready[key]>state.n[3]+ceili(Combat.MOVES.channel.recast/STEP):return false
 var traces:Variant=state.get("beds",[])
 if not traces is Array or traces.size()>Spell.Fields.CAP:return false
 var fresh:=Spell.Fields.new()
 for row in traces:
  if not (integers(row,5) or integers(row,7)) or row[0]<0 or row[0]>=Spell.Fields.NAMES.size() or row[1]<=0 or row[1]>Spell.Fields.LIFE:return false
  if not Session.numbers(row.slice(2,5),3,58000):return false
  var shape:=Vector2.ZERO
  if row.size()==7:
   if row[5]<-95 or row[5]>400 or absf(row[6])>315 or (row[5]!=0 and absf(row[5])<40):return false
   shape=Vector2(row[5],row[6])*.01
  var p:=unpack(row.slice(2,5))
  var ground:=_at_floor(p)
  if not ground.is_finite() or absf(p.y-ground.y-.09)>.1:return false
  fresh.beds.append({"kind":int(row[0]),"left":int(row[1]),"p":p,"shape":shape})
 var restored:={}
 var active:Variant=state.get("w",{})
 if not active is Dictionary or active.size()>4:return false
 for key in active:
  var row:Variant=active[key]
  if not ready.has(key) or not row is Array:return false
  if row.size()<15 or row.size()>15+Spell.MAX_HITS or not integers(row,row.size()):return false
  if not valid_spell([0,CAST]+row.slice(0,4)+row.slice(9,12)):return false
  if not Session.numbers(row.slice(6,9),3,58000) or row[3]>state.n[0]:return false
  var cast:=Spell.new(row[0],row[1],row[2],unpack(row.slice(6,9)),unpack(row.slice(9,12)),row[3])
  if absf(cast.arrival-row[5])>1 or row[5]<4:return false
  cast.arrival=int(row[5])
  cast.age=int(row[4])
  if cast.age<0 or cast.age>=cast.duration():return false
  cast.point=unpack(row.slice(12,15))
  var expected:=cast.start.lerp(cast.end,minf(1.,float(cast.age)/cast.arrival))
  if cast.form==Spell.Form.RING and cast.age>0:expected=cast.end
  if cast.point.distance_to(expected)>(Spell.LEASH+.03 if cast.target and cast.age>=cast.arrival else .03):return false
  for hit in row.slice(15):
   if hit<=0 or hit>state.n[0] or int(hit) in cast.hits:return false
   if cast.form==Spell.Form.LINK and (cast.age<cast.arrival+Spell.ARM or not cast.hits.is_empty() or (cast.target!=0 and cast.target!=hit)):return false
   if cast.form==Spell.Form.RING and cast.age<cast.arrival:return false
   cast.hits.append(int(hit))
  restored[key]=cast
 if state.o.size()>state.n[2]:return false
 var consumed:={}
 for event in state.o:
  if not event is Array or event.size()!=4 or not integers([event[0],event[3]],2):return false
  if event[0]<1 or event[0]>state.n[0] or not integers(event[1],3) or not event[2] is Array or event[2].size()>4:return false
  var id:=int(event[0])
  if next.has(id) or consumed.has(id) or event[3]<0 or event[3]>state.n[3]:return false
  if not Session.numbers(event[1],3,58000):return false
  consumed[id]=true
  for key in event[2]:
   if not key is String or key.length()>40:return false
 fields=fresh;spells=restored;wand_ready=ready
 entities=next;buds=flowers;serial=int(state.n[0]);kills=int(state.n[1]);harvested=int(state.n[2])
 tick=int(state.n[3]);delay=state.n[4]*.01;actions=state.a;opened=state.o
 return true
