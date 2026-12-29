# SPDX-License-Identifier: GPL-3.0-or-later
extends "metalwork.gd"
## The pilot walks one uninterrupted horizontal sheet. Inlaid panels
## stay below the walker's 25 mm contact patch. No floor spans the well.
const Circuit=preload("circuit.gd")
const N:=Circuit.COUNT
const CUT:=Circuit.OPEN
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
var plan:Circuit
var solid:=PackedVector3Array()
var accent:Color
var lacquer:Color

func build(parent:Node3D,survey:Circuit,layer:int)->void:
 plan=survey
 accent=Color("ff9eb9") if plan.torn else Color("62eced")
 lacquer=Color("47364c") if plan.torn else Color("154957")
 _dock()
 _bridge()
 _walk()
 _suspend()
 var glaze:=finish(accent)
 glaze.set_shader_parameter("mounts",Vector3(plan.optic(0).x,plan.CENTRE.z,plan.receiver.z))
 node(parent,"Promenade",glaze)
 var mesh:=ConcavePolygonShape3D.new()
 mesh.backface_collision=true
 mesh.set_faces(solid)
 var body:=StaticBody3D.new()
 body.name="ObservatoryFloor";body.collision_layer=layer;body.collision_mask=0
 var owner:=body.create_shape_owner(body)
 body.shape_owner_add_shape(owner,mesh)
 for i in 3:
  var point:=plan.receiver if i==2 else plan.optic(i)
  _cylinder(body,Vector3(point.x,.79,point.z),UP,.74,1.6)
  # Camera boom and jumping capsule meet the mechanism above each foot.
  if i==2:_cylinder(body,point,Z,1.25,.34)
  elif plan.torn:_cylinder(body,point,UP.cross(plan.bearing(i)),1.24,.48)
  else:
   _cylinder(body,point-UP*.96,UP,.52,.67)
   for side:float in [-1.,1.]:
    var tine:=point+plan.fork_axis(i)*.63*side
    _cylinder(body,tine+UP*.452,UP,.18,2.32)
 parent.add_child(body)

func _cylinder(body:StaticBody3D,p:Vector3,axis:Vector3,r:float,h:float)->void:
 var owner:=body.create_shape_owner(body)
 var shape:=CylinderShape3D.new()
 shape.radius=r;shape.height=h
 body.shape_owner_add_shape(owner,shape)
 body.shape_owner_set_transform(owner,Transform3D(Basis(Quaternion(UP,axis)),p))

func _floor(a:Vector3,b:Vector3,c:Vector3)->void:
 solid.append(a)
 if (c-a).cross(b-a).y>=0.:solid.append(b);solid.append(c)
 else:solid.append(c);solid.append(b)

func _bed(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color)->void:
 _floor(a,b,c);_floor(a,c,d)
 face(a,b,c,d,UP,ink)

func _stripe(a:Vector3,b:Vector3,c:Vector3,d:Vector3,s:float,t:float,h:float,ink:Color,lit:=0.,metal:=0.)->void:
 var lift:=UP*h
 face(a.lerp(b,s)+lift,a.lerp(b,t)+lift,d.lerp(c,t)+lift,d.lerp(c,s)+lift,UP,ink,lit,metal)

func _tile(a:Vector3,b:Vector3,c:Vector3,d:Vector3,i:int)->void:
 _bed(a,b,c,d,BLACK)
 # Two separate porcelain fields, a recessed centre spine and narrow
 # brass fillets. Alternating panels catch the light at the seams.
 var left:=a.lerp(d,.019)
 var right:=b.lerp(c,.019)
 var end_r:=c.lerp(b,.019)
 var end_l:=d.lerp(a,.019)
 var enamel:=SLATE.lerp(lacquer,.25+.12*cos(i*2.47))
 for side:float in [0.,.493]:
  _stripe(left,right,end_r,end_l,.074+side,.433+side,.006,enamel,.0,.22)
  _stripe(left,right,end_r,end_l,.082+side,.092+side,.009,BLUE.lightened(.23),.0,.56)
  _stripe(left,right,end_r,end_l,.133+side,.136+side,.01,INK)
  _stripe(left,right,end_r,end_l,.391+side,.417+side,.01,SILVER,.0,.42)
 _stripe(left,right,end_r,end_l,.438,.562,.006,lacquer,.0,.54)
 _stripe(left,right,end_r,end_l,.491,.509,.009,BRASS,.12,.85)
 for u:float in [.035,.965]:
  _stripe(a,b,c,d,u-.019,u+.019,.006,BRONZE,.0,.85)
  _stripe(left,right,end_r,end_l,u-.006,u+.006,.009,accent,.72)
 if i%3==0:
  var at:=(a+b+c+d)*.25+UP*.014
  var h:=a.direction_to(b)
  var v:=a.direction_to(d)
  for sign_x:float in [-1.,1.]:
   var side:=h*sign_x
   triangle(at+v*.15,at+side*.19,at-v*.15,UP,GOLD,.51)

func _dock()->void:
 var r:=Circuit.PAD_RADIUS
 var points_n:=84
 var start:=plan.portal
 # Reserve the same exact perimeter vertices for both the joining strip
 # and the landing disk so a foot cannot snag on an invisible chord.
 for i in range(-2*CUT,points_n):
  var a:=start*(1.+float(i)/CUT) if i<0 else start+(TAU-2.*start)*i/points_n
  var b:=start*(1.+float(i+1)/CUT) if i<0 else start+(TAU-2.*start)*(i+1)/points_n
  var v:=X*sin(a)+Z*cos(a)
  var w:=X*sin(b)+Z*cos(b)
  triangle(Vector3.ZERO,v*r,w*r,UP,BLUE.lerp(INK,.31+.13*cos(i*2.4)))
  _floor(Vector3.ZERO,v*r,w*r)
  if i<0:continue
  face(v*r,w*r,w*r-UP*.56,v*r-UP*.56,(v+w).normalized(),lacquer,.0,.35)
  if i%2==0:
   var mid:=(v+w)*.5
   bar(mid*7.2+UP*.009,mid*8.5+UP*.009,.043,.012,SILVER,.08,.6)
   bar(mid*8.56+UP*.011,mid*8.81+UP*.011,.29,.01,ICE if i%6==0 else BRASS,.66)
   bar(mid*8.82-UP*.89,mid*9.02-UP*.25,.31,.17,BRASS,.0,.78)
 for s in [[3.4,.11,INK],[5.52,.16,WHITE],[5.76,.047,GOLD],[7.03,.08,INK],[8.16,.25,INK],[8.31,.056,BRASS],[8.85,.06,ICE]]:
  ring(UP*.006,s[0],s[1],s[2],.76 if s[2]==ICE else .0,.43,84)
 lathe(-UP*1.62,-UP*.54,6.7,r,INK,72,0.,.57)
 lathe(-UP*.63,-UP*.52,r+.11,r+.11,BRASS,72,.0,.8)
 lathe(-UP*2.01,-UP*1.61,4.8,6.7,BLUE,48,.0,.61,true)
 # Return medallion. Keep both approach and the pilot's first steps clear.
 var m:=plan.GATE+UP*.013
 ring(m,1.06,.11,BLACK,.0,.0,36)
 ring(m+UP*.003,1.06,.053,GREEN,.95,.0,36)
 var f:=m.direction_to(UP*.013)
 var h:=f.cross(UP)
 for s:float in [-1.,1.]:
  triangle(m+f*.61,m+h*s*.56-f*.36,m-f*.12,UP,ICE,.87)

func _bridge()->void:
 for j in 2*CUT:
  var i:=j-CUT
  var a:=plan.portal*float(i)/CUT
  var b:=plan.portal*float(i+1)/CUT
  var p:=(X*sin(a)+Z*cos(a))*plan.PAD_RADIUS
  var q:=(X*sin(b)+Z*cos(b))*plan.PAD_RADIUS
  var end:=plan.outer[posmod(i,N)]
  var next:=plan.outer[posmod(i+1,N)]
  _bed(p,q,next,end,INK)
  face(p-UP*.61,q-UP*.61,next-UP*.61,end-UP*.61,-UP,INK)
  var edge:=X*(.018 if j%2==0 else .014)
  face(p+edge+UP*.005,q-edge+UP*.005,next-edge+UP*.005,end+edge+UP*.005,UP,SLATE if j in [1,2] else BLUE,.0,.31)
  if i==-CUT or i+1==CUT:
   var left:=i==-CUT
   var start:=p if left else q
   var last:=end if left else next
   cable(start-UP*.2,last-UP*.2,1.12,.058,BRASS)
   for k in 5:
    var t:=k*.2
    var post:=start.lerp(last,t)
    _fence(post,start.lerp(last,(k+1)*.2),-X if left else X,k)
    if k>0:rod(post-UP*.4,post-UP*(.2+4.48*t*(1.-t)),.039,BRONZE)
   if left:bar(last-UP*.17,last+UP*1.03,.115,.13,BLUE,.0,.65)
 var foot:=Z*(cos(plan.portal)*plan.PAD_RADIUS)
 var width:=plan.outer[CUT].x
 for i in 10:
  var at:=foot+Z*(.45+.66*i)
  if at.z>plan.outer[0].z-.24:break
  for side:float in [-1.,1.]:
   bar(at+X*side*.4+UP*.011,at+X*side*(width-.16)+UP*.011,.045,.012,BRONZE,0.,.54)
   if i%2==1:
    triangle(at+UP*.017+Z*.21,at+UP*.017+X*side*.29-Z*.14,at+UP*.017-Z*.016,UP,GOLD,.84)

func _walk()->void:
 for i in N:
  var k:=(i+1)%N
  var a:=plan.inner[i];var b:=plan.outer[i]
  var c:=plan.outer[k];var d:=plan.inner[k]
  var ray:=(b-a+c-d).normalized()
  _tile(a,b,c,d,i)
  _fence(a,d,-ray,i)
  if i>=CUT and i<N-CUT:_fence(b,c,ray,i)
  face(a-UP*.61,d-UP*.61,c-UP*.61,b-UP*.61,-UP,INK)
  if i%4==0:
   var r:=(a+b)*.5
   bar(a-UP*.27,r-UP*1.11,.21,.19,BRONZE,0.,.72)
   bar(b-UP*.27,r-UP*1.11,.21,.19,SILVER,0.,.72)
   rod(r-UP*1.11,r-UP*(1.86+.47*sin(i)),.095,accent,.71)

func _fence(a:Vector3,b:Vector3,ray:Vector3,i:int)->void:
 var h:=UP*1.03
 solid.append_array(PackedVector3Array([a,b,b+h,a,b+h,a+h]))
 face(a,b,b-UP*.66,a-UP*.66,ray,INK,.0,.42)
 bar(a-UP*.17,b-UP*.17,.145,.17,BRASS,.0,.89)
 bar(a-UP*.43,b-UP*.43,.045,.066,accent,.78)
 rod(a+h,b+h,.059,BRASS,.0,.88)
 rod(a+UP*.43,b+UP*.43,.026,SILVER,.16,.68,5)
 bar(a-UP*.17,a+h,.115,.13,BLUE,0.,.65)
 lathe(a+UP*.82,a+UP*1.06,.096,.082,BRASS,7,.0,.91,true)
 if i%2==0:
  lathe(a+UP*.74,a+UP*.82,.081,.081,ICE,7,.91)
  lathe(a,a+UP*.22,.17,.092,BRONZE,7,.0,.77)
  # The foot of the stanchion darkens the lip directly underneath it.
  bar(a-ray*.29+UP*.012,a-ray*.05+UP*.012,.17,.01,BLACK)

func _suspend()->void:
 var anchor:=plan.CENTRE-UP*8.
 for i in 8:
  var j:=i*(N/8)
  var root:=plan.outer[j]
  var v:=plan.inner[j].direction_to(root)
  var tangent:=v.cross(UP)
  var p:=plan.inner[j]-UP*.49
  var toe:=anchor+v*3.
  cable(p,toe,2.05,.075,BRASS)
  var joint:=p.lerp(toe,.5)-UP*2.05
  bar(root-UP*.43,joint,.21,.26,INK,.0,.71)
  lathe(joint-UP*.15,joint+UP*.15,.19,.19,BRASS,8,.0,.85,true)
  if i%2==0:continue
  var height:=4.74+plan.sample("mast/"+str(i))*2.73
  var pivot:=root+v*.74+UP*.62
  var peak:=pivot+v*(1.4 if plan.torn else .38)+UP*height
  bar(root-UP*1.4,pivot,.52,.68,INK,.0,.74)
  lathe(pivot,peak,.26,.098,SILVER,8,.0,.74,true)
  for side:float in [-1.,1.]:
   var foot:=plan.outer[posmod(j+int(side)*6,N)]+v*.06
   cable(peak,foot+UP*.55,1.06,.045,BRASS)
   cable(peak-UP*.41,foot+UP*.27,1.31,.021,accent,.65)
   bar(pivot+tangent*side*.18,peak+tangent*side*.45-UP*.46,.12,.15,BRASS,.0,.88)
   if plan.torn:
    var tip:=peak+UP*.76+tangent*side*.12
    triangle(pivot+tangent*side*.3,peak+tangent*side*.88-UP*1.42,tip,v,lacquer,.15,.67)
    rod(peak+tangent*side*.88-UP*1.42,tip,.039,accent,.87)
  if not plan.torn:
   arc(peak,tangent,UP,.85,.98,BRASS,0.,TAU,28,.0,.93)
   arc(peak,tangent,UP,.67,.719,accent,0.,TAU,28,.96)
  lathe(peak-UP*.23,peak+UP*.51,.156,.018,GOLD,8,1.)
 lathe(anchor-UP*.76,anchor,2.6,3.38,INK,48,.0,.78)
 lathe(anchor,anchor+UP*.2,3.4,3.26,BRASS,48,.0,.95)
 ring(anchor+UP*.24,3.12,.15,accent,.97)
