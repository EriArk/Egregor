# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public cartography only. A chart ID never indexes a port, save or server
## session. The small live network binds to chart IDs through 'ports'.
const R:=preload("res://scripts/egregore_regions.gd")
const VERSION:=1
const WILD:=2000
const SETTLED:=62
const RADIUS:=670.
const ARMS:=9
const INNER:=4
const REACH:=19
const SEED:=16122026

var positions:=PackedVector3Array()
var zones:=PackedInt32Array() # -1 wild, 0 Cradle, 1..9 outlying settled pockets
var centres:=PackedInt32Array()
var ports:Dictionary[int,int]={}
var _cells:Dictionary={}
const GAP:=12. # Separate the two 39 km flight envelopes and their approach margins.

const CELL:=48.
func _clear(at:Vector3) -> bool:
 var lo:=Vector3i(((at-Vector3.ONE*GAP)/CELL).floor())
 var hi:=Vector3i(((at+Vector3.ONE*GAP)/CELL).floor())
 for x in range(lo.x,hi.x+1):
  for y in range(lo.y,hi.y+1):
   for z in range(lo.z,hi.z+1):
    for other:Vector3 in _cells.get(Vector3i(x,y,z),[]):
     if at.distance_squared_to(other)<GAP*GAP:return false
 return true

func title(id:int) -> String:
 if ports.has(id):return R.NAMES[ports[id]]
 return "EG–%04d"%(id+1)

func _append(p:Vector3,zone:int=-1) -> int:
 var cell:=Vector3i((p/CELL).floor())
 if not _cells.has(cell):_cells[cell]=[]
 _cells[cell].append(p)
 positions.append(p)
 zones.append(zone)
 return positions.size()-1

func _init() -> void:
 # Freeze the original flight coordinates. New playable locations bind to
 # existing records instead of changing the size or order of the atlas.
 for i in INNER:
  ports[_append(R.CENTRES[i],0)]=i
 centres.append(0)
 var stems:=[]
 for arm in ARMS:
  var rng:=RandomNumberGenerator.new()
  rng.seed=SEED+arm*1031
  var settlers:=(SETTLED-INNER)/ARMS+int(arm<(SETTLED-INNER)%ARMS)
  stems.append(_stem(rng,arm,settlers))
 for arm in ARMS:
  var rng:=RandomNumberGenerator.new()
  rng.seed=SEED+1234+arm*1031
  var total:=WILD/ARMS+int(arm<WILD%ARMS)
  _grow(rng,arm,total-REACH+1,stems[arm])
 _cells.clear()

func _stem(rng:RandomNumberGenerator,arm:int,settlers:int) -> PackedVector3Array:
 # Every stem, pocket and branch grows from an existing point with a
 # sub-jump stride. This preserves space for later routes through the wilds.
 var base:=TAU*arm/ARMS
 var ray:=Vector3(cos(base),0,sin(base))
 var p:=positions[0]
 for i in range(1,INNER):
  if positions[i].dot(ray)>p.dot(ray):p=positions[i]
 var spine:=PackedVector3Array()
 var pocket:=7+(arm*7)%11
 for step in REACH:
  var angle:=base+.074*step+.12*sin(.5*step+arm)
  var direction:=Vector3(cos(angle),.24*cos(base+.33*step),sin(angle)).normalized()
  p=(p+direction*rng.randf_range(31.,37.)).snappedf(.125)
  spine.append(p)
  if step==pocket:
   centres.append(_append(p,arm+1))
   for i in settlers-1:
    var turn:=TAU*(i+.5)/(settlers-1)
    var satellite:=direction.cross(Vector3.UP)*cos(turn)+Vector3.UP*sin(turn)
    _append(p+(satellite.normalized()*rng.randf_range(23.,32.)).snappedf(.125),arm+1)
  else:
   _append(p)
 return spine

func _grow(rng:RandomNumberGenerator,arm:int,wild:int,spine:PackedVector3Array) -> void:
 var base:=TAU*arm/ARMS
 # Split into eddies above and below the equator. These are geographical
 # concentrations, independent of settlement or of a future discovery seed.
 for attempt in 1000:
  if wild<=0:return
  var p:=spine[rng.randi_range(4,REACH-1)]
  var turn:=rng.randf_range(-.84,.84)
  var pitch:=rng.randf_range(-.8,.8)
  var length:=mini(wild,rng.randi_range(9,25))
  for j in length:
   var radial:=Vector3(p.x,0,p.z).normalized()
   var tangent:=radial.cross(Vector3.UP)
   var inward:=smoothstep(RADIUS-110.,RADIUS-36.,p.length())
   var tilt:=clampf(pitch-.007*p.y+rng.randf_range(-.43,.43),-.96,.96)
   var bend:=turn+.32*sin(j*.52+base)+rng.randf_range(-.45,.45)
   var direction:=(tangent+radial*bend+Vector3.UP*tilt).normalized()
   direction=direction.lerp(-p.normalized(),inward).normalized()
   var next:=(p+direction*rng.randf_range(19.,36.)).snappedf(.125)
   if not _clear(next):break
   p=next
   _append(p)
   wild-=1
 push_error("Atlas arm %d ran out of space"%arm)
