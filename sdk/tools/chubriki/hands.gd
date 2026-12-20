# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Gloves use the wrist in the same bind pose for every jacket. Held pieces are
## skinned with them; a decorated character can still be seated empty-handed.
func finger(path:PackedVector3Array,r:float) -> void:
 var line:=spline(path,3)
 hose(line,[r*.85,r,r*.96,r*.83],9)
 ell(line[-1],Vector3.ONE*r*.83,Basis.IDENTITY,10)

func open_hand(s:float) -> void:
 var w:=Vector3(167.*s,337.,35.)
 paint(SKIN)
 ell(w+Vector3(4.*s,-19,5), Vector3(28,40,34),Basis(X,-.21),18)
 for j in 4:
  var z:=28.-j*14.8
  var l:float=[65.,72.,70.,60.][j]
  var p:=w+Vector3(3.*s,-31,z)
  finger([p,w+Vector3(s*1.,-l*.78,z+4.),w+Vector3(-s*11.,-l,z+6.)],9.7-j*.32)
 finger([w+Vector3(-4.*s,-9,19),w+Vector3(-15.*s,-23,36),w+Vector3(-19.*s,-40,36)],13.)

func clasp(s:float) -> void:
 var w:=Vector3(167.*s,337.,35.)
 paint(SKIN)
 ell(w+Vector3(-16.*s,-3.,17.),Vector3(26,36,34),Basis(U,-.35*s),20)
 for j in 4:
  var y:=16.-j*14.6
  var t:float=[.0,6.,2.,-6.][j]
  finger([w+Vector3(-s*13.,y,26),w+Vector3(-s*20.,y,49),
   w+Vector3(-s*(36.+t),y+1.,72.)],10.-j*.35)
 finger([w+Vector3(-s*23.,17.,14),w+Vector3(-s*40.,26.,18.),w+Vector3(-s*54.,27.,25.)],13.)

func bloom(p:Vector3,b:Basis,r:float) -> void:
 paint(BLOOM,WEAVE)
 for i in 5:
  var a:=b*Basis(Z,TAU*i/5.)
  ell(p+a.y*r*.59,Vector3(r*.39,r*.63,r*.215),a*Basis(X,.17),10)
 paint(EDGE,PLAIN)
 ell(p+b.z*r*.31,Vector3.ONE*r*.32,Basis.IDENTITY,12)

func seedling() -> void:
 bind(2)
 var p:=Vector3(0,395,185)
 paint(CLAY,TERRA)
 for k in [[0,.1,.61],[0,52,.72],[3,57,.92],[10,58,1.],[18,59,1.],[22,57,.87],[30,58,.95],[89,70,1.],[94,70,.83],
   [97,75,.96],[100,77,1.],[115,77,1.],[118,75,1.12],[119,68,1.06],[117,65,.92],[105,64,.78],[77,56,.67],[75,.1,.6]]:
  var y:float=k[0]
  var r:float=k[1]
  ring(p+U*y,X*r,Z*r,32,1.,k[2])
  if not is_zero_approx(y) or r>1:join(32)
 paint(LINEN,TERRA)
 for line in [[25.,58.],[37.,60.],[81.,69.],[102.,77.],[114.,77.]]:
  hoop(p+U*line[0],X*line[1],Z*line[1],1.66,44,1.,5)
 var rim:=PackedVector3Array()
 for j in 72:
  var t:=TAU*j/72.
  var r:=64.7+3.1*cos(t*8.)
  rim.append(p+Vector3(sin(t)*r,59.+13.*cos(t*8.),cos(t)*r))
 hose(rim,[1.9],5,true)
 for j in 16:
  var d:=Vector3(sin(TAU*j/16.),0,cos(TAU*j/16.))
  ell(p+d*77.+U*108.,Vector3.ONE*2.,Basis.IDENTITY,8)
 paint(EARTH,TERRA)
 ell(p+U*105.,Vector3(65,8,65),Basis.IDENTITY,24)
 for j in 34:
  var a:=j*2.41
  var d:=Vector3(sin(a),0,cos(a))
  paint(DARK if j%5 else SAND,TERRA)
  ell(p+d*sqrt(j+1.)*9.5+U*111.,Vector3(4,3,4),Basis.IDENTITY,6)
 p+=U*98.
 paint(INK,HIDE)
 hose(spline([p,p+Vector3(6.,52.,2.),p+Vector3(-5.,106.,0),p+Vector3(-21.,136.,3.)]),[5.4,4.1,3.1,2.2],9)
 for j in 7:
  var a:=.83+j*2.39
  var anchor:=p+U*(24.+j*14.)
  var len:=86.-j*4.
  var direction:=Vector3(sin(a),.35,cos(a)).normalized()
  var across:=direction.cross(U).normalized()
  paint(LEAF if j%3 else SEED)
  for i in 10:
   var t:=i/9.
   var middle:=anchor+direction*t*len+U*18.*sin(t*PI)
   var breadth:=.05+20.*pow(sin(t*PI),.81)
   vertex(middle-across*breadth+U*3., Vector2(20.,32.*t),1.22)
   vertex(middle-U*2., Vector2(0.,32.*t),.85)
   vertex(middle+across*breadth+U*4., Vector2(-20.,32.*t),1.11)
   if i:join(3,false)
  paint(SEED)
  thread(spline([anchor,anchor+direction*.51*len+U*16.,anchor+direction*len]),.9,5)
 bloom(p+Vector3(-22,138,3),Basis(X,-.34),24.)
 bloom(p+Vector3(38,96,11),Basis(U,.67)*Basis(X,-.62),18.)
 bloom(p+Vector3(12,82,42),Basis(U,.23),10.)

func card() -> void:
 var w:=RIG.rest(12)*1000.
 paint(SKIN)
 ell(w+Vector3(22.,0,7.),Vector3(40,30,31),Basis(Z,.19),18)
 for j in 3:
  var p:=w+Vector3(26,2-j*11.,19.)
  finger([p,p+Vector3(28,3.,6.),p+Vector3(31,13.,5.)],10.)
 finger([w+Vector3(21.,6.,-7.),w+Vector3(46.,18.,2.),w+Vector3(64.,24.,3.)],11.)
 # Clipped corners, border, miniature steam ferry, inspection punches.
 var b:=Basis(U,-.28)*Basis(X,-.37)*Basis(Z,-.11)
 var center:=w+Vector3(101.,11.,21.)
 paint(LINEN,WEAVE)
 slab(center,Vector3(52.,31.,1.4),b,.22,20)
 paint(INK)
 hoop(center+b.z*1.56,b.x*45.,b.y*25.,.68,32,.25,6)
 for part in [[0,3,17,3],[-1,9,10,3],[3,14,2,3],[-5,-6,24,1],[-9,-11,21,1]]:
  slab(center+b*Vector3(part[0],part[1],1.8),Vector3(part[2],part[3],.24),b,.28,10)
 for i in 7:ell(center+b*Vector3(32.,(i-3)*6.,1.9),Vector3(1.,1.,.25),b,8)
 paint(SKIN)
 finger([w+Vector3(0,12,19),w+Vector3(24,23,27),w+Vector3(54,22,29)],13.)

func suitcase() -> void:
 var w:=RIG.rest(12)*1000.
 paint(SKIN)
 ell(w+Vector3(6.,-21.,3.),Vector3(31,36,38),Basis.IDENTITY,18)
 for j in 4:
  var z:=25.-j*15.
  finger([w+Vector3(18.,-21.,z),w+Vector3(14.,-50.,z),w+Vector3(-6.,-57.,z),
   w+Vector3(-16.,-43.,z)],10.)
 finger([w+Vector3(-4.,-10.,19.),w+Vector3(-18.,-25.,29.),w+Vector3(-18.,-41.,26.)],12.)
 var b:=Basis(U,1.18)
 var p:=w+Vector3(7.,-147.,2.)
 paint(DARK,HIDE)
 hose(spline([p+b*Vector3(-50,78,0),p+b*Vector3(-40,102,0),p+b*Vector3(0,105,0),p+b*Vector3(40,102,0),p+b*Vector3(50,78,0)]),[8.],9)
 paint(LEATHER,HIDE,1.16)
 slab(p,Vector3(119,78,52),b,.26,28)
 paint(DARK,HIDE)
 for s in [-1.,1.]:
  hoop(p+b.z*s*42.,b.x*117.,U*78.,3.1,36,.27)
  hoop(p+b.x*s*73.,b.z*52.,U*78.,6.7,28,.3)
 for d in [1.,-1.]:
  for s in [-1.,1.]:
   var q:Vector3=p+b.x*s*73.
   paint(GOLD,ALLOY)
   hoop(q+b.z*d*59.+U*23.,b.x*11.,U*15.,2.5,16,.34)
   stud(q+b.z*d*58.+U*22.,3.6,b)
   for h in [-1.,1.]:
    var corner:=p+b*Vector3(106.*s,h*65.,39.*d)
    paint(GOLD,ALLOY)
    slab(corner,Vector3(15,16,15),b,.51,14)
    stud(corner+b.z*d*15.,2.8,b)
  paint(CORD,HIDE)
  var seam:=PackedVector3Array()
  for i in 55:
   var a:=TAU*i/54.
   seam.append(p+b*Vector3(sc(sin(a),.34)*104.,sc(cos(a),.34)*62.,d*52.25))
  sew(seam,.73)

func hands(hold:String) -> void:
 for s in [1.,-1.]:
  bind(12 if s>0 else 15)
  if hold=="sprout":clasp(s)
  elif hold=="ticket" and s>0:card()
  elif hold=="case" and s>0:suitcase()
  else:open_hand(s)
 if hold=="sprout":seedling()
# Bread on its way to the canal café. The tray is attached to Chest, exactly
# like the wrist targets in Idle_Carry and Walk_Carry. One skinned surface.
func bread() -> void:
 bind(2)
 var p:=Vector3(0.,406.,208.)
 paint(CLAY,TERRA,.58)
 slab(p,Vector3(144,14,92),Basis.IDENTITY,.32,28)
 # Tapered willow courses with a gently woven lip and four staves.
 for j in 10:
  var level:=p+U*(7.+10.7*j)
  paint(CORD,WEAVE,.82+.075*(j%2))
  hoop(level,X*(138.+1.36*j),Z*(86.+1.03*j),6.2,36,.38,6)
 for s in [-1.,1.]:
  for k in [-1.,1.]:
   paint(SAND,WEAVE)
   thread([p+Vector3(103.*s,1.,78.*k),p+Vector3(107.*s,117.,90.*k)],8.,8)
   paint(CORD,WEAVE)
   hoop(p+Vector3(107.*s,109.,92.*k),X*7.,U*9.,3.,10,.5,5)
  # A folded kitchen cloth tucked into each end.
  paint(LINEN,WEAVE)
  slab(p+Vector3(140.*s,107.,2.),Vector3(22.,12.,54.),Basis(U,s*.07),.42,16)
  paint(TRIM,WEAVE)
  for k in [-1.,1.]:
   thread([p+Vector3(156.*s,114.,25.*k),p+Vector3(124.*s,117.,27.*k)],2.)
 paint(SAND,WEAVE)
 hoop(p+U*113.,X*151.,Z*97.,7.3,36,.38,7)
 paint(LINEN,WEAVE,1.03)
 slab(p+Vector3(0,102,0),Vector3(145,11,94),Basis.IDENTITY,.37,28)
 # Shiny loaves, cut crust, toasted ends and scatter of flour.
 for j in 3:
  var basis:=Basis(U,(j-1.)*.083)*Basis(X,-.12+.165*j)
  var loaf:=p+Vector3((j-1.)*83.,119.+4.*j,3.*(j%2))
  paint(CORD,WEAVE,.96+j*.065)
  ell(loaf,Vector3(41,37,85),basis,22,.82)
  for k in 3:
   var cut:=loaf+basis*Vector3(0.,35.-absf(k-1.)*5.,42.*(k-1))
   var slash:=basis*Basis(X,(k-1.)*.27)*Basis(U,.4)
   paint(CLAY,TERRA,.68)
   ell(cut,Vector3(28,4,8),slash,12)
   paint(LINEN,WEAVE,.95)
   ell(cut+slash.y*2.,Vector3(24,4.2,6),slash,12)
