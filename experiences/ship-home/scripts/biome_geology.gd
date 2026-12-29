# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One closed, instanced surface per formation and distance. The near cut
## is also the walking mesh. Preserve the surveyed toes in both cuts.
static var library:Dictionary={}
var pen:=SurfaceTool.new()
var simple:=false
var worn:=false
var count:=0
var toes:=PackedVector3Array()

static func model(kind:String,distant:=false) -> ArrayMesh:
 var name:=kind+("_far" if distant else "")
 if not library.has(name):
  if kind.begins_with("drop_"):
   library[name]=_pendant(model(kind.trim_prefix("drop_"),distant))
  else:library[name]=new()._cut(kind,distant)
 return library[name]

static func width(kind:String) -> float:
 return maxf(model(kind).get_meta(&"span"),model(kind,true).get_meta(&"span"))

# The shoulders above the buried skirt. A long fractured point on an
# exposed face, a short rolled crest where the water does most of the
# cutting, and a split plate between them. All share the tip probes,
# upper clearance and eighteen-face closed shell.
enum { PLATE, SCREE, SHINGLE }
const CROWNS:=[
 [Vector3(-.52,.061,-.045),Vector3(-.25,.109,-.307),Vector3(.18,.084,-.281),
  Vector3(.463,.058,-.063),Vector3(.103,.128,.209)],
 [Vector3(-.563,.038,-.061),Vector3(-.305,.054,-.336),Vector3(.111,.128,-.247),
  Vector3(.512,.092,-.146),Vector3(.284,.078,.184)],
 [Vector3(-.379,.046,.021),Vector3(-.165,.091,-.208),Vector3(.119,.116,-.196),
  Vector3(.331,.067,-.026),Vector3(-.084,.128,.159)]]

static func flake(stone:Color,sand:Color,profile:=PLATE)->ArrayMesh:
 var key:="flake/"+stone.to_html()+sand.to_html()+"/"+str(profile)
 if not library.has(key):library[key]=new()._flake(stone,sand,profile)
 return library[key]

func _vertex(p:Vector3,n:Vector3,t:Vector2,c:Color)->void:
 pen.set_normal(n);pen.set_uv(t);pen.set_color(c)
 pen.add_vertex(p);count+=1

# The six buried corners retain the support skirt. A broken end leaves
# only five at the crown, with a long, oblique highlight along the split.
# This uses the cover material (linear colours, zero sway), not strata.
func _flake(stone:Color,sand:Color,profile:int)->ArrayMesh:
 var chip:=[
  Vector3(-.6396,-.1136,-.0492),Vector3(-.3567,-.152,-.4182),Vector3(.2091,-.1792,-.3567),
  Vector3(.6027,-.1456,-.1722),Vector3(.4182,-.1088,.3198),Vector3(-.1968,-.106,.3567)]
 chip.append_array(CROWNS[profile])
 const FACES:=[
  [0,1,7],[0,7,6],[1,2,8],[1,8,7],[2,3,9],[2,9,8],[3,4,9],[4,10,9],[4,5,10],[5,0,6],[5,6,10],
  [6,7,10],[7,8,10],[8,9,10],[0,2,1],[0,3,2],[0,4,3],[0,5,4]]
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var slate:=stone.lerp(Color("35324b"),.44)
 var dark:=slate.darkened(.51).srgb_to_linear()
 var rim:=slate.lerp(stone,.48).srgb_to_linear()
 var pale:=stone.lerp(sand,[.35,.22,.43][profile]).srgb_to_linear()
 var previous:=Vector3.ZERO
 for face:Array in FACES:
  var a:Vector3=chip[face[0]]
  var b:Vector3=chip[face[1]]
  var c:Vector3=chip[face[2]]
  var n:=(c-a).cross(b-a).normalized()
  if n.y<-.95:n=Vector3.DOWN
  elif n.dot(previous)>.95:n=previous
  for i:int in face:
   var tint:=dark if i<6 else rim.lerp(pale,.84 if i==7 or i==10 else .21)
   _vertex(chip[i],n,Vector2.ZERO,tint)
  previous=n
 pen.index()
 return pen.commit()

# Inverted beds under the spillway. Rotating Y and Z preserves winding.
# The compressed heel crosses y=0 on sloping joints, so transform the
# positions first and recover normals from the actual triangles.
static func _pendant(original:ArrayMesh) -> ArrayMesh:
 var data:=original.surface_get_arrays(0)
 var point:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var normal:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
 var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
 for i in point.size():
  var v:=point[i]
  point[i]=Vector3(v.x,-v.y*(.26 if v.y<0. else 1.),-v.z)
 normal.fill(Vector3.ZERO)
 for i in range(0,indices.size(),3):
  var a:=indices[i]
  var b:=indices[i+1]
  var c:=indices[i+2]
  var n:=(point[c]-point[a]).cross(point[b]-point[a]).normalized()
  normal[a]+=n;normal[b]+=n;normal[c]+=n
 for i in normal.size():normal[i]=normal[i].normalized()
 data[Mesh.ARRAY_VERTEX]=point
 data[Mesh.ARRAY_NORMAL]=normal
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 mesh.set_meta(&"span",original.get_meta(&"span"))
 return mesh

func _facet(a:Vector3,b:Vector3,c:Vector3,tint:Color,u:Vector3)->void:
 var n:=(c-a).cross(b-a).normalized()
 _vertex(a,n,Vector2(u.x,a.y),tint)
 _vertex(b,n,Vector2(u.y,b.y),tint)
 _vertex(c,n,Vector2(u.z,c.y),tint)
 for offset in [3,2,1]:pen.add_index(count-offset)

# Keep long joint faces flat. Split warped corners on the less folded
# diagonal so that neither a shelf nor its underside borrows a wall normal.
func _seam(lo:PackedVector3Array,hi:PackedVector3Array,light:float,glass:=false)->void:
 for j in lo.size():
  var k:=(j+1)%lo.size()
  var a:=lo[j]
  var b:=lo[k]
  var c:=hi[k]
  var d:=hi[j]
  var first:=(c-a).cross(b-a).normalized()
  var second:=(d-a).cross(c-a).normalized()
  var other:=false
  if first.dot(second)<.99:
   var left:=(d-a).cross(b-a).normalized()
   var right:=(d-b).cross(c-b).normalized()
   if left.dot(right)>first.dot(second):
    first=left;second=right;other=true
  var n:=(first+second).normalized()
  var joint:=.5+.5*sin(n.x*4.7+n.z*2.6)
  var recess:=clampf(light+.13*(joint-.5)+.32*n.y,.12,1.)
  var tint:=Color(recess,.09+.68*joint*light,float(glass))
  if first.dot(second)<.94:
   if other:
    _facet(a,b,d,tint,Vector3(0,1,0));_facet(b,c,d,tint,Vector3(1,1,0))
   else:
    _facet(a,b,c,tint,Vector3(0,1,1));_facet(a,c,d,tint,Vector3(0,1,0))
   continue
  _vertex(a,n,Vector2(0.,a.y),tint)
  _vertex(b,n,Vector2(1.,b.y),tint)
  _vertex(c,n,Vector2(1.,c.y),tint)
  _vertex(d,n,Vector2(0.,d.y),tint)
  for offset in ([4,3,1,3,2,1] if other else [4,3,2,4,2,1]):pen.add_index(count-offset)

func _cap(row:PackedVector3Array,mid:Vector3,top:bool,glass:=false)->void:
 var tint:=Color(.94 if top else .32,.16,float(glass))
 if glass and top:
  for j in row.size():
   _facet(row[j],row[(j+1)%row.size()],mid,tint,Vector3(0,1,.5))
  return
 # Planar bedding faces share the whole rim, including the hidden heel.
 var n:=(mid-row[0]).cross(row[1]-row[0]).normalized()
 if not top:n=-n
 var start:=count
 _vertex(mid,n,Vector2(.5,mid.y),tint)
 for v in row:_vertex(v,n,Vector2(0.,v.y),tint)
 for j in row.size():
  var a:=start+1+j
  var b:=start+1+(j+1)%row.size()
  pen.add_index(a if top else b);pen.add_index(b if top else a);pen.add_index(start)

# Decimal footprint landmarks are shared with the original survey.
# Keep their precision: the combined XZ hull also guards vertical landings.
# Plan corners are (x, susceptibility to erosion, z). Beds specify
# (elevation, breadth, erosion, lateral slip). A notch can die out
# against a hard joint while a neighbouring face remains continuous.
# Near and far share the same planes and a subset of the same corners.
func _bed(plan:Array,heart:Vector2,dip:Vector2,beds:Array,corners:Array,levels:Array,scar:Dictionary={},crest:=Vector4.ZERO)->void:
 var last:=PackedVector3Array()
 var bend:=is_same(scar,SCARPS.bench)
 for i in beds.size():
  if simple and not levels.has(i):continue
  var bed:Vector4=beds[i]
  var row:=PackedVector3Array()
  var origin:=heart+Vector2(bed.w,0.)
  var top:=i==beds.size()-1
  var limit:=0.
  for j in plan.size():
   if simple and not corners.has(j):continue
   var p:Vector3=plan[j]
   var loss:=1.-bed.y+bed.z*p.y
   if bend and i>=3:
    # A hard end remains on the southern joint and the broken slab
    # recedes on the northern face. Neither can exceed the old toe.
    var tongue:=clampf(.56+.89*p.x-1.48*p.z,.0,1.)
    loss+=BENCH_RETREAT[i-3]*(tongue-.45)
   var point:=Vector2(p.x,p.z).lerp(heart,loss)
   var rise:=dip.dot(point-heart)
   # The cliff bench fractures along a second axis. Along the same
   # rim a thin seam can close almost to a crack, then open into a
   # thick lip. Its surveyed foot, perimeter and summit stay fixed.
   if bend and i>=3 and not top:
    var slip:=clampf(((p.x-heart.x)+.91*(p.z-heart.y))*2.5,-1.,1.)
    var exposure:=1.-1.61*p.y
    var warp:Vector2=BENCH_SHEAR[i-3]
    rise+=warp.x*slip+warp.y*exposure
   elif bend and i==1:
    # The returning heel dives into the bank at a different angle
    # on each side of the fracture. Keep both ends outside the root.
    rise+=.186*p.z+.087*p.x-.043*p.y
   if top:limit=maxf(limit,rise)
   elif i==0:limit=minf(limit,rise)
   row.append(Vector3(point.x+bed.w,bed.x+rise,point.y))
  if top or i==0:
   for j in row.size():row[j].y-=limit
  if i==0 and (bend or is_same(scar,SCARPS.slump)):
   # A slope can cut the heel halfway across the second block. Keep
   # both closed bases available to the survey without a mesh readback.
   toes.append_array(row)
   toes.append(Vector3(origin.x,bed.x-limit,origin.y))
  # A granite dome parts along a sloping joint. Carry the same two
  # shoulders into the distant mesh. Preserve the apex, width and foot.
  var ridge:=top and crest!=Vector4.ZERO
  if ridge:
   for j in row.size():
    var d:=Vector2(row[j].x,row[j].z)-origin
    row[j].y=bed.x-.027-absf(d.x*crest.x+d.y*crest.y)+.12*d.x
  if i>0:_seam(last,row,.77-.44*bed.z)
  if ridge:
   var tip:=Vector3(origin.x+crest.z,bed.x,origin.y+crest.w)
   for j in row.size():
    _facet(row[j],row[(j+1)%row.size()],tip,Color(.94,.16,0.),Vector3(0.,1.,.5))
  elif top or i==0:_cap(row,Vector3(origin.x,bed.x-limit,origin.y),top)
  if worn and not scar.is_empty() and bed.y==1.:
   _scarp(row,plan,heart,corners,scar)
   return
  last=row

# Keep the surveyed skirt, then follow individual fracture lines to a
# broken ridge. Each rim runs in toe order. From head and head-1 the two
# banks run in opposite directions and meet across the cut.
# Courses give height along the wall, progress towards the rim and local
# undercut. A sloping joint fades out at the hard end of the same bed.
const SCARPS:={
 # A deep cooling joint splits the windward column lengthwise.
 "keystone":{"head":1,"dip":Vector2(.57,-.31),"keep":[1],
  "courses":[Vector3(.27,.13,.04),Vector3(.48,.25,.07),Vector3(.55,.31,.2),Vector3(.59,.32,.01)],
  "rim":[Vector3(-.116,.881,.075),Vector3(-.055,.996775627,-.036),
   Vector3(.015,.756,-.055),Vector3(.105,.859,-.024),Vector3(.091,.797,.108),Vector3(-.011,.706,.073)]},
 # A long sandstone slab tipped towards the sea. Cross-fault at 0--7.
 "table":{"head":4,"dip":Vector2(-.39,-.25),"keep":[1,4],"lean":[6],
  "courses":[Vector3(.14,.06,.04),Vector3(.31,.29,.24),Vector3(.35,.22,.015),
   Vector3(.54,.41,.065),Vector3(.75,.52,.01),Vector3(.87,.86,.035)],
  "rim":[Vector3(-.201,.741,.086),Vector3(-.276,.923,-.029),Vector3(-.174,1.047717,-.158),
   Vector3(-.115,.876,-.295),Vector3(.057,.85,-.301),Vector3(.117,1.012,-.224),
   Vector3(.142,1.022,-.03),Vector3(.075,.637,.024),Vector3(.136,.754,.074),
   Vector3(-.024,.66,.239),Vector3(-.094,.61,.263),Vector3(-.186,.673,.236),Vector3(-.232,.872,.162)]},
 "buttress":{"head":2,"dip":Vector2(-.22,.43),"keep":[2],
  "courses":[Vector3(.18,.14,.01),Vector3(.35,.32,.21),Vector3(.46,.34,.02),Vector3(.84,.69,.04)],
  "rim":[Vector3(.189,.506,-.062),Vector3(.237,.593,-.186),Vector3(.323,.577,-.149),
   Vector3(.369,.461,-.065),Vector3(.451,.272,.071),Vector3(.421,.208,.197),
   Vector3(.28,.273,.16),Vector3(.217,.413,.055)]},
 # Granite saddle. The lower western block rolls off over the apron.
 "tor":{"head":3,"dip":Vector2(.23,.37),"keep":[1,5],
  "courses":[Vector3(.17,.085,.035),Vector3(.32,.22,.08),Vector3(.417,.36,.24),
   Vector3(.457,.345,.01),Vector3(.58,.39,.02),Vector3(.74,.56,.04),Vector3(.89,.82,.04)],
  "rim":[Vector3(-.277,.658,.113),Vector3(-.379,.533,.052),Vector3(-.416,.392,-.059),
   Vector3(-.383,.451,-.163),Vector3(-.336,.577,-.283),Vector3(-.245,.691,-.276),
   Vector3(-.177,.534,-.148),Vector3(-.108,.834,-.196),Vector3(.047,.870043516,-.118),
   Vector3(.162,.726,-.056),Vector3(.159,.687,.072),Vector3(.032,.8,.157),
   Vector3(-.124,.814,.16),Vector3(-.195,.513,.047)]},
 "shoulder":{"head":1,"dip":Vector2(.41,-.23),"keep":[2],
  "courses":[Vector3(.23,.15,.02),Vector3(.36,.34,.2),Vector3(.455,.31,.01),Vector3(.81,.62,.025)],
  "rim":[Vector3(.137,.369,-.013),Vector3(.23,.478,-.226),Vector3(.328,.541,-.231),
   Vector3(.403,.41,-.19),Vector3(.51,.274,-.092),Vector3(.603,.163,.031),
   Vector3(.46,.212,.207),Vector3(.32,.362,.17),Vector3(.231,.491,.089)]},
 "apron":{"head":1,"dip":Vector2(-.33,.15),"keep":[1],"lean":[1,3],
  "courses":[Vector3(.29,.22,.13),Vector3(.44,.27,.03),Vector3(.78,.63,.07)],
  "rim":[Vector3(-.14,.179,.275),Vector3(-.061,.228,.206),Vector3(.102,.343,.167),
   Vector3(.229,.254,.274),Vector3(.301,.143,.378),Vector3(.142,.196,.402),Vector3(.007,.28,.36)]},
 # The long leading fin retains a broad blade above a diagonal tear.
 "fin":{"head":1,"dip":Vector2(-.4,.26),"keep":[3],"lean":[9],
  "courses":[Vector3(.19,.11,.055),Vector3(.31,.26,.23),Vector3(.356,.225,.01),
   Vector3(.63,.48,.03),Vector3(.83,.72,.04)],
  "rim":[Vector3(-.142,.765,-.007),Vector3(-.112,.823,-.123),Vector3(-.037,1.00873673,-.114),
   Vector3(.102,.961,-.091),Vector3(.168,.699,-.064),Vector3(.233,.807,-.057),
   Vector3(.389,.477,.039),Vector3(.274,.753,.074),Vector3(.147,.65,.047),
   Vector3(.074,.938,.069),Vector3(-.056,.987,.037)]},
 "spur":{"head":2,"dip":Vector2(.48,.1),"keep":[],
  "courses":[Vector3(.34,.24,.095),Vector3(.54,.52,.21),Vector3(.6,.49,.05),Vector3(.84,.71,.01)],
  "rim":[Vector3(-.369,.292,.142),Vector3(-.394,.231,.083),Vector3(-.327,.38,-.012),
   Vector3(-.24,.472,.016),Vector3(-.142,.418,.077),Vector3(-.048,.276,.109),
   Vector3(-.035,.229,.18),Vector3(-.189,.365,.216),Vector3(-.253,.412,.194),Vector3(-.32,.373,.168)]},
 # Oblique shale sheets. One end is almost flush with the beach.
 "bench":{"head":1,"dip":Vector2(.18,-.38),"keep":[2],
  "courses":[Vector3(.18,.1,.02),Vector3(.32,.22,.135),Vector3(.5,.23,.035),Vector3(.73,.48,.07)],
  "rim":[Vector3(-.47,.196,.113),Vector3(-.456,.237,-.081),Vector3(-.289,.376,-.257),
   Vector3(-.105,.278,-.289),Vector3(.026,.468764454,-.36),Vector3(.223,.424,-.276),
   Vector3(.321,.309,-.152),Vector3(.182,.371,.023),Vector3(.063,.424,.124),
   Vector3(-.111,.214,.156),Vector3(-.314,.327,.247)]},
 "slump":{"head":2,"dip":Vector2(-.32,-.21),"keep":[1],
  "courses":[Vector3(.25,.21,.13),Vector3(.42,.32,.03),Vector3(.75,.56,.09)],
  "rim":[Vector3(.214,.28,.162),Vector3(.307,.367,-.123),Vector3(.371,.343,-.181),
   Vector3(.487,.261,-.094),Vector3(.631,.202,-.032),Vector3(.704,.141,.049),
   Vector3(.654,.153,.129),Vector3(.491,.219,.258),Vector3(.324,.281,.23)]}}

func _scarp(toe:PackedVector3Array,plan:Array,heart:Vector2,corners:Array,shape:Dictionary)->void:
 var rim:=PackedVector3Array(shape.rim)
 var last:=toe
 for i in shape.courses.size():
  if simple and not shape.keep.has(i):continue
  var cut:Vector3=shape.courses[i]
  var row:=PackedVector3Array()
  for j in toe.size():
   var k:int=corners[j] if simple else j
   var base:=Vector2(toe[j].x,toe[j].z)
   var target:=Vector2(rim[k].x,rim[k].z)
   var tilt:float=shape.dip.dot(base-heart)
   var t:=cut.x+4.*cut.x*(1.-cut.x)*tilt
   var p:=base.lerp(target,cut.y).lerp(heart,cut.z*plan[k].y)
   row.append(Vector3(p.x,lerpf(toe[j].y,rim[k].y,t),p.y))
  _seam(last,row,.8-.62*cut.z)
  last=row
 if last.size()!=rim.size():_join_rim(last,rim,corners,shape.get("lean",[]))
 else:_seam(last,rim,.81)
 _ridge(rim,shape.head)

# Lean the fan towards the next corner where a central diagonal would
# double back under the lip. Both cuts still meet every summit vertex.
func _join_rim(wall:PackedVector3Array,rim:PackedVector3Array,corners:Array,lean:Array,glass:=false)->void:
 var tint:=Color(.81,.29,float(glass))
 for j in corners.size():
  var k:=(j+1)%corners.size()
  var start:int=corners[j]
  var end:int=corners[k]+(rim.size() if k==0 else 0)
  var mid:=end if lean.has(start) else (start+end)/2
  _facet(wall[j],wall[k],rim[mid%rim.size()],tint,Vector3(0,1,.5))
  for i in range(start,end):
   _facet(wall[j if i<mid else k],rim[(i+1)%rim.size()],rim[i%rim.size()],tint,Vector3(.5,1,0))

func _ridge(rim:PackedVector3Array,head:int,glass:=false)->void:
 var tint:=Color(.94,.16,float(glass))
 for i in (rim.size()-1)/2:
  var a:=rim[(head+i)%rim.size()]
  var b:=rim[(head+i+1)%rim.size()]
  var c:=rim[head-i-2]
  var d:=rim[head-i-1]
  _facet(a,b,d,tint,Vector3(0,1,0))
  if b!=c:_facet(b,c,d,tint,Vector3(1,1,0))

# Small lodged fragments use a broken trapezoid and a single spall face.
# All have their own buried heel, never just a painted triangle on a cliff.
func _chip(at:Vector2,size:Vector2,height:float,angle:float)->void:
 var plan:=[]
 for v:Vector2 in [Vector2(-1.,.18),Vector2(-.71,-.66),Vector2(.37,-1.),Vector2(1.,.21),Vector2(.33,.72),Vector2(-.73,.89)]:
  var p:=at+(v*size).rotated(angle)
  plan.append(Vector3(p.x,.5+.5*v.x,p.y))
 _bed(plan,at,Vector2.from_angle(angle)*.22,[
  Vector4(-height*.74,.84,0,0),Vector4(.035,1,0,0),
  Vector4(height*.79,.94,.35,0),Vector4(height,.59,.28,0)],[],[])

# Sandstone. A sheltered buttress carries the left end of a resistant
# cap. Wind has eaten back the opposite wall almost to the central joint.
func _table()->void:
 _bed([Vector3(-.41372994,.06,.14341334),Vector3(-.37337396,.18,-.1294063),
  Vector3(-.25984424,.52,-.31766248),Vector3(-.023254225,.71,-.39615583),
  Vector3(.116,.94,-.264),Vector3(.158,.38,-.271),Vector3(.302,.07,-.148),
  Vector3(.35,.61,.103),Vector3(.266,.89,.206),Vector3(-.07914452,1.,.3426332),
  Vector3(-.09143464,.93,.344398),Vector3(-.118383974,.85,.3474711),Vector3(-.35050476,.05,.27961186)],
  Vector2(-.04,-.015),Vector2(.108,-.056),[
  Vector4(-.584634125,.81,0,0),Vector4(.052,1,0,0),Vector4(.172,.92,.06,0),
  Vector4(.247,.88,.26,-.012),Vector4(.276,.9,.16,-.018),Vector4(.349,.79,.27,-.03),
  Vector4(.51,.71,.38,-.053),Vector4(.645,.68,.28,-.058),Vector4(.69,.7,.13,-.036),
  Vector4(.746,.9,.025,.009),Vector4(.793,.88,0,.014),Vector4(.936,.87,.075,.026),
  Vector4(1.047717,.73,.065,.019)],[0,1,3,6,7,11,12],[0,1,6,9,11,12],SCARPS.table)
 _bed([Vector3(.065,.27,-.086),Vector3(.1836039,.07,-.28187302),Vector3(.42589712,.85,-.11795985),
  Vector3(.51560014,.43,-.020801444),Vector3(.54417,.05,.13414447),
  Vector3(.45118964,.32,.26017472),Vector3(.203,.87,.266),Vector3(.088,.8,.189)],
  Vector2(.314,.022),Vector2(-.19,.061),[
  Vector4(-.284,.82,0,0),Vector4(.072,1,0,0),Vector4(.152,.93,.19,-.006),
  Vector4(.203,.81,.47,-.032),Vector4(.237,.83,.24,-.025),
  Vector4(.337,.74,.33,-.056),Vector4(.443,.62,.36,-.086)],[1,2,4,5,7],[0,1,4,6],SCARPS.buttress)
 if not simple:
  _chip(Vector2(.17,.238),Vector2(.13,.049),.139,-.33)

# The tor parts along two crossing joints. The crown rolls back in steps
# while a detached shoulder and a low apron lean out of its lower course.
func _tor()->void:
 _bed([Vector3(-.51986766,.68,.24795753),Vector3(-.51338434,.82,.09257136),
  Vector3(-.4394524,.6,-.16161956),Vector3(-.43249595,.58,-.18427461),Vector3(-.28669906,.2,-.4111779),
  Vector3(-.092,.39,-.39),Vector3(-.03,.89,-.254),Vector3(.04,.51,-.379),
  Vector3(.1746157,.62,-.41987824),Vector3(.256,1.,-.346),Vector3(.29,.89,-.075),
  Vector3(.244,.8,.172),Vector3(-.072,.31,.348),Vector3(-.278,.14,.318)],
  Vector2(-.117,-.032),Vector2(.079,-.084),[
  Vector4(-.543361962,.81,.05,0),Vector4(.033,1,0,0),Vector4(.194,.97,.04,-.013),
  Vector4(.287,.83,.2,-.032),Vector4(.312,.86,.06,-.034),Vector4(.39,.84,.01,-.043),
  Vector4(.532,.76,.16,-.073),Vector4(.581,.67,.23,-.085),Vector4(.608,.72,.09,-.098),
  Vector4(.683,.63,.044,-.079),Vector4(.742,.55,.12,-.024),Vector4(.870043516,.34,.136,.047)],
  [0,1,4,8,10,12,13],[0,1,3,5,9,11],SCARPS.tor,Vector4(.39,.48,-.064,-.018))
 _bed([Vector3(.043,.47,-.112),Vector3(.215,.1,-.331),Vector3(.38699386,.46,-.3620376),
  Vector3(.52594966,.5,-.263457),Vector3(.63470244,.22,-.13631898),Vector3(.673831,.35,.046300076),
  Vector3(.4836731,.96,.33660197),Vector3(.232,.71,.23),Vector3(.144,.36,.083)],
  Vector2(.385,-.018),Vector2(-.121,.174),[
  Vector4(-.356,.72,.06,-.046),Vector4(.051,1,0,0),Vector4(.184,.89,.04,-.005),
  Vector4(.281,.77,.22,.013),Vector4(.317,.8,.08,.021),Vector4(.444,.74,.1,.007),
  Vector4(.498,.63,.24,-.022),Vector4(.578,.45,.2,-.035)],
  [0,2,4,5,6],[0,1,3,5,7],SCARPS.shoulder)
 _bed([Vector3(-.249,.54,.223),Vector3(-.028,.04,.106),Vector3(.199,.19,.092),
  Vector3(.396,.74,.301),Vector3(.35756165,.94,.46158558),Vector3(.0023569763,.28,.48495817),
  Vector3(-.11219384,.61,.44690883)],Vector2(.08,.298),Vector2(.078,-.207),[
  Vector4(-.229,.78,.04,0),Vector4(.071,1,0,0),Vector4(.146,.84,.07,0),
  Vector4(.209,.9,.18,-.034),Vector4(.332,.68,.14,-.048),Vector4(.403,.48,.16,-.073)],
  [0,1,3,4,5],[0,1,3,5],SCARPS.apron)
 if not simple:
  _chip(Vector2(-.308,.272),Vector2(.102,.057),.204,.28)
  _chip(Vector2(.172,-.343),Vector2(.117,.064),.234,.11)

# Opposed fins, with a through cleft above the shared root. One long
# bedding plane breaks short and the taller tooth projects over the cut.
func _fin()->void:
 _bed([Vector3(-.315,.96,-.09),Vector3(-.25597975,.88,-.19064838),Vector3(-.024587253,.21,-.24035485),
  Vector3(.159,.05,-.159),Vector3(.22977102,.15,-.15599032),Vector3(.402,.27,-.022),
  Vector3(.49248892,.17,.011098986),Vector3(.3544868,.64,.14337204),
  Vector3(.125,.97,.159),Vector3(.053,.71,.202),Vector3(-.174,.91,.123)],
  Vector2(.107,.003),Vector2(.18,.103),[
  Vector4(-.46731925,.74,0,-.034),Vector4(.043,.96,.012,-.026),Vector4(.163,1,0,0),
  Vector4(.343,.87,.13,.026),Vector4(.399,.81,.27,.035),Vector4(.437,.84,.12,.045),
  Vector4(.647,.65,.28,.08),Vector4(.708,.59,.3,.081),Vector4(.749,.52,.14,.098),
  Vector4(.901,.32,.11,.107),Vector4(1.00873673,.123,.061,.052)],
  [0,2,4,6,7,9],[0,1,2,5,8,10],SCARPS.fin)
 _bed([Vector3(-.4244695,.16,.16555515),Vector3(-.4001311,.27,.03961389),
  Vector3(-.3625514,.29,-.0749714),Vector3(-.172,.59,-.145),Vector3(.154,.89,.029),
  Vector3(.126,.94,.17),Vector3(-.03107208,.66,.2568594),Vector3(-.17216691,.22,.2718038),
  Vector3(-.30938372,.42,.24969032),Vector3(-.40167147,.21,.21042544)],Vector2(-.185,.093),Vector2(-.144,-.08),[
  Vector4(-.32,.78,.15,.02),Vector4(.061,1,0,0),Vector4(.293,.82,.22,-.02),
  Vector4(.414,.7,.32,-.049),Vector4(.459,.73,.17,-.052),
  Vector4(.614,.44,.18,-.063),Vector4(.736,.24,.14,-.069)],
  [0,2,3,4,6,7],[0,1,4,6],SCARPS.spur)
 if not simple:
  _chip(Vector2(.116,.148),Vector2(.129,.046),.276,-.22)
  _chip(Vector2(-.265,-.119),Vector2(.085,.042),.178,-.59)

# Shale split across the strike. The thin ledge survives on one side
# of the seam. The opposite half has slumped towards the beach.
const BENCH_RETREAT:=[.088,-.066,-.115,.168,-.106,-.102,.181]
const BENCH_SHEAR:=[Vector2(.018,.024),Vector2(.036,.029),Vector2(.059,.044),
 Vector2(.047,.043),Vector2(.041,.036),Vector2(.021,.021)]

# Both lower courses turn back towards the anchor before meeting
# the bank. The upper lip can hang above the walkable slope without
# exposing the flat, normally buried underside of the stone.
func _bench()->void:
 _bed([Vector3(-.58187616,.39,.07834282),Vector3(-.5415781,.72,-.17537327),
  Vector3(-.36223266,.79,-.40594447),Vector3(-.2712428,.36,-.45421278),Vector3(-.024423875,.32,-.5100218),
  Vector3(.33,.18,-.31),Vector3(.405,.23,-.192),Vector3(.248,.8,.129),
  Vector3(.105,.97,.347),Vector3(-.14978847,.74,.4431468),Vector3(-.48274103,.09,.3328974)],
  Vector2(-.126,-.054),Vector2(-.164,-.084),[
  Vector4(-.428621888,.376,.031,.088),Vector4(-.164,.757,.167,.041),
  Vector4(.036,1,0,0),Vector4(.11,.94,.19,-.002),
  Vector4(.155,.926,.043,-.014),Vector4(.228,.906,.131,-.024),
  Vector4(.267,.736,.203,-.035),Vector4(.299,.77,.116,-.048),Vector4(.351,.736,.119,-.071),
  Vector4(.468764454,.55,.09,-.067)],[0,1,4,6,8,9,10],[0,2,6,7,9],SCARPS.bench)
 _bed([Vector3(.107,.42,.201),Vector3(.216,.23,-.142),Vector3(.33036223,.74,-.3113399),
  Vector3(.4884081,.61,-.2159822),Vector3(.74860877,.23,-.024892986),Vector3(.7832321,.34,.006038297),
  Vector3(.76056826,.65,.18345079),Vector3(.6001334,.88,.33326787),Vector3(.202,.61,.354)],
  Vector2(.463,.045),Vector2(.12,-.175),[
  Vector4(-.361,.369,.078,-.237),Vector4(.058,1,0,0),Vector4(.12,.87,.09,-.006),
  Vector4(.167,.9,.08,-.001),Vector4(.224,.78,.12,.013),Vector4(.323,.54,.19,.016)],
  [0,2,5,6,7,8],[0,1,3,5],SCARPS.slump)
 if not simple:
  _chip(Vector2(.149,.336),Vector2(.174,.066),.149,-.14)
  _chip(Vector2(.214,-.277),Vector2(.132,.072),.121,.41)

# Basalt breaks across the column. A cooling joint nearly closes on
# one face and opens on the opposite one. Stagger both joints and caps.
func _column(plan:Array,centre:Vector2,h:float,dip:Vector2,joint:float,keep:Array,breaks:Array=[])->void:
 var corners:=[]
 for v:Vector2 in plan:
  var bite:=clampf(.52+4.*(v-centre).dot(dip.normalized()),0.,1.)
  corners.append(Vector3(v.x,bite,v.y))
 var drift:=-.077*centre.x-.026*h
 var scar:Dictionary={}
 if worn:
  if breaks.is_empty():scar=SCARPS.keystone
  else:
   # The neighbouring prisms lean together, breaking at different heights.
   var rim:=[]
   for j in plan.size():
    if simple and not keep.has(j):continue
    var p:Vector2=centre*.79+(plan[j]-centre)*.69+Vector2(.038,.023)*breaks[j]
    rim.append(Vector3(p.x,breaks[j],p.y))
   scar={"head":0,"dip":dip.orthogonal()*2.,"rim":rim,"keep":[],
    "courses":[Vector3(joint,.33,.17),Vector3(joint+.06,.29,.03),Vector3(.87,.61,.03)]}
 _bed(corners,centre,dip,[
  Vector4(maxf(-.642021775,-.65*h),.83,.08,0),Vector4(.057,1,0,0),
  Vector4(h*(joint-.04),.953,.026,drift*joint),Vector4(h*joint,.917,.18,drift*joint),
  Vector4(h*(joint+.023),.961,.045,drift*joint),Vector4(h*.884,.934,.064,drift),
  Vector4(h,.787,.108,drift)],keep,[0,1,6],scar)

func _basalt()->void:
 _column([Vector2(-.167,-.051),Vector2(-.098,-.154),Vector2(.036,-.162),
  Vector2(.138,-.019),Vector2(.064,.122),Vector2(-.096,.133)],
  Vector2(-.013,-.008),.996775627,Vector2(.119,-.036),.72,[0,1,3,4])
 _column([Vector2(-.264,-.177),Vector2(-.2381606,-.30371097),Vector2(-.15645401,-.34961864),
  Vector2(-.017119765,-.31794143),Vector2(.023,-.168),Vector2(-.115,-.076)],
  Vector2(-.13,-.215),.592,Vector2(-.135,.117),.52,[0,2,3,5],[.64,.612,.718,.785,.81,.769])
 _column([Vector2(-.38972527,-.039851476),Vector2(-.36098373,-.11635523),Vector2(-.234,-.201),
  Vector2(-.115,-.117),Vector2(-.101,.04),Vector2(-.238,.121)],
  Vector2(-.238,-.037),.418,Vector2(.201,.113),.39,[0,2,3,5],[.436,.487,.629,.685,.612,.56])
 _column([Vector2(-.018,-.191),Vector2(.2755841,-.23910683),Vector2(.2818886,-.23313564),
  Vector2(.3350688,-.12720606),Vector2(.3344813,-.11246833),Vector2(.27550945,0),Vector2(.105,.028)],
  Vector2(.157,-.124),.745,Vector2(-.064,.192),.54,[0,1,3,6],[.518,.323,.317,.337,.361,.399,.46])
 _column([Vector2(-.026,.021),Vector2(.117,-.066),Vector2(.269,-.052),
  Vector2(.17114452,.19827926),Vector2(.15856194,.21432808),Vector2(.059,.251),Vector2(-.042,.136)],
  Vector2(.104,.082),.343,Vector2(.106,-.161),.69,[0,2,4,5],[.68,.633,.549,.534,.51,.563,.576])
 _column([Vector2(-.211,.066),Vector2(-.125,.02),Vector2(.006,.102),
  Vector2(.043,.237),Vector2(-.08960417,.34412062),Vector2(-.15612313,.3233401)],
  Vector2(-.089,.188),.66,Vector2(-.145,-.104),.416,[0,1,3,4,5],[.419,.448,.33,.266,.237,.3])
 if not simple:
  _column([Vector2(-.264,.153),Vector2(-.221,.016),Vector2(-.122,.029),
   Vector2(-.089,.18),Vector2(-.153,.279),Vector2(-.199,.235)],
   Vector2(-.172,.141),.267,Vector2(.147,.219),.47,[],[.177,.243,.237,.162,.146,.151])
  _chip(Vector2(.222,-.048),Vector2(.067,.124),.204,.39)

# Crystal grows outwards from the common root. A broad, oblique shoulder
# ends in a real asymmetric point. UV.y follows the unflipped growth axis.
func _blade(plan:Array,heart:Vector2,tip:Vector3,rake:Vector2,keep:Array,breaks:Array=[])->void:
 # A sheared twin in place of the central point. The outer crystals
 # retain their exact survey shoulders even where the tip has broken off.
 const TWIN:=[Vector3(-.152,.863,.074),Vector3(-.119,.91,-.108),Vector3(-.042,.659,-.097),
  Vector3(.054,1.001544833,-.034),Vector3(.042,.96,.08),Vector3(-.039,.723,.066)]
 var last:=PackedVector3Array()
 var foot:=heart*.54
 var depth:=-.478829086 if tip.y>1. else -tip.y*.55
 for i in 5:
  if simple and i in [2,3]:continue
  if worn and i==4 and breaks.is_empty():
   var twin:=PackedVector3Array(TWIN)
   if simple:_join_rim(last,twin,keep,[],true)
   else:_seam(last,twin,.83,true)
   _ridge(twin,1,true)
   return
  var origin:=foot.lerp(heart,[0.,.16,.54,.58,1.][i])
  var size:float=[.72,.99,.904,.963,1.][i]
  var y:float=[depth,.032,.39*tip.y,.425*tip.y,.722*tip.y][i]
  var row:=PackedVector3Array()
  for j in plan.size():
   if simple and not keep.has(j):continue
   var v:Vector2=plan[j]
   var delta:=v-heart
   var p:=v if i==4 else origin+delta*size
   var rise:=y+(rake.dot(delta) if i==4 else 0.)
   if worn and i>=2:
    var end:float=TWIN[j].y if breaks.is_empty() else breaks[j]
    rise=end*[.43,.48,1.][i-2]
   row.append(Vector3(p.x,rise,p.y))
  if i==0:_cap(row,Vector3(origin.x,y,origin.y),false,true)
  else:_seam(last,row,.51 if i==3 else .83,true)
  last=row
 if worn:_ridge(last,0,true)
 else:_cap(last,tip,true,true)

func _crystal()->void:
 _blade([Vector2(-.19,-.045),Vector2(-.137,-.146),Vector2(.006,-.189),
  Vector2(.123,-.048),Vector2(.036,.094),Vector2(-.109,.146)],
  Vector2(-.043,-.016),Vector3(-.071,1.001544833,-.016),Vector2(.34,.53),[0,2,3,5])
 _blade([Vector2(-.46842998,-.055054665),Vector2(-.46814954,-.06574597),Vector2(-.45332882,-.10517286),
  Vector2(-.43880808,-.13057736),Vector2(-.227,-.111),Vector2(-.191,.036),Vector2(-.2934754,.24851587),Vector2(-.394,.072)],
  Vector2(-.318,-.001),Vector3(-.367,.503,.107),Vector2(-.34,.12),[0,1,4,6],
  [.604,.62,.632,.647,.849,.787,.512,.565])
 _blade([Vector2(-.2697154,-.3803865),Vector2(-.18927632,-.4274841),Vector2(-.0021055713,-.40497676),
  Vector2(.053663712,-.39109316),Vector2(.028,-.272),Vector2(-.121,-.18),Vector2(-.243,-.212)],
  Vector2(-.134,-.306),Vector3(-.173,.724,-.362),Vector2(.54,-.17),[0,1,3,5],
  [.318,.389,.404,.398,.45,.533,.467])
 _blade([Vector2(.094,-.163),Vector2(.161,-.289),Vector2(.35767743,-.2873936),
  Vector2(.4023689,-.18962869),Vector2(.363017,0),Vector2(.224,.027),Vector2(.143,-.016)],
  Vector2(.253,-.141),Vector3(.335,.814,-.143),Vector2(-.37,.43),[0,2,3,4],
  [.553,.496,.307,.29,.415,.51,.492])
 _blade([Vector2(-.17226334,.40836886),Vector2(-.165,.261),Vector2(.001,.13),
  Vector2(.195,.173),Vector2(.21805352,.28279203),Vector2(-.10495354,.42817762),Vector2(-.12546252,.42790157),Vector2(-.15990043,.41718048)],
  Vector2(.007,.278),Vector3(.044,.563,.345),Vector2(.12,-.39),[0,2,4,5],
  [.447,.579,.725,.728,.627,.478,.463,.45])
 if not simple:
  _blade([Vector2(.112,.078),Vector2(.193,-.041),Vector2(.309,.038),
   Vector2(.254,.174),Vector2(.149,.16)],Vector2(.202,.082),Vector3(.243,.353,.13),Vector2(.38,.23),[],
   [.374,.435,.29,.308,.34])
  _blade([Vector2(-.177,.099),Vector2(-.065,.056),Vector2(.023,.161),
   Vector2(-.024,.302),Vector2(-.143,.284)],Vector2(-.079,.174),Vector3(-.114,.37,.213),Vector2(.14,-.32),[],
   [.433,.457,.314,.276,.294])

# Wave-cut window. Trace the roof and the soffit independently from
# the thick windward foot to the broken pier. The depth profile carves
# a second, shallower channel along the exposed side of the opening.
func _bridge()->void:
 const RIBS:=[
  Vector4(.718,-.43,.296,-.43),Vector4(.778,.026,.248,.026),
  Vector4(.719,.146,.293,.139),Vector4(.754,.216,.257,.186),
  Vector4(.681,.375,.221,.281),Vector4(.546,.539,.164,.37),
  Vector4(.522,.598,.134,.416),Vector4(.383,.643,.11,.481),
  Vector4(.273,.704,.047,.49),Vector4(.116,.735,-.031,.537),
  Vector4(.031,.716,-.094,.514),Vector4(-.043,.766808212,-.158,.52),
  Vector4(-.229,.741,-.223,.462),Vector4(-.357,.676,-.246,.423),
  Vector4(-.433,.582,-.263,.345),Vector4(-.548,.559,-.309,.321),
  Vector4(-.643,.389,-.342,.236),Vector4(-.622,.28,-.392,.165),
  Vector4(-.694,.176,-.36,.118),Vector4(-.702,.018,-.317,.018),
  Vector4(-.645,-.43,-.355,-.43)]
 const DEPTH:=[
  Vector2(-.119,.204),Vector2(-.092,.221),Vector2(-.127,.258),Vector2(-.109,.283),
  Vector2(-.18,.257),Vector2(-.186,.185),Vector2(-.198,.146),Vector2(-.174,.092),
  Vector2(-.165,.127),Vector2(-.153,.166),Vector2(-.127,.172),Vector2(-.167,.192),
  Vector2(-.188,.166),Vector2(-.244,.172),Vector2(-.216,.126),Vector2(-.222,.205),
  Vector2(-.207,.165),Vector2(-.169,.098),Vector2(-.231,.148),Vector2(-.24,.132),
  Vector2(-.199,.115)]
 const SECTION:=[Vector2(0,.29),Vector2(0,.72),Vector2(.31,1),
  Vector2(.63,.939),Vector2(.756,.805),Vector2(.89,.882),Vector2(1,.69),
  Vector2(.96,.27),Vector2(.83,0),Vector2(.235,.03)]
 var last:=PackedVector3Array()
 for i in RIBS.size():
  if simple and i not in [0,1,3,5,7,9,11,12,14,15,17,19,20]:continue
  var cut:Vector4=RIBS[i]
  var depth:Vector2=DEPTH[i]
  var row:=PackedVector3Array()
  for j in SECTION.size():
   if simple and j not in [0,1,2,6,8,9]:continue
   var p:Vector2=SECTION[j]
   var edge:=Vector2(cut.x,cut.y).lerp(Vector2(cut.z,cut.w),p.x)
   row.append(Vector3(edge.x,edge.y,lerpf(depth.x,depth.y,p.y)))
  if i>0:_seam(last,row,.76)
  if i==0 or i==RIBS.size()-1:
   _cap(row,Vector3((cut.x+cut.z)*.5,cut.y,(depth.x+depth.y)*.5),i>0)
  last=row
 _bed([Vector3(-.7801834,.22,-.1211849),Vector3(-.6656704,.32,-.35567588),Vector3(-.422,.67,-.302),
  Vector3(-.356,.92,-.123),Vector3(-.4905069,.72,.25137416),Vector3(-.5299238,.36,.23720534),
  Vector3(-.77758986,.64,.10162949)],Vector2(-.57,-.064),Vector2(.15,-.087),[
  Vector4(-.365,.87,.02,0),Vector4(.042,1,0,0),Vector4(.15,.97,.27,-.004),
  Vector4(.19,.974,.097,-.002),Vector4(.318,.824,.19,.012),Vector4(.401,.79,.33,.039),
  Vector4(.494,.54,.217,.05)],[0,1,2,5,6],[0,1,3,4,6])
 _bed([Vector3(.329,.54,.154),Vector3(.475,.31,-.139),Vector3(.698,.81,-.136),
  Vector3(.8009548,.91,-.010982946),Vector3(.9432553,.28,.23067646),
  Vector3(.72163224,.96,.4535302),Vector3(.4695403,.08,.4796615)],
  Vector2(.638,.226),Vector2(-.106,-.16),[
  Vector4(-.266,.78,.08,-.05),Vector4(.054,1,0,0),Vector4(.135,.94,.15,-.021),
  Vector4(.178,.91,.049,-.023),Vector4(.236,.827,.093,-.04),Vector4(.317,.678,.196,-.051),
  Vector4(.406,.546,.24,-.099)],[0,1,3,4,5,6],[0,1,3,4,6])
 if not simple:
  _bed([Vector3(.291,.19,-.173),Vector3(.40332988,.71,-.3425622),
   Vector3(.47221413,.36,-.33505315),Vector3(.5837643,.5,-.28893352),
   Vector3(.63027364,.43,-.2500566),Vector3(.7081863,.81,-.15369125),Vector3(.422,.23,-.018)],
   Vector2(.485,-.184),Vector2(-.24,.15),[
   Vector4(-.21,.86,0,0),Vector4(.034,1,0,0),Vector4(.134,.84,.28,.005),
   Vector4(.169,.87,.12,.005),Vector4(.316,.62,.16,.016)],[],[])

func _cut(kind:String,distant:bool)->ArrayMesh:
 simple=distant
 worn=kind.begins_with("worn_") and kind!="worn_bridge"
 if worn:kind=kind.trim_prefix("worn_")
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 match kind:
  "bridge":_bridge()
  "basalt":_basalt()
  "crystal":_crystal()
  "table":_table()
  "fin":_fin()
  "bench":_bench()
  "spur":preload("biome_scarp.gd").build(self)
  "tor":_tor()
  _:
   push_error("Unknown Atlas stone "+kind)
   return null
 var mesh:=pen.commit()
 var span:=0.
 for point:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  span=maxf(span,Vector2(point.x,point.z).length())
 mesh.set_meta(&"span",span)
 if kind in ["bench","spur"]:mesh.set_meta(&"toes",toes)
 return mesh
