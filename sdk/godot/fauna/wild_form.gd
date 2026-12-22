# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## +Z forward. Meshes are shared, only moving joints and pigments are local.
const PAINT=preload("spirit.gdshader")
const FACE=preload("shapes/head.res")
const BODY=preload("shapes/body.res")
const EAR=preload("shapes/ear.res")
const GRAZERS=["hare","stag","shell","ram"]
const LIZARDS=["skink","sail","gill","frill"]
const SNAKES=["coil","hood","horn","tassel"]
const INSECTS=["bee","beetle","moth","darter"]
const BIRDS=["chick","wader","swift","owl"]
const ODDITIES=["spore","orb","bell","kite"]
const AIR=["bee","moth","darter","swift","spore","orb","bell","kite"]
const SHY=["hare","chick","swift","skink","darter"]
const PLACID=["ram","shell","beetle","wader","bell"]
static var sphere:SphereMesh
static var tubes:={}
var paints:={}
var solids:={}
var kind:String
var pigment:Color
var dark:Color
var flash:Color
const MILK=Color("fff1cf")
const INK=Color("341e32")
var neck:MeshInstance3D
var head:Node3D
var body:Node3D
var tail:Node3D
var ears:Array[Node3D]=[]
var wings:Array[Node3D]=[]
var feet:Array[Node3D]=[]
var fringe:Array[Node3D]=[]
var home:Vector3
var crown:Vector3
var stride:=0.
var leg_scale:=1.
var sleeping:=0.
var settled:=0.
var eating:=0.
var speed:=0.
var variant:=1.
var eye_height:=.45
var pace:=1.
var pattern:=0.
var ornate:=false
var alternate:=false

static func supports(k:String)->bool:
 return k in GRAZERS or k in LIZARDS or k in SNAKES or k in INSECTS or k in BIRDS or k in ODDITIES

func pivot(parent:Node3D,p:Vector3)->Node3D:
 var joint:=Node3D.new()
 parent.add_child(joint)
 joint.position=p
 return joint

func piece(parent:Node3D,mesh:Mesh,p:Vector3,s:Vector3,mat:Material)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.mesh=mesh;node.material_override=mat
 node.position=p;node.scale=s
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func solid(tint:Color)->StandardMaterial3D:
 if not solids.has(tint):
  var mat:=StandardMaterial3D.new()
  mat.albedo_color=tint;mat.roughness=.32 if tint==INK else .77
  if tint==flash:
   mat.emission_enabled=true;mat.emission=tint;mat.emission_energy_multiplier=.26
  solids[tint]=mat
 return solids[tint]

func paint(part:int)->ShaderMaterial:
 if not paints.has(part):
  var mat:=ShaderMaterial.new();mat.shader=PAINT
  for pair in [["base",pigment],["velvet",dark],["cream",MILK],["sun",pigment.lerp(MILK,.49)],["gem",flash],["blush",Color("fb9880")]]:
   mat.set_shader_parameter(pair[0],pair[1])
  mat.set_shader_parameter("part",part)
  mat.set_shader_parameter("patterned",ornate)
  if part==0:
   var style:=0
   if kind in LIZARDS:style=1
   elif kind in SNAKES:style=2
   elif kind in INSECTS:style=3
   elif kind=="owl":style=4
   elif kind in GRAZERS:style=5
   elif kind in BIRDS:style=6
   elif kind in ODDITIES:style=7
   mat.set_shader_parameter("face_type",style)
  paints[part]=mat
 return paints[part]

func oval(parent:Node3D,p:Vector3,s:Vector3,tint:Color)->MeshInstance3D:
 if not sphere:
  sphere=SphereMesh.new()
  sphere.radius=1.;sphere.height=2.;sphere.radial_segments=16;sphere.rings=10
 return piece(parent,sphere,p,s,solid(tint))

func stroke(parent:Node3D,a:Vector3,b:Vector3,r:float,tint:Color)->MeshInstance3D:
 var delta:=b-a
 var line:=oval(parent,(a+b)*.5,Vector3(r,delta.length()*.58,r),tint)
 line.quaternion=Quaternion(Vector3.UP,delta.normalized())
 return line

func bead(parent:Node3D,p:Vector3,r:float,tint:Color):
 oval(parent,p,Vector3.ONE*r,tint)

func face(parent:Node3D,p:Vector3,size:Vector3,nose:=false)->void:
 head=pivot(parent,p)
 head.scale=size
 piece(head,FACE,Vector3.ZERO,Vector3.ONE,paint(0))
 if nose:oval(head,Vector3(0,-.054,.274 if kind in GRAZERS else .245),Vector3(.033,.021,.019),INK)

# Each axial loft is built once. UV.x is arc progress for rings and the
# travelling lateral wave. The base stays attached to the neck or pelvis.
static func tube(style:String)->ArrayMesh:
 if tubes.has(style):return tubes[style]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 const SIDES=16
 const STEPS=36
 for i in STEPS+1:
  var u:=float(i)/STEPS
  var p:=Vector3(0,.075+.16*pow(1.-u,7.),.37-1.36*u)
  var r:=.077*(1.-pow(u,3.))+.002
  if style=="curl":
   var angle:=u*5.63
   var span:=.164-.093*u
   p=Vector3(.157+.127*u,.062+span*cos(angle),-.026-span*sin(angle))
   r=(.062-.043*u)*(.971+.029*cos(86.*u))
  elif style=="brush":
   p=Vector3(.055*sin(PI*u),.26*u+.32*u*u-.06*sin(TAU*u),-.675*sin(1.85*u))
   r=.065*(1.-u)+.158*pow(maxf(0.,sin(PI*u)),.78)+.001
  elif style=="lash":
   p=Vector3(.13*sin(PI*u),-.076*sin(PI*u)+.12*u*u,-.69*u)
   r=.116*(1.-u)+.004
  for j in SIDES:
   var angle:=TAU*j/SIDES
   var tangent:=Vector3(0.,-1.12*pow(1.-u,6.),-1.36)
   if style=="curl":
    var theta:=u*5.63
    var width:=.164-.093*u
    tangent=Vector3(.127,-.093*cos(theta)-5.63*width*sin(theta),.093*sin(theta)-5.63*width*cos(theta))
   elif style=="brush":tangent=Vector3(.055*PI*cos(PI*u),.26+.64*u-.06*TAU*cos(TAU*u),-1.249*cos(1.85*u))
   elif style=="lash":tangent=Vector3(.13*PI*cos(PI*u),-.076*PI*cos(PI*u)+.24*u,-.69)
   var a:=tangent.cross(Vector3.RIGHT).normalized()
   var n:=a*cos(angle)+a.cross(tangent).normalized()*sin(angle)
   st.set_normal(n);st.set_uv(Vector2(u,float(j)/SIDES))
   st.add_vertex(p+n*r)
   if i:
    var k:=i*SIDES+j
    var m:=i*SIDES+(j+1)%SIDES
    for index in [k-SIDES,m,k,m,k-SIDES,m-SIDES]:st.add_index(index)
 var mesh:=st.commit()
 tubes[style]=mesh
 return mesh

func build(g:Dictionary)->void:
 kind=g.rig;pattern=g.coat.phase
 alternate=g.get("alternate",false)
 pigment=g.coat.tone;flash=g.coat.shine;variant=.92+.18*g.body.crest
 ornate=g.coat.pattern=="stripes" and kind!="fox"
 dark=pigment.darkened(.67).lerp(INK,.62)
 body=pivot(self,Vector3.ZERO)
 if kind in GRAZERS or kind=="fox":grazer()
 elif kind in LIZARDS:reptile()
 elif kind in SNAKES:serpent()
 elif kind in INSECTS:insect()
 elif kind in BIRDS:bird()
 else:anomaly()
 if alternate:regional_traits()
 if g.has("strain"):field_crest(g.strain)
 home=body.position
 crown=head.position
 eye_height=home.y+crown.y
 if kind in SHY:pace*=1.18
 elif kind in PLACID:pace*=.82
 pace*=.91+.18*g.activity

func grazer():
 var shape:=Vector3.ONE
 if kind=="stag":shape=Vector3(.9,1.36,1.1)
 if kind=="ram":shape=Vector3(1.26,1.12,1.1)
 if kind=="shell":shape=Vector3(1.22,.64,1.06)
 if kind=="hare":shape=Vector3(.94,.96,.82)
 leg_scale=shape.y
 piece(body,BODY,Vector3.ZERO,shape,paint(1))
 var at:=Vector3(0,.515,.247)*shape
 if kind=="stag":
  at+=Vector3(0,.114,.055)
  neck=stroke(body,Vector3(0,.42,.12),at,.125,pigment)
 if kind=="shell":
  at+=Vector3(0,-.043,.134)
  oval(body,Vector3(0,.295,-.059),Vector3(.274,.213,.354),dark)
  for j in 9:
   var az:=TAU*j/9.
   var spot:=Vector3(.188*sin(az),.414,.25*cos(az)-.059)
   oval(body,spot,Vector3(.079,.059,.112),flash if j%3==0 else pigment.lightened(.26)).rotation.y=az
  oval(body,Vector3(0,.486,-.061),Vector3(.143,.078,.169),pigment)
 face(body,at,Vector3.ONE*(.74 if kind=="shell" else 1.),kind!="shell")
 if kind=="fox":
  tail=pivot(body,Vector3(0,.35,-.225))
  piece(tail,tube("brush"),Vector3.ZERO,Vector3.ONE*variant,paint(4))
 else:
  oval(body,Vector3(0,.355,-.375)*shape,Vector3.ONE*(.106 if kind=="hare" else .067),MILK)
 for s in [-1.,1.]:
  if kind=="shell":continue
  var ear:=pivot(head,Vector3(s*.124,.129,-.038))
  ears.append(ear)
  ear.rotation.y=s*.22
  if kind=="hare":
   oval(ear,Vector3.UP*.166,Vector3(.079,.245,.059)*variant,pigment)
   oval(ear,Vector3(0,.167,.026),Vector3(.054,.192,.04)*variant,Color("ffb8a2"))
  else:piece(ear,EAR,Vector3.ZERO,Vector3.ONE*variant if kind=="fox" else Vector3(.8,.72,.8),paint(2))
  if kind=="stag":
   var join:=Vector3(.168*s,.369,-.045)
   bead(head,join,.031,dark)
   stroke(head,Vector3(.081*s,.126,-.046),join,.033,dark)
   for j in (4 if alternate else 3):
    var tip:=join+Vector3(s*(j-1)*.106,.172-absf(j-1)*.039,(j-1)*.042)*variant
    stroke(head,join,tip,.019,flash);bead(head,tip,.022,flash)
  if kind=="ram":
   var horn_scale:=1.09 if alternate else .87
   piece(head,tube("curl"),Vector3.ZERO,Vector3(s,1.,1.)*horn_scale,paint(5))

func reptile():
 pace=.94
 oval(body,Vector3(0,.155,-.021),Vector3(.157,.122,.382),pigment)
 oval(body,Vector3(0,.123,.128),Vector3(.143,.096,.241),MILK)
 tail=pivot(body,Vector3(0,.14,-.27))
 piece(tail,tube("lash"),Vector3.ZERO,Vector3.ONE*variant,paint(4))
 face(body,Vector3(0,.22,.326),Vector3(1.04,.79,1.07))
 for s in [-1.,1.]:
  for j in [1.,-1.]:
   var leg:=pivot(body,Vector3(.092*s,.141,.199*j))
   feet.append(leg)
   var knee:=Vector3(.123*s,-.025,-.039*j)
   var toe:=Vector3(.143*s,-.12,.035)
   stroke(leg,Vector3.ZERO,knee,.047,pigment)
   stroke(leg,knee,toe,.033,dark)
   for digit in [-1.,0.,1.]:
    stroke(leg,toe,toe+Vector3(.056*s+.039*digit,0,.06-.039*s*digit),.014,flash)
  if kind=="gill" or kind=="frill":
   for j in (3 if kind=="gill" else 6):
    var theta:=j*(.73 if kind=="gill" else .4)-.85
    var root_at:=Vector3(.16*s,.017,-.042)
    var tip:=root_at+Vector3(.234*s*cos(theta),.263*sin(theta),-.116)*variant
    stroke(head,root_at,tip,.044,flash if j%2==0 or kind=="gill" else pigment)
    if kind=="gill":bead(head,tip,.032,MILK)
 for j in 7:
  var h:=(.095 if alternate else .051) if kind!="sail" else .11+.089*sin(PI*j/7.)
  oval(body,Vector3(0,.252,.19-j*.072),Vector3(.016,h,.05),flash if j%2==0 else pigment.lightened(.27)).rotation.x=-.42
 if kind=="skink":
  for j in 4:bead(tail,Vector3(.13*sin(.12*j*PI),.054,-.083*j),.037,flash)

func serpent():
 pace=.78
 var coil:=piece(body,tube("wave"),Vector3.ZERO,Vector3.ONE,paint(3))
 coil.extra_cull_margin=.22
 face(body,Vector3(0,.267,.364),Vector3(.78,.71,.86))
 for s in [-1.,1.]:
  if kind=="hood":
   oval(head,Vector3(.158*s,-.097,-.18),Vector3(.188,.264,.059),dark).rotation.z=-.36*s
   oval(head,Vector3(.206*s,-.047,-.131),Vector3(.116,.171,.025),flash).rotation.z=-.36*s
  elif kind=="horn":
   stroke(head,Vector3(.086*s,.14,-.05),Vector3(.163*s,.326,-.185),.048,flash)
  else:
   oval(head,Vector3(.174*s,.08,-.091),Vector3(.062,.103,.033),flash).rotation.z=-1.05*s
 if kind=="horn" or kind=="hood":
  for s in [-1.,1.]:
   stroke(head,Vector3(0,-.077,.269),Vector3(.035*s,-.109,.367),.008,Color("ed6190"))
 if kind=="tassel":
  tail=pivot(body,Vector3(0,.075,-.99))
  stroke(tail,Vector3.ZERO,Vector3.UP*.106,.018,dark)
  bead(tail,Vector3.UP*.118,.044,flash)

func insect():
 var flyer:=kind!="beetle"
 body.position.y=.71 if flyer else .178
 pace=1.24 if flyer else .72
 face(body,Vector3(0,.018,.2),Vector3(.76,.74,.65))
 bead(body,Vector3.ZERO,.146,dark)
 var length:=.41 if kind=="darter" else .209
 var r:=.059 if kind=="darter" else .16
 oval(body,Vector3(0,0,-length),Vector3(r,r,length+.047),pigment)
 if kind=="bee" or kind=="darter":
  for i in 3:
   var at:float=(i-1)*.54
   var ring:float=r*sqrt(1.-at*at)+.01
   oval(body,Vector3(0,0,-length+at*length),Vector3(ring,ring,.047),dark if kind=="bee" else flash)
  bead(body,Vector3(0,0,-length*2.),.055,flash)
 for s in [-1.,1.]:
  var tip:=Vector3(.216*s,.318,.05)
  stroke(head,Vector3(.05*s,.142,.0),tip,.012,dark)
  bead(head,tip,.03,flash)
  for i in 3:
   var leg:=pivot(body,Vector3(.09*s,-.032,.136-i*.134))
   feet.append(leg)
   var knee:=Vector3(.127*s,.035,.067*(1-i))
   var toe:=Vector3(.167*s,-.132,.122*(1-i))
   stroke(leg,Vector3.ZERO,knee,.022,dark)
   stroke(leg,knee,toe,.017,dark)
   bead(leg,toe,.019,flash)
  if not flyer:
   oval(body,Vector3(.096*s,.069,-.15),Vector3(.12,.14,.261),pigment)
   stroke(head,Vector3(0,.114,.169),Vector3(.112*s,.341,.265),.032,flash)
   for i in 3:bead(body,Vector3(.197*s,.139,-.282+.11*i),.025,flash)
  else:
   var wing:=pivot(body,Vector3(.064*s,.08,0))
   wings.append(wing)
   for j in (1 if kind=="bee" else 2):
    var span:float=(.32 if kind=="darter" else .248)*variant
    var chord:=.054 if kind=="darter" else (.182 if kind=="moth" else .107)
    var p:=Vector3((span+.026)*s,0,.085-j*chord*1.76)
    var angle:float=s*(.42*j-.22)
    oval(wing,p,Vector3(span,.021,chord),MILK if kind=="bee" else flash).rotation.y=angle
    if kind=="moth":
     for y in [-1.,1.]:
      oval(wing,p+Vector3(.093*s,.017*y,0),Vector3(.078,.008,.073),dark)
      oval(wing,p+Vector3(.097*s,.024*y,.014),Vector3(.042,.006,.039),MILK)

func bird():
 var tall:=kind=="wader"
 var air:=kind=="swift"
 body.position.y=.46 if tall else (.83 if air else .226)
 var length:=.32 if tall else .137
 var offset:=Vector3(0,length,.141)
 oval(body,Vector3.ZERO,Vector3(.167,.191,.245),pigment)
 oval(body,Vector3(0,-.018,.069),Vector3(.152,.174,.206),MILK)
 if tall:neck=stroke(body,Vector3(0,0,.065),offset,.081,MILK)
 face(body,offset,Vector3.ONE*(1.03 if kind=="owl" else .78))
 var bill:=(.126 if alternate else .165) if tall or air else (.036 if kind=="owl" else .058)
 oval(head,Vector3(0,-.061,.186+bill),Vector3(.044,.036,bill+.021),Color("ffac38")).rotation.x=.56 if kind=="owl" else .05
 for s in [-1.,1.]:
  if kind=="owl":
   oval(head,Vector3(.136*s,.144,-.07),Vector3(.053,.148,.061),pigment).rotation.z=-.61*s
  else:
   oval(head,Vector3(.041*s,.169,-.042),Vector3(.043,.106,.049),flash).rotation.x=-.75*s
  if not air:
   var foot:=pivot(body,Vector3(.076*s,0,0));feet.append(foot)
   var ankle:=Vector3(0,.02-body.position.y,.015)
   stroke(foot,Vector3.ZERO,ankle,.017,Color("f9954a"))
   oval(foot,ankle,Vector3(.041,.022,.081),Color("ffb544"))
  var wing:=pivot(body,Vector3(.132*s,.065,.032));wings.append(wing)
  for j in 4:
   var feather:=oval(wing,Vector3(s*.036,-.064,.012-j*.062),Vector3(.057,.14-j*.006,.065),flash if j==3 else pigment)
   feather.rotation.x=.45+j*.24
   if air:
    feather.scale.y*=1.74
    feather.position.y-=.12
  oval(body,Vector3(.054*s,.05,-.222),Vector3(.069,.046,.19),flash).rotation.x=.38

func anomaly():
 body.position.y=.79
 pace=.7
 face(body,Vector3.ZERO,Vector3(.92,.93,.91))
 if kind=="orb":
  tail=pivot(body,Vector3.ZERO)
  var ring:=TorusMesh.new()
  ring.inner_radius=.351;ring.outer_radius=.374
  ring.rings=32;ring.ring_segments=8
  piece(tail,ring,Vector3.ZERO,Vector3.ONE,solid(flash))
  for i in 3:bead(tail,Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3.)*.36,.027+.01*i,MILK)
 elif kind=="kite":
  for s in [-1.,1.]:
   var wing:=pivot(body,Vector3(.124*s,0,-.062));wings.append(wing)
   for j in 5:
    var span:float=.32-j*.051
    oval(wing,Vector3(s*span*.86,0,-.084*j),Vector3(span,.051,.092),pigment.lerp(flash,j*.24)).rotation.y=s*.42
  tail=pivot(body,Vector3(0,0,-.116))
  piece(tail,tube("lash"),Vector3.ZERO,Vector3(.66,.67,1.39),paint(4))
 else:
  var cap:=kind=="spore"
  oval(head,Vector3(0,.182,0),Vector3(.37,.158,.36) if cap else Vector3(.276,.232,.248),pigment)
  oval(head,Vector3(0,.12,0),Vector3(.374,.049,.36) if cap else Vector3(.28,.032,.25),flash)
  for j in 8:
   var axis:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/8.)
   var strand:=pivot(body,axis*.136-Vector3.UP*.086)
   fringe.append(strand)
   var reach:=.14 if cap else .27+.089*(j%2)
   stroke(strand,Vector3.ZERO,Vector3.DOWN*reach,.02,dark)
   bead(strand,Vector3.DOWN*reach,.024,flash)
   bead(head,axis*(.235 if cap else .19)+Vector3.UP*(.286 if cap else .328),.036,MILK)
  if cap:
   tail=pivot(body,Vector3.ZERO)
   for j in 5:bead(tail,Vector3.RIGHT.rotated(Vector3.UP,j*TAU/5.)*.423,.023,flash)

# The brush-tail follows the baked gait. For other body plans the cadence
# follows actual distance (including interpolated peer movement), never FPS.
func move_paws(rig:Skeleton3D,cycle:float,bounce:float):
 var reach:=Vector4.ZERO
 var lift:=Vector4.ZERO
 for i in 4:
  var signum:=1. if i==0 or i==3 else -1.
  if rig:
   var joint:int=[19,20,27,28][i]
   var rest:=rig.get_bone_rest(joint).origin
   var d:=rig.get_bone_pose_position(joint)-rest
   reach[i]=clampf(d.z*.52,-.102,.102)*speed
   lift[i]=clampf(d.y*.82,0.,.094)*speed
  elif kind=="hare":
   reach[i]=cos(cycle)*speed*(.072 if i<2 else -.069)
   lift[i]=bounce*.044
  else:
   reach[i]=cos(cycle)*signum*speed*.084
   lift[i]=maxf(0.,-sin(cycle)*signum)*speed*.074
 var tuck:=sleeping*(1.-speed)
 if tuck>0.:
  reach+=Vector4(.071,.071,.035,.035)*tuck
  lift+=Vector4.ONE*.097*tuck
 var mat:ShaderMaterial=paints[1]
 mat.set_shader_parameter("reach",reach)
 mat.set_shader_parameter("lift",lift)

func animate(dt:float,distance:float,behavior:String,time:float,rig:Skeleton3D)->void:
 var fleeing:=behavior=="Fleeing"
 var ambush:=behavior=="Ambushing"
 var pounce:=behavior=="Pouncing"
 var active:=distance>.00001
 var feeding:=behavior in ["Feeding","Drinking"]
 sleeping=move_toward(sleeping,1. if behavior=="Sleeping" and not active else 0.,dt*2.)
 settled=move_toward(settled,1. if behavior in ["Sleeping","Sheltering"] and not active else 0.,dt*2.6)
 eating=move_toward(eating,1. if feeding else 0.,dt*3.7)
 speed=move_toward(speed,1. if active else 0.,dt*11.)
 var step_size:=(.68 if kind=="hare" else .494)*variant
 stride=fposmod(stride+distance*TAU/step_size,TAU)
 var breath:=sin(time*2.65)
 var nod:=sin(time*7.4)*eating
 var bounce:=maxf(0.,sin(stride))*speed
 var listen:=maxf(0.,sin(time*1.57))*(1.-eating)*(1.-speed)
 listen*=1.-settled
 var t:=time*2.2
 var sway:=sin(t+pattern)
 var air:=kind in AIR
 body.position=home
 if air:
  var floor_y:=.57 if kind=="bell" else .32
  body.position.y+=.066*breath-eating*(home.y-floor_y)+.023*nod
  body.position.y=lerpf(body.position.y,floor_y+.009*breath,settled)
  body.rotation.z=sway*.101*(1.-settled)
  body.rotation.x=speed*.18+.055*breath
 head.position=crown
 head.rotation.y=.41*listen*sway
 head.rotation.z=.125*listen*sin(t)
 head.rotation.x=.038*breath+.096*nod
 if kind=="fox" or kind in GRAZERS:
  var hop:=.138*bounce if kind=="hare" else 0.
  body.position.y+=hop-.097*sleeping*(1.-speed)*leg_scale
  move_paws(rig,stride,bounce)
  var low:=.193 if kind=="shell" else (.48 if kind=="stag" else .255)
  head.position+=Vector3(0,.007*breath-eating*(crown.y-low)+.018*nod+.015*speed*sin(2.*stride),.105*eating)
  head.rotation.x+=.5*eating-.106*speed
  for j in ears.size():
   var tilt:=(1.32 if alternate else .24) if kind=="hare" else (.43 if kind=="fox" else 1.26)
   ears[j].rotation.z=(1. if j==0 else -1.)*(tilt+.23*eating+.16*bounce+.17*listen*sin(time*13.+j))
   ears[j].rotation.x=-.37*speed-sleeping*(1.04 if kind=="hare" else .47)
  if tail:
   tail.rotation.x=-.061-.224*eating+.029*breath
   tail.rotation.y=lerpf(.19*sin(t)+.13*speed*cos(stride),1.14,sleeping)
 elif kind in LIZARDS:
  tail.rotation.y=.26*sin(t)+.48*sin(stride)*speed
  head.rotation.x+=.316*eating
  head.position.y+=.009*breath-.026*eating
  body.rotation.y=.089*speed*cos(stride)
 elif kind in SNAKES:
  var angle:=stride+.46*sway
  var width:=(.048 if alternate else .082)+.069*speed
  var mat:ShaderMaterial=paints[3]
  mat.set_shader_parameter("wave",angle);mat.set_shader_parameter("amplitude",width)
  if tail:tail.position.x=sin(angle-10.)*width
  head.rotation.x+=.41*eating
  head.position.y+=.013*breath-.065*eating
 elif kind in BIRDS:
  var dip:=eating*(.74+.26*sin(time*8.7))
  head.rotation.x+=.68*dip
  head.position+=Vector3(0,-dip*(.37 if kind=="wader" else .105)+speed*.021*sin(stride*2.),dip*.176)
  if kind=="wader":head.position.y-=.097*dip
 elif kind in ODDITIES:
  if tail:
   if kind=="kite":tail.rotation.y=.38*sway
   else:tail.rotation=Vector3(.32*sway,t*.68,.47)
  for j in fringe.size():
   fringe[j].rotation.x=.23*sin(t+j*.79)+.37*speed
   fringe[j].rotation.z=.34*cos(t+j*.79)
  if kind=="bell":head.scale=Vector3(.92,.93,.91)*(1.+.066*sway)
 if ambush or pounce:
  head.rotation.y*=.09
  if kind=="fox":
   head.position.y-=.097 if ambush else .036
   head.position.z+=.062
   tail.rotation.x+=.34 if ambush else -.31
  elif kind in SNAKES:
   head.position.y+=.06 if ambush else -.025
   head.position.z+=.082 if pounce else -.037
  elif kind=="owl":
   head.rotation.x+=.42 if ambush else .25
 if settled>0.:
  head.rotation.y+=sleeping*(.85 if kind in BIRDS else .28)
  head.rotation.x+=settled*.26
  head.position.y-=settled*minf(.102,absf(crown.y)*.22)
 if neck:
  var base:=Vector3(0,.42,.12) if kind=="stag" else Vector3(0,0,.065)
  var delta:=head.position-base
  neck.position=base+delta*.5
  neck.scale.y=delta.length()*.61
  neck.quaternion=Quaternion(Vector3.UP,delta.normalized())
 var blink:=maxf(0.,1.-absf(fposmod(time,4.4)-2.1)*11.)
 paints[0].set_shader_parameter("blink",maxf(blink,sleeping))
 for i in wings.size():
  var rate:=(4. if kind=="kite" else (10. if kind=="moth" else 24.))*variant
  var swing:float=sin(rate*time)*.64
  if kind in BIRDS:swing=1.39+swing if air else .16+.05*sway+(.87+.62*sin(time*18.) if fleeing else 0.)
  if kind=="owl" and behavior in ["Stalking","Returning","Pouncing","Ambushing"]:
   swing=1.45+.08*sway if ambush or pounce else 1.13+.63*sin(10.*time)
  swing=lerpf(swing,.12 if kind in BIRDS else 1.21,settled)
  wings[i].rotation.z=swing*(1. if i==0 else -1.)
 for i in feet.size():
  var foot:=feet[i]
  if air:
   foot.rotation.x=.28+.12*sin(t+i)
  else:
   var offset:=stride+(PI if i%2==1 else 0.)
   if kind in LIZARDS and i>=2:offset+=PI
   foot.rotation.x=-cos(offset)*speed*(.23 if kind=="wader" else .48)
   foot.position.y=(-.032 if kind=="beetle" else (.141 if kind in LIZARDS else 0.))+.043*maxf(0.,-sin(offset))*speed

# Features attached to articulated parts inherit their movement.
func regional_traits()->void:
 match kind:
  "shell","spore":
   for j in 5:
    var axis:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/5.)
    var base:=Vector3(0,.462,-.066) if kind=="shell" else Vector3(0,.277,0)
    var stem:=base+axis*.086
    stroke(body,stem,stem+axis*.116+Vector3.UP*(.12+.045*(j%2)),.037,flash)
  "coil","horn","skink","sail":
   for j in 3:
    var needle:=Vector3(0,.132,-.079*j)
    stroke(head,needle,needle+Vector3(0,.173-j*.024,-.062),.037,flash)
  "tassel":
   for j in 2:bead(tail,Vector3(0,.164+.054*j,0),.032-j*.007,flash)
  "orb":
   var hoop:=TorusMesh.new()
   hoop.inner_radius=.275;hoop.outer_radius=.293;hoop.rings=32;hoop.ring_segments=8
   piece(tail,hoop,Vector3.ZERO,Vector3.ONE,solid(MILK)).rotation.z=1.06
  "chick","wader","swift":
   for s in [-1.,1.]:
    stroke(head,Vector3(.043*s,.13,-.09),Vector3(.088*s,.249,-.336),.034,flash)
    stroke(body,Vector3(.052*s,.034,-.2),Vector3(.154*s,.144,-.524),.041,pigment)
  "beetle","bee","darter","moth":
   for s in [-1.,1.]:
    if kind=="beetle":
     stroke(head,Vector3(.1*s,-.076,.123),Vector3(.227*s,-.12,.314),.036,flash)
    else:
     var wing:=wings[0 if s>0. else 1]
     var p:=Vector3(.298*s,0,-.043 if kind!="moth" else -.28)
     stroke(wing,p,p+Vector3(.152*s,0,-.269),.039,pigment)
     bead(wing,p+Vector3(.152*s,0,-.269),.038,flash)
  "kite","gill","frill","hood","owl","bell":
   for s in [-1.,1.]:
    for j in 3:
     var root_at:=Vector3(s*.161,.037-.036*j,-.052)
     var tip:=root_at+Vector3(s*(.172-.023*j),.219-j*.058,-.088)
     stroke(head,root_at,tip,.03,flash if j==0 else pigment)

func field_crest(strain:String)->void:
 for sign_x in [-1.,1.]:
  var base:=Vector3(.118*sign_x,.12,-.057)
  match strain:
   "Aurora":
    for j in 3:
     var ray:=Vector3(sign_x*(.115+.036*j),.064+.067*j,-.093)
     sprig_glow(base,base+ray,.021)
   "Briar":
    var tip:=base+Vector3(.079*sign_x,.145,-.1)
    stroke(head,base,tip,.031,dark)
    for side in [-1.,1.]:
     sprig_glow(tip,tip+Vector3(.061*side,.12,-.022),.025)
   "Comet":
    for j in 4:
     var origin:=base+Vector3(sign_x*(.043*j),.104+.067*sin(j*.88),-.095*j)
     var gem:=oval(head,origin,Vector3(.024,.057,.025)*(1.-j*.118),flash)
     gem.rotation.z=-sign_x*(.5+j*.185)

func sprig_glow(a:Vector3,b:Vector3,r:float)->void:
 stroke(head,a,b,r,flash)
 bead(head,b,r*.83,MILK)
