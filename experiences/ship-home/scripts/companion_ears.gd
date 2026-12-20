# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two independently hinged acoustic dishes and fixed induction horns.
const Cast=preload("res://scripts/companion_cast.gd")
const INK:=Color("161e27")
const SEAL:=Color("100f14")
const BRASS:=Color("ca8646")
const CHAMFER:=Color("ffca83")
const COPPER:=Color("90461f")
const IVORY:=Color("fff1d9")

static func build(head:Node3D,ears:Array[Node3D],hull,lamps,metal:Material):
 var receiver:MeshInstance3D
 for side in [-1.,1.]:
  var s:float=side
  var hinge:=Node3D.new()
  hinge.name="PortEar" if s<0 else "StarboardEar"
  hinge.position=Vector3(.866*s,.42,.16)
  head.add_child(hinge)
  ears.append(hinge)
  hinge.scale=Vector3(1.085,.98,1.)
  if not receiver:
   var dish:=Cast.new()
   _dish(dish)
   _grille(dish)
   _axle(dish,1.)
   _axle(dish,-1.)
   receiver=dish.draw_on(hinge,"Receiver",metal)
   receiver.scale.x=s
  else:
   var copy:=MeshInstance3D.new()
   copy.name="Receiver"
   copy.mesh=receiver.mesh;copy.material_override=metal
   hinge.add_child(copy)
  _horn(hull,lamps,s)

static func _dish(part):
 # A single rolled shell. Its section runs from the back of the dish over
 # the graphite rim and down through a ceramic insert to a copper well.
 var edge:=PackedVector2Array()
 var a:=Vector2(.463,.992)
 var b:=Vector2(-.293,.255)
 var c:=Vector2(-.051,-.271)
 var d:=Vector2(.415,.542)
 var curves:=[
  [a,Vector2(.36,1.019),Vector2(-.231,.668),b],
  [b,Vector2(-.351,-.053),Vector2(-.173,-.245),c],
  [c,Vector2(.121,-.248),Vector2(.39,.055),d],
  [d,Vector2(.462,.772),Vector2(.50,.951),a]]
 for arc in curves:
  for i in 10:
   var from:Vector2=arc[0]
   edge.append(from.bezier_interpolate(arc[1],arc[2],arc[3],i*.1))
 var section:=[
  [.001,-.174,INK],[.34,-.16,INK],[.68,-.121,INK],[.88,-.072,INK],
  [.972,-.021,INK],[1.,.026,INK],[.99,.063,SEAL],
  [.951,.108,CHAMFER],[.903,.135,IVORY],[.838,.139,IVORY],[.819,.122,IVORY],
  [.81,.106,IVORY],[.795,.106,CHAMFER],[.787,.119,IVORY],
  [.772,.128,IVORY],[.748,.134,IVORY],[.62,.13,Color("f6d7a9")],
  [.569,.12,IVORY],[.555,.111,BRASS],[.548,.099,COPPER],
  [.537,.092,SEAL],[.531,.088,COPPER],[.495,.081,BRASS],
  [.45,.057,BRASS],[.318,.057,BRASS],[.001,.057,COPPER]]
 var first:int=part.points.size()
 var n:=edge.size()
 for k in section.size():
  var r:Array=section[k]
  for i in n:
   var uv:=Vector2(.012,.135).lerp(edge[i],r[0])
   var v:=Vector3(uv.x,uv.y,r[1]-.18*uv.y-.076*uv.x)
   part.points.append(v)
   part.colours.append(r[2])
   if k:
    var p:=first+k*n+i
    var q:=first+k*n+(i+1)%n
    part.indices.append_array(PackedInt32Array([p-n,p,q-n,q-n,p,q]))
 for k in section.size():
  for i in n:
   var p:=first+k*n
   var along:Vector3=part.points[p+(i+1)%n]-part.points[p+(i+n-1)%n]
   var prev:=first+maxi(k-1,0)*n+i
   var next:=first+mini(k+1,section.size()-1)*n+i
   var radial:Vector3=(part.points[p+i]-part.points[prev]).normalized()
   radial+=(part.points[next]-part.points[p+i]).normalized()
   part.normals.append(along.cross(radial).normalized())

# Staggered perforations on a single copper receiver plate. They share the
# ear draw call and sit back from the rounded lip and the moving spindle.
static func _grille(part):
 var slope:=Vector3(.076,.18,1.).normalized()
 for line in range(10):
  var y:=.153+.037*line
  var begin:=lerpf(-.071,.158,line/9.)
  var end:=.18+.012*sin(PI*line/9.)
  for i in 7:
   var x:=begin+.039*i+.018*(line%2)
   if x>end:break
   var at:=Vector3(x,y,.059-.18*y-.076*x)
   var index:int=part.points.size()
   for j in 6:
    part.points.append(at+Vector3.RIGHT.rotated(slope,TAU*j/6.)*.0168)
    part.normals.append(slope)
    part.colours.append(Color("54210f") if j>=3 else Color("2b150e"))
    if j>1:part.indices.append_array(PackedInt32Array([index,index+j,index+j-1]))

static func _axle(part,front:float):
 var axis:=Vector3(.095,.18,1.).normalized()*front
 var center:=Vector3(.032,.054,0)
 var rings:=[]
 var offset:=.052 if front>0 else .176
 var radius:=1. if front>0 else .86
 for r in [[-.068,.104,SEAL],[.004,.12,SEAL],[.017,.119,SEAL],
  [.018,.107,COPPER],[.035,.107,BRASS],[.044,.098,CHAMFER],
  [.046,.086,BRASS],[.039,.079,COPPER],[.032,.076,SEAL],
  [.033,.062,SEAL],[.045,.055,CHAMFER],[.046,.044,BRASS],[.046,0.,BRASS]]:
  var at:Vector3=center+axis*(offset+r[0])
  rings.append([at.x,at.y,at.z,r[1]*radius,r[1]*radius,r[2]])
 part.loft(rings,BRASS,24,axis)
 var mid:=center+axis*(offset+.046)
 part.pipe(mid-axis*.003,mid+axis*.003,.027,COPPER,.025,6)

static func _horn(hull,lamps,s:float):
 # Tilt the turned brass socket and its retaining screws together.
 var center:=Vector3(.31*s,.582,.358)
 var axis:=Vector3(.356*s,1.,-.206).normalized()
 var socket:=[]
 for r in [[-.09,.155,SEAL],[.015,.174,SEAL],[.024,.18,COPPER],
  [.042,.18,CHAMFER],[.052,.167,BRASS],[.059,.156,COPPER],
  [.065,.155,BRASS],[.195,.15,BRASS],[.201,.151,COPPER],
  [.209,.158,BRASS],[.218,.158,CHAMFER],[.227,.15,BRASS],
  [.227,.13,SEAL],[.222,.112,SEAL]]:
  var at:Vector3=center+axis*r[0]
  socket.append([at.x,at.y,at.z,r[1],r[1],r[2]])
 hull.loft(socket,BRASS,24,axis)
 for i in 5:
  var d:=Vector3.BACK.slide(axis).normalized().rotated(axis,i*TAU/5.)
  var at:Vector3=center+axis*.113+d*.15
  hull.pipe(at-d*.008,at+d*.009,.018,COPPER,.017,8)
  hull.pipe(at+d*.006,at+d*.012,.011,CHAMFER,.01,8)
 var base:=center+axis*.215
 var end:=Vector3(.239*s,1.412,.249)
 var p:=base+Vector3(.148*s,.292,-.058)
 var q:=Vector3(.418*s,1.327,.254)
 # Round sections normal to the arch keep the illuminated tips visible
 # from below and in profile. Both materials meet on the same section.
 for part in [hull,lamps]:
  var start:int=part.points.size()
  var first:=0 if part==hull else 10
  var last:=10 if part==hull else 21
  for i in range(first,last+1):
   var t:=i/21.
   var at:=base.bezier_interpolate(p,q,end,t)
   var tangent:=base.bezier_derivative(p,q,end,t)
   var u:=tangent.cross(Vector3.BACK).normalized()
   var v:=tangent.normalized().cross(u)
   var r:=.127*pow(1.-t*t,1.18)+.003
   var tint:=INK.lerp(Color("11dcb6"),smoothstep(.476,.843,t))
   tint=tint.lerp(Color("e0ffce"),smoothstep(.765,.988,t))
   for j in 20:
    var d:=u*cos(TAU*j/20.)+v*sin(TAU*j/20.)
    part.points.append(at+d*r)
    part.normals.append((d+tangent.normalized()*(.313*t)).normalized())
    part.colours.append(tint)
    if i>first:
     var k:=start+(i-first)*20+j
     var l:=start+(i-first)*20+(j+1)%20
     part.indices.append_array(PackedInt32Array([k-20,k,l-20,l-20,k,l]))
