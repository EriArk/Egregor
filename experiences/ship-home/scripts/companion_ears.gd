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
 for side in [-1.,1.]:
  var s:float=side
  var hinge:=Node3D.new()
  hinge.name="PortEar" if s<0 else "StarboardEar"
  hinge.position=Vector3(.786*s,.343,.14)
  head.add_child(hinge)
  ears.append(hinge)
  hinge.scale=Vector3(1.116,1.03,1.)
  var dish:=Cast.new()
  _dish(dish,s)
  _grille(dish,s)
  _axle(dish,s,1.)
  _axle(dish,s,-1.)
  dish.draw_on(hinge,"Receiver",metal)
  _horn(hull,lamps,s)

static func _dish(part,s:float):
 # A single rolled shell. Its section runs from the back of the dish over
 # the graphite rim and down through a ceramic insert to a copper well.
 var edge:=PackedVector2Array()
 var a:=Vector2(.396,.992)
 var b:=Vector2(-.293,.255)
 var c:=Vector2(-.051,-.271)
 var d:=Vector2(.415,.542)
 var curves:=[
  [a,Vector2(.32,1.017),Vector2(-.231,.668),b],
  [b,Vector2(-.351,-.053),Vector2(-.173,-.245),c],
  [c,Vector2(.121,-.248),Vector2(.39,.055),d],
  [d,Vector2(.475,.772),Vector2(.467,.953),a]]
 for arc in curves:
  for i in 10:
   var from:Vector2=arc[0]
   edge.append(from.bezier_interpolate(arc[1],arc[2],arc[3],i*.1))
 if s<0:edge.reverse()
 var section:=[
  [.001,-.174,INK],[.34,-.16,INK],[.68,-.121,INK],[.88,-.072,INK],
  [.972,-.021,INK],[1.,.026,INK],[.99,.063,INK],
  [.951,.108,CHAMFER],[.89,.135,IVORY],[.838,.139,IVORY],[.819,.122,IVORY],
  [.81,.106,IVORY],[.795,.106,CHAMFER],[.787,.119,IVORY],
  [.772,.128,IVORY],[.748,.134,IVORY],[.62,.13,IVORY],
  [.569,.12,IVORY],[.555,.111,BRASS],[.548,.099,COPPER],
  [.537,.092,SEAL],[.531,.088,COPPER],[.495,.081,BRASS],
  [.45,.057,BRASS],[.318,.057,COPPER],[.001,.057,COPPER]]
 var first:int=part.points.size()
 var n:=edge.size()
 for k in section.size():
  var r:Array=section[k]
  for i in n:
   var uv:=Vector2(.012,.135).lerp(edge[i],r[0])
   var v:=Vector3(uv.x*s,uv.y,r[1]-.18*uv.y-.076*uv.x)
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
static func _grille(part,s:float):
 var slope:=Vector3(.076*s,.18,1.).normalized()
 for line in range(10):
  var y:=.179+.0355*line
  var begin:=lerpf(-.071,.158,line/9.)
  var end:=.18+.012*sin(PI*line/9.)
  for i in 7:
   var x:=begin+.039*i+.018*(line%2)
   if x>end:break
   var at:=Vector3(x*s,y,.059-.18*y-.076*x)
   var index:int=part.points.size()
   for j in 6:
    part.points.append(at+Vector3.RIGHT.rotated(slope,TAU*j/6.)*.014)
    part.normals.append(slope)
    part.colours.append(Color("422021"))
    if j>1:part.indices.append_array(PackedInt32Array([index,index+j,index+j-1]))

static func _axle(part,s:float,front:float):
 var axis:=Vector3(.095*s,.18,1.).normalized()*front
 var center:=Vector3(.032*s,.054,0)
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
 var center:=Vector3(.31*s,.624,.24)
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
 var end:=Vector3(.233*s,1.409,-.107)
 var p:=base+Vector3(.123*s,.275,-.055)
 var q:=Vector3(.45*s,1.276,.046)
 var stations:=[]
 for i in 19:
  var t:=i/18.
  var at:=base.bezier_interpolate(p,q,end,t)
  var r:=.126*(1.-pow(t,1.68))+.002
  var tint:=INK.lerp(Color("1dc8b8"),smoothstep(.53,.892,t))
  tint=tint.lerp(Color("c7ffec"),smoothstep(.875,1.,t))
  stations.append([at.x,at.y,at.z,r,r,tint])
 hull.loft(stations.slice(0,12),INK,20,Vector3.UP)
 lamps.loft(stations.slice(11),INK,20,Vector3.UP)
