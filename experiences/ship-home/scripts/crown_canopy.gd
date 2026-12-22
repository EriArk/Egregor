# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## A triangle of tree terraces. Each bridge plank and its collision surface
## use the same sampled suspension curve as the guide and the walking crew.
const Plan=preload("res://scripts/crown_plan.gd")
const X:=Vector3.RIGHT
const U:=Vector3.UP
const Z:=Vector3.BACK
const BARK:="452d3b"
const RIDGE:="724348"
const VINE:="15575a"
const TILE:="286e68"
const SHADE:="1c253e"
const NIGHT:="162639"
const GOLD:="e4a44f"
const ROPE:="b18b60"
const HOT:="ffda94"
const MOON:="99e4dc"
const WOODS:=["a05e45","97513a","ba7550","91533c","ac6442"]
const LEAVES:=["123d45","205453","216c61","308973"]
var crowns:=preload("shore_ecology.gd").new()
var artist:ShipInterior
var trail:=Plan.new()
var bounds:Array[AABB]=[]
var rng:=RandomNumberGenerator.new()
var lamps:=Node3D.new()

func oval(p:Vector3,r:Vector3,tint:String,b:=Basis.IDENTITY) -> void:
 kit.round_part(Transform3D(b.scaled_local(r),p),tint,true)

func obstacle(p:Vector3,extent:Vector3) -> void:
 bounds.append(AABB(p-extent*.5,extent))

func fire(at:Vector3,reach:float,color:String) -> void:
 var lamp:=OmniLight3D.new()
 lamp.position=at;lamp.omni_range=reach;lamp.light_color=Color(color);lamp.light_energy=2.18
 lamp.distance_fade_enabled=true;lamp.distance_fade_begin=27.;lamp.distance_fade_length=8.
 lamps.add_child(lamp)

func plaque(at:Vector3,yaw:float,w:float,caption:String,size:int,tint:=NIGHT) -> Label3D:
 var f:=Transform3D(Basis(U,yaw),at)
 kit.part(f,Vector3.ZERO,Vector3(w,.536,.112),tint)
 for y in [-.257,.257]:kit.part(f,U*y,Vector3(w+.065,.047,.154),GOLD)
 artist.label(parent,caption,f*(Z*.064),yaw,size,Color(CREAM))
 var label:Label3D=parent.get_child(-1);label.visibility_range_end=45.
 return label

func pendant(p:Vector3,s:float,tint:=HOT) -> void:
 box(p,Vector3(.252,.48,.252)*s,tint)
 for a:float in [-1.,1.]:
  var end:=p+U*.242*s*a
  pipe(end,end+U*.067*s*a,.223*s,GOLD)
  pipe(end+U*.057*s*a,end+U*.122*s*a,.14*s,NIGHT)
  for b:float in [-1.,1.]:
   var bar:=p+Vector3(.126*a,0,.126*b)*s
   pipe(bar-U*.239*s,bar+U*.239*s,.019*s,BARK)
 oval(p-U*.399*s,Vector3(.061,.134,.061)*s,GOLD)

func post(foot:Vector3,light:bool) -> void:
 pipe(foot-U*.271,foot+U*1.113,.086,RIDGE)
 for y in [.169,.969]:pipe(foot+U*y,foot+U*(y+.086),.113,ROPE)
 if light:pendant(foot+U*1.392,.721)

func platform(p:Vector3,paths:Array) -> void:
 var r:=Plan.RADIUS
 pipe(p-U*.466,p-U*.076,r,BARK)
 # Parallel boards with a round edge and a brass rim.
 for i in 32:
  var z:=r*((i+.5)/16.-1.)
  var w:=2.*sqrt(r*r-z*z)
  box(p+Vector3(0,-.078,z),Vector3(w,.156,r/16.-.014),WOODS[(3*i)%5])
 var shape:=CylinderShape3D.new()
 shape.radius=r;shape.height=.448
 var owner_id:=kit.body.create_shape_owner(kit.body)
 kit.body.shape_owner_add_shape(owner_id,shape)
 kit.body.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,p-U*.224))
 obstacle(p-U*.284,Vector3(2*r,.568,2*r))
 for i in 40:
  var a:=TAU*i/40.
  var v:=Z.rotated(U,a)
  var edge:=p+v*r
  var next:=p+Z.rotated(U,a+TAU/40.)*r
  var f:=Transform3D(Basis(U,a+TAU/80.),(edge+next)*.5)
  kit.part(f,-U*.229,Vector3(1.012,.491,.162),RIDGE)
  kit.part(f,-U*.117,Vector3(1.023,.073,.194),GOLD)
  if i%4==0:
   pipe(edge-U*.373,p+v*1.922-U*3.12,.162,BARK)
  var open:=false
  for nearby:Vector3 in paths:
   if (nearby-p).slide(U).normalized().dot(v)>.933:open=true
  if open:continue
  post(edge,i%5==0)
  for y in [.54,.996]:pipe(edge+U*y,next+U*y,.037,ROPE)
  kit.collision(f.translated_local(U*.54),Vector3(1.018,1.08,.146))
 # Tapered root skirt, beams and feet.
 pipe(p-U*13.,p-U*.41,1.133,BARK)
 solid(p-U*6.716,Vector3(1.912,12.53,1.912))
 for i in 8:
  var v:=X.rotated(U,TAU*i/8.)
  pipe(p+v*.68-U*6.,p+v*1.726-U*.485,.34,RIDGE)

func span(line:PackedVector3Array,ramp:bool) -> void:
 var w:=Plan.BRIDGE_WIDTH*.5
 var edges:=[Vector3.ZERO,Vector3.ZERO]
 var start:=line[0]
 var finish:=line[-1]
 var side:=U.cross(finish-start).normalized()
 for i in line.size():
  var p:=line[i]
  if i>0:
   var a:=line[i-1]
   var axis:=(p-a).normalized()
   var length:=a.distance_to(p)
   var f:=Transform3D(Basis(side,axis.cross(side),axis),(p+a)*.5)
   var size_m:=Vector3(2*w+.25,.204,length+.027)
   kit.collision(f.translated_local(-U*.102),size_m)
   kit.part(f,-U*.112,size_m,BARK)
   for k in [-1.,1.]:
    kit.part(f,Vector3(0,-.048,length*k*.25),Vector3(w*2.+.264,.099,length*.5-.024),WOODS[rng.randi_range(0,4)])
    kit.part(f,X*w*k+U*.051,Vector3(.151,.22,length+.061),RIDGE)
    kit.collision(f.translated_local(X*w*k+U*.5),Vector3(.115,1.025,length+.037))
   if i%5==1:obstacle(f.origin,Vector3(3.82,1.72,3.84))
  if i%3!=0 and i!=line.size()-1:continue
  for k in 2:
   var foot:=p+side*(k*2-1)*w
   post(foot,i%9==0)
   if ramp and i>0:pipe(foot,Vector3(foot.x,-.28,foot.z),.127,BARK)
   if i>0:
    for y:float in [.531,1.01]:
     var last:Vector3=edges[k]+U*y
     var end:=foot+U*y
     var mid:Vector3=(last+end)*.5-U*.077
     pipe(last,mid,.042,ROPE);pipe(mid,end,.042,ROPE)
   edges[k]=foot

func bridges() -> void:
 platform(Plan.HALL,[Plan.GATE,Plan.WATCH,Plan.STORES])
 platform(Plan.WATCH,[Plan.HALL,Plan.STORES])
 platform(Plan.STORES,[Plan.HALL,Plan.WATCH])
 for path in trail.spans:
  if path.kind in ["ramp","bridge"]:span(path.points,path.kind=="ramp")
 for p in [Plan.HALL,Plan.STORES,Plan.WATCH]:
  for i in 24:
   var b:=Basis(U,i*TAU/24.)
   var v:=b*Z
   box(p+v*1.687+U*.01,Vector3(.061,.023,.061),HOT if i%6==0 else GOLD)
   pipe(p+v*1.543,p+Z.rotated(U,(i+1)*TAU/24.)*1.543,.021,GOLD)

func shelf(p:Vector3,s:float,angle:float) -> void:
 var b:=Basis(U,angle)
 for j in 3:
  var at:=p+U*j*.317*s+b*Z*(.287-.107*j)*s
  var size_m:=Vector3(.934-j*.14,.164,.639-j*.07)*s
  oval(at,size_m,GOLD,b)
  oval(at+U*.082*s,size_m*Vector3(.984,1.39,.976),TILE,b)
  for i in 4:
   box(at+b*Vector3(sin(i*1.012-1.52)*size_m.x*.91,0.,cos(i*1.012-1.52)*size_m.z*.912),Vector3.ONE*.068*s,MOON)

func great_tree(p:Vector3,height:float,size_m:float) -> void:
 var knee:=p+U*height*.535+X*.296
 var top:=p+U*height
 var s:=size_m
 pipe(p-U*9.,knee,1.284*s,BARK)
 pipe(knee-U*.471,top,1.04*s,RIDGE)
 solid(p+U*(height*.5-4.5),Vector3(2.24*s,height+9.,2.24*s))
 obstacle(p+U*(height*.5-1.8),Vector3(3.06*s,height+4.,3.06*s))
 obstacle(top-U*.65,Vector3(10.82*s,6.11*s,10.82*s))
 for j in 11:
  var b:=Basis(U,j*2.399)
  var v:=b*Z
  var foot:=p+v*1.169*s
  pipe(foot-U*6.147,knee+v*.956*s,.234*s,RIDGE if j%2 else WOODS[1])
  pipe(foot+U*.98,p+v*2.45*s-U*.257,.281*s,BARK)
  if j%2==0:shelf(foot+U*(1.8+j*.326),.843,j*2.399)
  var fork:=top+U*(-1.8+j*.242)
  var bow:=fork+v*2.72*s-U*1.168*s
  var tip:=bow+(v*1.657+U*1.647)*s
  pipe(fork-U*2.229,bow,.31*s,BARK);pipe(bow,tip,.182*s,RIDGE)
  for k in 3:
   var tuft:=tip+(U*k*.723-v*k*.882)*s
   crowns.add("crown",tuft,Vector3(2.37,1.21,1.868)*s,Color(LEAVES[(j%2)+k]),j*2.399)
  for k in 3:
   var vine:=tip+b*Vector3(k-1,0,1.011)*s
   var end:=vine+Vector3(.218,-rng.randf_range(1.65,4.83),.183)*s
   pipe(vine,end,.033,VINE)
   if k==1 and j%2==0:pendant(end,.71,MOON)
   else:
    for n in 4:oval(vine.lerp(end,(n+1)*.226),Vector3(.107,.515,.141)*s,LEAVES[(j+n)%4],b)
 crowns.add("crown",top+U*1.68,Vector3(3.32,1.75,3.217)*s,Color(LEAVES[2]),.54)

# Two rows of overlapping shingles climb up a flared roof. The roof edge
# curls up at each rib, like the fans growing on the trunks below.
func roof(c:Vector3,r:float,h:float,tint:String) -> void:
 var n:=24
 var rim:=c
 for tier in 3:
  var lower:=r*(1.-tier*.317)
  var upper:=r*(.641-tier*.317)
  var rise:=h*(.211+tier*.12)
  var dr:=lower-upper
  for i in n:
   var angle:=TAU*i/n
   var b:=Basis(U,angle)
   var flap:float=.105*cos(angle*6.)
   var start:=rim+b*Z*lower+U*flap
   var end:=rim+b*Z*upper+U*rise
   var frame:=Transform3D(b*Basis(X,atan2(rise-flap,dr)),(start+end)*.5)
   kit.part(frame,Vector3.ZERO,Vector3(lower*.272,.119,start.distance_to(end)+.064),tint if i%3 else VINE)
   kit.part(frame,-U*.089,Vector3(lower*.275,.098,start.distance_to(end)+.122),BARK)
   pipe(start+U*.04,end+U*.04,.045,GOLD if i%4==0 else TILE)
   if tier==0:
    var next:=rim+b*Z.rotated(U,TAU/n)*lower+U*.105*cos((i+1)*TAU/n*6.)
    pipe(start,next,.085,GOLD)
    if i%3==0:
     pipe(start,start-U*.508,.019,ROPE)
     pendant(start-U*.672,.69)
  rim+=U*(rise-.049)
 pipe(rim-U*.17,rim+U*.927,.116,GOLD)
 oval(rim+U*.515,Vector3(.244,.424,.244),TILE)
 box(rim+U*.94,Vector3.ONE*.17,HOT)

func raven(f:Transform3D,s:float) -> void:
 # Hand-shaped spread wings, tail and a turned head in dark enamel.
 var frame:=f.scaled_local(Vector3.ONE*s)
 kit.round_part(frame*Transform3D(Basis.IDENTITY.scaled(Vector3(.32,.66,.285)),Vector3.ZERO),NIGHT,true)
 kit.round_part(frame*Transform3D(Basis.IDENTITY.scaled(Vector3(.327,.318,.317)),Vector3(-.084,.593,.058)),SHADE,true)
 kit.part(frame,Vector3(-.48,.561,.095),Vector3(.447,.135,.184),GOLD)
 kit.part(frame,Vector3(-.187,.661,.339),Vector3.ONE*.074,HOT)
 for d:float in [-1.,1.]:
  var wing:=frame*Transform3D(Basis(Z,.493*d),Vector3(.824*d,.396,0))
  kit.part(wing,Vector3.ZERO,Vector3(1.42,.427,.196),NIGHT)
  kit.part(wing,U*.214,Vector3(1.5,.053,.238),GOLD)
  for i in 6:
   var quill:=wing*Transform3D(Basis(Z,-.52*d),Vector3((i-1.782)*.22*d,-.192,.002))
   kit.part(quill,Vector3.ZERO,Vector3(.246,.894-i*.057,.168),SHADE if i%2 else NIGHT)
   kit.part(quill,-U*(.414-i*.028),Vector3(.185,.058,.209),MOON if i==4 else TILE)
  var tail:=frame*Transform3D(Basis(Z,d*.28),Vector3(.144*d,-.623,0))
  kit.part(tail,Vector3.ZERO,Vector3(.203,.687,.159),NIGHT)
  kit.part(tail,-U*.281,Vector3(.211,.078,.173),GOLD)

func pavilion(at:Vector3,yaw:float,guild:bool) -> void:
 var f:=Transform3D(Basis(U,yaw),at)
 var center:=f*(-Z*2.576)
 obstacle(center+U*3.22,Vector3(7.36,6.553,7.36))
 var tone:=TILE if guild else "9f4e4d"
 roof(center+U*3.891,3.618,2.37,tone)
 for i in range(3,14):
  var panel:=Transform3D(f.basis*Basis(U,TAU*i/16.),center)
  var face:=panel.translated_local(Vector3(0,1.826,2.504))
  kit.part(face,Vector3.ZERO,Vector3(1.032,3.723,.219),RIDGE)
  kit.collision(face,Vector3(1.061,3.711,.219))
  kit.part(face,Vector3(.492,0,0),Vector3(.093,3.85,.302),BARK)
  for side in [-1.,1.]:
   var window:=face.translated_local(Z*.13*side)
   kit.part(window,U*.114,Vector3(.694,1.536,.048),HOT if i%2 else VINE)
   kit.part(window,U*.114,Vector3(.055,1.582,.082),BARK)
   for y in [-.653,.02,.592,.904]:
    kit.part(window,U*y,Vector3(.747,.059,.094),BARK)
 for d:float in [-1.,1.]:
  var foot:=f*(X*2.347*d-Z*.86)
  pipe(foot,foot+U*3.821,.146,BARK)
  solid(foot+U*1.89,Vector3(.3,3.778,.3))
  for y in [.13,.436,2.686,3.4]:pipe(foot+U*y,foot+U*(y+.127),.203,GOLD)
  var tie:=f*Vector3(2.071*d,3.721,.287)
  pipe(tie,tie-U*.69,.024,BRASS)
  pendant(tie-U*.819,1.181)
  if guild:
   var flag:=f*Vector3(d*2.69,2.396,-.222)
   var drop:=Transform3D(f.basis,flag)
   kit.part(drop,Vector3.ZERO,Vector3(.685,2.194,.061),DYE)
   for y in [-.95,.989]:kit.part(drop,U*y,Vector3(.721,.059,.1),GOLD)
   raven(drop.translated_local(Z*.087),.183)
  else:
   var pack:=f*Vector3(2.581*d,0,-.642)
   crate(pack,.729,TEAK)
   solid(pack+U*.353,Vector3(.721,.722,.721))
   drum(pack+U*.717,.249,.556,TILE)
 var board:=f*Vector3(0,2.716,.232)
 plaque(board,yaw,4.052,"RAVEN   GUILD" if guild else "SUPPLY   ROOST",63)
 if guild:
  raven(Transform3D(f.basis,f*Vector3(0,4.157,1.182)),.978)
  for d:float in [-1.,1.]:
   pipe(board+f.basis*X*d*1.53,board+f.basis*Vector3(d*1.53,.943,.21),.045,GOLD)
 var counter:=f.translated_local(-Z*1.168)
 kit.part(counter,U*.354,Vector3(4.217,.722,.743),tone)
 kit.collision(counter.translated_local(U*.362),Vector3(4.23,.731,.786))
 kit.part(counter,U*.78,Vector3(4.374,.128,.89),TEAK)
 kit.part(counter,Vector3(0,.785,.44),Vector3(4.411,.07,.051),GOLD)
 kit.part(counter,Vector3(0,.113,-.758),Vector3(3.49,.313,.823),BARK)
 for j in 4:
  kit.part(counter,Vector3(1.404,.883+j*.069,-.084),Vector3(.582,.065,.426),CREAM if j%2 else DYE)
 drum(counter*(-X*1.541+U*.844),.204,.336,BRASS)
 fire(counter.origin+U*2.241+f.basis*Z*1.032,6.55,"ffb66c")

const DYE:="92364c"
func gate() -> void:
 var entry:=Plan.GATE
 for s:float in [-1.,1.]:
  var post_at:=entry+Z*1.927*s
  pipe(post_at-U*.378,post_at+U*3.558,.203,BARK)
  solid(post_at+U*1.751,Vector3(.419,3.545,.419))
  for y in [.371,2.747,3.217]:pipe(post_at+U*y,post_at+U*(y+.172),.262,GOLD)
  shelf(post_at+X*.349+U*.318,.924,PI*.5)
  pendant(post_at+X*.551+U*2.244,1.014)
  pipe(post_at+U*2.748,post_at+X*.551+U*2.644,.049,TEAK)
  pipe(post_at+U*2.644+X*.551,post_at+U*2.39+X*.551,.019,ROPE)
  box(entry+Vector3(0,3.636,1.281*s),Vector3(.672,.198,2.83),TILE,0.,s*-.19)
 plaque(entry+U*3.134,PI*.5,3.614,"RAVEN  LODGE",58)
 raven(Transform3D(Basis(U,PI*.5),entry+Vector3(.194,4.129,0)),.785)
 fire(entry+U*2.93,5.84,"ffd085")

func fingerpost(start:Vector3,end:Vector3,text:String,tint:String) -> void:
 var edge:=Plan.end_at(start,end)
 var aim:=(start-edge).normalized()
 var yaw:=atan2(aim.x,aim.z)
 var f:=Transform3D(Basis(U,yaw),edge+U*2.934)
 for side:float in [-1.,1.]:
  var foot:=f*Vector3(1.54*side,-2.957,0.)
  pipe(foot-U*.247,foot+U*3.216,.093,BARK)
  for y in [1.086,2.539,3.11]:pipe(foot+U*y,foot+U*(y+.086),.123,GOLD)
  var spur:=foot+U*3.092
  pipe(spur,spur+f.basis*X*.394*side,.05,BARK)
  pendant(spur+f.basis*X*.36*side-U*.332,.731)
 plaque(f.origin,yaw,3.081,text,43,tint)

func fronds(p:Vector3,s:float) -> void:
 drum(p,.375*s,.493*s,RIDGE)
 for i in 9:
  var b:=Basis(U,i*2.399)*Basis(Z,.279+i*.151)
  oval(p+U*.423*s+b*U*.362*s,Vector3(.121,.52,.156)*s,LEAVES[i%4],b)
 for i in 3:
  var bud_at:=p+Vector3(.224,1.02+i*.124,0).rotated(U,i*2.397)*s
  pipe(p+U*.469*s,bud_at,.02,TILE)
  oval(bud_at,Vector3(.117,.194,.109)*s,DYE)
  box(bud_at+U*.139*s,Vector3.ONE*.106*s,HOT)

func lookout_details() -> void:
 fingerpost(Plan.HALL,Plan.STORES,"SUPPLY  ROOST",VINE)
 fingerpost(Plan.HALL,Plan.WATCH,"BLOOM  WATCH",NIGHT)
 fingerpost(Plan.STORES,Plan.HALL,"RAVEN  GUILD",DYE)
 fingerpost(Plan.WATCH,Plan.HALL,"RAVEN  GUILD",DYE)
 fingerpost(Plan.HALL,Plan.GATE,"LANDING  PAD",VINE)
 for base:Vector3 in [Plan.HALL,Plan.WATCH,Plan.STORES]:
  for i in 4:
   var b:=Basis(U,i*PI*.5)
   for k in 4:
    var v:=b*Z.rotated(U,(k-1.5)*.249)
    pipe(base+v*1.128,base+v*1.437,.021,BRASS)
 for pt:Vector3 in [Plan.HALL+Vector3(3.63,0.,-3.496),Plan.STORES+Vector3(3.281,0,2.798),Plan.WATCH+Vector3(-2.655,0.,3.564)]:
  for k in 3:fronds(pt+X*(k-1)*.785,1.235 if k==1 else .815)
  solid(pt+U*.275,Vector3(2.276,.531,.745))
 # Hanging brass chimes under the centre tree.
 var p:=Vector3(-64.,0.,34.)
 for i in 12:
  var b:=Basis(U,i*TAU/12.)
  var tip:=p+b*Vector3(0,9.326,2.67)
  pipe(p+U*8.74,tip,.071,RIDGE)
  pipe(tip,p+b*Z.rotated(U,TAU/12.)*2.67+U*9.326,.042,BRASS)
  var chime:=tip-U*(.823+.345*sin(i*1.5))
  pipe(tip,chime,.016,ROPE)
  if i%3==0:pendant(chime-U*.249,.912)
  else:
   for k in 3:
    var top:=chime+b*X*.172*(k-1)
    pipe(top,top-U*(.79+.127*k),.048,GOLD)
    box(top-U*(.821+.127*k),Vector3.ONE*.123,MOON)
 for i in 8:shelf(p+Z.rotated(U,i*2.4)*1.521+U*(2.385+i*.578),1.42,i*2.4)
 fire(p+Vector3(2.,7.48,1.),6.5,"67edcd")
