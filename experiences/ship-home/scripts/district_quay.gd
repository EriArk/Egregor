# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local +Z faces the water. Keep the original west ferry, fishing lane
## and field camp clear. All freight fixtures stand on the east extension.
const Coast=preload("res://scripts/island_coast.gd")
const Settlement=preload("res://scripts/island_settlement.gd")
const INK:="223e46"
const IRON:="405761"
const BRASS:="dfa75e"
const CREAM:="ffedc7"
const TEAK:="976040"
const WATER:="63c6ca"
const TOP:=.607
const DESK:=Vector3(3.14,TOP+.116,.25)
const RISER:=Vector3(4.28,.08,1.279)
const CLERK:=RISER+Vector3.UP*.08
const TRADE:={
 "fishery":"CATCH & ICE","mine":"ORE SORTING","nursery":"SEEDLINGS","range":"DAIRY",
 "exchange":"TRADE WHARF","homes":"BAKEHOUSE","lodge":"PROVISIONS","council":"PORT RECORDS","research":"WATER LAB"
}
const BACK_ROW:=Vector3(0,0,3.32)
var origin:=Vector3.ZERO
var kit:=Settlement.new()
var tone:String
var linked_boardwalk:=false
var flowerbed_at_entry:=false
var role:String
var parent:=Node3D.new()


static func coast_z(coast,radius:float,angle:float,x:float=-30.) -> float:
 var z:=48.
 while z<radius*1.45+48.:
  var p:=Vector2(x,z/.90)
  if p.length()>=radius*coast.headland(p.angle(),angle):break
  z+=.5
 return z-48.

func box(p:Vector3,extent:Vector3,color:String,roll:=0.,pitch:=0.) -> void:
 var frame:=Transform3D(Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch),p+origin)
 kit.part(frame,Vector3.ZERO,extent,color)

func solid(p:Vector3,extent:Vector3) -> void:
 p+=origin
 kit.collision(Transform3D(Basis.IDENTITY,p),extent)

func pipe(a:Vector3,b:Vector3,r:float,color:String) -> void:
 var dir:=b-a
 var basis:=Basis(Quaternion(Vector3.UP,dir.normalized())).scaled_local(Vector3(r,dir.length(),r))
 kit.round_part(Transform3D(basis,origin+(a+b)*.5),color)

func drum(p:Vector3,r:float,h:float,color:String) -> void:
 pipe(p,p+Vector3.UP*h,r,color)
 for t in [.10,.87]:
  var start:Vector3=p+Vector3.UP*h*t
  pipe(start,start+Vector3.UP*.038,r+.014,CREAM)
 pipe(p+Vector3.UP*h,p+Vector3.UP*(h+.034),r*.88,IRON)

func crate(p:Vector3,w:float,color:String) -> void:
 box(p+Vector3.UP*w*.48,Vector3(w,w*.96,w),color)
 for side:float in [-.34,.34]:
  box(p+Vector3(side*w,.49*w,0),Vector3(.045,w,w+.027),INK)
 box(p+Vector3(0,.55*w,-w*.51),Vector3(w*.37,w*.18,.024),CREAM)

func lantern(p:Vector3) -> void:
 pipe(p-Vector3.UP*.25,p-Vector3.UP*.08,.018,INK)
 box(p,Vector3(.112,.19,.112),"ffda94")
 for y in [-.102,.102]:box(p+Vector3.UP*y,Vector3(.16,.031,.16),BRASS)

func planks(a:float,b:float,first:float,last:float) -> void:
 var span:=last-first
 var n:=ceili(span/.28)
 var center:=Vector3((a+b)*.5,-.10,(first+last)*.5)
 var extent:=Vector3(b-a,.20,span)
 solid(center,extent)
 box(center-Vector3.UP*.044,extent,TEAK)
 for i in n:
  var at:=Vector3(center.x,-.032,first+(i+.5)*span/n)
  box(at,Vector3(extent.x,.063,span/n-.009),["bb8655","c48d60","b18056","b88252","ce9763"][i%5])
 for x in [a+.14,b-.14]:
  for i in range(0,n,2):box(Vector3(x,.003,first+(i+.5)*span/n),Vector3(.023,.008,.023),INK)

# Take soundings across the width. The shelf stays dry well past the
# mathematical coastline on large islands. Preserve both existing fishing lanes.
static func offshore(coast,radius:float,angle:float,trade:String) -> float:
 var beach:=coast_z(coast,radius,angle)
 var edge:=beach
 for x in [-27.,-24.,-21.,-19.]:
  edge=maxf(edge,coast_z(coast,radius,angle,x))
 return edge-beach+maxf(6.,radius*.075) if trade in ["fishery","mine"] else maxf(4.,edge-beach+2.)

func stage(legacy:bool,run:float) -> void:
 if not legacy:
  planks(-1.17,1.17,-5.2-run,5.2)
  if not linked_boardwalk:
   var ramp:=Transform3D(Basis(Vector3.RIGHT,-.095),Vector3(0,-.159,-6.29-run))
   kit.part(ramp,Vector3.ZERO,Vector3(2.34,.11,2.22),TEAK)
   kit.collision(ramp,Vector3(2.34,.11,2.22))
  for z in range(4,-5-ceili(run),-4):
   pipe(Vector3(-1.07,-1.7,z),Vector3(-1.07,.50,z),.086,TEAK)
   lantern(Vector3(-1.07,.58,z))
   pipe(Vector3(1.07,-1.7,z),Vector3(1.07,-.1,z),.086,TEAK)
 planks(1.17,6.67,-1.47,4.95)
 for x in [1.39,3.92,6.45]:
  for z in [-1.30,1.83,4.77]:
   pipe(Vector3(x,-2.1,z),Vector3(x,-.10,z),.132,TEAK)
   pipe(Vector3(x,-.73,z),Vector3(x,.0,z+.61),.055,TEAK)
 for edge in [[Vector3(1.27,0,-1.37),Vector3(6.58,0,-1.37)],[Vector3(6.58,0,-1.37),Vector3(6.58,0,4.86)],[Vector3(6.58,0,4.86),Vector3(1.27,0,4.86)]]:
  var a:Vector3=edge[0];var b:Vector3=edge[1]
  solid((a+b)*.5+Vector3.UP*.36,(b-a).abs()+Vector3(.10,.72,.10))
  for i in 4:
   var p:=a.lerp(b,i/3.)
   pipe(p,p+Vector3.UP*.78,.061,INK)
   pipe(p+Vector3.UP*.70,p+Vector3.UP*.81,.079,BRASS)
   if i==0:lantern(p+Vector3.UP*.91)
   if i==3:break
   for y in [.33,.62]:
    var start:Vector3=p+Vector3.UP*y
    var end:Vector3=start+(b-a)/3.
    var mid:Vector3=(start+end)*.5-Vector3.UP*.119
    pipe(start,mid,.019,CREAM);pipe(mid,end,.019,CREAM)
 for z in [-1.46,4.96]:box(Vector3(3.92,-.155,z),Vector3(5.55,.19,.065),tone)

func counter(art:ShipInterior) -> void:
 # Curved sail roof on four posts with a scalloped valance.
 for x in [2.59,5.99]:
  for z in [-.29,1.26]:
   var p:=Vector3(x,0,z)
   pipe(p,p+Vector3.UP*2.11,.065,INK)
   pipe(p,p+Vector3.UP*.23,.093,BRASS)
   solid(p+Vector3.UP,.144*Vector3(1,14,1))
   pipe(p+Vector3.UP*1.64,Vector3(x,2.08,.49),.045,TEAK)
 for i in 11:
  var x:=2.49+.36*i
  var dye:=tone if i%3!=1 else CREAM
  for j in 6:
   var t:=(j+.5)/6.
   box(Vector3(x,2.08+.38*sin(t*PI),-.71+t*2.46),Vector3(.361,.065,.46),dye,0.,-atan(.49*cos(t*PI)))
  box(Vector3(x,2.01,-.71),Vector3(.36,.19,.052),dye)
  pipe(Vector3(x,1.928,-.739),Vector3(x,1.928,-.679),.18,dye)
 box(Vector3(4.29,1.76,-.772),Vector3(2.64,.34,.077),INK)
 for y in [1.593,1.927]:box(Vector3(4.29,y,-.818),Vector3(2.65,.022,.018),BRASS)
 art.label(parent,TRADE[role],origin+Vector3(4.29,1.763,-.816),PI,43,Color(CREAM))
 var label:=parent.get_child(-1) as Label3D
 label.visibility_range_end=42.
 box(Vector3(4.33,.272,.48),Vector3(3.16,.544,.81),tone)
 solid(Vector3(4.33,.291,.48),Vector3(3.23,.582,.9))
 for i in 15:box(Vector3(2.91+i*.203,.276,.071),Vector3(.19,.424,.026),TEAK)
 for x in [2.79,4.22,5.86]:box(Vector3(x,.27,.04),Vector3(.065,.52,.053),BRASS)
 box(Vector3(4.33,.567,.48),Vector3(3.27,.08,.94),CREAM)
 # The strip between the terminal (ends at 3.41) and the first goods
 # (start at 4.061 or farther) is clear on every counter. Customers face +Z.
 parent.set_meta(&"payday_shelf",origin+Vector3(3.735,TOP,.35))
 # A low working step behind the goods keeps the clerk visible.
 box(RISER,Vector3(2.98,.16,.59),TEAK)
 solid(RISER,Vector3(2.98,.16,.59))
 box(DESK,Vector3(.54,.35,.11),INK,0.,-.23)
 for i in 4:box(DESK+Vector3(-.161+i*.098,.026,-.077),Vector3(.069,.167-.024*i,.022),"99e4dc",0.,-.23)
 lantern(Vector3(2.64,1.36,-.42))
 var light:=OmniLight3D.new()
 light.position=origin+Vector3(3.76,1.58,-.25);light.light_color=Color(CREAM)
 light.omni_range=3.35;light.light_energy=1.03;light.distance_fade_enabled=true
 light.distance_fade_begin=9;light.distance_fade_length=9
 parent.add_child(light)

func winch() -> void:
 # Rollers, twin cheeks and suspended cargo over the side.
 var foot:=Vector3(5.81,.01,.19)
 drum(foot,.49,.29,INK)
 for z in [-.12,.50]:
  pipe(Vector3(5.81,.27,z),Vector3(5.81,2.35,z),.113,tone)
  pipe(Vector3(5.81,2.3,z),Vector3(8.04,2.94,z),.091,tone)
  pipe(Vector3(5.81,1.21,z),Vector3(7.26,2.69,z),.058,BRASS)
 for x in [5.81,8.04]:
  var y:=2.3 if x<7 else 2.94
  pipe(Vector3(x,y,-.21),Vector3(x,y,.59),.151,INK)
  pipe(Vector3(x,y,-.227),Vector3(x,y,-.212),.092,BRASS)
 pipe(Vector3(5.7,.94,-.16),Vector3(5.7,.94,.51),.216,IRON)
 for i in 7:pipe(Vector3(5.7,.94,-.06+i*.071),Vector3(5.7,.94,-.02+i*.071),.229,CREAM)
 pipe(Vector3(8.04,3.05,.2),Vector3(8.04,1.22,.2),.024,INK)
 for side in [-.29,.29]:pipe(Vector3(8.04,1.22,.2),Vector3(8.04+side,.83,.2),.018,TEAK)
 crate(Vector3(8.04,.04,.2),.78,TEAK)

func pen() -> void:
 for i in 12:
  var a:=TAU*i/12.
  var b:=TAU*(i+1)/12.
  var c:=Vector3(8.95,Coast.SEA_Y-.012,2.83)
  var u:=c+Vector3(cos(a),0,sin(a))*1.82
  var v:=c+Vector3(cos(b),0,sin(b))*1.82
  pipe(u,v,.105,tone)
  pipe(u-Vector3.UP*.26,u+Vector3.UP*.37,.038,INK)
  pipe(u+Vector3.UP*.33,v+Vector3.UP*.33,.016,CREAM)
  if i%3==0:pipe(u,u+Vector3.UP*.19,.14,BRASS)
 for x in [4.25,5.04]:
  for z in [-.68,1.23]:pipe(Vector3(x,.0,z),Vector3(x,1.47,z),.044,TEAK)
  for y in [.51,1.10]:
   pipe(Vector3(x,y,-.72),Vector3(x,y,1.29),.035,TEAK)
   for j in 7:
    var top:=Vector3(x,y,-.55+j*.26)
    pipe(top,top-Vector3.UP*.079,.01,CREAM)
    bud(top-Vector3.UP*.19,Vector3(.043,.135,.066),.075,"77b4ba" if j%2 else "dac7a1")
    for side:float in [-1.,1.]:bud(top+Vector3(side*.036,-.131,.013),Vector3(.012,.012,.011),0.,INK)
    box(top-Vector3.UP*.32,Vector3(.029,.089,.128),CREAM,.2)
 for i in 3:drum(BACK_ROW+Vector3(4.59+i*.424,TOP,.56),.18,.19,IRON)

func bud(p:Vector3,scale:Vector3,tilt:float,tint:String) -> void:
 kit.round_part(Transform3D(Basis(Vector3.BACK,tilt).scaled_local(scale),p),tint,true)

func sprout(p:Vector3,blossom:bool) -> void:
 pipe(p,p+Vector3.UP*.213,.011,"428058")
 for side:float in [-1,1]:
  bud(p+Vector3(.067*side,.126,.012),Vector3(.053,.123,.032),-.93*side,"61a354" if side>0 else "9abe51")
  bud(p+Vector3(.042*side,.185,-.026),Vector3(.042,.094,.039),-.54*side,"428058")
 if blossom:
  for j in 5:
   var a:=TAU*j/5.
   bud(p+Vector3(.049*cos(a),.235+.024*absf(sin(a)),.049*sin(a)),Vector3(.039,.037,.04),0.,"ffc07c")
  bud(p+Vector3.UP*.279,Vector3(.041,.033,.041),0.,"f89927")

func grow() -> void:
 for x in [4.22,5.23]:
  box(Vector3(x,.34,.19),Vector3(.8,.68,2.16),TEAK)
  box(Vector3(x,.672,.19),Vector3(.86,.15,2.22),tone)
  box(Vector3(x,.76,.19),Vector3(.76,.033,2.10),"453d34")
  pipe(Vector3(x,.83,-.91),Vector3(x,.83,1.26),.031,BRASS)
  for i in 6:
   for s:float in [-1,1]:
    var p:=Vector3(x+s*.184,.821,-.64+i*.325)
    sprout(p,i%2==0)
 drum(Vector3(6.03,0,.65),.37,1.32,"387f80")
 pipe(Vector3(6.03,1.22,.64),Vector3(5.25,1.22,.64),.055,BRASS)
 pipe(Vector3(5.25,1.22,.64),Vector3(5.25,.85,.64),.046,BRASS)
 for i in 4:
  var p:=BACK_ROW+Vector3(4.29+i*.407,TOP,.53)
  drum(p,.171,.24,TEAK)
  sprout(p+Vector3.UP*.27,i%2==1)

func conveyor() -> void:
 box(Vector3(4.37,.331,.15),Vector3(.84,.61,2.25),INK)
 for x in [3.96,4.78]:box(Vector3(x,.62,.15),Vector3(.079,.16,2.33),tone)
 for i in 14:
  var p:=Vector3(4.01,.674,-.911+.161*i)
  pipe(p,p+Vector3.RIGHT*.72,.064,"9ab0b5")
 for i in 4:
  box(Vector3(4.36,.855,-.58+i*.49),Vector3(.31,.226,.26),["805b49","ab7460","6898aa","907e84"][i],.29*i,.18*i)
 for i in 4:box(BACK_ROW+Vector3(4.25+.411*i,TOP+.076,.48),Vector3(.378,.152,.33),"9aa9bb")

func cabinet() -> void:
 var lab:=role in ["research","council"]
 for x in [4.13,5.29]:
  for z in [-.67,1.10]:pipe(Vector3(x,0,z),Vector3(x,1.62,z),.043,INK)
 for shelf in 3:
  var y:=.25+shelf*.57
  box(Vector3(4.71,y,.21),Vector3(1.28,.081,1.87),TEAK if not lab else IRON)
  for j in 4:
   var p:=Vector3(4.39,y+.05,-.47+j*.44)
   if role=="homes":
    pipe(p+Vector3(-.104,.13,0),p+Vector3(.57,.13,0),.132,"e4a05a")
    for k in 3:box(p+Vector3(.01+k*.17,.256,0),Vector3(.05,.019,.139),CREAM)
   elif role=="council":
    box(p+Vector3(.19,.214,0),Vector3(.65,.423,.387),tone if j%2 else INK)
    box(p+Vector3(-.148,.229,0),Vector3(.02,.105,.19),CREAM)
   elif role=="lodge":
    crate(p,.38,"b27c4b")
   else:drum(p,.174,.41,WATER if lab else CREAM)
 if role=="research":
  pipe(Vector3(5.98,0,0),Vector3(5.98,2.51,0),.07,INK)
  for j in 3:
   var p:=Vector3(5.98,1.94+j*.27,0)
   pipe(p,p+Vector3.UP*.055,.42-.09*j,BRASS)
  box(Vector3(5.98,2.562,0),Vector3(.12,.17,.12),"99e4dc")
 if role=="range":
  for z in [-.35,.52]:drum(Vector3(5.89,0,z),.374,1.20,"9fb6b9")
 for i in 4:drum(BACK_ROW+Vector3(4.25+i*.42,TOP,.53),.17,.197,tone if i%2 else "c7aa88")

func build(node:Node3D,location:Vector3,art:ShipInterior,mask:int,district:Dictionary,legacy:bool,run:float) -> Vector3:
 role=district.id;tone=district.color
 parent.name="DistrictQuay"
 parent.position=location
 node.add_child(parent)
 kit.body.collision_layer=mask;kit.body.collision_mask=0;parent.add_child(kit.body)
 # One lamp per bend marker. The shoreline path is already level in Coast.relief.
 for metre in range(11,roundi(location.z-48.-run)-6,12):
  if linked_boardwalk:break
  # The first post and the hand-gathering camera share the west verge.
  # Keep that view clear without moving the crop or its action radius.
  var x:=1.53 if metre==11 and flowerbed_at_entry else -1.53
  var p:=Vector3(x,-.14,48.+metre-location.z)
  pipe(p,p+Vector3.UP*.76,.054,TEAK)
  box(p+Vector3.UP*.58,Vector3(.22,.14,.19),tone)
  lantern(p+Vector3.UP*.78)
  if metre==11:
   box(p+Vector3.UP*1.13,Vector3(1.71,.29,.072),INK)
   art.label(parent,"WHARF   "+str(roundi(location.z-48.-metre))+" m",p+Vector3(0,1.13,-.04),PI,34,Color(CREAM))
   parent.get_child(-1).visibility_range_end=34.
 # Godot culls a MultiMesh from its centre. On a long approach that centre
 # can be hundreds of metres inland, hiding a wharf under the player's feet.
 const DETAIL_RANGE:=94.
 if location.z-Coast.PAD_FROM_CENTER.y>DETAIL_RANGE:
  kit.flush(parent,art)
  kit.batches.clear()
 stage(legacy,run)
 origin=BACK_ROW
 counter(art)
 origin=Vector3.ZERO
 solid(Vector3(4.97,.442,.134),Vector3(2.26,.884,2.18))
 match role:
  "fishery":
   winch();pen()
  "nursery":grow()
  "mine":
   conveyor();winch()
  _:cabinet()
 kit.flush(parent,art,DETAIL_RANGE)
 return location+BACK_ROW+DESK
