# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public geography. Catalog IDs and flight contacts are separate namespaces.
const R:=preload("res://scripts/egregore_regions.gd")
const VERSION:=2
const WILD:=2000
const SETTLED:=62
const RIM_END:=SETTLED+WILD
const HOME_COUNT:=4
# The first expedition already owns chart ID 4. Append new ports after the rim.
static func size()->int:
 return RIM_END+R.NAMES.size()-HOME_COUNT

static func chart_id(sector:int)->int:
 if sector<0 or sector>=R.NAMES.size():return -1
 return sector if sector<HOME_COUNT else RIM_END+sector-HOME_COUNT

static func sector_id(id:int)->int:
 if id>=0 and id<HOME_COUNT:return id
 if id>=RIM_END and id<size():return id-RIM_END+HOME_COUNT
 return -1
const RADIUS:=670.
const SEED:=16122026
const GAP:=12.
const CELL:=48.
# Keep the occupied ID blocks from v1, including the four live regions.
const START:=[0,11,43,64,96,117,137,168,188,208]
const COALITIONS:=["Lantern Concord","Tide Union","Meridian League"]
const COLOURS:=[Color("54e7cd"),Color("ffba62"),Color("c494ff")]
const ALLEGIANCE:=[0,0,0,0,1,1,1,2,2,2]
const SECTORS:=["Lantern","Westbank","Estuary","Low Veil","Reef","Tidelands","Sound","Inner March","Overlook","Threshold"]
# The frontier tapers inwards from one edge. Y is altitude above its chart plane.
const ANCHORS:=[R.HOME_ARM+Vector3(0,0,9),Vector3(-552,0,49),Vector3(-542,0,-27),
 Vector3(-473,0,-50),Vector3(-401,0,-21),Vector3(-394,0,54),Vector3(-336,0,1),
 Vector3(-309,0,66),Vector3(-263,0,11),Vector3(-202,0,38)]
const PLAIN:=[Vector2(-600,-48),Vector2(-470,-103),Vector2(-326,-53),Vector2(-166,5),
 Vector2(-160,69),Vector2(-356,111),Vector2(-579,105)]
enum Signature { QUIET, KNOT, RIFT }
const SIGNATURES:=["Quiet field","Fluctuation","Spatial rift"]
var positions:=PackedVector3Array()
var zones:=PackedInt32Array()
var centres:=PackedInt32Array(START)
var ports:Dictionary[int,int]={}
var sectors:Array[PackedVector2Array]=[]
var currents:Array[Curve3D]=[]
var distortion:=PackedFloat32Array()
var signatures:=PackedByteArray()
var _cells:Dictionary={}
var _next:=0

func title(id:int) -> String:
 if ports.has(id):return R.NAMES[ports[id]]
 return "EG–%04d"%(id+1)

func colour(id:int) -> Color:
 var zone:=zones[id]
 return COLOURS[ALLEGIANCE[zone]] if zone>=0 else Color("8eabc8")

func _init() -> void:
 positions.resize(RIM_END)
 zones.resize(positions.size())
 zones.fill(-1)
 for i in HOME_COUNT:
  ports[i]=i
  _put(i,R.CENTRES[i],0)
 for zone in ANCHORS.size():
  sectors.append(_border(zone))
  if zone==0:continue
  var hub:Vector3=ANCHORS[zone]
  _put(START[zone],hub,zone)
  var count:=6 if zone<=4 else 5
  for i in count:
   var a:=i*TAU/count+.09*sin(zone*1.9)
   var offset:=Vector3(25.*cos(a),9.*sin(a*2.+zone),24.*sin(a))
   _put(START[zone]+i+1,hub+offset.snappedf(.125),zone)
 _weave()
 _cells.clear()
 for sector in range(HOME_COUNT,R.NAMES.size()):
  var id:=chart_id(sector)
  ports[id]=sector
  positions.append(R.CENTRES[sector])
  zones.append(0)
 _classify()

# Intersect the settled footprint with the half-planes between adjacent
# sectors. Both sides share an edge, even at steep camera angles.
func _border(zone:int) -> PackedVector2Array:
 var polygon:=PackedVector2Array(PLAIN)
 var anchor:Vector3=ANCHORS[zone]
 for other:Vector3 in ANCHORS:
  if other==anchor:continue
  var normal:=Vector2(other.x-anchor.x,other.z-anchor.z)
  var cut:=.5*(other.length_squared()-anchor.length_squared())
  var result:=PackedVector2Array()
  var a:=polygon[-1]
  for b in polygon:
   var x:=normal.dot(a)-cut
   var y:=normal.dot(b)-cut
   if (x>0.)!=(y>0.):result.append(a.lerp(b,x/(x-y)))
   if y<=0.:result.append(b)
   a=b
  polygon=result
 return polygon

func _put(id:int,p:Vector3,zone:int) -> void:
 var cell:=Vector3i((p/CELL).floor())
 if not _cells.has(cell):_cells[cell]=[]
 _cells[cell].append(p)
 positions[id]=p
 zones[id]=zone

func _wild(p:Vector3) -> bool:
 while _next<positions.size() and zones[_next]>=0:_next+=1
 if _next>=positions.size() or p.length()>RADIUS or p.length()<24.:return false
 if absf(p.y)<32. and p.x< -150. and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),PackedVector2Array(PLAIN)):return false
 var lo:=Vector3i(((p-Vector3.ONE*GAP)/CELL).floor())
 var hi:=Vector3i(((p+Vector3.ONE*GAP)/CELL).floor())
 for x in range(lo.x,hi.x+1):
  for y in range(lo.y,hi.y+1):
   for z in range(lo.z,hi.z+1):
    for other:Vector3 in _cells.get(Vector3i(x,y,z),[]):
     if p.distance_squared_to(other)<GAP*GAP:return false
 _put(_next,p,-1)
 _next+=1
 return true

# Used when an island is entered before the chart has ever been opened.
# Build just the 18 field lines, without populating the 2,062-region atlas.
static var local_lines:Array[Curve3D]=[]
static func lines(rng:RandomNumberGenerator)->Array[Curve3D]:
 var result:Array[Curve3D]=[]
 # Field lines leave the nucleus in two lobes and fold back into the rim.
 # These very same curves feed the chart renderer and the anomaly generator.
 rng.seed=SEED
 for arm in 9:
  var phase:=TAU*arm/9.+.13*sin(arm*2.)
  var reach:=rng.randf_range(474.,620.)
  for sign_y:float in [-1.,1.]:
   var crest:=rng.randf_range(142.,295.)
   var curve:=Curve3D.new()
   curve.bake_interval=10.
   for step in 49:
    var t:=step/48.
    var r:=reach*pow(sin(PI*.5*t),1.75)
    var turn:=phase+sign_y*(1.-t)*(.51+.18*sin(PI*t))
    var at:=Vector3(cos(turn)*r,sign_y*crest*sin(t*PI)+27.*t*sin(phase*3.),sin(turn)*r)
    curve.add_point(at)
   result.append(curve)
 return result

func _weave() -> void:
 var rng:=RandomNumberGenerator.new()
 currents=lines(rng)
 for curve in currents:
  var span:=curve.get_baked_length()
  var steps:=ceili(span/23.)
  for j in range(1,steps+1):
   _wild(curve.sample_baked(span*j/steps).snappedf(.125))
 # Small offshoots introduce quiet gaps between the concentrations.
 for i in 16000:
  if _next==positions.size():return
  var arm:=currents[rng.randi_range(0,currents.size()-1)]
  var dist:=arm.get_baked_length()*rng.randf_range(.18,1.)
  var p:=arm.sample_baked(dist)
  var dir:=Vector3(rng.randfn(),rng.randfn(),rng.randfn()).normalized()
  for j in rng.randi_range(3,10):
   dir=(dir+Vector3(rng.randfn(),rng.randfn(),rng.randfn())*.29).normalized()
   p=(p+dir*rng.randf_range(20.,32.)).snappedf(.125)
   if not _wild(p):break
 push_error("Incomplete atlas")

static func surface_strength(p:Vector3)->float:
 if local_lines.is_empty():local_lines=lines(RandomNumberGenerator.new())
 return measure(p,local_lines)

func field_strength(p:Vector3) -> float:
 return measure(p,currents)

static func measure(p:Vector3,paths:Array[Curve3D])->float:
 var separation:=INF
 for line in paths:separation=minf(separation,p.distance_squared_to(line.get_closest_point(p)))
 var depth:=1.-smoothstep(34.,RADIUS,p.length())
 var current:=1.-smoothstep(0.,110.,sqrt(separation))
 return .52*depth+.48*current

func _classify() -> void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=SEED+412
 for i in positions.size():
  var strength:=field_strength(positions[i])
  distortion.append(strength)
  var roll:=rng.randf()
  var kind:=Signature.QUIET
  if zones[i]<0:
   if roll<.17*pow(strength,3.):kind=Signature.RIFT
   elif roll<.04+.40*strength*strength:kind=Signature.KNOT
  signatures.append(kind)
