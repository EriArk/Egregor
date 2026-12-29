# SPDX-License-Identifier: GPL-3.0-or-later
extends "formation_mesh.gd"
## Survey geometry only. Reuse the terrain evaluator and actual level graphs
## without adding a physics body, invisible landing pad or simulation tick.
const Region:=preload("atlas_region_plan.gd")
const Coast:=preload("island_coast.gd")
const Apron:=preload("atlas_coast.gd")
const BRIGHT:=Color("fff4da")
const DARK:=Color("18384b")
const SECTIONS:=56

func build(e:Dictionary,coast:Coast) -> ArrayMesh:
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 match e.kind:
  "island":_island(e,coast if coast is Apron else Apron.new(true))
  "relic":_relic(e)
  "station":_port(e.tint)
  "tear","knot":_fold(e)
 return pen.commit()

func _arc(centre:Vector3,axis:Vector3,r:float,width:float,c:Color,start:=0.,span:=TAU) -> void:
 var points:=[]
 var radii:=[]
 var side:=axis.cross(Vector3.RIGHT).normalized()
 var steps:=maxi(6,ceili(span*8.))
 for j in steps+1:
  points.append(centre+side.rotated(axis,start+span*j/steps)*r)
  radii.append(width)
 tube(points,radii,c.darkened(.13),c,5,1.)

func _island(e:Dictionary,coast:Coast) -> void:
 var land:Dictionary=e.land
 var pigment:Dictionary=Region.Biome.PALETTES[e.habitat.biome]
 var rock:=Color(pigment.rock).lerp(DARK,.54)
 var soil:=Color(pigment.ground).lightened(.17)
 var foam:=Color(pigment.water).lightened(.45)
 var radius:float=land.radius
 var last:=PackedVector3Array()
 for j in 19:
  var row:=PackedVector3Array()
  var f:=j/18.
  for k in SECTIONS:
   var a:=k*TAU/SECTIONS
   var p:=coast.polar(a,radius*coast.headland(a,land.angle)*f)
   var height:=coast.relief(p,radius,land.angle,f,land.form)
   var point:=Vector3(p.x,height,p.y)
   var hue:=soil.lerp(e.tint,clampf(height/radius*2.,0.,1.))
   if height<1.:hue=foam.lerp(soil,.35)
   row.append(point);vertex(point,hue)
  join_rows(last,row,true,false);last=row
 var shore:=last
 for level in range(1,10):
  var row:=PackedVector3Array()
  var t:=level/9.
  for k in SECTIONS:
   var a:float=k*TAU/SECTIONS+land.angle
   var p:=shore[k]*(1.-t)*(.95+.06*cos(19.*a+t))
   p.y=-radius*t*(.64+.1*sin(5.*a)+.18*cos(13.*a))
   if level==9:p=Vector3.DOWN*radius*.74
   row.append(p);vertex(p,rock.lerp(DARK,t).lightened(.09*sin(11.*a)))
  join_rows(last,row,true,false);last=row
 # Trace the suspended outer shoreline as a sounding, leaving the underside visible.
 var rim:=[]
 var radii:=[]
 for k in SECTIONS+1:
  var a:=k*TAU/SECTIONS
  var p:=coast.polar(a,radius*coast.rim(a,land.angle))
  rim.append(Vector3(p.x,Coast.SEA_Y,p.y))
  radii.append(radius*.017)
 tube(rim,radii,foam.darkened(.3),foam,5,1.)
 for level in range(1,6):
  var f:=.48+level*.085
  var line:=[]
  var weights:=[]
  for v:Vector3 in rim:
   line.append(v*f-U*(level*.012*radius));weights.append(radius*.0045)
  tube(line,weights,foam.darkened(.5),foam.darkened(.14),4)
 for k in range(1,SECTIONS,3):
  var p:Vector3=rim[k]
  tube([p,p*.99-U*radius*(.18+.44*sin(k)*sin(k))],[radius*.021,.01],foam,DARK,4)
 if e.has("district"):
  _arc(U*8.,U,radius*.14,radius*.032,BRIGHT)
  tube([Vector3.ZERO,U*radius*.46],[radius*.06,radius*.025],foam,BRIGHT,6)

func _relic(e:Dictionary) -> void:
 var graph:=Region.topology(e)
 var tint:Color=e.tint
 var centre:=Vector3(0,0,153)
 var top:float=graph.nodes[graph.stops.crown].p.y
 # Plot only the actual walkways. The open ribs trace the structure around them.
 for path in graph.spans:
  var a:Vector3=graph.nodes[path.a].p
  var b:Vector3=graph.nodes[path.b].p
  var ink:=BRIGHT if path.kind=="lift" else tint
  tube([a,b],[3.1,3.1],ink,ink.lightened(.16),6,1.)
 for stop in graph.nodes:
  var p:Vector3=stop.p
  var size:=11. if stop.kind in ["pad","crown"] else 7.
  tube([p-U*5.,p+U],[size*.85,size],DARK,tint,9)
  _arc(p+U,U,size,1.2,BRIGHT)
 tube([centre-U*47.,centre-U*8.,centre+U*(top+8.),centre+U*(top+49.)],[1.,14.,11.,1.],DARK,tint,12)
 for end:float in [-1.,1.]:
  var anchor:=centre if end<0. else centre+U*top
  for k in 4:_arc(anchor+U*end*(k*8.+5.),U,31.-k*5.,1.8,tint)
 if e.style=="orrery":
  for i in 3:_arc(centre+U*top*.5,Vector3.RIGHT.rotated(U,TAU*i/3.),92.+i*8.,1.2,BRIGHT,.18+i,4.9)
 if e.style=="excavation":
  for i in graph.circuit:
   var p:Vector3=graph.nodes[i].p
   for j in 4:_arc(p+U*j*5.,U,12.-j,1.3,tint)
  _arc(centre,U,39.,2.5,tint)
  return
 for j in graph.floors.size():
  var p:Vector3=graph.nodes[graph.floors[j][0]].p
  var axis:=U.rotated(Vector3.FORWARD,(j-.5)*.19) if e.style=="orrery" else U
  var ring:=centre+U*p.y
  var span:=78.+10.*sin(j*.87+e.turn)
  for i in 3:
   var a:=i*TAU/3.+j*.56
   _arc(ring,axis,span,2.6,tint,a,1.71)
   _arc(ring,axis,span+6.,.78,BRIGHT,a+.22,.86)
  if Region.Machine.Catalog.is_ark(e):
   for k in 10:
    var anchor:=ring+fan(k*TAU/10.+j)*span
    tube([anchor-U*(9.+k),anchor,anchor+U*8.],[.5,6.,1.],DARK,tint,5)

func _port(tint:Color) -> void:
 for y:float in [-32.,0.,32.]:
  _arc(U*y,U,68.,7.,tint)
  for k in 6:
   var p:=fan(k*TAU/6.)*68.+U*y
   tube([U*y,p],[3.,6.],DARK,tint,6)
   tube([p-U*8.,p+U*8.],[8.,9.],tint,BRIGHT,6)
 tube([-U*99.,-U*48.,U*55.,U*106.],[2.,21.,17.,1.],tint,BRIGHT,12)
 _arc(Vector3.ZERO,U,104.,1.2,tint)

func _fold(e:Dictionary) -> void:
 var tear:bool=e.kind=="tear"
 var tint:Color=e.tint
 for k in e.folds:
  var phase:float=k*TAU/e.folds
  var line:=[]
  var widths:=[]
  for j in 89:
   var t:=j/88.
   var a:=TAU*t
   var f:=sin(t*PI)
   if tear:
    var seam:=22.*sin(5.*t+e.turn)+6.*sin(23.*t)
    var w:float=(1. if k%2==0 else -1.)*(7.+4.*k+6.*cos(11.*t+phase))
    line.append(Vector3(seam+w*f,230.*(t-.5),7.*sin(9.*t+phase)*f))
   else:
    var r:=48.+21.*cos(3.*a+phase)
    line.append(Vector3(r*cos(2.*a),26.*sin(3.*a+phase),r*sin(2.*a)).rotated(Vector3.RIGHT,phase*.47))
   widths.append(12. if not tear else maxf(1.,f*19.))
  var ink:=tint.lerp(Color("8055ff" if tear else "19eddf"),.5+.5*cos(phase))
  var start:=count
  for j in line.size():
   var tangent:Vector3=(line[mini(j+1,88)]-line[maxi(0,j-1)]).normalized()
   for side in [-1.,1.]:
    pen.set_normal(tangent)
    pen.set_uv2(Vector2(widths[j],phase))
    vertex(line[j],ink,Vector2(j/88.,side))
   if j>0:
    var n:=start+j*2
    for offset:int in [-2,-1,0,0,-1,1]:pen.add_index(n+offset)
