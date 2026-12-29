# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_foreshore.gd"
## The metre between low shell fans and the first shrubs. The same
## front that carries foam leaves a windrow in the reach of a wave,
## then fixes sand in a loose fringe on the sheltered side of a spit.
enum { WINDROW, DUNE }
const CELLS:=4
const COUNTS:=[61,164]
const RADII:=[.69,.59]
const FOOT:=[.55,.115]
static var marks:Dictionary={}

static func piece(id:String,kind:int)->Mesh:
 var key:=id+str(kind)
 if not marks.has(key):marks[key]=new(true)._piece(id,kind)
 return marks[key]

# A ridge running into a bent blade. Fold the edge back into its own
# keel and let only the outer half answer the wind. No alpha cards.
func _ribbon(start:Vector3,ray:Vector3,peak:float,end:float,width:float,turn:float,
  t:Color,sway:float,hard:bool)->void:
 var flank:=ray.cross(U).normalized()
 var k:=count
 var bend:=flank*turn
 var mid:=start+ray*(.47 if hard else .58)+U*peak
 var tip:=start+ray+U*end+bend
 var n:=(U*ray.length()-ray.normalized()*peak).normalized()
 var color:=root_color.lerp(t,.77)
 _mark(start,n,root_color,-.5,-1.)
 _mark(mid-flank*width,n-flank*.7,color.darkened(.18),0.,-1.53,sway*.33)
 _mark(mid+U*(.55*width),n,color.lightened(.12),-.5,-1.53,sway*.33)
 _mark(mid+flank*width,n+flank*.7,color,-1.,-1.53,sway*.33)
 _mark(tip,(U*ray.length()+ray.normalized()*(peak-end)),t,-.5,-2.,sway,.061 if hard else .0)
 _facet(k,k+1,k+2);_facet(k,k+2,k+3)
 _facet(k+1,k+4,k+2);_facet(k+2,k+4,k+3)

# Two cross sections let a blade keep growing into a curved tip. The
# outer crease moves with the rest of the leaf and the root stays put.
func _grass(start:Vector3,ray:Vector3,peak:float,end:float,width:float,turn:float,
  t:Color,sway:float)->void:
 var k:=count
 var flank:=ray.cross(U).normalized()
 var fold:=flank*width
 var bend:=flank*turn
 var low:=start+ray*.24+U*peak*.71-bend*.08
 var high:=start+ray*.62+U*peak+bend*.22
 var tip:=start+ray+U*end+bend
 var n:=flank.cross(low-start).normalized()
 var m:=flank.cross(tip-low).normalized()
 var shade:=root_color.lerp(t,.57)
 _mark(start,n,root_color,-.5,-1.)
 _mark(low-fold,n-flank*.59,shade.darkened(.18),0.,-1.32,sway*.17)
 _mark(low+fold,n+flank*.53,shade,-1.,-1.32,sway*.17)
 _mark(high-fold*.61,m-flank*.57,t.darkened(.19),0.,-1.68,sway*.53)
 _mark(high+m*width*.31,m,t.lightened(.085),-.5,-1.68,sway*.53)
 _mark(high+fold*.76,m+flank*.48,t,-1.,-1.68,sway*.53)
 _mark(tip,flank.cross(tip-high),t.lightened(.113),-.5,-2.,sway)
 _facet(k,k+1,k+2)
 _facet(k+1,k+3,k+4);_facet(k+1,k+4,k+2);_facet(k+2,k+4,k+5)
 _facet(k+3,k+6,k+4);_facet(k+4,k+6,k+5)

func _dune(id:String,hard:bool)->void:
 var broad:=id in ["orchard","fen","autumn"]
 var rush:=id in ["reed","fen"]
 var blades:=9 if hard else 12
 var salt:=accent.lerp(Color("fff3cb"),.45)
 var dry:=leaf.lerp(salt,.34 if not rush else .13)
 for i in blades:
  var age:=float(i)/blades
  var ray:=fan(2.39996*i+.22*cos(i*.902))
  var length:=.127+.219*age+.043*cos(i*3.61)
  var width:=.064 if hard else (.038 if broad else .019)
  var tip:=(.136 if hard else (.44 if rush else .34))*(1.-.77*age)
  var neck:=tip*(.54 if hard else (.67+1.26*age))
  var grasp:=ray*(.036+.03*age)-U*.063
  var wind:=Vector3(.125,.0,.04)*(1.-age) if not hard else Vector3.ZERO
  var dye:=dry.lerp(salt,.32+.31*sin(i*2.12))
  var reach:=ray*length+wind
  var turn:=.071*sin(3.51*i)
  if hard:
   _ribbon(grasp,reach,neck+.033,tip+.039,width*(1.-.26*age),turn,dye,0.,true)
  else:
   _grass(grasp,reach,neck+.033,tip+.039,width*(1.-.26*age),turn,dye,.14+.22*age)
 if hard:return
 # The two pale, heavy heads nod together. They share their stem's
 # last point and sway weight, including at the smallest detail scale.
 for i in 2:
  var foot:=Vector3(-.036+.064*i,-.048,.015)
  var high:=.419-.098*i+.087*float(rush)
  var mid:=Vector3(.014-.03*i,.57*high,.041*i)
  var head:=Vector3(.124-.09*i,high,.095-.17*i)
  var tip:=head+Vector3(.09,.048,.03-.043*i)
  sweep([foot,mid,head],[.009,.008,.006],root_color,dry,3,.0,.21)
  var k:=count
  var axis:=(tip-head).normalized()
  var edge:=axis.cross(U).normalized()
  var front:=edge.cross(axis)
  _dot(head-axis*.017,-axis,leaf,.21)
  for j in 4:
   var n:=front*cos(j*PI*.5)+edge*sin(j*PI*.5)
   _dot(head.lerp(tip,.39)+n*(.026+.004*float(broad)),n,salt.lerp(leaf,.12*j),.21)
  _dot(tip,axis,salt,.21)
  for j in 4:
   var next:=k+1+(j+1)%4
   _facet(k,k+1+j,next);_facet(k+1+j,k+5,next)

# Driftwood uses a continuous chart along the limb. Split the seam and
# cap vertices (not faces) so the grain meets itself without stretching
# or bending into the end of a broken branch.
func _broken(path:Array,radii:Array,wood:Color,bone:Color,n:int)->void:
 var side:=Vector3.RIGHT
 var end_ring:=PackedVector3Array()
 var run:=0.
 var axis:=U
 for i in path.size():
  var at:Vector3=path[i]
  if i>0:run+=at.distance_to(path[i-1])
  axis=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
  if absf(axis.dot(side))>.99:side=Vector3.FORWARD
  var front:=side.cross(axis).normalized()
  side=axis.cross(front)
  var row:=count
  for j in n+1:
   var phi:=float(j%n)*TAU/n+.075*sin(i*.73)
   var radial:=front*cos(phi)+side*sin(phi)
   var timber:=wood.lerp(bone,clampf(.18+.42*run+.39*radial.y,.06,.89))
   var rim:=at+radial*float(radii[i])*(1.+.11*sin((j%n)*13.+i*.71))
   if i==path.size()-1:
    rim+=axis*(.41*float(radii[i])*cos(2.*phi))
    if j<n:end_ring.append(rim)
   var age:=smoothstep(-.016,.088,rim.y)
   _mark(rim,radial,timber.darkened((1.-age)*.48),-float(j)/n,-5.-run)
   if i>0 and j<n:
    var k:=row+j
    _facet(k-n-1,k,k+1);_facet(k+1,k-n,k-n-1)
 var hub:=count
 _mark(path[-1]-axis*float(radii[-1])*.42,axis,wood,-.5,-7.5)
 for i in n:
  var theta:=i*TAU/n
  _mark(end_ring[i],axis,bone.lerp(wood,.09+.16*absf(cos(theta))),-.5-.5*cos(theta),-7.5-.5*sin(theta))
  _facet(hub,hub+1+i,hub+1+(i+1)%n)

func _wood()->void:
 var bone:=Color("dfba88").lerp(accent,.17)
 var wood:=root_color.lerp(Color("715342"),.57)
 var knot:=Vector3(-.073,.051,-.008)
 var shoulder:=Vector3(.211,.019,.065)
 _broken([Vector3(-.551,-.086,-.073),Vector3(-.339,.022,-.032),knot,
  shoulder,Vector3(.489,-.019,.03),Vector3(.567,.007,.023)],
  [.079,.095,.071,.056,.041,.032],wood,bone,5)
 _broken([knot,Vector3(.03,.085,-.133),Vector3(.165,.114,-.216)],
  [.041,.029,.021],wood,bone,4)
 _broken([shoulder,Vector3(.346,.078,.177)],[.038,.018],wood,bone,4)
 # The wave leaves the longest ribbons tangled around the thick end.
 for i in 5:
  var at:=Vector3(-.316+.06*i,-.046,.048-.023*i)
  var ray:=fan(.35+i*1.781)
  _ribbon(at,ray*(.195+.044*sin(4.71*i)),.117+.024*cos(i*3.71),.067,
   .043,.056,leaf.lerp(bone,.174*i),.0,false)

# Porous fire glass and sea-worn prism gravel collect along the same
# front. They form one low asymmetric ridge instead of a drift limb.
func _reef_line(id:String)->void:
 var ice:=id=="prism"
 var cut:=Color("b1e0e2") if ice else Color("cb8d71")
 var core:=root_color.lerp(Color("333042"),.41)
 for i in 4:
  var scale:float=[.7,1.,.66,.46][i]
  var x:float=[-.372,-.084,.158,.367][i]
  var z:=.07*cos(4.3*i)
  var base:=Vector3(x,-.079,z)
  var point:=Vector3(x-.057,.152*scale,z-.031)
  var k:=count
  var size:=Vector3(.269,0.,.154)*scale
  for side in 5:
   var n:=fan(1.256637*side+.22*i)
   var p:=base+size*n
   _dot(p,n,core,0.)
   var neck:=p.lerp(point,.44+.17*float(side%2))
   neck+=size*n*.24
   _dot(neck,n+U*.71,leaf.lerp(cut,.08+.087*side),0.,.053 if ice else .0)
  _dot(point,U,cut.lerp(accent,.49),0.,.09 if ice else .0)
  for j in 5:
   var u:=k+2*j
   var v:=k+2*((j+1)%5)
   _facet(u,v,u+1);_facet(u+1,v,v+1);_facet(u+1,v+1,k+10)
 for i in 5:
  _ribbon(Vector3(.091*i-.27,-.047,.097),fan(1.33-.71*i)*.193,
   .082+.013*cos(i),.067,.032,.019,leaf.lerp(cut,.18*i),0.,true)

func _piece(id:String,kind:int)->Mesh:
 var palette:Array=PALETTE[id]
 root_color=Color(palette[0]);leaf=Color(palette[1]);accent=Color(palette[2])
 var hard:=id in ["prism","ember"]
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 if kind==DUNE:_dune(id,hard)
 elif hard:_reef_line(id)
 else:_wood()
 var mesh:=pen.commit()
 # The buried end of a bent limb is offset from the four probes
 # used for the contact plane. Export all actual piercings to the
 # private survey while the model is still on the main thread.
 var toes:=PackedVector3Array()
 for point:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  if point.y<-.039:toes.append(point)
 mesh.set_meta(&"tide_toes",toes)
 return mesh

# Keep the whole fallen limb on supported triangles. A live grass fan
# needs its root collar only; its leaves can lean out over the bank.
static func _land(site,p:Vector2,size:float,angle:float,kind:int)->Transform3D:
 var invalid:=Transform3D(Basis.IDENTITY,Vector3.INF)
 var shelf:Shelf=site.shelf
 var margin:=float(RADII[kind])*size+.098
 if site._avoid(p,margin) or site._crowded(p,false) or not _free(site,p,margin):return invalid
 var plane:=shelf.planting_plane(p,true)
 if not plane.is_finite():return invalid
 var low:=kind==WINDROW
 if plane.y<(.937 if low else .842):return invalid
 var h:=plane.w-SEA
 if low and (h<.141 or h>1.24):return invalid
 if not low and (h<.43 or h>3.17):return invalid
 var n:=Vector3(plane.x,plane.y,plane.z)
 var frame:=Basis(Quaternion(U,n))*Basis(U,angle)
 var seat:=Transform3D(frame.scaled_local(Vector3.ONE*size),Vector3(p.x,plane.w,p.y))
 var reach:=float(FOOT[kind])
 var tolerance:=size*(.031 if low else .039)
 for stake:Vector2 in [Vector2(-reach,-.108),Vector2(-.11,.11),Vector2(reach,-.078),Vector2(.23 if low else .072,.196 if low else .079)]:
  var tip:=seat*Vector3(stake.x,0.,stake.y)
  var floor:=shelf.planting_plane(Vector2(tip.x,tip.z),true)
  if not floor.is_finite() or floor.w<SEA+.032 or absf(floor.w-tip.y)>tolerance:return invalid
 for toe:Vector3 in site.tide_feet[kind]:
  var buried:=seat*toe
  var face:=shelf.planting_plane(Vector2(buried.x,buried.z),true)
  if not face.is_finite() or buried.y>face.w-.002:return invalid
 return seat

static func _joint(p:Vector2,space:float,busy:Dictionary)->bool:
 var cell:=Vector2i((p/1.6).floor())
 for i in range(cell.x-1,cell.x+2):
  for j in range(cell.y-1,cell.y+2):
   var key:=Vector2i(i,j)
   if not busy.has(key):continue
   for other:Vector3 in busy[key]:
    if p.distance_to(Vector2(other.x,other.y))<other.z+space:return false
 if not busy.has(cell):busy[cell]=[]
 busy[cell].append(Vector3(p.x,p.y,space))
 return true

# Reuse the measured surf and lee instead of sampling the disc of the
# island. Broken crests do not form bridges across outlets. In a cove
# wrack sweeps along the water; new shoots lean with the prevailing wind.
# With reduced cover each reach keeps its main clump before gaining tails.
static func banks(site)->Dictionary:
 var shelf:Shelf=site.shelf
 var rng:=RandomNumberGenerator.new()
 rng.seed=site.climate.tile_seed+3961
 const N:=Shelf.N
 var stop:Semaphore=site.get("cancel")
 var trays:={}
 var tails:=[]
 var taken:=[0,0]
 var busy:={}
 var start:=rng.randi_range(0,N-1)
 for hop in N:
  if hop%16==0 and stop and stop.try_wait():return {}
  var i:=(start+43*hop)%N
  var k:=(i+1)%N
  var a:=shelf.swell[i]
  var b:=shelf.swell[k]
  if minf(a.w,b.w)<.5:continue
  var l:=Vector2(a.x,a.y)
  var r:=Vector2(b.x,b.y)
  var along:=l.direction_to(r)
  if along==Vector2.ZERO:continue
  var dry:=along.orthogonal()
  if dry.dot(l)>0.:dry=-dry
  var width:=minf(shelf.surf[i].x*shelf.surf[i].y,shelf.surf[k].x*shelf.surf[k].y)
  var wind:=.5*(a.z+b.z)
  var edge:=l.lerp(r,rng.randf_range(.17,.85))
  var hold:=shelf.cover_at(edge+dry*4.,SEA+.8,1.)
  var bowl:=smoothstep(.8,8.,width)*(.96-.57*wind)
  var quality:=minf(1.,.13+.39*bowl+.48*hold)
  for kind in 2:
   var low:=kind==WINDROW
   if taken[kind]>=COUNTS[kind]:continue
   if rng.randf()>(.51*quality if low else quality):continue
   var reach:=rng.randf_range(.99,2.73) if low else clampf(width*.68,3.5,9.1)+rng.randf_range(-.68,1.64)
   var at:=edge+dry*reach
   var number:=rng.randi_range(1,3) if low else rng.randi_range(4,8)
   var cell:=Vector2i(i*CELLS/N,kind)
   var seed:=rng.randf_range(.77,1.16)
   # A sparse deck shows the first 40% of each instance buffer.
   # Keep a second shoot at its windward root before spreading
   # extra tips over the rest of the dune. Preserve isolated spars
   # of driftwood where there is no room for a full line.
   var leaders:=0
   var head:=1 if low else 2
   for j in number:
    var s:=float(j)/number
    var hand:=-1. if j%2 else 1.
    var bend:=(1.44 if low else 1.37+bowl*2.1)*s
    var p:=at+along*hand*bend+dry*(s*s+rng.randf_range(-.65,.57)*float(j!=0))
    var size:=seed*(1.-.47*s)*rng.randf_range(.87,1.03)
    var yaw:=-along.angle()+PI*float(j%2) if low else -shelf.wind.angle()
    yaw+=rng.randf_range(-.41,.41) if low else rng.randf_range(-1.,1.)
    var frame:=_land(site,p,size,yaw,kind)
    if not frame.origin.is_finite() or not _joint(p,size*(.61 if low else .195),busy):continue
    if leaders>=head or taken[kind]>=COUNTS[kind]:tails.append([cell,frame])
    else:
     if not trays.has(cell):trays[cell]=[]
     trays[cell].append(frame)
     leaders+=1
     taken[kind]+=1
 for row:Array in tails:
  var kind:int=row[0].y
  if taken[kind]>=COUNTS[kind]:continue
  trays[row[0]].append(row[1])
  taken[kind]+=1
 return trays
