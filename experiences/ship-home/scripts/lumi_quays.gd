# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The three quays share a single inlaid surface. Only the paths, buildings
## and stalls have collision. All positions are local to this pocket.
const V=preload("res://scripts/lumi_vessels.gd")
const Form=V.Form
const Citizen=preload("res://addons/avatar/lumi/citizen.gd")
const Trade=preload("res://scripts/lumi_exchange.gd")
const LAYER:=1<<15
const HORIZON:=1<<14
const UP:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const GOLD:=V.BRASS
const MINT:=V.JADE
const AMBER:=V.HONEY
const IVORY:=V.PEARL
const INK:=V.INK
const ROSE:=Color("ff6588")
const IRIS:=Color("a899ff")
const LAKE:=Color("166283")
const SLATE:=Color("354867")
const DISKS:=[Vector3.ZERO,Vector3(-23,0,-15),Vector3(23,0,-15)]
const DYES:=[AMBER,MINT,ROSE]
const APRON:=Vector3(0,0,20)
const LIFT:=Vector3(0,0,8.1)
const SPAWN:=Vector3(0,.05,4.)
const TRADERS:=[Vector3(.68,0,.4),Vector3(-21.,0,-14.),Vector3(21.,0,-14.)]
const MOORS:=[Vector3(0,6,-17),Vector3(-34,3,-13),Vector3(34,3,-13)]
var flock:=preload("current_flock.gd").new()
var citizens:Array[Node3D]=[]
var runners:Array[Node3D]=[]
var boats:Array[Node3D]=[]
var bales:Array[Node3D]=[]
var hull
var environment:=Environment.new()
var sky:=ShaderMaterial.new()
var fill:=OmniLight3D.new()
var form:=Form.new()
var base:=StaticBody3D.new()

static func radial(angle:float)->Vector3:
 return Vector3(sin(angle),0.,cos(angle))

func surface(geo:Form)->MeshInstance3D:
 var item:=MeshInstance3D.new()
 item.mesh=geo.bake();item.layers=LAYER
 add_child(item)
 return item

func solid(p:Vector3,r:float,height:float)->void:
 var s:=CylinderShape3D.new();s.radius=r;s.height=height
 var col:=CollisionShape3D.new();col.shape=s;base.add_child(col);col.position=p

func roundel(p:Vector3,r:float,w:float,dye:Color,glow:=.0,n:=48)->void:
 form.hoop(p,X*r,Z*r,w,dye,glow,.52,n)

func loft(p:Vector3,k:float,rings:Array,n:=36)->void:
 for i in rings.size():
  var v:Array=rings[i]
  form.ring(p+UP*v[0]*k,X*v[1]*k,Z*v[1]*k,v[2],n,v[3] if v.size()>3 else 0.,.29)
  if i:form.join(n)

func disc(p:Vector3,r:float,dye:Color)->void:
 solid(p-UP*.4,r,.8)
 loft(p,r,[[-.88,.01,dye,1.6],[-.56,.19,GOLD],[-.37,.64,LAKE],[-.29,.73,INK],[-.16,.87,INK],[-.10,.99,GOLD],[-.04,1.,SLATE],[0.,1.,SLATE],[0.,.93,SLATE],[0.,.92,INK],[0.,.88,INK],[0.,.87,SLATE],[0.,.001,SLATE]],80)
 for f in [.47,.8,.89,.959]:roundel(p,r*f,.021,GOLD,.22,80)
 roundel(p-UP*.87,r*.99,.098,dye,1.5,72)
 roundel(p-UP*3.,r*.70,.15,GOLD,.27)
 for j in 24:
  var d:=radial(j*TAU/24.)
  var q:=p+d*r*.94
  form.pipe([p+d*r*.46,q],.014,INK)
  form.pipe([p+d*r*.88,p+d*r*.92],.036,dye,1.)
  var low:=q-UP*(2.+2.*sin(j*14.)**2)
  form.pipe([q-UP*.3,low,p+d*r*.64-UP*4.6],.064,GOLD)
  form.oval(low,Vector3(.10,.28,.1),dye,1.7)

# The inlays radiate in the same colours as the bridge lamps.
func compass(p:Vector3,r:float,dye:Color)->void:
 var base_point:=p+UP*.006
 for i in 12:
  var d:=radial(TAU*i/12.)
  var side:=UP.cross(d)
  var centre:=base_point+d*r*.304
  form.hoop(centre,d*r*.153,side*r*.046,.014,GOLD,.22,.47,20)
  form.pipe([centre+d*(r*.067),centre+d*(r*.13)],.023,dye,.82)
  for j in 3:
   var v:=radial(TAU*(i*3+j)/36.)
   form.pipe([base_point+v*r*.507,base_point+v*r*.778],.011,INK)
  form.pipe([base_point+d*r*.16,base_point+d*r*.421],.021,INK)
 roundel(base_point,r*.139,.043,GOLD,.19)
 roundel(base_point,r*.105,.022,dye,.97)

func span(i:int,j:int)->void:
 var a:Vector3=DISKS[i];var b:Vector3=DISKS[j]
 var end:=(b-a).normalized()
 var side:=UP.cross(end)
 var axis:=Basis(side,UP,end)
 var p:=(a+b)*.5
 var length:=a.distance_to(b)-17.8
 var s:=BoxShape3D.new();s.size=Vector3(3.7,.36,length)
 var c:=CollisionShape3D.new();c.shape=s;base.add_child(c)
 c.transform=Transform3D(axis,p-UP*.18)
 form.box(p-UP*.205,Vector3(1.86,.20,length*.5),SLATE,.25,axis)
 for k in ceili(length):
  var point:=p+end*(k-length*.5+.4)
  form.pipe([point-1.8*side,point+1.8*side],.018,INK)
 for sign_x in [-1.,1.]:
  var mid:Vector3=p+side*1.72*sign_x
  var w:=end*(length*.5-.6)
  form.pipe([mid-w,mid+w],.084,GOLD,.11,.7)
  form.pipe([mid-w+UP*.6,mid+w+UP*.6],.042,DYES[j],1.25)
  for k in 7:
   var foot:=mid+w*(k/3.-1.)
   form.pipe([foot-UP*.53,foot+UP*.64],.064,GOLD,.15,.72)
   if k%3==0:form.oval(foot+UP*.70,Vector3(.085,.159,.085),DYES[j],1.95)
  for k in 5:
   var at:Vector3=mid-w+end*.68*k-side*sign_x*.52
   form.pipe([at,at+end*.36-side*sign_x*.33],.032,DYES[j],.73)
  var gate:=mid-w
  form.pipe([gate,gate+UP*2.,gate+UP*2.7-side*.34*sign_x,gate+UP*3.38-side*1.72*sign_x],.095,GOLD,.12,.58)
  form.oval(gate+UP*2.14,Vector3(.13,.34,.13),DYES[j],1.24)

# The upper roof folds back under itself. Separate copper splines follow
# the silhouette of each shell and meet at the detachable lantern.
func bud(p:Vector3,k:float,dye:Color,far:=false)->void:
 var n:=12 if far else 28
 loft(p,k,[[0.,1.82,INK],[.35,2.,GOLD],[.47,1.86,IVORY],[.78,1.66,IVORY],[2.25,1.47,LAKE],[2.4,1.75,GOLD],[2.64,2.28,INK],[2.76,2.3,dye,1.],[2.88,2.17,LAKE],[3.92,1.34,LAKE],[4.43,.67,INK],[4.88,.30,GOLD],[5.26,.06,dye,1.]],n)
 for i in 6 if far else 10:
  var d:=radial(TAU*i/(6. if far else 10.))
  var face:=Basis(Vector3.UP,atan2(d.x,d.z))
  form.oval(p+(d*1.59+UP*1.47)*k,Vector3(.31,.66,.14)*k,dye,1.05,.15,face,8 if far else 14)
  if not far:
   form.hoop(p+(d*1.64+UP*1.47)*k,face.x*.338*k,(UP-.12*d)*.69*k,.048*k,GOLD,.1,.77,16)
   form.pipe([p+(d*2.25+UP*2.77)*k,p+(d*1.45+UP*3.94)*k,p+(d*.72+UP*4.46)*k,p+UP*4.98*k],.05*k,GOLD,.16,.8)
 form.oval(p+UP*5.42*k,Vector3(.19,.38,.19)*k,dye,1.45)
 if not far:
  solid(p+UP*1.8*k,k*1.80,k*3.6)
  form.hoop(p+UP*5.42*k,X*.48*k,UP*.77*k,k*.047,GOLD,.26,.65)

func garden(p:Vector3,k:float,dye:Color)->void:
 loft(p,k,[[0.,.58,INK],[.4,.94,LAKE],[.5,.95,GOLD],[.53,.02,INK]],20)
 for i in 11:
  var d:=radial(i*2.40)
  var q:=p+(UP*(1.3+.62*sin(i*1.83))+d*.87)*k
  var stem:=p+(.53*d+.63*UP)*k
  form.pipe([p+.43*UP*k,stem,q],k*.029,LAKE)
  form.oval((q+stem)*.5,Vector3(.13,.36,.09)*k,V.LEAF,.23,.17,Basis(UP.cross(d),.61),8)
  for j in 4:
   var leaf:=radial(j*1.571)
   form.oval(q+.102*leaf*k,Vector3(.13,.21,.084)*k,dye,.53,.04,Basis(UP.cross(leaf),.81),8)
  form.oval(q+UP*.18*k,Vector3(.08,.13,.08)*k,IVORY,1.86)
 solid(p+UP*.49*k,.86*k,.98*k)

func market(i:int)->void:
 var p:Vector3=TRADERS[i]
 var dye:Color=DYES[i]
 var v:Vector3=Vector3(0,0,-1) if i==0 else (DISKS[i]-p).normalized()
 var side:=v.cross(UP)
 var b:=Basis(-side,UP,v)
 var q:=p+v*1.33
 for s in [-1.,1.]:
  var leg:Vector3=q+side*1.58*s
  form.pipe([leg,leg+UP*2.31,q+UP*2.98],.063,GOLD,.12,.67)
  form.oval(leg+UP*1.95,Vector3(.14,.24,.14),dye,1.54)
  solid(leg+UP*1.1,.13,2.2)
 for j in 9:
  var t:=j*.25-1.
  var peak:=q+side*t*1.8+UP*(2.7-t*t*.36)
  form.oval(peak,Vector3(.292,.119,1.11),IVORY if j%2 else dye,.17,.17,b*Basis(Vector3.RIGHT,.14))
  form.oval(peak-v*1.05-UP*.16,Vector3(.072,.117,.072),AMBER,1.4)
 solid(p+UP*.47,.31,.94)
 var shelf:=q+side*.82
 form.box(shelf+UP*.29,Vector3(.65,.32,.32),V.INK,.4,b)
 form.box(shelf+UP*.59,Vector3(.72,.046,.38),GOLD,.65,b)
 var pile:=Form.new()
 for j in 5:
  var tip:=shelf+side*(.41*(j%3-1)+(.2 if j>2 else 0.))+UP*(.81+(.29 if j>2 else .0))
  pile.oval(tip,Vector3(.185,.16,.23),dye,.55,.25,b)
  pile.hoop(tip,side*.18,UP*.164,.032,IVORY)
 for j in 5:
  var slat:=shelf+side*(j-2)*.246-v*.325
  form.pipe([slat+UP*.062,slat+UP*.54],.018,GOLD,.2)
 form.hoop(shelf+UP*.31-v*.35,side*.165,UP*.163,.025,GOLD,.24)
 form.oval(shelf+UP*.31-v*.35,Vector3(.079,.113,.067),dye,1.15)
 bales.append(surface(pile))
 solid(shelf+UP*.36,.58,.72)
 var local:=Citizen.new();add_child(local);local.configure(i,[0,2,1][i],Trade.NAMES[i]);local.equip(true)
 local.position=p;local.rotation.y=atan2(-v.x,-v.z)
 citizens.append(local)
 var lamp:=OmniLight3D.new();add_child(lamp);lamp.position=p-v*1.27+UP*1.84
 lamp.light_color=IVORY.lerp(dye,.25);lamp.omni_range=5.8;lamp.light_energy=2.85
 lamp.layers=LAYER;lamp.light_cull_mask=LAYER|(1<<17)

func scenery()->void:
 for i in 3:
  var p:Vector3=DISKS[i]
  disc(p,9.4,DYES[i]);compass(p,9.4,DYES[i]);market(i)
  for sign_x in [-1.,1.]:
   if i==0:
    garden(Vector3(sign_x*3.5,0,-2.),1.13,AMBER)
    bud(Vector3(sign_x*5.6,0,-4.7),.81,MINT)
   else:
    bud(p+Vector3(sign_x*3.,0,-5.),1.03 if sign_x>0 else 1.33,DYES[i])
    garden(p+Vector3(sign_x*1.97,0,3.9),1.18,DYES[i])
 span(0,1);span(0,2);span(1,2)
 disc(APRON,12.65,MINT);compass(APRON,12.65,MINT)
 for i in 2:
  var runner:=Citizen.new();add_child(runner)
  runner.configure(1-i,1,"Spindle"+str(i));runner.equip(true)
  runners.append(runner)
 roundel(LIFT,.9,.061,MINT,1.43)
 # Light looms tensioned between the spires at the sailmakers.
 for i in 5:
  var p:Vector3=DISKS[2]+Vector3(-3.1,2.9+i*.49,-4.98)
  form.pipe([p,p+Vector3(2.7,-1.,.61),p+X*6.],.025,ROSE if i%2 else AMBER,1.43)
 for i in 4: garden(DISKS[1]+Vector3(-5.,0,-2.+1.52*i),.79,ROSE if i%2 else MINT)
 for i in 2:
  var end:=Vector3(-5.6 if i==0 else 5.6,4.16,-4.7)
  var landing:Vector3=DISKS[1+i]+Vector3(3. if i==0 else -3.,5.36,-5.)
  var wire:=PackedVector3Array()
  for j in 25:
   var point:=end.lerp(landing,j/24.)-UP*2.21*sin(j*PI/24.)
   wire.append(point)
   if j%2==1:
    form.pipe([point,point-UP*.36],.016,GOLD)
    form.oval(point-UP*.39,Vector3(.096,.174,.096),DYES[1+i] if j%4==1 else IVORY,1.84)
  form.pipe(wire,.027,GOLD,.23)
 for i in 20:
  var d:=radial(TAU*i/20.)
  var p:=d*(84.+12.*cos(i*1.7))+UP*(sin(i*4.35)*9.-3.)
  var r:=.89+.52*(1.+sin(6.6*i))
  loft(p,r,[[-6.,.1,AMBER,1.],[-2.,2.4,LAKE],[0.,4.,INK],[.3,4.,GOLD],[.42,.0,INK]],16)
  bud(p,r*1.52,DYES[i%3],true)
  bud(p+d.cross(UP)*3.2*r,r*.68,DYES[(i+1)%3],true)
  for j in 4:
   var point:=p+radial(j*PI*.5)*2.1*r
   form.pipe([point,point-UP*(r*(5.+j))],.043,GOLD,.21)
   form.oval(point-UP*(r*(5.+j)),Vector3(.16,.46,.16),MINT,1.22)
 # Nested hoops around an open channel, never a sealed dome.
 for i in 4:
  var centre:=Vector3(0,9.+i*.7,-36.-i*4.)
  var tilt:=Basis(Vector3.FORWARD,i*.41)
  form.hoop(centre,tilt.x*(12.-i*1.6),tilt.y*(14.-i*1.5),.16,GOLD,.44,.79,72)
  form.hoop(centre,tilt.x*(11.63-i*1.6),tilt.y*(13.63-i*1.5),.074,MINT,1.84,.3,72)
  for j in 12:
   var angle:=TAU*j/12.
   var point:=centre+tilt.x*(12.-i*1.6)*cos(angle)+tilt.y*(14.-i*1.5)*sin(angle)
   form.oval(point,Vector3(.29,.47,.29),IVORY,1.51)
 surface(form);form=null

func build(ship)->void:
 add_child(base);add_child(flock)
 sky.shader=preload("res://shaders/lumi_stream.gdshader")
 environment.background_mode=Environment.BG_COLOR
 environment.background_color=INK
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.ambient_light_color=Color("b9caff");environment.ambient_light_energy=.77
 environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 environment.glow_enabled=RenderingServer.get_current_rendering_method()!="gl_compatibility"
 environment.glow_intensity=.62;environment.glow_bloom=.014
 environment.tonemap_exposure=.46
 environment.tonemap_mode=Environment.TONE_MAPPER_ACES
 var sun:=DirectionalLight3D.new();add_child(sun)
 sun.rotation_degrees=Vector3(-48,37,0);sun.light_color=Color("ffdcac")
 sun.light_energy=.91;sun.light_cull_mask=LAYER|(1<<17)
 scenery()
 hull=ship.ExteriorScene.instantiate();add_child(hull)
 if ship.exterior.industrial:hull.switch_model(true,ship.art)
 for i in 3:
  for j in 2:
   var boat:=V.new();add_child(boat);boat.build((i+1)%3 if not j else 0)
   boat.scale=Vector3.ONE*(.6 if not j else .28)
   boats.append(boat)
 for item in find_children("*","VisualInstance3D",true,false):item.layers=LAYER
 # The pilot retains the normal cabin layer throughout the excursion.
 fill.light_color=Color("a6efff");fill.light_energy=1.8;fill.omni_range=6.
 fill.layers=LAYER;fill.light_cull_mask=ship.Exterior.CABIN_LAYER
 add_child(fill)
 # Purely emissive horizon. Do not rebuild radiance cubemaps on every frame
 # of a dive or allocate another environment texture on each visit.
 var skybox:=MeshInstance3D.new();add_child(skybox)
 skybox.layers=HORIZON;skybox.mesh=SphereMesh.new();skybox.material_override=sky
 skybox.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 skybox.extra_cull_margin=190.

func convoy(world,dt:float)->void:
 var now:float=world.now+world.fraction
 flock.harbour(dt,now,LAYER)
 for i in 3:
  var t:=Trade.phase(now,i)
  if i:
   # Light runners collect consignments at the pier and turn on the far
   # apron. Their path stays on the walkable part of their bridge.
   var runner:=runners[i-1]
   var bearing:Vector3=DISKS[i].normalized()
   var trip:=fposmod(t,48.)
   var returning:=trip>=24.
   var progress:=clampf(fposmod(trip,24.)-1.5,0.,21.)
   var along:=21.-progress if returning else progress
   runner.position=bearing*(5.4+.82*along)+UP.cross(bearing)*.87
   runner.rotation.y=atan2(bearing.x,bearing.z)+(PI if returning else 0.)
   runner.step(dt,.82 if progress>0. and progress<21. else 0.)
  var point:Vector3=MOORS[i]
  var outward:=Vector3(point.x,0.,point.z).normalized()
  var turn:=outward.cross(UP)
  var u:=maxf(0.,(t-Trade.STOP)/(Trade.PERIOD-Trade.STOP))
  var angle:=TAU*smoothstep(0.,1.,u)
  var course:=turn*cos(angle)+outward*sin(angle)
  var pos:=point+turn*sin(angle)*23.+(1.-cos(angle))*(outward*15.5+UP*4.5)
  for j in 2:
   var boat:=boats[i*2+j]
   boat.position=pos+UP*(.23*sin(now*1.36+j)+j*2.)-course*j*6.+outward*j*3.
   boat.basis=Basis.looking_at(course)
   boat.shine(1. if t<2. else .12+.1*sin(now*1.4),now)
  bales[i].visible=not Trade.served(world,i)
  citizens[i].step(dt)
