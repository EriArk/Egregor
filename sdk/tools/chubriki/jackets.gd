# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Independent patterns for the orchard apron, ticket coat, traveller's waistcoat
## and the workshop smock. Every trim follows the same skinned surface as its panel.
const CHEST:=[
 [306,137,90], [318,135,91], [336,129,91], [352,120,87], [380,114,82], [391,108,78],
 [407,105,76], [433,112,82], [460,115,83], [480,114,82], [508,110,80], [532,106,76],
 [553,99,69], [567,90,64], [579,71,57], [585,50,50], [593,33,36]]
const SKIRT:=[
 [156,174,139], [165,173,138], [188,167,133], [218,160,126], [261,149,115],
 [297,141,106], [327,133,99], [353,128,94], [380,119,87], [407,107,78]]
var sleeve:=10
var side:=1.

func bodice_weight(v:Vector3) -> Vector3:
 if v.y<340.:
  var w:=smoothstep(345.,268.,v.y)
  return Vector3(0.,4. if v.x>0. else 7.,w*.89)
 if v.y<416.:return Vector3(0.,1.,smoothstep(340.,416.,v.y))
 return Vector3(1.,2.,smoothstep(416.,513.,v.y))

func shirt_weight(v:Vector3) -> Vector3:
 var lateral:=absf(v.x)
 if lateral<68.:return Vector3(2.,sleeve,0.)
 if v.y>491.:return Vector3(2.,sleeve,smoothstep(62.,119.,lateral))
 if v.y>389.:return Vector3(sleeve,sleeve+1,smoothstep(474.,398.,v.y))
 return Vector3(sleeve+1,sleeve+2,.22*smoothstep(365.,328.,v.y))

func fit(y:float,pattern:=CHEST) -> Vector2:
 for i in range(1,pattern.size()):
  var a:Array=pattern[i-1]
  var b:Array=pattern[i]
  if y<=b[0]:
   return Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),clampf((y-a[0])/(b[0]-a[0]),0.,1.))
 return Vector2(pattern.back()[1],pattern.back()[2])

func drape(a:float,y:float,pattern:=CHEST,offset:=0.) -> Vector3:
 var r:=fit(y,pattern)+Vector2.ONE*offset
 var fold:=sin(5.*a+y*.016)*1.25+sin(a*9.+.4+y*.01)*.55+sin(14.*a+y*.024)*.31
 if y<350.:fold*=1.+smoothstep(350.,155.,y)*2.12
 if y>550.:fold*=smoothstep(598.,550.,y)
 if y>395. and y<444.:fold+=sin((y-398.)/46.*PI)*cos(6.*a+y*.055)*1.25
 return Vector3((r.x+fold)*sin(a),y,(r.y+.86*fold)*cos(a)-1.)

func front(x:float,y:float,depth:=0.,pattern:=CHEST) -> Vector3:
 var p:=drape(asin(clampf(x/fit(y,pattern).x,-.999,.999)),y,pattern)
 return Vector3(x,y,p.z+depth)

func draw_shell(heights:Array,pattern:Array,offset:float,lapel:="",n:=48) -> void:
 for j in heights.size():
  var y:float=heights[j]
  var u:=smoothstep(413.,311.,y)
  var boot:=smoothstep(490.,594.,y)
  var seam:=0.
  var gape:=.0
  if lapel=="vest":gape=boot*.826
  if lapel=="coat" or lapel=="vest" or lapel=="worker":seam=u*.32
  for i in n+1:
   var a:=lerpf(seam+gape,TAU-seam-gape,float(i)/n)
   var next_y:=y
   if lapel=="vest":next_y+=u*clampf((1.-cos(1.8*minf(a,TAU-a)-.79))*12.,0.,24.)
   if lapel=="apron":next_y+=sin(a*4.+.23)*2.9*smoothstep(384.,158.,y)
   if lapel=="coat":next_y+=u*1.4*sin(a*3.)
   var p:=drape(a,next_y,pattern,offset)
   var hem:=.88 if j==0 else 1.
   var belt:=1.-.19*smoothstep(35.,8.,absf(y-389.))
   var soft:=1.-.20*smoothstep(530.,593.,y)
   # Soft contact underneath sleeves and the collar.
   var arms:=1.-.24*pow(absf(sin(a)),6.)*smoothstep(376.,440.,y)
   vertex(p,Vector2(a*100.,next_y),hem*belt*soft*arms)
  if j:join(n+1,false)

func line_on(y:float,offset:float,pattern:=CHEST,a0:=0.,a1:=TAU,n:=64) -> PackedVector3Array:
 var result:=PackedVector3Array()
 for i in n+1:result.append(drape(lerpf(a0,a1,float(i)/n),y,pattern,offset))
 return result

func button_row(heights:Array,dx:=0.) -> void:
 for y in heights:stud(front(dx,y,4.),6.5)

func band(min_y:float,max_y:float,d:float,depth:float,pattern:=CHEST) -> void:
 for j in 7:
  var y:float=lerpf(min_y,max_y,[.03,0.,.1,.5,.87,1.,.96][j])
  var push:float=d+depth*[.0,.7,.96,1.,.96,.7,0.][j]
  for i in 48:
   var a:=TAU*i/48
   var p:=drape(a,y,pattern,push)
   vertex(p,Vector2(100.*a,y),[.63,.79,.93,.99,1.,1.07,.77][j])
  if j:join(48)

func neckline() -> void:
 # A narrow linen stand, an open throat and a warm shadow immediately below the head.
 bind(2)
 paint(SKIN)
 ell(Vector3(0,604,-3),Vector3(41,65,39),Basis.IDENTITY,20)
 paint(SHIRT,WEAVE,.95)
 for j in 6:
  var r:float=[30.,48.,49.,50.,47.,36.][j]
  var h:float=[574.,570.,576.,596.,601.,595.][j]
  ring(Vector3(0,h,-3),X*r,Z*(r-.5),32,.91,.81+j*.032)
  if j:join(32)
 paint(CORD,WEAVE,.86)
 hoop(Vector3(0,595,-3),X*50.,Z*49.5,.86,40,.93)
 paint(CORD,WEAVE,.73)
 thread([Vector3(0,575,52),Vector3(0,586,49),Vector3(0,598,47)],1.08)

func sleeve_part(heights:Array,rad:Array,ao:Array,grip:=1.) -> void:
 var n:=24
 for j in heights.size():
  var y:float=heights[j]
  var b:=clampf((549.-y)/108.,0.,1.)
  var c:=maxf(0.,(441.-y)/104.)
  var t:=smoothstep(522.,585.,y)
  var p:=Vector3((98.+52.*b+17.*c-24.*t)*side,y-3.*t,3.*b+32.*c)
  var axis:=Vector3(-lerpf(.39,.15,c)*side,1.,-c*.32).normalized()
  var axis_x:=X.slide(axis).normalized()
  var axis_z:=axis_x.cross(axis)
  for i in n:
   var a:=TAU*i/n
   var r:float=rad[j]+grip*(.83*sin(a*4.+y*.17)+.74*sin(a*7.+y*.02))
   var q:=p+axis_x*sin(a)*r+axis_z*cos(a)*r*(1.01+.01*grip)
   vertex(q,Vector2(45.*a,y),ao[j]*(1.+(r-rad[j])*.049))
  if j:join(n)

func shirt_sleeve(style:String) -> void:
 follow(shirt_weight)
 paint(SKIN,PLAIN)
 sleeve_part([321,338,365,391,423,440,469,515,546],[27,30,32,33,34,34,33,33,29],
  [.8,.96,.99,.98,1.,.96,.96,.93,.7],0.)
 paint(COAT if style in ["purser","smock"] else SHIRT,WEAVE)
 if style=="garden":
  sleeve_part([468,475,484,506,527,552,564,576,581,583],[35,45,46,47,46,42,36,26,12,.4],
   [.72,.9,.94,1.,1.,.99,.96,.96,.92,.9])
  sleeve_part([461,460,463,469,480,484,484,481],[35,45,49,50,51,50,47,42],[.57,.85,1.,1.,1.,1.,.96,.67],.32)
  sleeve_part([340,338,342,353,369,374,375,372],[29,35,37,37,38,37,35,31],[.78,.94,1.,1.,1.,1.,1.,.8],.18)
  return
 if style=="purser":
  sleeve_part([325,342,367,398,425,438,448,474,496,527,552,565,576,581,583],
   [34,44,45,44,43,41,44,43,42,43,40,34,26,12,.5],[.6,.74,.96,.97,.98,.9,.96,.98,.98,1.,1.,.98,.95,.89,.87])
  sleeve_part([319,318,322,338,361,371,374,371],[31,47,50,50,50,50,47,42],[.57,.74,.98,1.,1.,1.,.98,.68],.25)
  paint(TRIM,WEAVE)
  sleeve_part([332,333,337,338],[49,51,51,49],[.89,1.,1.,.96],0.)
  stud(Vector3(211*side,353,46),5.4,Basis(U,1.21*side))
  return
 sleeve_part([390,402,416,422,428,441,451,461,473,486,505,521,536,553,564,575,581,583],
  [33,45,48,48,46,49,51,51,48,46,47,45,46,44,39,30,17,.5],
  [.6,.74,.9,.89,.94,.9,1.,.98,.99,.98,1.,.98,.99,.98,.98,.97,.95,.91])
 paint(SHIRT,WEAVE)
 sleeve_part([389,386,390,397,409,415,422,423,421],[35,44,48,51,51,52,51,47,44],[.68,.9,.98,1.,.97,.94,1.,1.,.87],.65)
 if style=="smock":
  paint(LEATHER,HIDE)
  sleeve_part([334,333,335,358,361,358],[31,35,36,37,36,29],[.89,.9,.99,1.,1.,.89],.0)
  stud(Vector3(190*side,346,58),4.7,Basis(U,.57*side))
func regalia(style:String) -> void:
 paint(COAT,WEAVE)
 draw_shell([310,317,324,339,353,369,384,398,411,421,439,459,481,498,527,544,559,568,574,581,587],CHEST,0., "coat")
 paint(COAT,WEAVE,1.12)
 for s in [-1.,1.]:
  var rail:=PackedVector3Array()
  for j in 11:
   var y:=310.+j*10.
   rail.append(drape(s*.285*smoothstep(413.,311.,y),y,CHEST,1.))
  thread(rail,1.72)
  paint(SHIRT,WEAVE)
  for j in rail.size():rail[j].x+=s*5.
  sew(rail,.72)
  paint(COAT,WEAVE)
 paint(COAT,WEAVE,1.13)
 thread(line_on(313.,1.,CHEST,.32,TAU-.32),2.35)
 # Reinforced placket and darts, with double stitching at the hem.
 paint(COAT,WEAVE,.80)
 for band_x in [-1.,1.]:
  var fold:=PackedVector3Array()
  var dart:=PackedVector3Array()
  for j in 14:
   var h:=411.+float(j)*12.15
   fold.append(front(11.*band_x,h,1.7))
   dart.append(front(band_x*(64.-6.*sin(j*.29)),h,1.7))
  thread(fold,.92)
  thread(dart,.66)
  paint(COAT,WEAVE,.90)
  sew(dart,.93)
  paint(COAT,WEAVE,.73)
 sew(line_on(319.,2.45,CHEST,.327,TAU-.327),.92,6.6)
 button_row([436,466,496,526])
 if style=="purser":
  paint(TRIM,WEAVE,.91)
  slab(front(0,367,5.),Vector3(21,36,4),Basis(Z,-.7))
  slab(front(80,381,-7.),Vector3(32,17,6),Basis(U,.76)*Basis(Z,-.27))
  band(374,411,-1.,6.)
  paint(TRIM,WEAVE,1.14)
  for s in [-1.,1.]:
   var p:=front(s*64.,393,6.)
   slab(p,Vector3(6,21,4.),Basis(U,s*.69))
  paint(LEATHER,HIDE)
  ell(front(0,393,7),Vector3(21,21,7))
  stud(front(0,393,11),17.2)
  return
 # Shoulder satchel for workshop hands. No held clutter during pickups.
 paint(LEATHER,HIDE)
 var strap:=PackedVector3Array()
 for i in 23:
  var x:=lerpf(-101.,72.,i/22.)
  var y:=lerpf(399.,571.,i/22.)
  strap.append(front(x,y,6.3))
 hose(strap,[14.],12,false,true,Vector3(-1,1,0).normalized(),.28,.29)
 paint(CORD,WEAVE)
 thread(strap,1.1)
 stud(front(17,513,13),8.5)
 paint(LEATHER,HIDE)
 band(372,409,.8,6.)
 var b:=Basis(U,-.87)
 var p:=front(-94,361,16)
 slab(p,Vector3(43,43,25),b,.44,20)
 paint(LEATHER,HIDE,1.27)
 slab(p+b*Vector3(0,22,22),Vector3(46,22,7),b,.37,20)
 stud(p+b*Vector3(0,11,30),6.,b)
 paint(GOLD,ALLOY)
 hoop(front(0,387,10),X*26.,U*18.,3.2,24,.3)

func waistcoat() -> void:
 paint(COAT,HERRING)
 draw_shell([308,312,318,326,343,360,375,389,403,424,446,467,481,490,498,507,520,530,545,557,566,576,581],CHEST,2.,"vest")
 for s in [-1.,1.]:
  var piping:=PackedVector3Array()
  for i in 30:
   var y:=lerpf(316.,579.,i/29.)
   var gap:=.826*smoothstep(490.,594.,y)+.285*smoothstep(413.,311.,y)
   piping.append(drape(s*gap,y,CHEST,3.2))
  paint(COAT,HERRING,.8)
  thread(piping,2.3)
  paint(CORD,WEAVE,.82)
  for i in piping.size():piping[i].x+=4.5*s
  sew(piping,.64)
  var pocket:=PackedVector3Array()
  for j in 7:pocket.append(front(s*(41.+9.*j),390.+1.8*j,4.))
  paint(COAT,HERRING,1.18)
  hose(pocket,[8.6],10,false,true,U,.36,.49)
  paint(DARK,WEAVE)
  thread(pocket,1.45)
 button_row([356,399,443,483])
 # Folded collar with a soft four-in-hand knot, fitted to the open vest.
 paint(TRIM,VELVET)
 ell(Vector3(0,550,58),Vector3(28,23,13),Basis(Z,-.065),16,.62)
 hose([Vector3(-2,548,59),Vector3(-5,530,72),Vector3(0,501,80),Vector3(2,490,83)],[12.,16.,19.,3.],14,false,true,X,.38,.46)
 for s in [-1.,1.]:
  paint(SHIRT,WEAVE,1.08)
  var left:=spline([Vector3(11*s,563,72),Vector3(22*s,582,60),Vector3(46*s,589,34)])
  var right:=spline([Vector3(39*s,534,83),Vector3(59*s,557,68),Vector3(67*s,579,36)])
  ribbon(left,right,10,4.7,s<0)
  paint(SHIRT,WEAVE,.76)
  thread(right,1.)
 # Watch chain with alternating links.
 for i in 17:
  var f:=i/16.
  var tip:=front(28.+62.*f,452.-31.*f-35.*sin(f*PI),8.)
  var h:=Vector3(.8,-.4-sin(PI/2.+f*PI)*1.4,-.42).normalized()
  var v:=h.cross(Z).normalized()
  paint(GOLD,ALLOY,1.15)
  hoop(tip,h*5.1,v.rotated(h,.98*(i%2)-.36)*2.9,1.23,10,1.,5)
 stud(front(28.,452,6.),4.7)
 stud(front(90.,421,6.),4.7,Basis(U,.78))

func apron() -> void:
 follow(bodice_weight,true)
 paint(COAT,WEAVE)
 draw_shell([155,160,166,171,183,196,215,230,248,265,281,298,320,344,357,369,384,398,407],SKIRT,1.,"apron")
 paint(COAT,WEAVE,.84)
 thread(line_on(158.,2.,SKIRT),2.2)
 paint(CORD,WEAVE,1.16)
 sew(line_on(172.,2.35,SKIRT),.86,7.)
 follow(bodice_weight)
 paint(COAT,WEAVE)
 band(381.,410.,1.,5.)
 # Front bib, soft turned edges, brass brace buttons.
 for j in 13:
  var w:=j/12.
  for i in 23:
   var t:=i/11.-1.
   var y:=398.+118.*w-3.*(1.-t*t)*w
   var p:=front(t*lerpf(88.,76.,w),y,4.6)
   vertex(p,Vector2(p.x,p.y),.94+w*.08)
  if j:join(23,false)
 for s in [-1.,1.]:
  var path:=spline([front(64.*s,496.,5.),front(70.*s,532.,3.),Vector3(71.*s,560,46),Vector3(64.*s,580,27),Vector3(60.*s,588,-1),
   Vector3(61.*s,574,-45),Vector3(37.*s,542,-73),Vector3(0.,490,-84),Vector3(-71.*s,404,-66)])
  paint(COAT,WEAVE,.96)
  hose(path,[13.],12,false,true,X,.3,.32)
  paint(CORD,WEAVE,.9)
  var stitches:=PackedVector3Array()
  for p:Vector3 in path:stitches.append(p+Vector3(s*8.,2.,signf(p.z)*3.7))
  sew(stitches,.67)
  stud(front(67*s,502,10),9.,Basis(U,.5*s))
 paint(CORD,WEAVE)
 var edge:=PackedVector3Array()
 for i in 17:edge.append(front(i*9.-72.,507.,5.))
 sew(edge,.72)
 # Side bow and loose tails.
 for s in [-1.,1.]:
  bind(16 if s>0 else 17)
  var bow:=spline([Vector3(0,395,-85),Vector3(s*46,412,-114),Vector3(s*86,402,-110),
   Vector3(s*63,384,-107),Vector3(0,395,-85)])
  paint(COAT,WEAVE,1.12)
  hose(bow,[12.,18.,22.,19.,11.],10,false,true,U,.51,.48)
  hose(spline([Vector3(s*23,391,-92),Vector3(s*68,329,-104),Vector3(s*92,283,-98),Vector3(s*130,254,-90)]),[14.,21.,23.],10,false,true,X,.47,.17)
 bind(0)
 ell(Vector3(0,395,-108),Vector3(24,21,18),Basis.IDENTITY,16,.72)
 follow(bodice_weight,true)
 # Patch pockets follow the curve of the skirt. Left pocket holds a twine reel and shears.
 for s in [-1.,1.]:
  var a:float=s*.51
  var b:=Basis(U,a)
  var center:=front(74.*s,262.,11.,SKIRT)
  paint(COAT,WEAVE,1.12)
  slab(center,Vector3(56,54,11),b,.32,22)
  var stitch:=PackedVector3Array()
  paint(CORD,WEAVE,1.2)
  for j in 49:
   var t:=TAU*j/48.
   stitch.append(center+b*Vector3(sc(sin(t),.31)*50.,sc(cos(t),.31)*47.,11.2))
  sew(stitch,.8,7.)
  if s<0:
   var p:=center+b*Vector3(22.,51.,3.)
   paint(SAND,WEAVE)
   ell(p,Vector3(19,33,18))
   paint(CORD,WEAVE)
   for k in 6:hoop(p+U*(k*4.),X*18.,Z*18.,2.8,16)
   var l:=center+b*Vector3(-24.,52.,1.)
   paint(GOLD,ALLOY)
   for s2 in [-1.,1.]:
    hose(spline([l+U*(-12),l+U*15.,l+b.x*10.*s2+U*43.,l+b.x*13.*s2+U*64.]),
     [4.,6.,5.,.4],8,false,true,b.x,.85,.5)
   stud(l+b.z*5.,5.8,b)
  else:
   var p:=center+b.z*12.
   paint(LINEN,WEAVE)
   ell(p,Vector3(30,30,2),b,24)
   paint(COAT,WEAVE,.92)
   thread([p-U*19.+b.z*3.,p+U*8.+b.z*3.],1.8)
   for k in [-1.,1.]:
    ell(p+b*Vector3(9.*k,7.,4.),Vector3(6.6,15,2),b*Basis(Z,-k*.77))
func cut(style:String) -> void:
 neckline()
 for s in [1.,-1.]:
  side=s;sleeve=10 if s>0 else 13
  shirt_sleeve(style)
 follow(bodice_weight,true)
 paint(SHIRT,WEAVE)
 draw_shell([350,373,390,415,439,468,480,501,516,532,544,555,566,579,590],CHEST,-2.6)
 match style:
  "tweed":waistcoat()
  "garden":apron()
  _:regalia(style)
# Optional items attach to the chest, independently of sleeves, shoe and hat.
# They use the wearer's existing dyes. No per-character procedural mesh work.
func personal(style:String) -> void:
 bind(2)
 var knot:=Vector3(15,550,75)
 if style=="kerchief":
  paint(TRIM,VELVET)
  for j in 5:
   for i in 40:
    var a:=TAU*i/40
    var at:=drape(a,lerpf(558.,594.,j*.25)-21.*pow(maxf(.0,cos(a+.19)),4.),CHEST,6.+4.*sin(j*.72))
    vertex(at,Vector2(a*66.,j*11.),[.67,.92,1.1,1.,.82][j])
   if j:join(40)
  knot=Vector3(-29,546,77)
  for s in [-1.,1.]:
   var tip:=knot+Vector3(s*26.,-48.+s*7.,8.)
   var b:=Basis(Z,s*.48)
   ell(tip.lerp(knot,.5),Vector3(12,31,5),b,16,.62)
   paint(TRIM,VELVET,1.21)
   thread([knot+Z*6.,tip+Z*5.],1.)
   paint(TRIM,VELVET)
  ell(knot,Vector3(18,15,11),Basis(Z,-.33),16,.6)
 elif style=="ribbon":
  paint(TRIM,VELVET,.94)
  for s in [-1.,1.]:
   var b:=Basis(U,-.32*s)*Basis(Z,-s*.16)
   var p:=Vector3(27.*s,563.,69.)
   ell(p,Vector3(24.,19.,6.),b,16,.63)
   paint(TRIM,VELVET,.69)
   thread([Vector3(2,563,76),p+b*Vector3(7.*s,4.,6.)],2.)
   paint(TRIM,VELVET,1.09)
  ell(Vector3(0,563,76),Vector3(12,13,9),Basis(Z,-.09),16,.57)
 elif style=="pin":
  var c:=front(54.,514.,5.)
  var b:=Basis(U,.48)
  paint(GOLD,ALLOY,.94)
  ell(c,Vector3(18,18,2),b,20)
  paint(TRIM,VELVET)
  ell(c+b.z*2.,Vector3(15,15,2),b,16)
  paint(EDGE,ALLOY,.94)
  for j in 4:
   ell(c+b.z*4.3,Vector3(3.4,13.,2),b*Basis(Z,j*PI*.25),10)
  stud(c+b.z*5.,5.,b)
 elif style=="lenses":
  paint(LEATHER,HIDE)
  hoop(Vector3(0,566,0),X*107.,Z*79.,6.,36,.98)
  for s in [-1.,1.]:
   var b:=Basis(U,s*.31)*Basis(X,.21)
   var c:=Vector3(35.*s,553.,74.)
   paint(LEATHER,HIDE)
   ell(c,Vector3(34,33,16),b,20)
   paint(GOLD,ALLOY,.93)
   hoop(c+b.z*10.,b.x*29.,b.y*29.,4.,23,1.,7)
   paint(TEAL,ALLOY,.85,.82)
   ell(c+b.z*10.,Vector3(27.,26.,9.),b,20)
   paint(BLOOM,ALLOY)
   ell(c+b*Vector3(-7.,9.,18.),Vector3(3.,7.,1.),b*Basis(Z,-.46),10)
  paint(GOLD,ALLOY)
  thread([Vector3(-8,550,88),Vector3(8,550,88)],5.)
