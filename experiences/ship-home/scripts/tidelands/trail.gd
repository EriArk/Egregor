# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A shoreline is not necessarily connected to the landing. Offer a walk
## only after a two-way corridor has reached a real dry lookout. Unmarked
## coves still work for a pilot who explores on foot from another pad.
const Bays=preload("bays.gd")
const Sweep=preload("../ground/trail_sweep.gd")
const Ground=Sweep.Ground
const CELL:=5.9
const MAX_PER_COVE:=360
const MAX_TOTAL:=1170
const START:=Vector2(8.04,5.45) # west end of the pier rail
const TURN:=Vector3(8.04,0.,2.65)
const ARRIVAL_SQ:=.75*.75
const STEP:= [Vector2i(1,0),Vector2i(1,1),Vector2i(1,-1),Vector2i(0,1),
 Vector2i(0,-1),Vector2i(-1,-1),Vector2i(-1,1),Vector2i(-1,0)]

class BeachSweep extends Sweep:
 # The reference landing has a fixed bridge and no outlying lift. This
 # walk starts AFTER the service lane. Never route under the parked ship.
 const CORE:=Rect2(-7.4,-7.5,14.8,15.7)
 const REAR:=Rect2(-2.5,6.8,5.,6.4)
 func obstructed(a:Vector2,b:Vector2)->bool:
  if _crosses(a,b,CORE) or _crosses(a,b,REAR) or _crosses(a,b,_quay):return true
  if _crosses(a,b,_street) or _crosses(a,b,_bridge):return true
  for p:Vector3 in _obstacles:
   if _near(a,b,p.x,p.y,p.z):return true
  return false

class Step:
 var pos:Vector2
 var cell:Vector2i
 var length:float
 var prior:Step
 var y:float

var done:=true
var cove:=-1
var points:=PackedVector3Array()
var lengths:=PackedFloat32Array()
var probes:=0
var _costs:=PackedFloat64Array()
var _starts:Array[Step]=[]
var _seen:Dictionary[Vector2i,bool]={}
var _attempts:Dictionary[Vector2i,int]={}
var _queue:Array[int]=[]
var _survey:Bays
var _sweep:Sweep
var _turn:=Transform2D.IDENTITY
var _target:=Vector2.INF
var _tested:=0

func _distance(id:int)->float:return Bays.plan(_survey.sites[id].stand).distance_squared_to(START)

func begin(survey:Bays,shore)->void:
 reset()
 if shore.away or survey.sites.is_empty():return
 var ground:=Ground.new()
 ground._surface=survey.floor_map
 if not ground._air.build(shore.terrain,shore.entry.habitat.biome,ground.bounds()):return
 _survey=survey
 _sweep=BeachSweep.new(ground,{"yaw":0.,"center":Vector3.ZERO},shore)
 for i in survey.sites.size():
  var target:=Bays.plan(survey.sites[i].stand)
  # A tree or overhanging rock at the lookout invalidates every approach.
  var inward:Vector3=survey.sites[i].frame.basis.z
  if _sweep.trace(target,target+Bays.plan(inward)*1.12).is_empty():continue
  _queue.append(i)
 _queue.sort_custom(func(i:int,j:int):return _distance(i)>_distance(j))
 if shore.entry.land.form=="crown" and 0 in _queue:
  _queue.erase(0);_queue.append(0)
 done=false
 _next()

func reset()->void:
 done=true
 cove=-1;probes=0;_tested=0
 points.clear();lengths.clear()
 _sweep=null;_survey=null
 _queue.clear();_costs.clear();_starts.clear();_seen.clear();_attempts.clear()

func _next()->void:
 _tested=0
 _costs.clear();_starts.clear();_seen.clear();_attempts.clear()
 if _queue.is_empty() or probes>=MAX_TOTAL:
  done=true;cove=-1;_sweep=null
  return
 cove=_queue.pop_back()
 _target=Bays.plan(_survey.sites[cove].stand)
 _turn=Transform2D((_target-START).angle(),START)
 var start:=Step.new()
 start.pos=START
 start.y=_sweep.ground.height(START)
 _open(start)

func _open(base:Step)->void:
 _seen[base.cell]=true
 # Prefer long straight sections and delay a bend until the direct
 # segment has actually failed. Only finalize a cell on a valid sweep.
 for delta:Vector2i in STEP:
  var cell:=base.cell+delta
  if _seen.has(cell):continue
  var end:=_turn*(Vector2(cell)*CELL)
  var gap:=end.distance_to(_target)
  if gap>START.distance_to(_target)+20.:continue
  var branch:=Step.new()
  branch.prior=base
  branch.cell=cell
  branch.pos=end
  branch.length=base.length+base.pos.distance_to(end)
  var turn_cost:=0.
  if base.prior and base.cell-base.prior.cell!=delta:turn_cost=1.1
  var score:=branch.length+gap*1.55+turn_cost
  var index:=_costs.bsearch(-score)
  _costs.insert(index,-score)
  _starts.insert(index,branch)

func _expand()->void:
 if _starts.is_empty() or _tested>=MAX_PER_COVE or probes>=MAX_TOTAL:
  _next();return
 var branch:Step=_starts.pop_back()
 _costs.resize(_costs.size()-1)
 if _seen.has(branch.cell):return
 var x:=branch.cell
 var d:Vector2i=x-branch.prior.cell
 var mask:=1<<STEP.find(d)
 if (_attempts.get(x,0)&mask)!=0:return
 _attempts[x]=_attempts.get(x,0)|mask
 var gap:=branch.prior.pos.distance_to(_target)
 if gap<=Sweep.STRIDE and gap>.001:
  # Check once from each parent. The exact end can lie between cells.
  const DIRECT:=1<<9
  var a:=branch.prior.cell
  if (_attempts.get(a,0)&DIRECT)==0:
   _attempts[a]=_attempts.get(a,0)|DIRECT
   probes+=1;_tested+=1
   if not _sweep.trace(branch.prior.pos,_target).is_empty():
    _finish(branch.prior);return
 if probes>=MAX_TOTAL:return
 probes+=1;_tested+=1
 var path:=_sweep.trace(branch.prior.pos,branch.pos)
 if path.is_empty():return
 branch.y=path[-1].y
 if branch.pos.distance_squared_to(_target)<.000001:
  _finish(branch.prior);return
 _open(branch)

func step(budget_usec:=820)->void:
 if done:return
 var start:=Time.get_ticks_usec()
 # Independent caps on work per tick and absolute number of probes. The
 # selected route does not depend on render/physics interval or speed.
 for part in 18:
  _expand()
  if done or Time.get_ticks_usec()-start>=budget_usec:return

func _finish(last:Step)->void:
 points.append(_survey.sites[cove].stand)
 while last:
  points.append(Bays.at(last.pos,last.y))
  last=last.prior
 points.append(TURN)
 points.reverse()
 lengths.resize(points.size())
 lengths[-1]=0.
 for i in range(points.size()-2,-1,-1):lengths[i]=lengths[i+1]+points[i].distance_to(points[i+1])
 done=true
 _starts.clear();_costs.clear();_queue.clear();_seen.clear();_attempts.clear()
 _sweep=null

func ready()->bool:return done and cove>=0 and points.size()>=3

func index_at(at:Vector3,back:bool)->int:
 if not ready() or not at.is_finite():return -1
 var d:=INF
 var index:=-1
 for i in points.size()-1:
  var p:=Geometry3D.get_closest_point_to_segment(at,points[i],points[i+1])
  var off:=p.distance_squared_to(at)
  if off>=d:continue
  index=i if back else i+1
  d=off
 if index<0:return -1
 # At spawn the first mark is .87 m away. A projection behind the
 # rail must point to the near end until the same arrival threshold
 # used at every turn. Never cut across the parked ship on a detour.
 if not back and index==1 and d>=ARRIVAL_SQ:
  if (at-points[0]).dot(points[1]-points[0])<=0.:return 0
 if at.distance_squared_to(points[index])<ARRIVAL_SQ:index=clampi(index+(-1 if back else 1),0,points.size()-1)
 return index

func remaining(at:Vector3,back:=false)->float:
 var i:=index_at(at,back)
 if i<0:return INF
 return at.distance_to(points[i])+(lengths[0]-lengths[i] if back else lengths[i])
