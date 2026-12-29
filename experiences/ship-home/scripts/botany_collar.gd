# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Near wood only. Keep the actual parent cross sections while growing its
## children, including the frame transported round bends in the trunk.
class Ring:
 var centre:Vector3
 var front:Vector3
 var side:Vector3
 var radius:float
 var phase:float
 var points:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var dyes:=PackedColorArray()
 var grain:=PackedFloat32Array()

var rings:Array[Ring]=[]

func section(centre:Vector3,front:Vector3,side:Vector3,radius:float,phase:float)->void:
 var ring:=Ring.new()
 ring.centre=centre
 ring.front=front
 ring.side=side
 ring.radius=radius
 ring.phase=phase
 rings.append(ring)

func store(point:Vector3,normal:Vector3,dye:Color,phase:=-1.)->void:
 var ring:=rings[-1]
 ring.points.append(point)
 ring.normals.append(normal)
 ring.dyes.append(dye)
 ring.grain.append(ring.phase if phase<0. else phase)

# Follow the parent above and below the fork. In each quad the diagonal
# runs from (0,0) to (1,1). Sample that triangle, including its shading,
# then tuck the edge slightly under the skin to close the opening.
func _sit(parent:Array[Ring],row:int,height:float,ray:Vector3,inset:float)->void:
 if height<0.:
  row-=1
  height+=parent[row].centre.distance_to(parent[row+1].centre)
 elif row+2<parent.size() and height>parent[row].centre.distance_to(parent[row+1].centre):
  height-=parent[row].centre.distance_to(parent[row+1].centre)
  row+=1
 var a:=parent[row]
 var b:=parent[row+1]
 var t:=clampf(height/a.centre.distance_to(b.centre),0.,1.)
 var n:=a.points.size()
 var x:=ray.dot(a.front.lerp(b.front,t))
 var y:=ray.dot(a.side.lerp(b.side,t))
 var turn:=fposmod(atan2(y,x)/TAU,1.)*n
 var j:=floori(turn)%n
 var k:=(j+1)%n
 var u:=turn-floorf(turn)
 var mid:=a if u>t else b
 var index:=k if u>t else j
 var lo:=1.-maxf(t,u)
 var hi:=minf(t,u)
 var w:=absf(t-u)
 var point:=a.points[j]*lo+b.points[k]*hi+mid.points[index]*w
 var normal:=(a.normals[j]*lo+b.normals[k]*hi+mid.normals[index]*w).normalized()
 var dye:=a.dyes[j]*lo+b.dyes[k]*hi+mid.dyes[index]*w
 store(point-normal*inset,normal,dye,lerpf(a.phase,b.phase,t))

# The seam runs underneath. A long heel carries the load down the parent,
# the shorter ridge curls up into the crotch. Shear the next ring towards
# the parent so the bark rounds the elbow before the normal taper resumes.
func grow(parent:Array[Ring],at:int,path:Array,n:int,weight:float,wood:Color)->void:
 var a:=parent[at]
 var b:=parent[at+1]
 var axis:=(b.centre-a.centre).normalized()
 var base:Vector3=path[0]
 var offset:=(base-a.centre).dot(axis)
 var t:=offset/a.centre.distance_to(b.centre)
 var thick:=lerpf(a.radius,b.radius,t)
 var small:=path.size()==3
 var guide:Vector3=path[1]-base
 var reach:Vector3=path[2]-base
 var along:=guide.normalized().lerp(reach.normalized(),.62 if small else .18).normalized()
 var out:=along.slide(axis).normalized()
 var side:=axis.cross(out)
 var r:=(.010 if small else .026)*(1.+.14*weight)
 var run:=minf(thick+r*.9,reach.dot(out)*.67)
 # A steep shoot must clear the knee before its parent narrows to the
 # tip. Bound the projected crest by the length of the regular strip.
 if small:
  var clearance:=minf(.9,(run+1.24*r)/a.centre.distance_to(b.centre))
  if along.dot(out)<clearance:along=out*clearance+axis*sqrt(1.-clearance*clearance)
 var sine:=along.dot(out)
 var cosine:=along.dot(axis)
 var shoulder:=base+along*(run/sine)
 var pitch:=(.126 if small else .211)*(1.+.09*weight)
 var phase:=lerpf(a.phase,b.phase,t)
 var lip:=r*(1.24-.32*cosine*cosine)
 var heel:=r*(1.55+.62*weight)
 section(base,side.cross(along),side,r,phase)
 for j in n+1:
  var angle:=TAU*j/(n+1)
  var down:=cos(angle)
  var spread:=sin(angle)*(.90+.22*weight)
  var ray:=out*cos(spread)+side*sin(spread)
  var height:=thick*cosine+((run-thick)*cosine+lip)*maxf(0.,-down)-heel*maxf(0.,down)
  _sit(parent,at,offset+height/sine,ray,r*.085)

 var centres:Array=path.duplicate()
 centres[1]=shoulder
 var radii:=[r,r,.002] if small else [r,r,.020,.012,.003]
 # Keep the three sections around the socket at their original density.
 # The bough tip gives up one or two sides to the two seats.
 var grain:=phase+(run-thick+r*.91)/pitch
 for v in rings[0].grain:grain=maxf(grain,v+.45*r/pitch)
 for row in range(1,centres.size()):
  var p:Vector3=centres[row]
  var last:=row==centres.size()-1
  var next:=mini(row+1,centres.size()-1)
  var tangent:=along
  if row>1:
   tangent=(centres[next]-centres[row-1]).normalized()
   grain+=p.distance_to(centres[row-1])/pitch
  var front:=side.cross(tangent).normalized()
  side=tangent.cross(front)
  var size:float=radii[row]
  var taper:float=(radii[row-1]-radii[next])/centres[row-1].distance_to(centres[next])
  section(p,front,side,size,grain)
  var sides:=maxi(3,n-2) if last else n
  for j in sides:
   var angle:=TAU*j/sides
   var down:=cos(angle)
   var radial:=front*down+side*sin(angle)
   var point:=p+radial*size
   var normal:=radial+tangent*taper
   var shade:=.13+.092*down
   if row==1:
    point-=along*(r*.68*cosine*down/sine)
    point+=radial*r*.12*weight*maxf(0.,down)
    normal+=along*(.18+.09*weight)+out*.12
    shade+=.056*maxf(0.,-down)
   var dye:=wood.lightened(.163).darkened(shade)
   dye.a=.5-.41*down
   store(point,normal.normalized(),dye)
