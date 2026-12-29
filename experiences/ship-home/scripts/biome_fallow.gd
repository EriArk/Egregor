# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pioneers take root on the future building parcel until the actual
## district is erected. No trunks, traversable ledges or navigation edits.
## A personal colony can change stage while its island is still borrowed.
const Bank=preload("biome_bank.gd")
const Verge=Bank.Verge
const Parcel=Verge.District
const PAD=Verge.PAD
const SEATS:=7
const SAMPLES:=44
const SPACING:=3.57
const GROW:=&"pioneer_growth"
const CAPS:=[28,56,21]
# Berth zero is dry ground, nearly a metre above the sea. The cut-bank
# survey normally ignores anything below the one-metre contour.
const BED:=Verge.Coast.SEA_Y+.65
const BUSH:=0
const GRASS:=1
const TALUS:=2

static func clear(p:Vector2,r:float)->bool:
 var q:=p-PAD
 if not Parcel.PARCEL.grow(-r).has_point(q) or Parcel.LANDING.grow(r+.68).has_point(q):return false
 if Verge.Watch.reserved(q,r) or Verge.Hollow.reserved(q,r):return false
 if Verge.RAIL.grow(r).has_point(q) or Verge.EAST.grow(r).has_point(q):return false
 return not Verge.Coast.GRADE.grow(r+.18).has_point(q)

# Survey across the first break of slope, then follow its contour north
# and south. A concave run has a finer toe, a dry spur retains plates.
static func _bays(site,rng:RandomNumberGenerator) -> Array[Bank.Pocket]:
 var shelf:Bank.Shelf=site.shelf
 var bays:Array[Bank.Pocket]=[]
 var first:=Parcel.PARCEL.position+PAD
 var area:=Parcel.PARCEL.size
 var start:=rng.randf()
 for i in SAMPLES:
  var p:=first+area*Vector2(.13+.74*fmod(.381966*i+start,1.),.083+.834*(i+rng.randf())/SAMPLES)
  if not clear(p,1.31) or site._crowded(p,false):continue
  var hit:=shelf.planting_plane(p,true)
  if not hit.is_finite() or hit.w<BED or hit.y<.49:continue
  var fall:=Vector2(hit.x,hit.z).normalized() if hit.y<.999 else Vector2.LEFT
  var high:float=site._height(p-fall*2.8)
  var low:float=site._height(p+fall*2.8)
  if not is_finite(high) or not is_finite(low):continue
  var bend:float=high+low-2.*hit.w
  var wet:float=site.style.wet
  var water:=shelf.cover_at(p,hit.w,hit.y)
  var bank:=Bank.Pocket.new()
  bank.at=p
  bank.fall=fall
  bank.channel=bend>.23
  bank.age=clampf(.16+.52*wet+.31*water+.18*smoothstep(.1,1.,bend),.21,1.)
  var stepping:=smoothstep(.0,.16,1.-hit.y)*(1.-smoothstep(.21,.47,1.-hit.y))
  bank.score=.34*stepping+.27*smoothstep(-.29,.84,bend)+.21*bank.age+.18*rng.randf()
  bays.append(bank)
 bays.sort_custom(func(a:Bank.Pocket,b:Bank.Pocket)->bool:return a.score>b.score)
 return bays

static func _piece(site,p:Vector2,r:float,kind:int,facing:float,age:float) -> Transform3D:
 if not clear(p,r) or site._crowded(p,false):return Transform3D()
 var shelf:Bank.Shelf=site.shelf
 var hit:=shelf.planting_plane(p,true)
 if not hit.is_finite() or hit.w<BED or hit.y<.46 or absf(site._height(p)-hit.w)>.0015:return Transform3D()
 var foot:=Vector3(p.x,hit.w,p.y)
 var normal:=Vector3(hit.x,hit.y,hit.z)
 var steep:=smoothstep(.054,.29,1.-hit.y)
 var w:=r*.75
 var h:float=w*(.43+.67*steep+.31*age)
 var turn:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,facing)
 if kind==GRASS:
  h=w*(.77+.35*age)
 elif kind==TALUS:
  w=r*1.38
  h=minf(.34+.40*steep,w*(.58+.27*steep))
 var basis:=turn.scaled_local(Vector3(w,h,w))
 var frame:=Transform3D(basis,foot-basis.y*(.04 if kind==BUSH else .0))
 if kind==BUSH:
  if not Bank._seated(shelf,frame):return Transform3D()
 elif not preload("biome_colluvium.gd")._seated(shelf,frame,kind==TALUS,BED):return Transform3D()
 return frame

# Keep complete cores in the sparse prefix. Trailing chips and young
# shoots are the first things to thin at Lower ground-cover settings.
static func measure(site)->Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=site.climate.tile_seed+1307
 var dry:bool=site.climate.id in ["steppe","ember","prism"]
 var settled:=PackedVector2Array()
 var cores:=[[],[],[]]
 var tips:=[[],[],[]]
 for bay:Bank.Pocket in _bays(site,rng):
  if settled.size()>=SEATS:break
  var distinct:=true
  for old in settled:
   if old.distance_squared_to(bay.at)<SPACING*SPACING:distinct=false;break
  if not distinct:continue
  var foot:=bay.at
  var along:=bay.fall.orthogonal()
  var size:=.96+bay.age*.65
  var middle:=_piece(site,foot,size,BUSH,rng.randf()*TAU,bay.age)
  if middle==Transform3D.IDENTITY:continue
  cores[BUSH].append(middle)
  settled.append(foot)
  var ran:=rng.randf_range(-.26,.26)
  for j in 3:
   var side:=(-.63 if j==0 else (.58 if j==1 else .21))*size
   var offset:=foot+along*side+bay.fall*size*(ran*side+(.52 if j==2 else .08))
   var reach:=size*rng.randf_range(.48,.76)
   var cut:=dry and j==2
   var kind:=TALUS if cut else BUSH
   var frame:=_piece(site,offset,reach*.62 if cut else reach,kind,rng.randf()*TAU,bay.age*.59)
   if frame!=Transform3D.IDENTITY:tips[kind].append(frame)
  for j in 11:
   var chip:=j<3
   var side:=(float(j%3)-1.)*.77 if chip else (float(j-3)-3.5)*.42
   var stride:=.4+.61*rng.randf() if chip else .84+.54*rng.randf()-.23*absf(side)
   var q:=foot+size*(side*along+bay.fall*(stride+ran*side))
   var r:=rng.randf_range(.31,.63) if chip else rng.randf_range(.31,.77)
   var yaw:=-along.angle()+rng.randf_range(-.37,.37) if chip else rng.randf()*TAU
   var kind:=TALUS if chip else GRASS
   var sprig:=_piece(site,q,r,kind,yaw,bay.age)
   if sprig==Transform3D.IDENTITY:continue
   if j==1 or j in [4,6,9]:cores[kind].append(sprig)
   else:tips[kind].append(sprig)
 for k in 3:
  cores[k].append_array(tips[k])
  if cores[k].size()>CAPS[k]:cores[k].resize(CAPS[k])
 return cores

static func hold(ground:MeshInstance3D,view:MultiMeshInstance3D)->void:
 if not ground.has_meta(GROW):ground.set_meta(GROW,[])
 var list:Array=ground.get_meta(GROW)
 list.append(view)
 view.hide()

static func apply(ground:MeshInstance3D,open:bool)->void:
 if not is_instance_valid(ground):return
 for node:MultiMeshInstance3D in ground.get_meta(GROW,[]):
  if is_instance_valid(node):node.visible=open
