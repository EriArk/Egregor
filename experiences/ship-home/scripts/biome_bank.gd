# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Redistribute a small part of the low scrub on the measured shelf. All
## selection is island-local, before either of the two Scrub LODs is built.
const Shelf = preload("biome_shelf.gd")
const Verge = preload("biome_verge.gd")
const PAD := Shelf.Coast.PAD_FROM_CENTER
const NOON := Vector3(0., 2., -1.)/sqrt(5.) # IslandBiome.lighting at noon
const SAMPLES := 144
const TREES := 36
const LIMIT := 64
const CELL := 2.
# Both LODs start at radius .024 (leaf stems) or .066 (mineral blades).
# Test the enclosing square at the shallower of their two buried heights.
const FEET := [Vector3(-.067,-.053,-.067),Vector3(.067,-.053,-.067),
 Vector3(-.067,-.053,.067),Vector3(.067,-.053,.067)]

class Pocket:
 var at: Vector2
 var fall: Vector2
 var age: float
 var score: float
 var channel: bool

# Rise through the next bed, relief across the flow and the actual drop
# below the roots. A planar incline or a projecting nose cannot collect
# runoff. Keep the steep face as a source even if nothing can grow on it.
static func _pocket(site,p:Vector2,maturity:=-1.) -> Pocket:
 var shelf:Shelf=site.shelf
 var face:=shelf.planting_plane(p,true)
 var rooted:=maturity>=0.
 if not face.is_finite() or face.w<.06 or (not rooted and face.y>.996):return null
 if site._avoid(p,1.) or site._crowded(p,false):return null
 var fall:=Vector2(face.x,face.z).normalized() if face.y<.999 else shelf.wind.normalized()
 var run:=clampf(site.radius*.027,3.5,6.)
 var side:=fall.orthogonal()*run
 var rise:float=(site._height(p-fall*run)-face.w)/run
 var drop:float=(face.w-site._height(p+fall*run))/run
 var rim:float=(minf(site._height(p-side),site._height(p+side))-face.w)/run
 if not is_finite(rise+drop+rim):return null
 var foot:=smoothstep(.09,.86,rise-drop)*smoothstep(.22,.91,rise)*(1.-smoothstep(.64,1.18,drop))
 var hollow:=smoothstep(.04,.40,rim)*smoothstep(.06,.5,rise)
 var catchment:=maxf(foot,hollow)
 if not rooted and catchment<.13:return null
 var water:=shelf.cover_at(p,face.w,face.y)
 var wet:float=site.style.wet
 var sun:=maxf(.0,Vector3(face.x,face.y,face.z).dot(NOON))
 sun*=1.-.42*site.climate.recipe.mist
 if rooted:sun*=1.-.52*maturity
 # Relative age, not elapsed game time. The most developed colonies
 # occupy stable damp toes or grow beside a mature tree of this biome.
 var settled:=1.-smoothstep(.22,1.14,absf(drop))
 var age:=.43*settled+.32*water+.25*catchment
 if rooted:age=lerpf(age,maturity,.61)
 var fit:=lerpf(.67*sun+.33*(1.-water),.61*water+.39*(1.-sun),wet)
 var pocket:=Pocket.new()
 pocket.at=p
 pocket.fall=fall
 pocket.age=clampf(age*(.61+.39*wet)+.16*fit,.0,1.)
 pocket.score=.51*catchment+.24*fit+.25*pocket.age+.12*smoothstep(.03,.38,1.-face.y)
 pocket.channel=hollow>foot and hollow>.23
 return pocket

# Transects start at the actual edges of the graded ground. Sample both
# sides of the future district even on an island without a settlement.
static func _cuts(site) -> Array[Pocket]:
 var parcel:=Verge.District.PARCEL
 var grade:=Verge.Coast.GRADE
 var cuts:Array[Pocket]=[]
 var edges:=[Vector2(parcel.position.x,parcel.position.y-3.6),
   Vector2(parcel.position.x,parcel.end.y+3.6),Vector2(.0,grade.position.y),
   grade.position,Vector2(grade.position.x,grade.end.y)]
 for edge:Vector2 in edges:
  var step:=Vector2.RIGHT if edge.x>0. else (Vector2.UP if edge.x==0. else Vector2.LEFT)
  # A single centreline often falls exactly between a graded shelf
  # and a neighbouring outcrop. Keep a runner-up on each bank at a
  # different setback, then let the real root and crown tests decide.
  var options:Array[Pocket]=[]
  var levels:=[.0,-1.2,1.65] if edge.x>0. else [.0]
  var outward:=Vector2(0.,signf(edge.y))
  for offset:float in levels:
   var best:Pocket
   var next:Pocket
   for j in 8:
    var candidate:=_pocket(site,PAD+edge+step*(5.75+1.5*j)+outward*offset)
    if not candidate:continue
    if not best or candidate.score>best.score:
     next=best
     best=candidate
    elif not next or candidate.score>next.score:next=candidate
   if best:options.append(best)
   if next:options.append(next)
  options.sort_custom(func(a:Pocket,b:Pocket)->bool:return a.score>b.score)
  cuts.append_array(options)
 return cuts

# A bounded subsample of the already eroded lattice, not a second terrain
# survey. Probe just inside a face, away from ambiguous radial seams.
static func _folds(site,dice:RandomNumberGenerator,stop:Semaphore,folds:Array[Pocket]) -> bool:
 var shelf:Shelf=site.shelf
 var rings:int=site.coast.land_rings(site.land.form)
 var start:=dice.randi()%Shelf.N
 for i in SAMPLES:
  if stop and stop.try_wait():return false
  var k:=dice.randi_range(2,rings-2)*Shelf.N+(start+43*i)%Shelf.N
  var wall:=shelf.normals[k]
  var point:=shelf.points[k]
  if point.y<.23 or wall.y>.992:continue
  var fall:=Vector2(wall.x,wall.z).normalized()
  var offset:=.43 if shelf.shore_profile[k].y<-.12 else 2.36
  var pocket:=_pocket(site,Vector2(point.x,point.z)+fall*offset)
  if pocket:folds.append(pocket)
 folds.sort_custom(func(a:Pocket,b:Pocket)->bool:return a.score>b.score)
 return true

static func _roots(site) -> Array[Pocket]:
 var trees:Array=site.trees
 var mature:float=site.GROVES[site.climate.id][2]
 var samples:=mini(trees.size(),TREES)
 var roots:Array[Pocket]=[]
 for i in samples:
  var tree:Transform3D=trees[floori((i+.5)*trees.size()/samples)]
  var h:=tree.basis.y.length()
  var at:=Vector2(tree.origin.x,tree.origin.z)
  # Between the second and third canopy stamps, beyond the occupied stem.
  var reach:=Vector2(.31,.27).rotated(.57*sin(site.phase+i*2.4))
  var pocket:=_pocket(site,at+h*reach,smoothstep(.53,1.31,h/mature))
  if pocket:roots.append(pocket)
 roots.sort_custom(func(a:Pocket,b:Pocket)->bool:return a.score>b.score)
 return roots

static func _seated(shelf:Shelf,frame:Transform3D)->bool:
 for v:Vector3 in FEET:
  var toe:=frame*v
  var face:=shelf.planting_plane(Vector2(toe.x,toe.z),true)
  if not face.is_finite() or face.w<toe.y:return false
 return true

# An adult at the bend, younger shoots in two tapering arms. Stop an
# arm at the first gap; never scatter detached tips across a path or fold.
static func _group(site,bed:Pocket,dice:RandomNumberGenerator,marks:Dictionary) -> Array[Transform3D]:
 var shelf:Shelf=site.shelf
 var width:=lerpf(1.28,2.35,bed.age)
 # A narrow lip of soil supports a younger, narrower core. Set the
 # crown back from the real parcel even when its survey is still wild.
 var parcel:=Verge.District.PARCEL
 var local:=bed.at-PAD
 var room:=local.distance_to(local.clamp(parcel.position,parcel.end))
 width=minf(width,(room-.19)/1.29)
 if width<.82:return []
 var axis:=bed.fall.orthogonal()
 if bed.channel:axis=axis.lerp(bed.fall,.71).normalized()
 var lean:=dice.randf_range(-.22,.22)
 var frames:Array[Transform3D]=[]
 var ends:=[Vector3.INF,Vector3.INF]
 var arms:=3 if bed.age>.61 else 2
 for j in (1+arms*2):
  var arm:=j%2
  if j and not ends[arm].is_finite():continue
  var t:=ceilf(j*.5)/arms
  var step:=width*t*arms
  var length:=step*(.61 if arm else -.46)
  var p:=bed.at+axis*length+bed.fall*(step*.24*t+lean*length)
  var w:=width*(1.-t*.54)*dice.randf_range(.91,1.04)
  var r:=w*1.23+.16
  var hit:=shelf.planting_plane(p,true)
  var previous:Vector3=ends[arm]
  ends[arm]=Vector3.INF
  if not hit.is_finite() or hit.w<.02 or site._crowded(p,false):continue
  if site._avoid(p,r) or not Verge.clear(p-PAD,r,marks):continue
  var foot:=Vector3(p.x,hit.w,p.y)
  if j and foot.distance_to(previous)>width*(1.14-.31*t):continue
  var ground_y:float=site._height(p)
  if not is_finite(ground_y) or absf(ground_y-hit.w)>.0015:continue
  var steep:=smoothstep(.074,.29,1.-hit.y)
  var height:=(.72+.31*bed.age+1.26*steep)*(.98-.53*t)
  var normal:=Vector3(hit.x,hit.y,hit.z)
  var turn:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,dice.randf()*TAU)
  var basis:=turn.scaled_local(Vector3(w,height,w))
  var frame:=Transform3D(basis,foot-basis.y*.04)
  # Recover the same buried contact used by the shore survey. A round
  # trip near a triangle edge must not silently switch to the other face.
  var root:=frame.origin+basis.y*.04
  var check:=shelf.planting_plane(Vector2(root.x,root.z),true)
  if not check.is_finite() or normal.dot(Vector3(check.x,check.y,check.z))<.9999:continue
  if not _seated(shelf,frame):continue
  frames.append(frame)
  ends[arm]=foot
  if not j:ends[1]=foot
 return frames

# Only recycle low, unshadowed shrubs. Every recruited group fits into
# the Sparse prefix of its own sectors, even when crossing a sector seam.
# Commit once, after cancellation checks. The shared RNG and all shadow
# stamps, draw counts, tree poses and the rest of the cover stay intact.
static func spread(site) -> bool:
 var stop:Semaphore=site.get("cancel")
 if stop and stop.try_wait():return false
 var slots:={}
 var used:={}
 var total:=0
 for key:Vector2i in site.scrub:
  if stop and stop.try_wait():return false
  var family:Array=site.scrub[key]
  var sparse:=ceili(family.size()*.4)
  var available:=[]
  for j in family.size():
   var frame:Transform3D=family[j]
   var p:=frame.origin+frame.basis.y*.04
   used[Vector2i((Vector2(p.x,p.z)/CELL).floor())]=true
   # Do not strip a useful foreground plant to fill a distant fold.
   var local:=Vector2(p.x,p.z)-PAD
   if local.length_squared()<36.*36. or Verge.District.PARCEL.grow(8.).has_point(local):continue
   if j<sparse and frame.basis.y.length()<1.06 and frame.basis.y.normalized().y>.94:
    available.append(j)
  # Retain at least half of the earlier Sparse view on populated sectors.
  var keep:=maxi(0,available.size()-maxi(5,floori(sparse*.5)))
  slots[key]=available.slice(keep)
  total+=family.size()
 var room:=mini(LIMIT,floori(total*.14))
 if room<3:return true
 var dice:=RandomNumberGenerator.new()
 dice.seed=site.climate.tile_seed+2579
 var beds:=_cuts(site)
 var folds:Array[Pocket]=[]
 if not _folds(site,dice,stop,folds):return false
 var roots:=_roots(site)
 for i in 24:
  if i<folds.size():beds.append(folds[i])
  if i%2==0 and (i>>1)<roots.size():beds.append(roots[i>>1])
 var marks:=Verge.stakes(site.climate.tile_seed)
 var changes:=[]
 var centres:=PackedVector2Array()
 for bed:Pocket in beds:
  if room<3:break
  if stop and stop.try_wait():return false
  if used.has(Vector2i((bed.at/CELL).floor())):continue
  var close:=false
  for p in centres:
   if bed.at.distance_squared_to(p)<10.*10.:close=true;break
  if close:continue
  var group:=_group(site,bed,dice,marks)
  if group.size()<3:continue
  var before:=changes.size()
  for frame:Transform3D in group:
   if changes.size()-before>=room:break
   var root:=frame.origin+frame.basis.y*.04
   var key:=Vector2i(int(root.x>0.),int(root.z>0.))
   if not slots.has(key) or slots[key].is_empty():break
   changes.append([key,slots[key].pop_back(),frame])
  var count:=changes.size()-before
  if count<3:
   while changes.size()>before:
    var drop:Array=changes.pop_back()
    slots[drop[0]].append(drop[1])
   continue
  room-=count
  centres.append(bed.at)
 if stop and stop.try_wait():return false
 for change:Array in changes:site.scrub[change[0]][change[1]]=change[2]
 return true
