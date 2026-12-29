# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Atlas shore in local metres. The land uses the original collision lattice.
## Beyond the tide line, inclined beds split into buttresses and a hanging keel.
const Coast=preload("island_coast.gd")
const N:=Coast.SEGMENTS
const SEA:=Coast.SEA_Y
const LAGOON:=14
# Radius from the spillway, depth in island radii. Narrow, recessed seams
# between hard beds catch light below the falls even from a low approach.
const SHELL:=[
 Vector2(.996,.026),Vector2(.969,.076),Vector2(.938,.097),
 Vector2(.915,.104),Vector2(.923,.138),Vector2(.858,.198),
 Vector2(.782,.232),Vector2(.768,.298),Vector2(.66,.39),
 Vector2(.592,.408),Vector2(.603,.454),Vector2(.455,.564),
 Vector2(.325,.672),Vector2(.233,.717),Vector2(.137,.824),Vector2(0.,.945)]
const WATER:=[0.,.035,.12,.84,1.]
# Three topologies per resolution. Only the index lists are shared across
# islands. No shader parameters, site data or terrain are held in this cache.
static var strips:Dictionary={}
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var shore_profile:=PackedVector2Array()
var surf:=PackedVector2Array()
var exposure:=PackedFloat32Array()
var swell:=PackedVector4Array()
var reefs:=PackedVector4Array()
var wind:=Vector2.ZERO
var eddy:=Vector2.ZERO

func set_wind(land:Dictionary,phase:float)->void:
 var prevailing:=Vector2.from_angle(phase+land.angle)
 wind=prevailing/clampf(land.radius*.071,9.2,21.)
 eddy=prevailing.orthogonal()/clampf(land.radius*.043,5.2,14.)

# Runoff collects in lee pockets and at the bottom of the slope. Use the
# same metre-scale field for groups of plants, scree and ground pigment.
# No texture download or scene state on the survey thread.
func cover_at(p:Vector2,y:float,grade:float)->float:
 var a:=wind.dot(p)
 var b:=eddy.dot(p)
 var vein:=sin(b+1.3*sin(.62*a)+y*.087)
 var shelter:=.48+.23*vein+.19*cos(a+.62*vein)+.106*sin(2.06*b+.68*a)
 var bank:=1.-smoothstep(.0,5.7,maxf(.0,y))
 return clampf(shelter+.076*bank-.39*(1.-grade),0.,1.)

static func _strip(rings:int,stride:int) -> PackedInt32Array:
 var key:=Vector2i(rings,stride)
 if strips.has(key):return strips[key]
 var indices:=PackedInt32Array()
 var bands:=range(0,rings,stride)
 # Keep the narrow lips and undercuts. All levels meet the same waterline.
 bands.append_array(range(rings,rings+LAGOON+SHELL.size()+1))
 for row in bands.size()-1:
  var lo:int=N*bands[row]
  var hi:int=N*bands[row+1]
  for i in range(0,N,stride):
   var k:=(i+stride)%N
   if row<bands.size()-2:
    indices.append(lo+i if row else 0);indices.append(hi+i);indices.append(hi+k)
   if row>0:
    indices.append(lo+i);indices.append(hi+k if row<bands.size()-2 else hi);indices.append(lo+k)
 strips[key]=indices
 return indices

# These arrays and a private height cache also work on a survey worker.
# No mesh, shared index cache or scene-tree operations until build().
func measure(coast:Coast,land:Dictionary,id:String,phase:float,stop:Semaphore=null) -> bool:
 var radius:float=land.radius
 var turn:float=land.angle
 set_wind(land,phase)
 reefs.clear()
 var rings:=coast.land_rings(land.form)
 var end:=rings+LAGOON+SHELL.size()
 points.resize((end+1)*N)
 uv.resize(points.size());normals.resize(points.size())
 shore_profile.resize(points.size());surf.resize(N);exposure.resize(N)
 # Set the coast's island-local cache key before sharing the vertices with
 # the walking query, the tree roots, and the strata contact survey.
 coast.shore_height(Vector2.ZERO,radius,turn,land.form)
 var flare:=1.24 if id in ["prism","ember"] else (.72 if id=="reed" else .95)
 var axis:=Vector2.from_angle(phase)*(.17*radius)
 for i in N:
  if stop and stop.try_wait():return false
  var a:=TAU*i/N
  var shore:=coast.headland(a,turn)*radius
  var edge:=coast.rim(a,turn)*radius
  for row in rings+1:
   var at:=row*N+i
   points[at]=coast.land_corner(i,row,radius,turn,land.form)
   uv[at]=Vector2(shore*(float(row)/rings-1.),0.)
  var mouth:=points[rings*N+i].y
  # A protected cove accumulates a wedge of sand. The same seam runs out
  # past the water as a submerged bar. On the exposed side, a short rocky
  # nose falls away fast. The flight planner keeps its full dry area.
  var reach:=cos(2.*a-3.*turn+.63)
  var bay:=sin(6.*a+turn+1.13*reach)
  var notch:=smoothstep(.49,.995,bay)
  var folds:=.21*reach+.13*sin(9.*a-2.*turn+bay)+.082*cos(17.*a+turn)
  var teeth:=smoothstep(.14,.79,.53*cos(4.*a+turn)+.42*sin(7.*a-2.*turn)+folds)
  var apron:=smoothstep(SEA-.09,SEA+.58,mouth)
  # One coastal formation spans several sectors. A shelf cut into the
  # resistant bed ends in a spur. A soft pocket beside it holds a beach.
  var crimp:=sin(17.*a+turn+.86*bay)+.52*cos(23.*a+phase)
  var seam:=smoothstep(.26,.97,teeth+.19*crimp-.44*notch)
  var bed:=apron*seam
  exposure[i]=bed
  var head:=(.46*teeth+.54*seam)*apron*clampf((radius-76.)/115.,.53,1.)
  var projection:=clampf(.83+.73*folds+.72*head-.49*notch,.41,1.66)
  var stride:=minf(1.13,225./radius)
  var coast_span:=minf(.165*radius,34.)
  var grade:=lerpf(.32,1.46,apron*clampf(.49+.82*folds+.38*bay+.12*crimp,0.,1.))
  var ridge_gain:=.58 if id in ["prism","ember","steppe"] else (.17 if id in ["fen","reed"] else .38)
  # The shelf stays continuous even where a river cuts through the beach.
  for row in range(1,LAGOON+1):
   var t:=pow(float(row)/LAGOON,1.38)
   t*=lerpf(stride*projection,1.,smoothstep(.0,.23,t))
   var d:=lerpf(shore,edge,t)
   var sea_xz:=coast.polar(a,d)
   var floor_y:=coast.seabed(sea_xz,radius,turn)
   var run:=(d-shore)/coast_span
   # The orbital depth profile has broad Gaussian peaks. Sparse offshore
   # triangles turn those into pyramids. Keep only the wave-cut platform
   # here. The exposed head is built from matching, walkable bedrock.
   if run>.98 and floor_y>SEA:
    var ledge:=radius*(.014+.0053*sin(17.*a+phase+run))
    var take:=floor_y-SEA-ledge
    if take>0.:
     floor_y-=take
     if take>.009*radius:reefs.append(Vector4(sea_xz.x,sea_xz.y,take,a))
   var toe:=smoothstep(.04,grade*1.51+.15,run)
   var h:=lerpf(mouth,floor_y,toe)
   if row<=3 and mouth>SEA:
    var tier:=smoothstep(.0,.39,run)*(1.-smoothstep(.36,1.32,run))
    var spire:=head*coast_span*tier
    # Fracture runs into the next lower bed. Keep openings next to the
    # exposed teeth where the incoming tide can reach farther inland.
    var lip:=smoothstep(.0,.34,run)*(1.-smoothstep(.36,.88,run))
    h+=spire*ridge_gain+minf(3.9,coast_span*.147)*bed*lip
   h=lerpf(h,SEA-.25,smoothstep(.9,1.,t))
   var at:=(rings+row)*N+i
   points[at]=coast.surface_point(a,d,h)
   uv[at]=Vector2(d-shore,0.)
  var lobes:=.5+.32*cos(3.*a+phase)+.18*sin(5.*a-turn)
  var flutes:=.59*cos(10.*a+phase+lobes*2.)+.29*sin(19.*a+turn)+.12*cos(31.*a+phase)
  var keel:=pow(.5+.5*flutes,2.)*(.49+.51*lobes)
  for row in SHELL.size():
   var cut:Vector2=SHELL[row]
   var blend:=smoothstep(.0,.61,cut.y)
   var erosion:=.61*flutes+.33*sin(13.*a+5.*cut.y+phase)+.12*sin(33.*a-cut.y*9.)
   var d:=edge*cut.x*(1.+blend*(.16*erosion+.17*(lobes-.5)))
   var p:=coast.polar(a,d)+axis*blend
   var thickness:=cut.y*(.83+.41*lobes+.135*erosion)
   thickness+=blend*(.02+.39*keel)*flare
   var depth:=lerpf(thickness,1.04*flare,1.-smoothstep(.0,.155,cut.x))
   var at:=(rings+LAGOON+1+row)*N+i
   points[at]=Vector3(p.x,SEA-radius*depth,p.y)
   uv[at]=Vector2(d-shore,cut.y)
 for row in end+1:
  var base:=row*N
  for i in N:
   if row==0 or row==end:
    normals[base+i]=Vector3.UP if row==0 else Vector3.DOWN
    continue
   var tangent:=points[base+(i+1)%N]-points[base+(i+N-1)%N]
   var outward:=points[base+i+N]-points[base+i-N]
   normals[base+i]=tangent.cross(outward).normalized()
 _profile(rings)
 return true

# The outer land ring is still dry on most islands. Locate the actual surf
# on each lagoon spoke, then project radial metres onto the beach normal.
# This keeps a sand ribbon on the sides of a headland as well as its tip.
func _profile(rings:int)->void:
 swell.resize(N)
 for i in N:
  var rim:=rings*N+i
  var spoke:=points[rim]
  var radial:=Vector2(spoke.x,spoke.z)
  var across:=points[rings*N+(i+1)%N]-points[rings*N+(i+N-1)%N]
  var tangent:=Vector2(across.x,across.z).normalized()
  var scale:=absf(tangent.cross(radial))/(radial/Vector2(1.,.9)).length()
  var reach:=0.
  for j in LAGOON:
   var at:=rim+j*N
   var a:=points[at].y
   var b:=points[at+N].y
   if a<=SEA:break
   if b<=SEA:
    reach=lerpf(uv[at].x,uv[at+N].x,(a-SEA)/(a-b))
    break
  surf[i]=Vector2(reach,scale)
  # The acoustic shore shares the mesh's first water intersection. A
  # river mouth breaks the line rather than joining its banks over water.
  var end:=radial*(1.+reach/(radial/Vector2(1.,.9)).length())
  swell[i]=Vector4(end.x,end.y,exposure[i],1. if reach>0. else 0.)
  for row in range(1,rings+LAGOON):
   var at:=row*N+i
   # Positive on convex shoulders, negative in sheltered hollows.
   var bend:=normals[at].dot(2.*points[at]-points[at-N]-points[at+N])
   shore_profile[at]=Vector2((reach-uv[at].x)*scale,clampf(bend,-1.,1.))
  shore_profile[i]=Vector2(radial.length(),0.)
 # Distance now lives in UV2, freeing the first component for shelter.
 # The shell keeps its depth in UV.y. No extra vertex stream.
 for at in (rings+LAGOON+1)*N:
  var p:=points[at]
  var bluff:=exposure[at%N]*(1.-smoothstep(3.,23.,absf(shore_profile[at].x)))
  uv[at]=Vector2(cover_at(Vector2(p.x,p.z),p.y,normals[at].y) if p.y>=SEA-.5 else .5,-bluff)
 for at in range((rings+LAGOON+1)*N,points.size()):uv[at].x=.5

func _rock(coast:Coast,land:Dictionary,id:String,phase:float) -> ArrayMesh:
 if points.is_empty():measure(coast,land,id,phase)
 var rings:=coast.land_rings(land.form)
 var radius:float=land.radius
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_TEX_UV2]=shore_profile
 arrays[Mesh.ARRAY_INDEX]=_strip(rings,1)
 # Native index LOD. Keep the complete near mesh for get_faces() and physics.
 var levels:={radius*.014:_strip(rings,2),radius*.044:_strip(rings,4)}
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],levels)
 return mesh

func _lagoon(coast:Coast,land:Dictionary) -> ArrayMesh:
 var positions:=PackedVector3Array([Vector3.UP*SEA])
 var tex:=PackedVector2Array([Vector2(-1.,0.)])
 var strand:=PackedVector2Array([Vector2(-land.radius,0.)])
 var triangles:=PackedInt32Array()
 for i in N:
  var a:=TAU*i/N
  var shore:=coast.headland(a,land.angle)
  var edge:=coast.rim(a,land.angle)
  var j:=positions.size()
  var k:=1+(i+1)%N*WATER.size()
  for t:float in WATER:
   positions.append(coast.surface_point(a,land.radius*lerpf(shore,edge,t),SEA))
   tex.append(Vector2(0.,t))
   var cut:=surf[i]
   strand.append(Vector2((land.radius*(edge-shore)*t-cut.x)*cut.y,minf(1.,cut.x)))
  triangles.append_array(PackedInt32Array([0,j,k]))
  for n in WATER.size()-1:
   triangles.append_array(PackedInt32Array([j+n,j+n+1,k+n+1,j+n,k+n+1,k+n]))
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=positions
 arrays[Mesh.ARRAY_TEX_UV]=tex
 arrays[Mesh.ARRAY_TEX_UV2]=strand
 arrays[Mesh.ARRAY_INDEX]=triangles
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 return mesh

func build(coast:Coast,parent:Node3D,land:Dictionary,id:String,phase:float,center:Vector3) -> MeshInstance3D:
 var root:=Node3D.new()
 root.name="OpenIsland"
 root.position=center
 parent.add_child(root,true)
 var ground:=coast._attach(root,_rock(coast,land,id,phase),"Terrain")
 var water:=coast._attach(root,_lagoon(coast,land),"Water")
 ground.mesh.surface_set_material(0,coast.land)
 water.mesh.surface_set_material(0,coast.water)
 coast.add_falls(root,land.radius,land.radius*.74,land.angle)
 return ground

# Conservative floor under a root fan. A triangle cannot dip below any
# of its three corners. On a polar sector the fractional row is an
# affine function of XZ, so its extrema on a disc are cheap to bound.
# Include the boundary rays. Crossing the beach can expose a wet root.
func root_floor(p:Vector2,reach:float)->float:
 var v:=p/Vector2(1.,.90)
 if v.length()<=reach/.90:return SEA
 var offset:=asin(minf(1.,reach/(.90*v.length())))
 var a:=v.angle()
 var rings:=points.size()/N-LAGOON-SHELL.size()-1
 var base:=rings*N
 var low:=INF
 for j in range(floori((a-offset)*N/TAU),floori((a+offset)*N/TAU)+1):
  var i:=posmod(j,N)
  var k:=(i+1)%N
  var l:=Vector2(points[base+i].x,points[base+i].z)
  var r:=Vector2(points[base+k].x,points[base+k].z)
  var slope:=Vector2(r.y-l.y,l.x-r.x)*(float(rings)/l.cross(r))
  var row:=slope.dot(p)
  var spread:=slope.length()*reach
  if row+spread>=rings:return SEA
  for band in range(maxi(0,floori(row-spread)),ceili(row+spread)+1):
   low=minf(low,minf(points[band*N+i].y,points[band*N+k].y))
 return maxf(SEA,low)

# A point on a submerged triangle can still have a toe protruding onto
# the walkable shelf. Check each edge spanned by the footprint. Undo the
# 0.90 compression to bound its angular extent conservatively.
func beyond_lip(p:Vector2,margin:float,base:int)->bool:
 var polar:=p/Vector2(1.,.9)
 var half:=asin(minf(1.,margin/(polar.length()*.9)))
 var a:=polar.angle()
 for j in range(floori((a-half)*N/TAU),floori((a+half)*N/TAU)+1):
  var x:=points[base+posmod(j,N)]
  var y:=points[base+posmod(j+1,N)]
  var q:=Geometry2D.get_closest_point_to_segment(p,Vector2(x.x,x.z),Vector2(y.x,y.z))
  if p.distance_squared_to(q)<margin*margin:return false
 return true

# Use the actual submerged triangles, including the steep faces of the
# three small stacks. The continuous seabed can differ by metres here.
func offshore_height(p:Vector2)->float:
 var rings:=points.size()/N-LAGOON-SHELL.size()-1
 var a:=fposmod((p/Vector2(1.,.9)).angle(),TAU)
 var i:=floori(a*N/TAU)%N
 var k:=(i+1)%N
 for row in range(rings,rings+LAGOON):
  var j:=row*N
  var center:=points[j+i]
  var offset:=p-Vector2(center.x,center.z)
  var side:=points[j+N+i]-center
  for far in [points[j+N+k],points[j+k]]:
   var edge:Vector3=far-center
   var x:=Vector2(side.x,side.z)
   var y:=Vector2(edge.x,edge.z)
   var bary:=Vector2(offset.cross(y),x.cross(offset))/x.cross(y)
   if bary.x>=-.00001 and bary.y>=-.00001 and bary.x+bary.y<=1.00001:
    return center.y+bary.x*side.y+bary.y*edge.y
   side=edge
 return -INF

# The small tilted plants need the plane as well as the height. Read
# the exact triangle in the packed mesh once instead of probing three
# neighbouring points (which can even fall on different cliff faces).
func planting_plane(p:Vector2,fringe:=false)->Vector4:
 var rings:=points.size()/N-LAGOON-SHELL.size()-1
 var a:=fposmod((p/Vector2(1.,.90)).angle(),TAU)
 var i:=floori(a*N/TAU)%N
 var k:=(i+1)%N
 var left:=points[rings*N+i]
 var right:=points[rings*N+k]
 var l:=Vector2(left.x,left.z);var r:=Vector2(right.x,right.z)
 var u:=p.cross(r)/l.cross(r)
 var v:=l.cross(p)/l.cross(r)
 if not fringe and u+v>=.97:return Vector4.INF
 var s:=(u+v)*rings
 var row:=maxi(0,floori(s))
 if row>=rings:
  # The outer strips are not equally spaced. Only follow the beach,
  # never cross a submerged strip to an offshore stack.
  row=rings
  while row<rings+4:
   if minf(points[row*N+i].y,points[row*N+k].y)<=SEA:return Vector4.INF
   left=points[(row+1)*N+i];right=points[(row+1)*N+k]
   l=Vector2(left.x,left.z);r=Vector2(right.x,right.z)
   if (p-l).cross(r-l)<=0.:break
   row+=1
  if row>=rings+4:return Vector4.INF
 var base:=row*N
 var corner:=points[base+i]
 var far:=points[base+N+k]
 var normal:Vector3
 var inner:=v*rings>(s-row)*(row+1)
 if row>=rings:
  inner=Vector2(far.x-corner.x,far.z-corner.z).cross(p-Vector2(corner.x,corner.z))>0.
 if row>0 and inner:
  normal=(points[base+k]-corner).cross(far-corner).normalized()
 else:normal=(far-corner).cross(points[base+N+i]-corner).normalized()
 if normal.y<(.43 if fringe else .71):return Vector4.INF
 var y:=corner.y-((p.x-corner.x)*normal.x+(p.y-corner.z)*normal.z)/normal.y
 return Vector4(normal.x,normal.y,normal.z,y)
