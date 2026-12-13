# SPDX-License-Identifier: GPL-3.0-or-later
extends "formation_mesh.gd"
## The civic masonry and the shear above it use separate frames. Spans,
## entrances and interior floors always retain the validated street axes.
const City=preload("res://scripts/city_formation.gd")
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const INK:=Color("182336")
const SLATE:=Color("37405b")
const BRONZE:=Color("ba854d")
const STYLES:={
 "prism":["e9e0ce","446888","69f9ff","ffca66"],
 "kiln":["be8267","583958","ffb161","70eeef"],
 "verdigris":["9dbca8","20616a","9afbd6","ffc58b"]}
var city:City
var stone:Color
var tile:Color
var glow:Color
var gold:Color
var register:Callable
var turn:float
var axis:Vector3

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,solid:=false,shine:=0.) -> void:
 var start:=count
 for p in [a,b,c,d]:vertex(p,tint,Vector2(0.,shine))
 for i in [0,1,2,0,2,3]:pen.add_index(start+i)
 if solid:faces.append_array(PackedVector3Array([a,b,c,a,c,d]))

func block(p:Vector3,size:Vector3,color:Color,solid:=false,shine:=0.,basis:=Basis.IDENTITY) -> void:
 var x:=basis.x*size.x*.5;var y:=basis.y*size.y*.5;var z:=basis.z*size.z*.5
 var foot:=p-y;var start:=count
 var outline:=PackedVector3Array([foot-x-z,foot+x-z,foot+x+z,foot-x+z])
 var top:=PackedVector3Array()
 for v in outline:top.append(v+2.*y)
 var uv:=Vector2(0.,shine)
 for v in outline:vertex(v,color.darkened(.19),uv)
 for v in top:vertex(v,color,uv)
 join_rows(outline,top,true,solid)
 for i in [0,1,2,0,2,3,4,6,5,4,7,6]:pen.add_index(start+i)
 if solid:
  for i in [0,1,2,0,2,3]:faces.append(outline[i])
  for i in [0,2,1,0,3,2]:faces.append(top[i])

func rod(a:Vector3,b:Vector3,width:float,height:float,c:Color,solid:=false,shine:=0.) -> void:
 var dir:=a.direction_to(b)
 var side:=U.cross(dir).normalized()
 if side.length_squared()<.01:side=X
 block((a+b)*.5,Vector3(width,height,a.distance_to(b)),c,solid,shine,Basis(side,dir.cross(side).normalized(),dir))

# Tapered, offset cross sections keep the silhouette fractured at any scale.
func spire(p:Vector3,h:float,r:float,lean:Vector3,tint:Color,bright:=false) -> void:
 var n:=5 if city.motif=="kiln" else 8
 var old:=PackedVector3Array()
 for k in 6:
  var t:float=[0.,.12,.16,.68,.92,1.][k]
  var size:float=[1.,.96,.74,.69,.49,.009][k]*r
  var row:=PackedVector3Array()
  for j in n:
   var v:=p+U*t*h+lean*t*t+fan(TAU*j/n+turn*t)*size
   row.append(v)
   var tone:=tint.darkened(.24*(1.-t)+.13*cos(TAU*j/n))
   if k in [1,4]:tone=BRONZE
   if bright and k>=4:tone=glow
   vertex(v,tone,Vector2(0.,.62 if bright and k>=4 else 0.))
  join_rows(old,row,true,false);old=row
 if h>4.:
  for j in range(0,n,2):
   var a:=TAU*j/n
   var base:=p+U*h*.20+lean*.04+fan(a+turn*.2)*r*.745
   var end:=p+U*h*.68+lean*.462+fan(a+turn*.68)*r*.7
   rod(base,end,.12,.09,gold if bright else BRONZE,false,.63 if bright else .12)

func arc(center:Vector3,right:Vector3,up:Vector3,r:float,start:float,end:float,thickness:float,c:Color,shine:=0.) -> void:
 var n:=maxi(5,ceili(absf(end-start)*6.))
 var points:=[];var sizes:=[]
 for i in n+1:
  var a:=lerpf(start,end,float(i)/n)
  points.append(center+r*(right*cos(a)+up*sin(a)));sizes.append(thickness)
 tube(points,sizes,c,c,6,shine)

func street(p:Vector3,q:Vector3,width:float,rails:bool,broken:=false) -> void:
 var d:=p.direction_to(q)
 var w:=d.cross(U).normalized()
 var half:=width*.5
 var h:=U*.48
 var a:=p-w*half;var b:=p+w*half;var c:=q-w*half;var e:=q+w*half
 quad(a,b,e,c,stone.lerp(tile,.40),true)
 quad(a-h,c-h,e-h,b-h,INK,true)
 quad(a,a-h,b-h,b,SLATE,true);quad(c,c-h,e-h,e,SLATE,true)
 for s:float in [-1.,1.]:
  var edge:=w*s*half
  quad(p+edge,q+edge,q+edge-h,p+edge-h,tile,true)
  var at:=edge*.84+U*.019
  rod(p+at,q+at,.09,.027,glow if not broken else gold,false,.88)
  rod(p+edge-h*.65,q+edge-h*.65,.21,.23,BRONZE)
  if rails:
   var n:=maxi(1,ceili(p.distance_to(q)/5.))
   for i in range(1,n):
    var post:=p.lerp(q,float(i)/n)+edge
    block(post+U*.49,Vector3(.19,1.13,.19),INK)
    block(post+U*1.09,Vector3(.21,.13,.21),glow,false,.76)
   rod(p+edge+U*.89,q+edge+U*.89,.14,.12,BRONZE,true)
 var count_steps:=floori(p.distance_to(q)/2.1)
 for i in range(1,count_steps):
  var at:=p.lerp(q,float(i)/count_steps)+U*.013
  rod(at-w*width*.34,at+w*width*.34,.043,.019,tile)
 if broken:
  for j in 5:
   var v:=q+w*(j-2)*.53-U*.27
   rod(v,v+d*random.randf_range(.29,1.42)-U*random.randf_range(.14,1.1),.15,.18,BRONZE)
  rod(q-w*half+U*.07,q+w*half+U*.07,.13,.12,gold,false,1.)
 var extent:=(q-p).abs()+Vector3(width,1.,width)
 register.call((q+p)*.5,extent)

func foundation(cell:Vector2i,p:Vector3) -> void:
 var width:=city.HALF*2.
 block(p-U*.68,Vector3(width,1.36,width),SLATE,true)
 block(p-U*1.45,Vector3(width+.13,.23,width+.13),BRONZE)
 block(p-U*2.28,Vector3(width-.92,1.57,width-.92),INK)
 # A broken keystone hanging under each street block.
 spire(p-U*2.8,-random.randf_range(7.,14.),7.1,axis*3.,tile)
 for j in 3:
  var shift:=Basis(U,turn+j*.44)
  var lower:=p-U*(3.4+2.7*j)
  block(lower,Vector3(13.-j*1.6,1.2,12.-j*1.9),tile,false,0.,shift)
  block(lower-U*.75,Vector3(12.7-j*1.6,.19,11.7-j*1.9),BRONZE,false,0.,shift)
 if city.motif=="verdigris":
  for i in 9:
   var start:=p+X*(i-4)*1.64-U*1.7+Z*7.9
   var end:=start-U*(4.2+4.*random.randf())
   rod(start,end,.085,.085,tile)
   spire(end,-1.48,.21,Z*.25,glow,true)
 var open:Array=city.gates[city.lots[cell]]
 for i in 4:
  var dir:Vector3=[X,Z,-X,-Z][i]
  var w:=dir.cross(U)
  var edge:=p+dir*city.HALF
  var material:=stone.lerp(tile,.36)
  var inner:=p+dir*.16+U*.012
  quad(inner-w*.16,edge-w*city.HALF+U*.012,edge+w*city.HALF+U*.012,inner+w*.16,material)
  if absi(cell.x)!=1 or cell.y!=1:
   for j:float in [1.,2.]:
    var at:=p+dir*(j*2.63)+U*.03
    rod(at-w*j*2.5,at+w*j*2.5,.09,.022,BRONZE)
  for side:float in [-1.,1.]:
   var border:=edge+w*side*7.6
   rod(border-U*1.6,border-dir*.55-U*random.randf_range(4.,9.),.75,.68,BRONZE)
   if absi(cell.x)==1 and cell.y==1:continue
   var start:=edge+w*side*(2.45 if dir in open else 0.)
   rod(start+U*.36,border+U*.36,.47,.72,tile,true)
   rod(start+U*.78,border+U*.78,.5,.12,BRONZE)
   if dir in open:
    rod(start-dir*.38+U*.047,start-dir*5.4+U*.047,.083,.04,glow,false,.46)
    block(start+U*.89,Vector3(.31,.16,.31),glow,false,1.)
 register.call(p-U*6.,Vector3(16.,14.,16.))

func arch(p:Vector3,along:Vector3,r:float,h:float,broken:bool) -> void:
 # Unequal springers and a missing keystone are deliberate.
 var cross_axis:=along.cross(U)
 for sign_x:float in [-1.,1.]:
  var foot:=p+along*r*sign_x
  var end:=foot+U*h+cross_axis*h*.21
  rod(foot,end,.78,.72,tile,true)
  rod(foot-along*.43*sign_x,end-along*.43*sign_x,.12,.13,gold,false,.57)
  block(foot+U*.35,Vector3(1.24,.8,1.2),BRONZE)
  var sweep:float=(1.41 if sign_x>0 else .85) if broken else PI*.505
  var center:=p+U*h+cross_axis*h*.21
  arc(center,along*sign_x,U,r,0.,sweep,.42,stone)
  arc(center,along*sign_x,U,r-.48,0.,sweep,.085,glow,.81)

# A flight of steps torn upwards, turning through its own vertical plane.
# It has no street sockets and never appears as a through route.
func procession(p:Vector3,side:float) -> void:
 var center:=p+X*side*7.+U*15.+Z*4.
 var previous:Vector3
 for i in 37:
  var a:=float(i)*.102-1.44
  var point:=center+Vector3(side*(cos(a)*11.-a*1.73),sin(a)*10.2,a*3.6)
  var frame:=Basis(Z,a*side)*Basis(X,a*.72)
  if i not in [6,17,18,19,32]:
   var shift:=U*(.43 if i%7==0 else .0)
   block(point+shift,Vector3(.44,.79,5.94),stone,false,0.,frame)
   block(point+shift+frame.z*2.31,Vector3(.47,.84,.32),glow,false,.58,frame)
   block(point+shift-frame.z*2.31,Vector3(.47,.84,.32),BRONZE,false,0.,frame)
  if i>0 and i not in [17,18,19,20]:rod(previous,point,.21,.29,tile)
  previous=point
 register.call(center+X*side*4.,Vector3(22.,25.,23.))

func ruin(cell:Vector2i,p:Vector3) -> void:
 var rng:=city.sample("kink/%s"%cell)
 var rise:=10.+rng*26.
 var tilt:=Vector3(rng-.46,0.,.28-rng*.28)*rise*.56
 var cant:=Vector3(0.,0.,-1.) if cell.y==0 else Z
 for side:float in [-1.,1.]:
  var base:=p+X*5.57*side
  var high:=rise*(1. if side<0 else .74)
  for pair:float in [-1.,1.]:
   var foot:=base+cant*5.4*pair
   var shear:=tilt+X*side*2.
   var h:=high*(1. if pair>0 else .56)
   spire(foot,h,1.62,shear,tile if pair<0 else stone,pair>0)
   block(foot+U*1.75,Vector3(2.45,3.5,2.45),tile,true)
   if pair>0 and city.motif=="kiln":
    for k in 3:
     var c:=foot+U*(h*.62+k*1.4)+shear*.47
     block(c,Vector3(3.85-k*.58,.41,3.85-k*.58),BRONZE,false,0.,Basis(U,k*.21))
   elif pair>0:
    arc(foot+U*h*.61+shear*.4,X,U,2.9,PI*.08,PI*.9,.15,gold,.44)
  rod(base-cant*5.4+U*4.8,base+cant*5.4+U*5.6,.83,1.19,stone)
  # Torn masonry never crosses a street socket.
  for i in range(5):
   var v:=base+cant*(i-2)*1.38
   var h:=random.randf_range(.28,2.68)
   if absi(i-2)<2:continue
   block(v+U*h*.5,Vector3(1.57,h,1.3),SLATE,true)
 if rng>.51 or cell.x==0:
  var hand:float=-1. if cell.x<0 else 1.
  fold(p+X*hand*5.1+U*6.,hand,rise,city.sample("inversion/%s"%cell)*2.-1.)
 if rng<.59:splinters(p+U*rise*.65,6.,9)
 arch(p+Z*3.45,X,4.04,5.,true)
 register.call(p+U*rise*.51,Vector3(17.+2.*absf(tilt.x),rise+6.,20.+tilt.z*2.))

func facade(p:Vector3,normal:Vector3,door:bool) -> void:
 var across:=normal.cross(U)
 var center:=p+normal*city.TOWER
 for s:float in [-1.,1.]:
  var post:=center+across*s*2.14
  rod(post,post+U*4.7,.67,.69,stone,true)
  rod(post+normal*.38+U*.37,post+normal*.38+U*4.25,.092,.086,gold,false,.56)
  var rim:=center+across*s*6.74
  rod(post+U*.61,rim+U*.61,.6,1.22,tile,true)
  rod(post+U*1.25,rim+U*1.25,.72,.14,BRONZE)
  for i in range(1,4):
   var edge:=post.lerp(rim,i*.25)
   rod(edge+U*1.28,edge+U*4.27,.13,.12,BRONZE,true)
 rod(center+U*4.15-across*6.8,center+U*4.15+across*6.8,.84,.87,tile,true)
 if door:
  arc(center+U*1.87,across,U,2.14,0.,PI,.27,BRONZE)
  arc(center+U*1.87,across,U,1.88,0.,PI,.07,glow,.72)
 else:
  rod(center+U*1.91-across*2.,center+U*1.91+across*2.,.52,3.82,tile,true)
  arc(center+U*2.2-normal*.31,across,U,1.15,0.,TAU,.08,gold,.75)

# Longitudinal ribs of a folded city wall. Crossing a fracture rotates
# the entire following section, including its broken balustrade.
func fold(p:Vector3,hand:float,reach:float,offset:float) -> void:
 var n:=20
 var offset_index:=0
 var last:=PackedVector3Array()
 var chunk:=AABB(p,Vector3.ZERO)
 var lo:=p;var hi:=p
 for i in n+1:
  var t:=float(i)/n
  var angle:=t*(1.19+.69*offset)
  var basis:=Basis(Z,angle*hand)*Basis(U,t*turn+.82*offset)
  var v:=p+Vector3(-hand*(2.8+reach*.64)*t*t,reach*sin(t*1.69),reach*.28*sin(t*2.6)*offset)
  if i>13:v+=Vector3(-hand*1.9,2.55,-2.4*offset)
  var w:=basis.x*(3.-t*1.86)
  var d:=basis.z*(4.4-t*1.57)
  var row:=PackedVector3Array([v-w-d,v+w-d,v+w+d,v-w+d])
  var color:=stone if hand<0 else tile
  var first:=count
  for j in 4:vertex(row[j],color.darkened(.17 if i%3==1 else .06))
  if i!=14:
   join_rows(last,row,true,false,offset_index)
   if i>0:
    rod(lo,row[0],.26,.24,BRONZE);rod(hi,row[1],.21,.23,glow,false,.52)
  else:
   quad(last[0],last[1],last[2],last[3],SLATE)
   quad(row[0],row[1],row[2],row[3],SLATE)
  if i%2==0:
   block(v,Vector3(w.length()*2.24,.28,d.length()*2.11),BRONZE,false,0.,basis)
   block(v+U*.34,Vector3(w.length()*2.18,.17,d.length()*2.08),INK,false,0.,basis)
  if i>1 and i<14 and i%3!=0:
   for sign_x:float in [-1.,1.]:
    var inset:=v+d*sign_x*1.018
    block(inset,Vector3(w.length()*.93,.78,.24),INK,false,0.,basis)
    for j in range(-1,2):
     block(inset+basis.z*sign_x*.13+w*j*.21,Vector3(.13,.56,.12),gold,false,.67,basis)
  if i==n:quad(row[0],row[1],row[2],row[3],gold)
  for point in row:chunk=chunk.expand(point)
  if i%5==0 and i>0:
   register.call(chunk.get_center(),chunk.size+Vector3.ONE)
   chunk=AABB(v,Vector3.ZERO)
   for point in row:chunk=chunk.expand(point)
  offset_index=first;lo=row[0];hi=row[1];last=row

func splinters(p:Vector3,radius:float,n:int) -> void:
 for j in n:
  var a:=random.randf()*TAU
  var v:=p+fan(a)*radius*random.randf_range(.45,1.)+U*random.randf_range(.0,radius*.82)
  var size:=random.randf_range(.26,1.31)
  var basis:=Basis(fan(a),a)
  block(v,Vector3(size,size*1.63,size*.61),stone if j%3 else tile,false,0.,basis)
  if j%4==0:block(v,Vector3(size*1.07,.14,size*.69),glow,false,.87,basis)
 register.call(p+U*radius*.4,Vector3(radius*2.,radius,radius*2.))

func hall(cell:Vector2i,p:Vector3) -> void:
 var side:=cell.x
 var top:=p+U*city.STOREY
 var sockets:Array=city.gates[city.lots[cell]]
 for dir:Vector3 in [X,-X,Z,-Z]:
  facade(p,dir,dir in sockets)
  facade(top,dir,dir==-side*X)
 # Open light well along the long axis of the stair. A flat landing at
 # each end lets the same controller movement work in both directions.
 var heel:=p+X*side*city.RAMP_X-Z*city.RUN
 var head:=top+X*side*city.RAMP_X+Z*city.RUN
 street(heel,head,3.6,true)
 var limit:=city.TOWER
 var a:=city.RAMP_X-1.8;var b:=city.RAMP_X+1.8
 block(top+X*side*(a-limit)*.5-U*.14,Vector3(limit+a,.28,2.*limit),stone,true)
 block(top+X*side*(b+limit)*.5-U*.14,Vector3(limit-b,.28,2.*limit),tile,true)
 for s:float in [-1.,1.]:
  block(top+X*side*city.RAMP_X+Z*s*(limit+city.RUN)*.5-U*.14,Vector3(3.6,.28,limit-city.RUN),stone,true)
 var rail:=top+X*side*a+U*.84
 rod(rail-Z*city.RUN,rail+Z*2.47,.11,.13,BRONZE,true)
 for i in 5:
  var at:=rail+Z*(-city.RUN+i*1.8)
  rod(at-U*.84,at,.09,.09,BRONZE)
 for i in 13:
  var at:=heel.lerp(head,(i+.5)/13.)+U*.034
  rod(at-X*1.45,at+X*1.45,.043,.03,gold,false,.24)
 var roof:=top+U*4.68
 var high:=42. if side<0 else 28.
 if city.motif=="kiln":high+=11.
 if city.motif=="verdigris":high-=5.
 fold(roof+X*side*2.,side,high,side*.73)
 splinters(roof+U*(high*.85)-X*side*high*.31,8.,18)
 for t:float in [-1.,1.]:
  var foot:=p+Z*6.7*t+X*side*5.0
  var axis_in:=(U-X*side*.15).normalized()
  arc(foot-X*side*4.,X,axis_in,6.4,PI*.06,PI*.95,.55,stone)
  rod(foot-Z*t*.17,foot+U*16.+X*side*1.35,.91,.78,tile)
  rod(foot+Z*t*.86,foot+U*15.6+X*side*1.3+Z*t*.86,.11,.12,gold,false,.79)
 for s:float in [-1.,1.]:
  block(roof+X*s*4.9,Vector3(4.3,.44,14.3),tile,true)
  block(roof+Z*s*5.16,Vector3(5.5,.44,3.97),SLATE,true)
  for t:float in [-1.,1.]:
   var corner:=p+Vector3(s*6.33,0.,t*6.33)
   block(corner+U*4.77,Vector3(1.08,9.54,1.08),stone,true)
   var inclination:=Vector3(-side*4.,0.,t*2.5)
   spire(corner+U*9.,10.+t*3.+s*2.,1.02,inclination,tile,true)
 # A leaning broken crown rather than a pitched roof.
 for k in 3:
  var up:=(U+X*side*.31).normalized()
  if city.motif=="verdigris":up=(U-Z*.5).normalized()
  arc(roof+Z*(k-1)*2.63,X,up,6.45-k*.36,.15+.34*k,PI-.16,.47,stone)
  arc(roof+Z*(k-1)*2.63,X,up,5.88-k*.36,.15+.34*k,PI-.16,.083,gold,.61)
 # Coloured inlays and stacks mark the hall, leaving the central route open.
 for level in [p,top]:
  arc(level+U*.041,X,Z,1.52,0.,TAU,.036,BRONZE)
  arc(level+U*.04,X,Z,1.33,0.,TAU,.023,glow,.43)
  for t:float in [-1.,1.]:
   var at:Vector3=level-X*side*4.9+Z*t*4.5
   block(at+U*1.12,Vector3(1.56,2.24,.87),INK,true)
   for j in 6:
    block(at+U*(.22+j*.35)-Z*t*.45,Vector3(1.38,.23,.18),BRONZE if j%2 else stone)
    block(at+U*(.22+j*.35)-Z*t*.55,Vector3(.73,.05,.02),glow,false,.78)
 if side<0:
  var tablet:Vector3=city.samples["echo-script"]
  block(tablet-U*.83,Vector3(1.8,1.13,.93),tile,true)
  block(tablet+Z*.14,Vector3(1.9,1.29,.18),BRONZE)
  for k in 6:
   var v:=tablet+X*(k-2.5)*.28
   block(v,Vector3(.235,1.08,.08),INK)
   for j in 5:
    block(v-Z*.058+U*(j-2)*.18,Vector3(.074+.086*random.randf(),.08,.04),glow,false,1.)
 else:
  var bell:Vector3=city.samples["echo-chime"]
  arc(bell,X,U,1.34,0.,TAU,.08,gold,1.1)
  for j in 5:
   var at:=bell+X*(j-2)*.32
   rod(at+U*2.68,at-U*(.77-absf(j-2)*.24),.14,.14,BRONZE)
   block(at-U*(.72-absf(j-2)*.24),Vector3(.15,.11,.15),glow,false,1.25)
 register.call(p+U*11.5,Vector3(18.,24.,18.))

func remembrance(p:Vector3) -> void:
 # The broken dial is a landmark, the hovering relief its last recorded image.
 var center:=p+U*14.+Z*5.
 splinters(center+U*8.,14.,26)
 var up:=(U+X*turn*.46-Z*.21).normalized()
 var right:=Z.cross(up).normalized()
 for band in 3:
  var r:=13.-band*1.07
  var start:=.28+band*.7
  for k in 3:
   var a:=start+TAU*k/3.
   var end:=a+1.82
   arc(center,right,up,r,a,end,.44 if band==0 else .18,stone if band==0 else BRONZE)
   arc(center,right,up,r-.47,a,end,.08,glow,.83)
   for i in 6:
    var theta:=lerpf(a,end,i/6.)
    var spoke:=up*sin(theta)+right*cos(theta)
    rod(center+spoke*(r-.16),center+spoke*(r+.63),.18,.14,gold,false,.31)
 var at:Vector3=city.samples[city.ECHOES[city.motif]]
 block(at-U*1.34,Vector3(2.54,.62,2.54),INK,true)
 block(at-U*1.01,Vector3(2.72,.11,2.72),BRONZE)
 arc(at-U*.91,X,Z,.97,0.,TAU,.044,glow,1.22)
 for i in 13:
  var v:=at+fan(i*2.4)*(.22+.48*i/13.)
  var size:=.27+.57*city.sample("image/%d"%i)
  var w:=fan(i*.7)*.14
  var lift:=U*size
  var a:=count
  var uv:=Vector2(1.+i*.5,1.6)
  for point in [v-lift,v+w,v+lift,v-w,v+w.cross(U)]:
   vertex(point,glow if i%3 else gold,uv)
  for j in [0,1,4,4,1,2,2,3,4,0,4,3]:pen.add_index(a+j)
 if city.motif=="kiln":
  for j in 3:
   var axis_in:=(X+Z*(j-1)*.62).normalized()
   arc(center,axis_in,U,15.9+j*.42,-1.26,2.75,.32,BRONZE)
 else:
  arc(center,(X-Z*.46).normalized(),up,16.2,-.58,PI+.8,.21,gold,.55)
 register.call(center,Vector3(38.,38.,22.))

func build(parent:Node3D,shape:City,climate,obstacle:Callable,layer:int) -> ArrayMesh:
 city=shape;plan=city;register=obstacle
 city.frame=Node3D.new();city.frame.name="CityShard";parent.add_child(city.frame)
 var colors:Array=STYLES[city.motif]
 stone=Color(colors[0]);tile=Color(colors[1]);glow=Color(colors[2]);gold=Color(colors[3])
 random.seed=int(city.sample("ornaments")*2147483647.)
 turn=city.sample("shear")*1.6-.8
 axis=fan(turn*PI)
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 for cell:Vector2i in city.lots:
  var p:=city.node_at(cell)
  foundation(cell,p)
  if absi(cell.x)==1 and cell.y==1:hall(cell,p)
  elif cell==Vector2i(0,city.rows-1):remembrance(p)
  elif cell==Vector2i.ZERO:
   arch(p+Z*3.65,X,4.07,5.,true)
   register.call(p+U*5.,Vector3(12.,11.,14.))
  elif cell!=Vector2i(0,1):ruin(cell,p)
 for side:float in [-1.,1.]:
  var cell:=Vector2i(side*city.wing,0)
  if city.lots.has(cell) and (city.motif!="kiln" or side>0):
   procession(city.node_at(cell),side)
 for road in city.streets:
  var a:Vector3=road.start;var b:Vector3=road.end
  if road.intact:street(a,b,4.55,true)
  else:
   street(a,a.lerp(b,.22),3.78,false,true)
   street(b,b.lerp(a,.19),3.78,false,true)
 var start:Vector3=city.nodes[city.stops.entry].p
 var arrival:=city.origin-Z*city.HALF
 street(start,arrival,4.38,true)
 var n:=floori(start.distance_to(arrival)/16.)
 for j in range(1,n):
  var at:=start.lerp(arrival,float(j)/n)
  arch(at,X,2.98,3.52,j%3==0)
  spire(at-U*.49,-7.,1.91,Z*1.34,SLATE)
  register.call(at,Vector3(7.,15.,5.))
 var peak:Vector3=city.nodes[city.stops.skywalk].p
 for s in [-1,1]:
  var v:Vector3=city.nodes[city.upper[s]].p-X*s*city.TOWER
  street(v,peak,3.81,true)
 for id:String in city.samples:Target.attach(city.frame,id,city.samples[id])
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/city_shard.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("resonance",glow)
 climate.boughs=mat
 return finish_mesh(layer,mat)
