# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Tousled breeches and footwear cut on one last. The apron uses the same
## ankles, so a florist can wear travelling boots without a gap above the heel.
var sign_x:=1.
var base:=4

func leg_links(p:Vector3) -> Vector3:
 if p.y>286.:return Vector3(base,0,smoothstep(292.,360.,p.y))
 return Vector3(base+1,base,smoothstep(168.,225.,p.y))

func leg(rows:Array,wrinkle:=0.,n:=24) -> void:
 for j in rows.size():
  var row:Array=rows[j]
  var y:float=row[0]
  var a:=clampf((y-68.)/127.,0.,1.)
  var b:=clampf((y-195.)/127.,0.,1.)
  var shift:=Vector3(sign_x*(74.-a*3.-b*10.),y,-5.+a*11.-b*6.)
  var w:float=row[1]
  var depth:float=row[2] if row.size()>2 else w
  var shade:float=row[3] if row.size()>3 else 1.
  var fold:=sin((y-72.)/270.*PI)
  for i in n:
   var t:=TAU*i/n
   var r:=wrinkle*(2.*cos(t*5.+sin(y*.025))+1.5*sin(t*3.+y*.064)+.8*sin(9.*t+.3))
   var knee:=maxf(0.,cos(t*sign_x+.7))*exp(-absf(y-172.)*.025)
   var p:=shift+Vector3((w+r)*sin(t),wrinkle*fold*(2.*sin(t*2.)+.5*sin(t*4.)),(depth+r+2.*knee)*cos(t))
   vertex(p,Vector2(p.x+sign_x*p.z*.36,p.y+sin(p.x*.08)),shade*(1.+.027*r))
  if j:join(n)

func bottom(style:String) -> void:
 for s in [1.,-1.]:
  sign_x=s;base=4 if s>0 else 7
  follow(leg_links)
  paint(SKIN)
  leg([[48,31,30,.65],[82,30,31,.8],[103,31,33],[142,36],[175,36],[192,37],[210,37],[251,43],[288,47],[324,50]])
  match style:
   "socks":
    paint(LINEN,VELVET)
    leg([[61,34,35],[89,35],[96,37],[100,35],[105,38],[114,36],[128,36],[134,38],[138,40],[142,39],[144,35],[142,32]])
    paint(LEATHER,WEAVE)
    leg([[110,37],[114,37],[116,37]])
    leg([[122,37],[127,38]])
    paint(PANTS,WEAVE,.8)
    leg([[253,43],[258,51],[273,54],[313,58],[354,51]],.5)
   "capri":
    paint(PANTS,WEAVE)
    leg([[136,41,42,.77],[148,44,45,.88],[165,44,47],[179,46,47],[185,44,46,.94],[198,48,49],
     [210,49,48],[227,50],[244,54,58],[272,57,63],[300,61,68],[326,62,66],[347,56,63],[360,51,58,.72]],.87)
    leg([[131,36,38,.56],[130,46,49,.73],[132,49,52],[137,50,53],[153,51,53],[159,51,53],[161,48,51],[160,43,46,.6]],.49)
   "breeches":
    paint(PANTS,HERRING)
    leg([[115,39,41,.75],[122,46,45,.83],[136,49,49],[145,53,52],[156,57,56],[168,58,56],
     [187,56,55],[217,57,57],[237,60,59],[277,62,65],[305,65,73],[329,64,72],[350,58,63],[364,49,60,.78]],.9)
    paint(CORD,VELVET,.95)
    leg([[99,35,35,.73],[99,44,45],[102,48,49],[108,49,49],[124,50,51],[129,49,50],[132,46,46],[130,41,41,.65]],.25)
 # Waist and inset seat cover the changing angle between the two hips.
 bind(0)
 paint(PANTS,HERRING if style=="breeches" else WEAVE)
 ell(Vector3(0,343,0),Vector3(109,47,69),Basis.IDENTITY,24)

func vamp(at:Vector3,rows:Array) -> void:
 var n:=32
 for j in rows.size():
  var y:float=rows[j][0]
  var w:float=rows[j][1]
  var depth:float=rows[j][2]
  var z:float=rows[j][3]
  var ao:float=rows[j][4] if rows[j].size()>4 else 1.
  for i in n:
   var a:=TAU*i/n
   var front:=sc(cos(a),.78)
   var edge:=sc(sin(a),.78)
   var p:=at+Vector3(w*edge*(1.+.10*front),y+2.*pow(maxf(0.,front),4.),z+front*depth)
   vertex(p,Vector2(p.x+.24*p.z,p.y+.13*p.z),ao)
  if j:join(n)

func shoe(style:String) -> void:
 for s in [1.,-1.]:
  var p:=Vector3(74.*s,0.,0.)
  bind(6 if s==1 else 9)
  paint(RUBBER,HIDE)
  vamp(p,[[.15,.1,.1,30],[.15,53,85,29],[2,55,88,29],[8,56,89,29],[11,55,87,29],[12,48,82,29]])
  paint(SAND if style!="oxford" else DARK,HIDE)
  vamp(p,[[7,53,85,29,.74],[11,57,91,29,.97],[17,56,90,29],[19,53,88,29],[18,50,84,29,.78]])
  paint(LEATHER if style!="deck" else DARK,HIDE)
  vamp(p,[[17,51,84,29],[19,55,88,29],[22,55,88,29],[24,52,85,29]])
  var dark:=style=="oxford"
  paint(LEATHER if dark else SHIRT,HIDE)
  vamp(p,[[20,51,84,29,.72],[24,53,87,29],[35,52,85,29],[44,51,82,29],[51,49,75,26],[59,47,65,19],
   [68,44,54,7],[74,43,48,1],[81,42,45,-3],[86,41,44,-5],[87,37,40,-5],[84,33,38,-5,.65],[60,30,35,-5,.55]])
  if dark:
   paint(LEATHER,HIDE,1.14)
   vamp(p,[[66,40,46,-1],[77,43,47,-2],[94,41,42,-5],[97,40,42,-5],[99,35,38,-5],[94,31,35,-5]])
  # Heel tab, binding and fine top-stitch around the welt.
  paint(LEATHER,HIDE,1.04)
  slab(p+Vector3(0,57,-49),Vector3(10,32,3))
  hoop(p+Vector3(0,83 if not dark else 96,-5),X*41.,Z*44.,2.7,32,.8)
  # Shaped side panels wrap the heel. Their edge and open eyelets must
  # remain visible on shoes with light uppers, including the deck uniform.
  var trail:=PackedVector3Array()
  for k in 24:
   var a:=lerpf(1.165,TAU-1.165,k/23.)
   var f:=sc(cos(a),.78)
   var q:=sc(sin(a),.78)
   var u:=smoothstep(-.6,.3,f)
   var ankle:Vector3=p+Vector3(43.*q,83.-u*23.,-4.+55.*f)
   var heel:Vector3=p+Vector3(54.*q*(1.+.1*f),23.,29.+f*88.)
   trail.append(ankle)
   paint(LEATHER,HIDE,1.19 if dark else .96)
   vertex(ankle,Vector2(40.*a,46.),1.08)
   vertex(ankle.lerp(heel,.5)+Vector3(5.*q,0,2.6*f),Vector2(40.*a,23.),1.0)
   vertex(heel,Vector2(40.*a,0.),.78)
   if k:join(3,false)
  thread(trail,2.4)
  paint(CORD,WEAVE,1.15)
  sew(trail,.95)
  var sole:=PackedVector3Array()
  for i in 65:
   var a:=TAU*i/64.
   var f:=sc(cos(a),.78)
   sole.append(p+Vector3(54.*sc(sin(a),.78)*(1.+.1*f),23.+2.*pow(maxf(0.,f),4.),29.+f*87.))
  paint(EDGE,WEAVE)
  sew(sole,.86,7.)
  for j in (3 if dark else 2):
   var y:=57.+8.*j
   var z:=82.-12.*j
   var a:=Vector3(-24.,y-3.,z-4.)
   var b:=Vector3(24.,y-3.,z-4.)
   if style=="garden" and j==1: continue
   paint(LEATHER if not dark else CORD,HIDE)
   var r:=10. if style=="garden" else 3.4
   var line:=spline([p+a+Vector3(-15,-12,-20),p+a,p+Vector3(0,y+.6,z+2.),p+b,p+b+Vector3(15,-12,-20)],4)
   hose(line,[r],9,false,true,U,.61,.66)
   for side in [-1.,1.]:
    var pin:=p+Vector3(30.*side,y-5.,z-7.)
    stud(pin,5.9 if style=="garden" else 4.3,Basis(U,.62*side)*Basis(X,-.56))
