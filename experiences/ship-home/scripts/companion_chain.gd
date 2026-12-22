# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One telescopic arm, solved in head units. A guide sets the bend between
## a socket and a contact. Re-space the cuffs by arc length, not curve time.
const Sleeve=preload("companion_sleeve.gd")
const N:=Sleeve.LINKS
const HALF:=N/2
const REST:=N*Sleeve.PITCH
const REACH:=REST*1.055
var points:=PackedVector3Array()
var path:=PackedVector3Array()
var lengths:=PackedFloat32Array()
var radii:=PackedFloat32Array()
var across:=Vector3.ZERO
var axis:=Vector3.ZERO
var extent:=0.
var lag:=Vector3.ZERO
var speed:=Vector3.ZERO
var release:=.0
var last_task:=false
var from:=Vector3.ZERO
var from_axis:=Vector3.DOWN
var wall:=Plane()

func _init():
 points.resize(N+1)
 path.resize(N+1)
 lengths.resize(N+1)
 # Cup lips increase the clearance along the gripping edge.
 for k in N+1:
  radii.append((Sleeve.radius(k)+(.028 if k>6 and k<=16 else .0))*minf(1.,(N-k)*.79))

func follow(aim:Vector3,dt:float,frequency:float)->Vector3:
 # Exact critically damped response, including long portable frames.
 var dif:=lag-aim
 var b:=speed+dif*frequency
 var gain:=exp(-frequency*dt)
 speed=(speed-b*(frequency*dt))*gain
 lag=aim+((dif+b*dt)*gain).limit_length(.293)
 return lag

func fit(root:Vector3,neck:Vector3,tip:Vector3,approach:Vector3,bend:Vector3,floor_y:float,pressure:float):
 var chord:=tip-root
 var size:=maxf(chord.length(),.001)
 var along:=chord/size
 # Keep the arm seated in its collar. Only a nearly fully extended arm
 # pulls the approach straight. The end pad faces the surface under load.
 var taut:=smoothstep(REST*.77,REACH,size)
 var start:=neck.lerp(along,taut*.74).normalized()
 var final:=approach.lerp(along,taut*(1.-.86*pressure)).normalized()
 var through:=along-(start+final)*.157
 if through.is_zero_approx():through=along
 through=through.normalized()
 var mid:=(root+tip)*.5
 var elbow:Vector3=bend-along*bend.dot(along)*.76
 var slack:=sqrt(maxf(.0,REST*REST-size*size))*.5
 mid+=elbow.limit_length(slack*.82)
 mid.y=maxf(mid.y,floor_y+.252)
 # Two smooth spans, same velocity vector on either side of the elbow.
 var l0:=root.distance_to(mid)
 var l1:=mid.distance_to(tip)
 var reach:=root+start*minf(.425,l0*.48)
 var grip:=tip-final*minf(.433,l1*.51)
 var span:=through*minf(.466,minf(l0,l1)*.44)
 path[0]=root
 var first:=0.
 for k in range(1,N+1):
  var v:Vector3
  if k<=HALF:v=root.bezier_interpolate(reach,mid-span,mid,k/float(HALF))
  else:v=mid.bezier_interpolate(mid+span,grip,tip,(k-HALF)/float(HALF))
  if k<N:v.y=maxf(v.y,floor_y+radii[k])
  else:v=tip
  if wall.normal!=Vector3.ZERO and k<N:
   var miss:=radii[k]-wall.distance_to(v)
   if miss>.0:v+=wall.normal*miss*smoothstep(.0,3.,k)
  path[k]=v
  first+=v.distance_to(path[k-1])
  lengths[k]=first
 # Limit longitudinal strain by pulling a long guide toward its chord.
 var factor:=1.
 if first>REACH:
  factor=sqrt(clampf((REACH-size)/maxf(.0001,first-size),.0,1.))
  first=0.
  for k in range(1,N+1):
   path[k]=root.lerp(tip,k/float(N)).lerp(path[k],factor)
   first+=path[k].distance_to(path[k-1])
   lengths[k]=first
 extent=first
 points[0]=root
 points[N]=tip
 var j:=1
 for k in range(1,N):
  var d:=first*k/N
  while j<N and lengths[j]<d:j+=1
  var p:=path[j-1].lerp(path[j],(d-lengths[j-1])/maxf(.00001,lengths[j]-lengths[j-1]))
  p.y=maxf(p.y,floor_y+radii[k])
  points[k]=p
 axis=(points[N]-points[N-1]).normalized().lerp(final,pressure).normalized()
 if axis.is_zero_approx():axis=final

func pose(parent:Skeleton3D,index:int,palm:Vector3):
 # Parallel transport the cup row down the sleeve. Following the last
 # valid orientation at the collar avoids a 180° flip on a tight turn.
 var start:=(points[1]-points[0]).normalized()
 if start.is_zero_approx():start=Vector3.DOWN
 var local:=palm.slide(start)
 if local.length_squared()<.025:
  local=across.slide(start)
  if local.length_squared()<.001:local=(Vector3.RIGHT if absf(start.x)<.75 else Vector3.BACK).slide(start)
 local=local.normalized()
 if not across.is_zero_approx():
  var old:=across.slide(start)
  if old.length_squared()>.01:
   old=old.normalized()
   local=old.rotated(start,clampf(old.signed_angle_to(local,start),-.19,.19))
 across=local
 var forward:=start
 for k in N+1:
  var delta:Vector3=points[mini(N,k+1)]-points[maxi(0,k-1)]
  var normal:=axis if k==N else delta.normalized()
  if normal.is_zero_approx():normal=forward
  forward=normal
  var y:=normal.cross(local)
  if y.length_squared()<=.0001:
   y=normal.cross(Vector3.UP if absf(normal.y)<.8 else Vector3.BACK)
  y=y.normalized()
  local=y.cross(normal)
  var pitch:=Sleeve.PITCH if k==0 or k==N else 2.*Sleeve.PITCH
  var z:=normal*clampf(delta.length()/pitch,.362,1.064)
  var basis:=Basis(local,y,z)
  parent.set_bone_pose(index*(N+1)+k,Transform3D(basis,points[k]-z*(k*Sleeve.PITCH)))
