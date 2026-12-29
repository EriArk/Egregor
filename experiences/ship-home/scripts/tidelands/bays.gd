# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resolve shallow coves on the exact shoreline. One inland terrace and
## two flanks have to fit the same face fan as the swimmer and the pilot.
## All points are in field space. +Z faces inland, -Z looks out to sea.
const Surface=preload("bed.gd")
const Waterline=preload("../littoral/waterline.gd")
const Coast=Surface.Coast
const Survey=preload("../districts/survey.gd")
const SEA:=Coast.SEA_Y-Coast.GAP
const LIMIT:=5
const BUDGET:=96
const MARGIN:=1.30
const SPACING:=24.
const DRY:=Coast.SEA_Y+.50
const DEPTH:=.08
const PERIOD:=108.
var sites:Array[Dictionary]=[]
var phase:=0.
var examined:=0
var floor_map:=Surface.new()

static func tide(seconds:float,offset:float)->float:
 # Absolute regional time. Reopening the shore, a skipped transfer or a
 # different cadence of rendered frames does not reset the tide.
 return .5+.5*cos(TAU*(fposmod(seconds,PERIOD)/PERIOD+offset))

static func plan(p:Vector3)->Vector2:return Vector2(p.x,p.z)
static func at(q:Vector2,height:float)->Vector3:return Vector3(q.x,height,q.y)

func ground(p:Vector3)->float:
 var hit:=floor_map.contact(plan(p))
 return hit.w-Coast.GAP if hit.is_finite() else -INF

func nearest(foot:Vector3,radius:=INF)->int:
 if not foot.is_finite() or radius<0.:return -1
 var best:=-1
 var limit:=radius*radius
 for i in sites.size():
  var d:=foot.distance_squared_to(sites[i].stand)
  if d<limit:best=i;limit=d
 return best

func _fit(wet:Vector2,id:int,seed:int,biome:String)->Dictionary:
 var cut:=floor_map.contact(wet)
 if not cut.is_finite() or absf(cut.w-Coast.SEA_Y)>.014 or cut.y<.75:return {}
 var inward:=-Vector2(cut.x,cut.z)
 if inward.length_squared()<.001:return {}
 inward=inward.normalized()
 var side:=inward.orthogonal()
 # Follow the bank up to a dry place, keeping the outer ledge low and
 # leaving the pilot room to turn around without entering the water.
 var stand:=Vector3.INF
 for i in 10:
  var dist:=1.78+.42*i
  var q:=wet+inward*dist
  var lip:=floor_map.contact(q)
  if not lip.is_finite() or lip.y<.86 or lip.w>Coast.SEA_Y+1.39:return {}
  if lip.w<DRY:continue
  var dry:=true
  # A .72 m half-width sweep ends in a square. Allow the pilot to
  # turn through the whole diagonal before standing by the tide line.
  for j in 16:
   var heel:=floor_map.contact(q+Vector2.from_angle(j*TAU/16.)*1.05)
   if not heel.is_finite() or heel.y<.865 or heel.w<Coast.SEA_Y+.34 or absf(heel.w-lip.w)>.57:
    dry=false;break
  if dry:
   stand=at(q,lip.w)
   break
 if not stand.is_finite():return {}
 # Both ends and the central low basin must be on the upper shell. Never
 # extrapolate across a waterfall lip or into a nearby vertical rock.
 for x:float in [-MARGIN,0.,MARGIN]:
  var pool:=floor_map.contact(wet+side*x-inward*.82)
  var bank:=floor_map.contact(wet+side*x+inward*.70)
  if not pool.is_finite() or not bank.is_finite():return {}
  if pool.w>Coast.SEA_Y-.009 or pool.w<Coast.SEA_Y-.70 or bank.w<Coast.SEA_Y-.03 or bank.w>Coast.SEA_Y+.58:return {}
  if x==0. and pool.w>Coast.SEA_Y-DEPTH:return {}
 var frame:=Transform3D(Basis(at(side,0.),Vector3.UP,at(inward,0.)),at(wet,SEA))
 return {"frame":frame,"stand":stand,"centre":frame*Vector3(0,0,-.68),"biome":biome,"index":id,"seed":posmod(seed+id*1031,2147483647)}

func survey(terrain:MeshInstance3D,entry:Dictionary,edge:Waterline,anchor:Vector3)->void:
 sites.clear();examined=0
 floor_map=Surface.new()
 if not terrain or not edge or entry.get("kind")!="island" or not anchor.is_finite():return
 var count:=edge.points.size()
 if count==0 or count!=edge.ends.size():return
 if not floor_map.build(terrain,entry.land.form):return
 var seed:int=entry.habitat.seed
 phase=posmod(seed,997)/997.
 # Spend the initial probes close to the arrival gate. Then distribute
 # them across the full circumference. No dependency on visit order.
 var candidates:=PackedFloat64Array()
 var keys:=PackedInt32Array()
 # At least one survey line follows the old approach ravine. On large
 # terraced islands the nearest coastline is behind several cliff bands.
 # Looking down the valley first finds an alternative at walking height.
 var outlet:=PackedFloat64Array()
 var mouth:=PackedInt32Array()
 var max_checks:=mini(count,1536)
 for j in max_checks:
  var i:=floori(float(j)*count/max_checks)
  var a:=edge.points[i]
  var b:=edge.ends[i]
  if a.distance_squared_to(b)<.035:continue
  var q:Vector2=(a+b)*.5+plan(anchor)
  var d:=q.length_squared()
  if d<24.*24. or Survey.LANDING.grow(9.).has_point(q) or Survey.PARCEL.grow(9.).has_point(q):continue
  if q.y>16. and absf(q.x)<31.:
   var cost:=absf(q.x-6.)+.03*q.y
   var ix:=outlet.bsearch(cost)
   if ix<12:
    if outlet.size()==12:outlet.resize(11);mouth.resize(11)
    outlet.insert(ix,cost);mouth.insert(ix,i)
  var k:=candidates.bsearch(d)
  if k>=BUDGET:continue
  if candidates.size()==BUDGET:
   candidates.resize(candidates.size()-1);keys.resize(keys.size()-1)
  candidates.insert(k,d)
  keys.insert(k,i)
 # Duplicate edges never spend two trials or change the seed of a pool.
 var tried:={}
 var start:=posmod(seed/997,count)
 var stride:=maxi(1,floori(.618034*count))
 for j in mini(BUDGET*3,keys.size()+count):
  var n:=j-mouth.size()
  var i:=mouth[j] if n<0 else (keys[n/2] if n%2==0 and n/2<keys.size() else posmod(start+stride*n,count))
  if tried.has(i):continue
  tried[i]=true
  var point:Vector2=(edge.points[i]+edge.ends[i])*.5+plan(anchor)
  if point.length_squared()<24.*24. or Survey.LANDING.grow(9.).has_point(point) or Survey.PARCEL.grow(9.).has_point(point):continue
  if nearest(at(point,SEA),SPACING)>=0:continue
  examined+=1
  var bed:=_fit(point,i,seed,entry.habitat.biome)
  if not bed.is_empty():sites.append(bed)
  if sites.size()>=LIMIT or examined>=BUDGET:break

func mount(field)->void:
 survey(field.terrain,field.entry,field.littoral._edge,field.littoral.position)
