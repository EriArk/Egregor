# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/region_foliage.gd"
## The orchard lives in the same frame as its island. The leading apple and
## the beds at the foot of the walkway retain the Pier03 camera composition.
## Plan the other trees before hulls, shade and wildlife are registered.
const Pier=preload("../plan.gd")
const Lanes=preload("../lanes.gd")
const Lod=preload("res://scripts/scenery_lod.gd")
const Eddy=preload("res://scripts/field_noise.gd")
const LIBRARY:="res://assets/pier03/garden/trees.res"
const Graft=preload("graft.gd")
const NEAR_TREES:={&"tree0_0":0,&"tree1_0":1,&"tree2_0":2}
const MAIN_FOOT:=Vector3(-7.52,0.,-8.66)
const MOTHER_HEIGHT:=8.47
const WORKSHOP:=Pier.WORKSHOP
const CAMP:=Rect2(-49.,48.,12.,15.)
const TENT:=Rect2(-44.6,51.1,4.2,3.8)
const TRIPODS:=[Vector2(-44.3,60.4),Vector2(-40.12,53.51),Vector2(-47.2,51.5)]
const WALK:=Rect2(-32.1,56.,4.2,29.)
const CELL:=26.
const UP=Vector3.UP
# The first entries are on the approaches to the landing. Keep their IDs
# stable as more rows are planted uphill. Y gives height for the trees and
# scale for berry bushes. XZ are the exact interactive and visual roots.
const ROWS:={
 "apple":[Vector3(-45.6,5.51,44.3),Vector3(-17.5,4.6,71.5),Vector3(-38.6,4.5,10.),
  Vector3(-8.,5.,37.7),Vector3(-58.7,4.4,-10.7),Vector3(18.5,5.6,66.2)],
 "pear":[Vector3(-28.5,5.4,31.1),Vector3(-54.1,6.4,55.6),Vector3(-12.8,5.7,70.8),
  Vector3(-51.4,4.6,29.3),Vector3(-14.1,4.3,19.),Vector3(21.8,4.9,26.9),Vector3(45.7,6.1,-47.1)],
 "plum":[Vector3(-19.,4.2,57.9),Vector3(-44.,4.8,38.7),Vector3(-41.2,4.65,66.5),
  Vector3(-51.8,5.9,2.),Vector3(-6.2,5.2,48.8),Vector3(-15.6,4.1,11.8),Vector3(12.,4.8,55.3),Vector3(40.3,5.,-50.2)],
 "currant":[Vector3(-40.2,1.12,43.5),Vector3(-32.98,.91,35.16),Vector3(-24.6,1.,59.2),
  Vector3(-46.7,1.13,35.74),Vector3(-39.6,.87,12.2),Vector3(-58.6,1.,-8.5),Vector3(3.6,1.17,44.2),
  Vector3(-14.7,1.,23.1),Vector3(17.,.91,57.),Vector3(27.8,1.11,57.)],
 "blueberry":[Vector3(-31.2,1.17,36.3),Vector3(-43.6,.98,41.2),Vector3(-25.1,1.09,35.1),
  Vector3(-49.,1.,12.),Vector3(-41.,1.23,13.),Vector3(-52.,.92,53.5),Vector3(-56.1,1.,56.3),
  Vector3(-56.,1.15,-2.),Vector3(6.,.88,36.),Vector3(6.,1.,65.),Vector3(-3.55,1.12,62.85),
  Vector3(-18.,1.,22.1),Vector3(58.4,1.04,45.3)]
}
const FRUIT_TREES:=["apple","pear","plum"]
const BERRIES:=["currant","blueberry"]
const BLOOMS:=[&"flowers",&"campion",&"lupin"]
# Mainland meadows. XZ give the centre, Y the outer radius of the drift.
const MEADOWS:=[
 [Vector3(-36.9,4.4,64.1),Vector3(-48.1,5.8,18.3),Vector3(-10.1,6.,34.),
  Vector3(-54.4,5.4,-11.7),Vector3(-2.,7.2,63.),Vector3(29.1,9.,61.2),
  Vector3(-64.7,6.9,49.6),Vector3(57.,9.,14.),Vector3(-10.,8.4,-50.8)],
 [Vector3(-42.4,5.5,43.7),Vector3(-19.,4.6,57.9),Vector3(-34.8,6.9,22.1),
  Vector3(-37.4,6.6,-9.6),Vector3(-1.7,7.6,41.),Vector3(46.,8.7,-47.3),
  Vector3(16.1,8.3,59.4),Vector3(-74.1,7.1,24.),Vector3(-15.,7.1,10.)],
 [Vector3(-23.7,5.1,32.7),Vector3(-54.,6.1,46.3),Vector3(-41.1,5.,8.9),
  Vector3(-44.1,5.1,-19.3),Vector3(9.,8.9,52.),Vector3(-22.2,8.,4.),
  Vector3(22.4,7.7,31.),Vector3(62.,7.7,44.),Vector3(1.,7.7,-48.)]
]
const COVER:={
 &"grass":42.,&"flowers":23.,&"shrub":67.,&"rush":52.,&"lawn":21.,&"scrub":405.,
 &"tuft":28.,&"campion":23.,&"lupin":24.
}
var beds:Dictionary={}
var bushes:Dictionary={}
var library:Resource
var wood:ShaderMaterial
var leaves:ShaderMaterial
var mask_scale:=0.

static func is_mother(tree:Transform3D,center:Vector3)->bool:
 return (tree.origin-center).distance_squared_to(Pier.LOCAL*MAIN_FOOT)<.01

static func tree_kind(p:Vector2)->String:
 var foot:=Pier.LOCAL*MAIN_FOOT
 if p.distance_squared_to(Vector2(foot.x,foot.z))<.01:return "apple"
 for kind:String in FRUIT_TREES:
  for spot:Vector3 in ROWS[kind]:
   if p.distance_squared_to(Vector2(spot.x,spot.z))<.01:return kind
 var cell:=(p/CELL).floor()
 return FRUIT_TREES[posmod(int(cell.x+cell.y*2),3)]

static func fruit_sites(coast,layout:Dictionary,cut:Rect2)->Array[Dictionary]:
 var sites:Array[Dictionary]=[]
 for kind:String in ROWS:
  var line:Array=ROWS[kind]
  for i in line.size():
   var q:Vector3=line[i]
   var p:=Vector2(q.x,q.z)
   if kind in BERRIES:
    if Lanes.reserved(p,.18):continue
    if Plan.occupied(layout,p,.88) or (cut.has_area() and cut.grow(7.).has_point(p)):continue
   elif not _free_site(p,layout,cut,.15):continue
   var ground:float=coast.shore_height(p,94.,0.,"ridge")
   if not is_finite(ground) or ground<-.58:continue
   sites.append({"id":kind+"-"+str(i),"kind":kind,"at":Vector3(p.x,ground,p.y),"size":q.y})
 return sites

static func _free_site(flat:Vector2,layout:Dictionary,cut:Rect2,margin:=1.)->bool:
 var p:=flat-Plan.PAD
 if p.length_squared()<14.*14. or (absf(p.x)<11. and p.y>-.5):return false
 if CAMP.grow(1.5).has_point(flat) or WORKSHOP.grow(2.).has_point(flat):return false
 if Lanes.reserved(flat,margin):return false
 for spur:Vector3 in Pier.SPURS:
  var radius:=1.19*spur.z+2.
  if flat.distance_squared_to(Vector2(spur.x,spur.y))<radius*radius:return false
 if cut.has_area() and cut.grow(12.).has_point(flat):return false
 if p.distance_squared_to(Vector2(-12.,-23.))<104. or p.distance_squared_to(Vector2(-17.,-56.))<104.:return false
 if p.y<0. and p.y>-60.:
  var t:=clampf(-p.y/56.,0.,1.)
  if absf(p.x+17.*t+4.*sin(PI*t))<4.3:return false
 return not Plan.occupied(layout,flat,1.7)

static func _grow(trees:Array,coast,center:Vector3,flat:Vector2,h:float,yaw:float,layout:Dictionary,cut:Rect2,margin:=1.)->void:
 if not _free_site(flat,layout,cut,margin):return
 for kind:String in BERRIES:
  for q:Vector3 in ROWS[kind]:
   if flat.distance_squared_to(Vector2(q.x,q.z))<3.24:return
 var ground:float=coast.shore_height(flat,94.,0.,"ridge")
 if not is_finite(ground) or ground<-.58:return
 var at:=Vector3(flat.x,ground-.072,flat.y)
 for tree:Transform3D in trees:
  var d:=tree.origin-center-at
  var gap:=.383*(h+tree.basis.y.length())
  if d.x*d.x+d.z*d.z<gap*gap:return
 # Sampling just the two uphill directions misses eroded shelves. Require
 # soil under the full spread of the roots at the edge of a ledge.
 for i in 8:
  var sample:=flat+Vector2.from_angle(i*TAU/8.)*.58
  if absf(ground-coast.shore_height(sample,94.,0.,"ridge"))>.60:return
 trees.append(Transform3D(Basis(UP,yaw).scaled(Vector3.ONE*h),center+at))

static func plant(trees:Array,coast,center:Vector3,layout:Dictionary,cut:Rect2)->void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=447712
 var hillside:=trees.duplicate()
 trees.clear()
 trees.append(Transform3D(Pier.LOCAL.basis.scaled(Vector3.ONE*MOTHER_HEIGHT),center+Pier.LOCAL*MAIN_FOOT))
 # Flank each open sightline in groups. The service terrace, the low field
 # camp and the flight corridor sit in the gaps between them.
 for kind:String in FRUIT_TREES:
  for p:Vector3 in ROWS[kind]:
   _grow(trees,coast,center,Vector2(p.x,p.z),p.y,rng.randf()*TAU,layout,cut,.15)
 # Preserve trees from the island recipe when their roots also fit here.
 # Explicit rows and the old apple on the pier take precedence.
 for original:Transform3D in hillside:
  var root:=original.origin-center
  var turn:=atan2(original.basis.z.x,original.basis.z.z)
  _grow(trees,coast,center,Vector2(root.x,root.z),original.basis.y.length(),turn,layout,cut)
 # Broken rows follow the headlands with some high, broad-crowned trees.
 for i in 147:
  var a:=rng.randf()*TAU
  var ring:=sqrt(rng.randf())*.924
  var anchor:Vector2=coast.polar(a,94.*coast.headland(a,.0)*ring)
  var heading:=Vector2.from_angle(a+rng.randf_range(.7,1.88))
  var size:=rng.randf_range(3.72,7.12)
  for j in 4:
   var p:=anchor+heading*(j-1.5)*4.72+heading.orthogonal()*rng.randf_range(-2.51,2.51)
   _grow(trees,coast,center,p,size*rng.randf_range(.74,1.21),rng.randf()*TAU,layout,cut)

func seed_beds(crown:MeshInstance3D,layout:Dictionary,cut:Rect2,background:bool)->void:
 var survey:=_sow.bind(crown.mesh.get_faces(),layout.duplicate(true),cut)
 if background:task=WorkerThreadPool.add_task(survey,false,"Pier 03 · orchard")
 if task<0:survey.call()

# The three short links painted by the land shader. The boardwalk itself
# and the longer cross-island track have their own clearance checks.
static func _path(p:Vector2)->bool:
 if p.y<1.6 or p.y>16.2 or p.x<-14. or p.x>6.:return false
 if p.x<-6.:
  return Geometry2D.get_closest_point_to_segment(p,Vector2(-8.,3.),Vector2(-12.5,6.)).distance_to(p)<1.08
 if p.x<0.:
  return Geometry2D.get_closest_point_to_segment(p,Vector2(-.6,9.7),Vector2(-4.3,11.)).distance_to(p)<.96
 return Geometry2D.get_closest_point_to_segment(p,Vector2(-.55,10.1),Vector2(4.,14.5)).distance_to(p)<1.23

static func _equipment(p:Vector2)->bool:
 if TENT.grow(.42).has_point(p):return true
 for station:Vector2 in TRIPODS:
  if station.distance_squared_to(p)<1.12*1.12:return true
 return false

static func _cell(p:Vector2)->Vector2i:
 return Vector2i((p/12.).floor())

static func _drifts()->Dictionary:
 var fields:={}
 for i in MEADOWS.size():
  for v:Vector3 in MEADOWS[i]:
   var p:=Vector2(v.x,v.z)
   var start:=_cell(p-Vector2.ONE*v.y)
   var end:=_cell(p+Vector2.ONE*v.y)
   for x in range(start.x,end.x+1):
    for y in range(start.y,end.y+1):
     var key:=Vector2i(x,y)
     if not fields.has(key):fields[key]=[]
     fields[key].append(Vector4(v.x,v.z,v.y*v.y,i))
 return fields

static func _meadow(fields:Dictionary,p:Vector2)->int:
 var key:=_cell(p)
 if not fields.has(key):return -1
 for drift:Vector4 in fields[key]:
  var d2:=p.distance_squared_to(Vector2(drift.x,drift.y))
  if d2<drift.z*(.86+.18*cos(p.x*1.32)+.16*sin(p.y*1.62)):return int(drift.w)
 return -1

func _berry_plots(lots:Dictionary,cut:Rect2)->Dictionary:
 var roots:={}
 for site:Dictionary in fruit_sites(Coast.new(true),lots,cut):
  if not site.kind in BERRIES:continue
  var at:Vector3=site.at
  var p:=Vector2(at.x,at.z)
  var key:=_cell(p)
  var pose:=Transform3D(Basis(UP,at.x+at.z*.77).scaled(Vector3.ONE*site.size),at)
  if not bushes.has(key):bushes[key]={}
  if not bushes[key].has(site.kind):bushes[key][site.kind]=[]
  bushes[key][site.kind].append(pose)
  for x in range(_cell(p-Vector2.ONE).x,_cell(p+Vector2.ONE).x+1):
   for y in range(_cell(p-Vector2.ONE).y,_cell(p+Vector2.ONE).y+1):
    var index:=Vector2i(x,y)
    if not roots.has(index):roots[index]=[]
    roots[index].append(p)
 return roots

static func _under_bush(roots:Dictionary,p:Vector2)->bool:
 var key:=_cell(p)
 if roots.has(key):
  for root:Vector2 in roots[key]:
   if root.distance_squared_to(p)<1.:return true
 return false

func _sow(faces:PackedVector3Array,lots:Dictionary,cut:Rect2)->void:
 # Film bounds enclose planted land as well as the jetty. Reserve the real
 # path and buildings below, retaining the settlement road and parcels.
 var fields:=_drifts()
 var berries:=_berry_plots(lots,cut)
 lots.erase("waterfront")
 var rng:=RandomNumberGenerator.new()
 rng.seed=43412
 var rim:=RandomNumberGenerator.new()
 rim.seed=113409
 var gate:=cut.grow(7.)
 var ramp:=WALK.grow(.22)
 var workshop:=WORKSHOP.grow(.65)
 for i in range(0,faces.size(),3):
  var a:=faces[i]
  var b:=faces[i+1]-a
  var c:=faces[i+2]-a
  var up:=c.cross(b)
  if up.y<.0005 or a.y<-.98:continue
  var n:=up.normalized()
  if n.y<.32:continue
  var anchor:=Vector2(a.x,a.z)
  # Short trailing scrub takes root on shelves too steep for a full tree.
  # Keep low plants above the rock at each ledge without adding obstacles.
  if (n.y<.83 or a.y>12.) and anchor.distance_squared_to(Plan.PAD)>37.*37.:
   var band:=.51+.36*cos(anchor.x*.17+sin(anchor.y*.23))+.26*sin(anchor.y*.42)
   var amount:=mini(7,floori(rim.randf()+.13*up.y*maxf(.03,band)))
   for j in amount:
    var u:=sqrt(rim.randf())
    var v:=rim.randf()*u
    var at:=a+b*(u-v)+c*v
    var p:=Vector2(at.x,at.z)
    if at.y<-.55 or not _free_site(p,lots,cut):continue
    var normal:=n.lerp(UP,.31).normalized()
    var basis:=Basis(Quaternion(UP,normal))*Basis(UP,rim.randf()*TAU)
    var size:=rim.randf_range(.69,1.95)
    _plant(&"scrub",at-n*.13,basis,Vector3(1.48,.97,.96)*size)
  if n.y<.686:continue
  var shore:=Pier.COVE.has_point(anchor)
  var trail:=anchor.distance_squared_to(Plan.PAD)<48.*48.
  var density:=2.26 if shore else (.87 if trail else .33)
  if not shore and _meadow(fields,anchor)>=0:density=1.34
  var count:=mini(32,floori(rng.randf()+.5*up.y*density))
  for j in count:
   var u:=sqrt(rng.randf())
   var v:=rng.randf()*u
   var at:=a+b*(u-v)+c*v
   if at.y<-.91:continue
   var p:=Vector2(at.x,at.z)
   var offset:=p-Plan.PAD
   var dist:=offset.length()
   if dist<9.77 or (cut.has_area() and gate.has_point(p)):continue
   if ramp.has_point(p) or workshop.has_point(p) or _path(offset):continue
   if p.y>73.2 and p.x>-33. and p.x<-19.6:continue
   if offset.y<0. and offset.y>-58.:
    var t:=-offset.y/56.
    if absf(offset.x+17.*t+4.*sin(PI*t))<1.86:continue
   if Plan.occupied(lots,p,.55) or Lanes.reserved(p,.27):continue
   var in_camp:=CAMP.has_point(p) or p.distance_squared_to(Vector2(-34.5,58.8))<1.65
   if in_camp and _equipment(p):continue
   var field:=offset.distance_squared_to(Vector2(-12.,-23.))<54. or offset.distance_squared_to(Vector2(-17.,-56.))<59.
   var bloom:=_meadow(fields,p)
   var lush:=.62+.25*sin(p.x*.71+cos(p.y*.36))+.21*sin(p.y*1.07+p.x*.24)
   if bloom<0 and not trail and lush<.29:continue
   if n.y<.79 and rng.randf()<.34:continue
   var scale_m:=rng.randf_range(.72,1.34)*(.61+.56*lush)
   var yaw:=rng.randf()*TAU
   var basis:=Basis(Quaternion(UP,n))*Basis(UP,yaw)
   var close:=p.distance_squared_to(Vector2(-34.,66.7))<6.*6.
   if at.y<-.68:
    if n.y>.83 and rng.randf()<.32:_plant(&"rush",at, Basis(UP,yaw),Vector3.ONE*scale_m)
    continue
   # Short lawn by the boardwalk, under the hare and near the tracking kit.
   # On steeper banks, shrink the footprint as well as burying the crown.
   if in_camp or field or _under_bush(berries,p):
    _plant(&"tuft",at-n*.009,basis,Vector3(.92,scale_m,.93))
    continue
   var span:=(.81 if shore else 1.22)*lerpf(.59,1.,smoothstep(.68,.94,n.y))
   var height:=scale_m*(.53 if close else .91)*lerpf(.38,1.,smoothstep(9.77,11.83,dist))
   if bloom>=0:height*=.76
   var size:=Vector3(span,height,span*.94)
   _plant(&"grass",at-n*.009,basis,size)
   if close:
    _plant(&"lawn",at,basis,Vector3(.95,.72+lush*.39,.91))
   if bloom>=0:
    if rng.randf()<.76:
     var style: StringName=BLOOMS[bloom if rng.randf()<.83 else (bloom+1)%3]
     _plant(style,at,basis,Vector3.ONE*scale_m)
    continue
   if (not trail and lush>.67 and rim.randf()<.048 and dist>43. and _free_site(p,lots,cut)):
    _plant(&"scrub",at-n*.13,basis,Vector3(1.51,1.19,1.22)*scale_m)
   if close:continue
   var choice:=rng.randf()
   if choice<.10 and dist>10.93:
    _plant(&"shrub",at-n*.038,basis,Vector3(1.34,.99,1.1)*scale_m)
   elif choice<(.27 if trail else .22):
    _plant(&"flowers",at,basis,Vector3.ONE*scale_m)
 # Settings retain a prefix. Distribute every density throughout each cell.
 for cell:Dictionary in beds.values():
  for rows:Array in cell.values():
   for i in range(rows.size()-1,0,-1):
    var other:=rng.randi_range(0,i)
    var swap:Transform3D=rows[i]
    rows[i]=rows[other];rows[other]=swap

func _plant(name:StringName,at:Vector3,basis:Basis,size:Vector3)->void:
 # Scrub is seen from above across several ridges at once.
 var span:=65. if name==&"scrub" else CELL
 if name in BLOOMS:span=19.
 var key:=Vector2i((Vector2(at.x,at.z)/span).floor())
 if not beds.has(key):beds[key]={}
 var bed:Dictionary=beds[key]
 if not bed.has(name):bed[name]=[]
 bed[name].append(Transform3D(basis.scaled_local(size),at))

func _batch(parent:Node3D,id:StringName,rows:Array,ink:ShaderMaterial,first:float,last:float,bounds:=AABB(),cover:=false,shadow:=false)->MultiMeshInstance3D:
 var model:Mesh=library.get_meta(id)
 # Only graft the familiar rows inside 27 m. The hero tree, harvest
 # points and original library are also used in the approach survey.
 if NEAR_TREES.has(id):model=Graft.near(model,NEAR_TREES[id])
 var data:=Lod.painted(model,rows.size())
 for i in rows.size():
  var pose:Transform3D=rows[i]
  data.set_instance_transform(i,pose)
  var p:=pose.origin
  data.set_instance_custom_data(i,Color(.5+p.x*mask_scale,.5+p.z*mask_scale,fposmod(p.x*.745+p.z*.582,1.),float(cover)))
 var view:=MultiMeshInstance3D.new()
 view.name=id
 view.multimesh=data
 view.material_override=ink
 view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if cover:view.add_to_group("ground_cover")
 Lod.band(view,bounds if bounds.has_volume() else data.get_aabb().grow(.16),first,last)
 parent.add_child(view)
 return view

# Reuse the reduced branch geometry in the depth pass when the full
# canopy is visible. The leaf masks still make the dappled shadows.
func _shade(model:MultiMeshInstance3D)->void:
 var shadow:=MultiMeshInstance3D.new()
 shadow.multimesh=model.multimesh
 shadow.material_override=model.material_override
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
 Lod.band(shadow,model.custom_aabb,0.,model.visibility_range_begin)
 model.get_parent().add_child(shadow)

func _grove(parent:Node3D,trees:Array,center:Vector3)->void:
 var plots:={}
 for tree:Transform3D in trees:
  if is_mother(tree,center):continue
  var pose:=tree
  pose.origin-=center
  var p:=pose.origin
  var width:=.99+.14*cos(p.x*.74+p.z*.33)
  pose.basis=pose.basis.scaled_local(Vector3(width,1.,2.-width))
  var point:=Vector2(p.x,p.z)
  var cell:=Vector2i((point/CELL).floor())
  var key:=Vector3i(cell.x,cell.y,FRUIT_TREES.find(tree_kind(point)))
  if not plots.has(key):plots[key]=[]
  plots[key].append(pose)
 for key:Vector3i in plots:
  var rows:Array=plots[key]
  var region:=AABB(rows[0].origin,Vector3.ZERO)
  for pose:Transform3D in rows:
   region=region.merge(pose*AABB(Vector3(-.76,-.2,-.77),Vector3(1.53,1.73,1.55)))
  # Share bounds across all levels and the woody / leafy portions so a
  # change in distance cannot leave a floating crown or an invisible trunk.
  var suffix:=str(key.z)+"_"
  for level in 3:
   var first:float=[0.,27.,99.][level]
   var last:float=[27.,99.,1490.][level]
   var id:=suffix+str(level)
   var trunk:=_batch(parent,"tree"+id,rows,leaves if level==2 else wood,first,last,region)
   if level==1:_shade(trunk)
   if level<2:_batch(parent,"shoot"+id,rows,leaves,first,last,region,false,level==0)

# Short looping flights from the leading bough. Keep the whole volume in
# the pier frame, even when the player's camera or world origin changes.
func _petals(parent:Node3D,climate)->void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=8716
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=true
 batch.mesh=QuadMesh.new()
 batch.instance_count=95
 for i in batch.instance_count:
  var dust:=i%3!=0
  var at:=Vector3(rng.randf_range(-8.1,-2.12),rng.randf_range(3.29,4.6),rng.randf_range(-11.15,-6.87))
  if dust:at=Vector3(rng.randf_range(-11.1,2.12),rng.randf_range(.18,3.5),rng.randf_range(-14.39,-2.87))
  batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
  batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),float(dust)))
 var ink:=ShaderMaterial.new()
 ink.shader=preload("petals.gdshader")
 var view:=MultiMeshInstance3D.new()
 view.name="AppleBlossom"
 view.multimesh=batch
 view.material_override=ink
 view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 view.transform=Pier.LOCAL
 view.add_to_group("sky_particles")
 Lod.band(view,AABB(Vector3(-12.5,-.6,-16.),Vector3(19.,6.,15.)),0.,31.)
 climate.canopies.append(ink)
 parent.add_child(view)

func mount(shore:Node3D,trees:Array,climate)->void:
 library=load(LIBRARY)
 var parent:=Node3D.new()
 parent.name="AppleGrove"
 shore.add_child(parent)
 wood=ShaderMaterial.new()
 wood.shader=preload("botany.gdshader")
 wood.set_shader_parameter("bark",library.get_meta(&"diff"))
 wood.set_shader_parameter("ridges",library.get_meta(&"nor_gl"))
 wood.set_shader_parameter("ripple",Eddy.texture())
 leaves=ShaderMaterial.new()
 leaves.shader=preload("shoot.gdshader")
 leaves.set_shader_parameter("sprays",library.get_meta(&"atlas"))
 if climate.ground and climate.ground.get_shader_parameter("occlusion"):
  mask_scale=climate.ground.get_shader_parameter("shade_scale")
  leaves.set_shader_parameter("shade_map",climate.ground.get_shader_parameter("occlusion"))
 climate.foliage=wood
 climate.sward=leaves
 climate.canopies.append(leaves)
 var anchor:=Pier.LOCAL.translated_local(MAIN_FOOT)
 var frame:AABB=anchor*library.get_meta(&"mother").get_aabb()
 _batch(parent,&"mother",[anchor],wood,0.,33.,frame)
 _shade(_batch(parent,&"mother_far",[anchor],wood,33.,380.,frame))
 _batch(parent,&"mother_shoots",[anchor],leaves,0.,233.,frame,false,true)
 _petals(parent,climate)
 _batch(parent,&"quayside",[Pier.LOCAL],wood,0.,34.)
 _grove(parent,trees,shore.position)
 # The player can gather fruit even at minimum grass density. Use the
 # real size and position of each bush for both levels of detail.
 for cell:Dictionary in bushes.values():
  for kind:String in cell:
   var frame_bush:=AABB(cell[kind][0].origin,Vector3.ZERO)
   for pose:Transform3D in cell[kind]:
    frame_bush=frame_bush.merge(pose*library.get_meta(kind).get_aabb())
   _batch(parent,kind,cell[kind],wood,0.,14.,frame_bush)
   _batch(parent,kind+"_far",cell[kind],wood,14.,95.,frame_bush)
 bushes.clear()
 for cell:Dictionary in beds.values():
  for id:StringName in cell:
   var ink:=leaves if id in [&"grass",&"shrub",&"scrub"] else wood
   var bed:=_batch(parent,id,cell[id],ink,0.,COVER[id],AABB(),true)
   if id in BLOOMS:_batch(parent,id+"_far",cell[id],wood,COVER[id],71.,bed.custom_aabb,true)
 beds.clear()
