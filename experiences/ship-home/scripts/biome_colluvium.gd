# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Thin courses at the foot of a cut. The measured triangles supply both
## the fall line and the final contact. This runs inside the private survey.
const Shelf=preload("biome_shelf.gd")
const Verge=preload("biome_verge.gd")
const PAD:=Shelf.Coast.PAD_FROM_CENTER
const RAYS:=40
const SAMPLES:=224
const LIMIT:=180
const COVER_LIMIT:=360*9
const CELL:=1.65

# The buried skirt shared by all three Rocks.flake profiles. Keep the
# survey numerical. The test reads the actual mesh, including tuft roots.
const SKIRT:=[
 Vector3(-.6396,-.1136,-.0492),Vector3(-.3567,-.152,-.4182),Vector3(.2091,-.1792,-.3567),
 Vector3(.6027,-.1456,-.1722),Vector3(.4182,-.1088,.3198),Vector3(-.1968,-.106,.3567)]
const CLASP:=[
 Vector3(-.062,-.036,-.062),Vector3(.062,-.036,-.062),
 Vector3(.062,-.036,.062),Vector3(-.062,-.036,.062)]

static func _seated(shelf:Shelf,pose:Transform3D,stone:bool,minimum:=1.)->bool:
 var up:=pose.basis.y.normalized()
 for foot:Vector3 in (SKIRT if stone else CLASP):
  var toe:=pose*foot
  var face:=shelf.planting_plane(Vector2(toe.x,toe.z),true)
  if not face.is_finite() or face.w<=minimum or face.w<toe.y+.002:return false
  if stone and face.y>=.92 and pose.basis.y.length()>.361:return false
  if not stone and up.dot(Vector3(face.x,face.y,face.z))<.999:return false
 return true

# Start at the low end of a transect on the apron. Elsewhere start on a
# steep flank and follow it down. A planar hillside and a convex crest
# both fail the rise/drop comparison, regardless of their absolute grade.
static func _foot(site,p:Vector2,delta:Vector2,cut:bool,reach:float)->Vector2:
 var shelf:Shelf=site.shelf
 for i in (11 if cut else 4):
  var q:=p+delta*i
  var face:=shelf.planting_plane(q,true)
  if not face.is_finite() or face.w<=1.05 or face.y>.93:continue
  var fall:=Vector2(face.x,face.z).normalized()
  if cut and fall.dot(delta)>-.6:continue
  if site._avoid(q,.55):continue
  var high:float=site._height(q-fall*reach)
  if not is_finite(high) or high-face.w<.52*reach:continue
  var low:float=site._height(q+fall*reach)
  if not is_finite(low) or high+low-2.*face.w<.13*reach:continue
  # Leave space for a broken tail above the one-metre contour.
  return q-fall*clampf((2.85-face.w)*.65,0.,1.12)
 return Vector2.INF

# Long axis across the local grade. Paired scales recede into the lip,
# then a skewed tongue opens downhill. Moist pockets grow a fringe on
# the flanks, leaving the centre channel clear of the larger leaves.
static func _fan(site,p:Vector2,dice:RandomNumberGenerator,busy:Dictionary,span:float,marks:Dictionary)->Array:
 var shelf:Shelf=site.shelf
 var face:=shelf.planting_plane(p,true)
 if not face.is_finite() or face.y>.94 or face.w<=1.:return []
 var normal:=Vector2(face.x,face.z)
 var fall:=normal.normalized()
 var cross_slope:=fall.orthogonal()
 var moisture:float=site.style.wet*(.32+.68*shelf.cover_at(p,face.w,face.y))
 var scale:=dice.randf_range(1.12,1.51)*(1.-.16*moisture)
 # The same fall in height produces a short apron against a wall and
 # a longer tail on a bench. Recheck each fragment across any break.
 var run:=clampf((face.w-1.18)*face.y/(normal.length()*scale),.72,2.64)
 var lean:=dice.randf_range(-.56,.56)
 var side:=-1. if dice.randf()<.5 else 1.
 var count:=dice.randi_range(8,11)
 var parts:=[]
 var occupied:=PackedVector3Array()
 for j in count:
  if j==1 and parts.is_empty():break
  var q:=p
  var width:=scale
  var stone:=true
  if j:
   var t:=(j-1.+dice.randf_range(-.24,.24))/(count-1.)
   var offset:=side*(1. if j%2 else -1.)
   var along:=dice.randf_range(.72,1.03)
   var down:=dice.randf_range(-.41,.26)
   if j>=3:
    along=dice.randf_range(.08,1.)*(.52+1.72*t)
    down=.23+run*t
   if j>=2 and along>.53 and dice.randf()<moisture*.83:stone=false
   q+=scale*(cross_slope*(along*offset+lean*t)+fall*down)
   width*=lerpf(.82,.31,t)*dice.randf_range(.78,1.09)
  if busy.has(Vector2i((q/CELL).floor())) or site._crowded(q,false):continue
  var margin:=width*.71+.12
  if site._avoid(q,margin) or not Verge.clear(q-PAD,margin,marks):continue
  var overlap:=false
  for other in occupied:
   var gap:=.33*(width+other.z)
   if q.distance_squared_to(Vector2(other.x,other.y))<gap*gap:overlap=true;break
  if overlap:continue
  var key:=Vector2i((q/span).floor())
  if not site.drifts.has(key):continue
  var batch:Array=site.drifts[key][int(stone)]
  if batch.is_empty():continue
  var hit:=face if not j else shelf.planting_plane(q,true)
  if not hit.is_finite() or hit.w<=1. or (j>=3 and hit.w>face.w+.12):continue
  var y:float=site._height(q)
  if not is_finite(y) or absf(y-hit.w)>.0015:continue
  var up:=Vector3(hit.x,hit.y,hit.z)
  var angle:=-cross_slope.angle()+dice.randf_range(-.27,.27)+PI*(j%2)
  var height:=width
  var depth:=width
  if stone:
   depth*=dice.randf_range(.68,.91)
   height=minf(width*.71,.88 if hit.y<.84 else .36)
  var basis:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,angle)
  var pose:=Transform3D(basis.scaled_local(Vector3(width,height,depth)),Vector3(q.x,hit.w,q.y))
  if not _seated(shelf,pose,stone):continue
  if stone and not site._supported(pose):continue
  occupied.append(Vector3(q.x,q.y,width))
  parts.append([batch,pose])
 return parts

# Loose plates collect in short slides below the actual overhangs.
# Work outwards from the buried heel, never across the lip of the bed.
# Try a second side if the first catches on a trunk, path or lower shelf.
static func _slide(site,ledge:Vector4,side:float,busy:Dictionary)->Vector2:
 var shelf:Shelf=site.shelf
 var top:=Vector2(ledge.x,ledge.y)
 var along:=Vector2.from_angle(ledge.z)
 var cross_slope:=along.orthogonal()*side
 for offset:Vector2 in [Vector2(.622,.08),Vector2(.522,.397),Vector2(.394,.522),
    Vector2(.68,-.24),Vector2(.82,.117),Vector2(.72,.532)]:
  var q:=top+ledge.w*(along*offset.x+cross_slope*offset.y)
  if busy.has(Vector2i((q/CELL).floor())):continue
  var face:=shelf.planting_plane(q,true)
  if not face.is_finite() or face.y>.935 or face.w<=1.05:continue
  var normal:=Vector2(face.x,face.z)
  if normal.normalized().dot(along)<.52:continue
  if site._avoid(q,1.25) or site._crowded(q,false):continue
  return q
 return Vector2.INF

# Call immediately after _scatter(). A false result consumes the worker's
# stop signal. The caller must leave _meadow() without starting the next pass.
static func spread(site)->bool:
 var stop:Semaphore=site.get("cancel")
 if stop and stop.try_wait():return false
 var room:=COVER_LIMIT
 var busy:={}
 for pair:Array in site.drifts.values():
  for batch:Array in pair:
   room-=batch.size()
   for pose:Transform3D in batch:
    if pose.origin.y>.4:
     busy[Vector2i((Vector2(pose.origin.x,pose.origin.z)/CELL).floor())]=true
  if stop and stop.try_wait():return false
 # Count even the surf caps against the limit, conservatively.
 var radius:float=site.radius
 room=mini(room,clampi(roundi(radius*.96),112,LIMIT))
 var span:=maxf(84.,radius*.46)
 var reach:=clampf(radius*.03,3.5,6.3)
 var dice:=RandomNumberGenerator.new()
 dice.seed=site.climate.tile_seed+2203
 var shelf:Shelf=site.shelf
 var rings:int=site.coast.land_rings(site.land.form)
 var marks:=Verge.stakes(site.climate.tile_seed)
 var start:=dice.randi()%Shelf.N
 var hubs:=PackedVector2Array()
 var fans:=[]
 var tries:=0
 # Reuse a quarter of the existing attempts and exactly the same
 # per-cell buffers. Keep a separate random sequence for the old cuts.
 var ledges:PackedVector4Array=site.ledge_faces
 var slides:=RandomNumberGenerator.new()
 slides.seed=site.climate.tile_seed+2341
 var courses:=0
 var peeks:=mini(2*ledges.size(),26)
 for i in range(-peeks,RAYS+SAMPLES):
  if room<3 or tries>=42:break
  if stop and stop.try_wait():return false
  var cut:=i<RAYS
  var p:Vector2
  if i<0:
   if courses>=4 or tries>=10:continue
   var index:=(peeks+i)%ledges.size()
   p=_slide(site,ledges[index],1. if peeks+i<ledges.size() else -1.,busy)
  elif cut:
   if hubs.size()-courses>=8 or tries>=20+courses:continue
   # Interleave the two shoulders and the inland wall. The approach
   # itself remains open, even on a completely enclosed landing.
   var t:=((17*i)%RAYS+dice.randf_range(.22,.78))/RAYS
   var ray:=Vector2.from_angle(-PI*.5+4.56*(t-.5))
   p=_foot(site,PAD+ray*dice.randf_range(18.8,20.7),ray*3.08,true,reach)
  else:
   var k:=(start+43*i)%Shelf.N
   var at:=dice.randi_range(3,rings-2)*Shelf.N+k
   var wall:=shelf.normals[at]
   var rock:=shelf.points[at]
   if wall.y>.9 or rock.y<1.45:continue
   var fall:=Vector2(wall.x,wall.z).normalized()
   p=_foot(site,Vector2(rock.x,rock.z)+fall*.31,fall*reach*.72,false,reach)
  if not p.is_finite() or site._crowded(p,false):continue
  var free:=true
  for other in hubs:
   if other.distance_squared_to(p)<6.1*6.1:free=false;break
  if not free:continue
  var cell:=Vector2i((p/CELL).floor())
  # A ledge can feed a pre-existing field of scree. Its centre must
  # remain free, but stones in neighbouring cells are natural here.
  var limit:=0 if i<0 else 1
  for x in range(-limit,limit+1):
   for z in range(-limit,limit+1):
    if busy.has(cell+Vector2i(x,z)):free=false;break
   if not free:break
  if not free:continue
  tries+=1
  var parts:=_fan(site,p,slides if i<0 else dice,busy,span,marks)
  if parts.size()<3:continue
  if parts.size()>room:parts.resize(room)
  room-=parts.size()
  for part:Array in parts:
   var pos:Vector3=part[1].origin
   busy[Vector2i((Vector2(pos.x,pos.z)/CELL).floor())]=true
  hubs.append(p)
  fans.append(parts)
  if i<0:courses+=1
 if stop and stop.try_wait():return false
 # Sparse/Normal show only the first 40/75 percent. Interleave the
 # courses in the existing Grass/Talus arrays, keeping all older frames
 # in relative order. No extra keys, batches or scene objects.
 for parts:Array in fans:
  for j in parts.size():
   var batch:Array=parts[j][0]
   batch.insert(floori((j+.5)*batch.size()/parts.size()),parts[j][1])
 return true
