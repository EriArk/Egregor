# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## Copper ribs, enamel and limestone. The whole high court shares one set
## of instance buffers. Only the mobile at the centre turns independently.
const Plan=preload("res://scripts/meridian_plan.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const GOLD:="e6ac51"
const COPPER:="ae6032"
const JADE:="156768"
const MINT:="53b6ae"
const NIGHT:="1c3655"
const INDIGO:="3c4c89"
const TIDE:="99e4dc"
const SUN:="ffda94"
const IVORY:="ffe9c2"
const STONE:="c99876"
const LAKE:="2999ab"
const LEAF:="227865"
const FLAGS:=[JADE,INDIGO,"a53d48"]
var bounds:Array[AABB]=[]
var artist:ShipInterior
var mobile:=Node3D.new()
var rng:=RandomNumberGenerator.new()

func oval(p:Vector3,r:Vector3,tint:String) -> void:
 kit.round_part(Transform3D(Basis.IDENTITY.scaled_local(r),p),tint,true)

func obstacle(p:Vector3,extent:Vector3) -> void:
 bounds.append(AABB(p-extent*.5,extent))

func block(p:Vector3,extent:Vector3,tint:String) -> void:
 box(p,extent,tint);solid(p,extent)

func slab(x:float,z:float,y:float,w:float,d:float) -> void:
 var drop:=y+4.
 block(Vector3(x,y-drop*.5,z),Vector3(w,drop,d),STONE)
 box(Vector3(x,y-.16,z),Vector3(w+.024,.33,d+.028),"ead3a8")
 for inset in [.17,.359]:
  for side:int in [-1,1]:
   box(Vector3(x+side*(w*.5-inset),y+.012,z),Vector3(.066,.019,d-inset*2.),COPPER)
   box(Vector3(x,y+.012,z+side*(d*.5-inset)),Vector3(w-inset*2.,.019,.066),COPPER)

func ring(p:Vector3,r:float,thick:float,tint:String,axis:=U,segments:=32) -> void:
 var basis:=Basis(Quaternion(U,axis.normalized()))
 var a:=p+basis*X*r
 for i in range(1,segments+1):
  var b:=p+basis*X.rotated(U,TAU*i/segments)*r
  pipe(a,b,thick,tint)
  a=b

func garden_light(p:Vector3) -> void:
 pipe(p,p+U*.238,.218,NIGHT)
 pipe(p,p+U*1.42,.073,JADE)
 for i in [1.19,1.82]:pipe(p+U*i,p+U*(i+.088),.208,GOLD)
 pipe(p+U*1.28,p+U*1.82,.149,SUN)
 oval(p+U*1.943,Vector3(.217,.142,.217),JADE)

func basin(p:Vector3,r:float) -> void:
 pipe(p-U*.1,p+U*.203,r,JADE)
 pipe(p+U*.202,p+U*.244,r*.964,LAKE)
 ring(p+U*.235,r*.986,.099,IVORY)
 ring(p+U*.236,r*.867,.025,TIDE)
 solid(p+U*.126,Vector3(r*1.63,.24,r*1.63))

func plaza() -> void:
 # West terrace, lower station, approach and single continuous slope.
 slab(-79.,44.5,Plan.TOP,34.,51.)
 slab(-50.,44.5,0.,8.,51.)
 slab(-44.,53.5,0.,4.,33.)
 slab(-39.,46.,0.,6.,5.)
 for side:int in [-1,1]:
  slab(-58.,46.+side*13.9,Plan.TOP,8.,21.8)
  var arc:=Vector3(-58.,0,46.+side*3.01)
  box(arc+U*2.44,Vector3(8.,.124,.34),CREAM)
  for i in 5:
   var v:=arc+X*(i*1.887-3.774)
   pipe(v+U*(Plan.height(v.x)+.037),v+U*2.629,.068,JADE)
   if i%2==0:garden_light(v+U*2.457)
  pipe(arc+Vector3(-4,2.69,0),arc+Vector3(4,2.69,0),.058,GOLD)
 var slope:=Vector3(Plan.LO-Plan.HI,Plan.TOP,0)
 var ramp:=Transform3D(Basis(Z,-atan(Plan.TOP/(Plan.HI-Plan.LO))),Vector3(-58.,1.2,46.))
 var size_m:=Vector3(slope.length(),.316,6.)
 kit.part(ramp,-U*.153,size_m,IVORY);kit.collision(ramp.translated_local(-U*.158),size_m)
 kit.part(ramp,U*.012,Vector3(slope.length(),.011,2.7),INDIGO)
 for side:int in [-1,1]:
  for d in [1.19,1.3,2.792]:kit.part(ramp,Vector3(0,.021,d*side),Vector3(slope.length(),.012,.048),GOLD)
  for i in 7:
   kit.part(ramp,Vector3((i-3)*1.202,.017,side*2.533),Vector3(.62,.027,.081),TIDE)
  box(Vector3(-45.,.016,46.+side*.99),Vector3(18.,.021,.11),JADE)
  box(Vector3(-53.+side*.744,.018,53.5),Vector3(.083,.023,15.),GOLD)
 for i in 5:
  for side:int in [-1,1]:
   var p:=Vector3(-38.-3.029*i,.033,46.)
   pipe(p-X*.183,p+X*.17+Z*side*.322,.032,JADE)
 var c:=Plan.ORBIT
 for r in [4.082,4.297,5.614,5.81]:ring(c+U*.006,r,.026,JADE if r<5.7 else COPPER,U,48)
 for i in 16:
  var f:=Transform3D(Basis(U,TAU*i/16),c)
  kit.part(f,Vector3(4.96,.018,0),Vector3(1.02,.019,.092),GOLD)
  kit.part(f*Transform3D(Basis(U,PI*.25),X*5.),Vector3(0,.023,0),Vector3(.342,.02,.342),INDIGO)
 basin(c,3.115)
 pipe(c,c+U*.464,.94,IVORY);pipe(c+U*.3,c+U*.552,.725,GOLD)
 for side:int in [-1,1]:
  for step in [6.6,9.017]:
   box(c+Vector3(.638,.016,side*step),Vector3(3.5,.018,.108),GOLD)
  for dx in [-4.21,4.01]:garden_light(c+Vector3(dx,0,side*3.31))
 for i in 10:
  var foot:=c+X.rotated(U,TAU*i/10)*.746
  var prev:=foot+U*.423
  for j in range(1,7):
   var t:=j/6.
   var point:=c+(foot-c)*(1.+2.03*t)+U*(.423+2.487*t*(1.-t)-.19*t)
   pipe(prev,point,.026,TIDE);prev=point
  oval(prev,Vector3(.21,.047,.192),WATER)
 parent.add_child(mobile);mobile.position=c+U*2.479
 var fixed:=kit;kit=Settlement.new();kit.body.free()
 var sun:=SphereMesh.new();sun.radius=.59;sun.height=1.18;sun.radial_segments=32;sun.rings=16
 var emitter:=MeshInstance3D.new();parent.add_child(emitter)
 emitter.position=mobile.position;emitter.mesh=sun;emitter.material_override=artist.material(Color(SUN),true)
 for i in 3:
  var normal:=Vector3(.74,.57,.128).rotated(U,TAU*i/3.)
  var r:=1.161+.273*i
  ring(Vector3.ZERO,r,.049,GOLD if i!=1 else TIDE,normal)
  var sat:=normal.cross(U).normalized()*r
  oval(sat,Vector3.ONE*(.171+i*.045),[MINT,ROSE,INDIGO][i])
 kit.flush(mobile,artist,166.);kit=fixed

const ROSE:="ea6a79"

# A continuous glazed dome with alternating enamel gores, concentric bands
# and a dark underside. Angular sampling is independent of the walking grid.
func dome(p:Vector3,r:float,h:float,large:=false) -> void:
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var sections:=64 if large else 32
 var rows:=10 if large else 5
 for i in sections:
  var tint:=Color("177577" if (i/4)%2==0 else "23888a")
  var dir:=X.rotated(U,TAU*i/sections)
  var next:=X.rotated(U,TAU*(i+1)/sections)
  for j in rows:
   var a:=j*1.486/rows
   var b:=(j+1)*1.486/rows
   var vertices:=[dir*r*cos(a)+U*h*sin(a),next*r*cos(a)+U*h*sin(a),dir*r*cos(b)+U*h*sin(b),next*r*cos(b)+U*h*sin(b)]
   if i%4==0:pipe(p+vertices[0],p+vertices[2],r*.015,GOLD)
   for k in [0,2,1,1,2,3]:
    var v:Vector3=vertices[k]
    surface.set_color(tint)
    surface.set_normal((v/Vector3(r*r,h*h,r*r)).normalized())
    surface.add_vertex(v)
 var shell:=MeshInstance3D.new();shell.mesh=surface.commit();parent.add_child(shell);shell.position=p
 var material:=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true;material.cull_mode=BaseMaterial3D.CULL_DISABLED
 material.roughness=.349;material.metallic=.176;shell.material_override=material
 ring(p,r,r*.037,GOLD)
 for y in [.32,.66,.91]:ring(p+U*y*h,sqrt(1.-y*y)*r,.038,JADE)
 pipe(p+U*(h-.063),p+U*(h+.127),r*.163,GOLD)
 pipe(p+U*h,p+U*(h+r*.48),r*.022,GOLD)
 oval(p+U*(h+r*.289),Vector3.ONE*r*.092,TIDE)

func column(p:Vector3,h:float,r:float) -> void:
 pipe(p,p+U*h,r,IVORY)
 for y in [0.,h-.375]:
  pipe(p+U*y,p+U*(y+.31),r*1.46,JADE)
  pipe(p+U*(y+.31),p+U*(y+.385),r*1.61,GOLD)
 for y in [1.22,h-.754]:pipe(p+U*y,p+U*(y+.15),r*1.168,COPPER)
 solid(p+U*h*.5,Vector3(r*2.16,h,r*2.16))

func arch(a:Vector3,b:Vector3,h:float,bow:float) -> void:
 var last:=a+U*h
 for i in range(1,13):
  var angle:=i*PI/12.
  var v:=a.lerp(b,.5-.5*cos(angle))+U*(h+bow*sin(angle))
  pipe(last,v,.155,CREAM)
  pipe(last-U*.167,v-U*.167,.048,GOLD)
  last=v

func rotunda() -> void:
 var c:=Plan.HALL
 var r:=8.54
 obstacle(c+U*6.78,Vector3(17.85,13.56,17.85))
 for i in 12:
  var dir:=X.rotated(U,(i+.5)*TAU/12.)
  var a:=c+dir*r
  var b:=c+X.rotated(U,(i+1.5)*TAU/12.)*r
  column(a,6.25,.347)
  arch(a,b,4.14,1.861)
  if i%2==0:
   pipe(a-dir*.354+U*2.65,a-dir*.354+U*4.026,.074,GOLD)
   oval(a-dir*.416+U*2.625,Vector3(.164,.267,.164),TIDE)
  if i>=3 and i<=7:
   var f:=Transform3D(Basis(U,(i+1)*TAU/12.),c)
   kit.part(f,Vector3(8.285,2.96,0),Vector3(.174,6.,4.312),NIGHT)
   kit.collision(f.translated_local(Vector3(8.285,2.96,0)),Vector3(.18,6.,4.312))
   for j in range(-2,3):
    var h:=3.66-.316*j*j
    kit.part(f,Vector3(8.184,h*.5+.67,j*.665),Vector3(.107,h,.577),[INDIGO,MINT,JADE][abs(j)])
    kit.part(f,Vector3(8.111,1.328,j*.665),Vector3(.033,.061,.59),GOLD)
    kit.part(f*Transform3D(Basis(X,.7854),Vector3(8.109,h+.593,j*.665)),Vector3.ZERO,Vector3(.057,.315,.315),TIDE)
 for j in 3:
  ring(c+U*(6.098+.241*j),r-.061*j,.164,[GOLD,NIGHT,CREAM][j],U,48)
 dome(c+U*6.69,r,5.405,true)
 for r2 in [3.65,3.764,6.345]:ring(c+U*.015,r2,.03,JADE)
 for i in 12:
  var off:=X.rotated(U,i*TAU/12.)*3.275
  pipe(c+off+U*5.185,c+off+U*8.98,.026,GOLD)
  oval(c+off+U*5.128,Vector3(.173,.276,.173),SUN)
 ring(c+U*5.196,3.275,.058,GOLD)
 ring(c+U*5.32,2.834,.057,TIDE)
 for side:int in [-1,1]:
  var tower:=c+Vector3(-3.83,0,side*10.03)
  pipe(tower,tower+U*12.218,1.644,IVORY)
  for y in [.4,5.,9.42,12.1]:pipe(tower+U*y,tower+U*(y+.27),1.878,GOLD)
  for i in 8:
   var radial:=X.rotated(U,i*PI/4.)*1.698
   pipe(tower+radial,tower+radial+U*12.14,.103,JADE)
   var fin:=radial.rotated(U,PI/8.)*.938
   pipe(tower+fin+U*9.837,tower+fin+U*11.834,.168,TIDE)
  solid(tower+U*6.,Vector3(3.22,12.,3.22))
  obstacle(tower+U*8.33,Vector3(3.65,16.66,3.65))
  dome(tower+U*12.366,1.975,2.756)
  var flag:=c+Vector3(8.91,3.19,side*2.892)
  box(flag,Vector3(.087,3.796,1.128),INDIGO)
  for off in [-.47,.47]:box(flag+Vector3(.046,0,off),Vector3(.036,3.79,.061),GOLD)
  ring(flag+X*.067,.324,.042,CREAM,X,16)
  box(flag+X*.07,Vector3(.038,1.814,.052),GOLD)

func pergola(f:Transform3D,length:float,deep:float,h:float,shade:String) -> void:
 var extent:=Vector3(length,h,deep)
 obstacle(f*(U*h*.5),(f.basis*extent).abs())
 for dx in [-.46,.46]:
  for dz in [-.414,.414]:column(f*Vector3(dx*length,0,dz*deep),h,.194)
 for side in [-1,1]:
  kit.part(f,Vector3(0,h,side*deep*.47),Vector3(length+.44,.327,.249),shade)
  kit.part(f,Vector3(0,h+.173,side*deep*.47),Vector3(length+.461,.069,.267),GOLD)
  for i in 3:
   var tilted:=f*Transform3D(Basis(X,side*.237),Vector3(0,h+.46-i*.073,side*(i+.5)*deep/6.))
   kit.part(tilted,Vector3.ZERO,Vector3(length+.392,.116,deep/5.65),"477e91" if i%2==0 else JADE)
 for i in 11:
  kit.part(f,Vector3(length*(i-5)*.094,h+.094,0),Vector3(.111,.169,deep+.225),GOLD)
  if i%2:kit.part(f,Vector3(length*(i-5)*.094,h-.176,deep*.46),Vector3(.38,.112,.277),SUN)

func orchard(p:Vector3,peach:bool) -> void:
 var height:=rng.randf_range(3.52,4.611)
 pipe(p,p+U*.48,1.034,JADE);pipe(p+U*.423,p+U*.564,1.098,IVORY)
 pipe(p+U*.506,p+U*.603,.916,LEAF)
 solid(p+U*.34,Vector3(1.69,.68,1.69))
 var trunk:=p+U*height*.611
 pipe(p,trunk,.173,"6a4143")
 var leaves:=["cf5767","f39481","ffc3a1","df7277"] if peach else ["255875","37a39a","82c78c",LEAF]
 for i in 7:
  var rad:=X.rotated(U,i*2.411)
  var b:=trunk+rad*rng.randf_range(.58,1.29)+U*rng.randf_range(.27,1.136)
  pipe(trunk-U*.745,b,.091,"824041")
  for k in 3:
   var pos:=b+Vector3(rng.randf_range(-.47,.47),k*.414,rng.randf_range(-.47,.47))
   var radius:=rng.randf_range(.653,1.242)
   oval(pos,Vector3(radius,radius*.749,radius*.861),leaves[(k+i)%4])
  var swing:=b+rad*.38
  pipe(swing,swing-U*.917,.019,GOLD)
  oval(swing-U*.922,Vector3(.112,.19,.112),SUN)
 for i in 13:
  var v:=p+X.rotated(U,i*2.406)*.707+U*.608
  oval(v,Vector3(.283,.208,.243),MINT)
  oval(v+U*.154,Vector3.ONE*.111,ROSE if i%2 else CREAM)

func gardens() -> void:
 rng.seed=619885
 for side:int in [-1,1]:
  for x in [-58.,-76.2,-89.6]:
   for dz in [14.715,19.732]:
    orchard(Vector3(x,Plan.TOP,46.+side*dz),dz<19. or x< -76.)
  orchard(Vector3(-58.,Plan.TOP,46.+side*6.43),true)
  # Reflecting channels flank the thoroughfare.
  for x in [-60.56,-73.81]:
   var p:=Vector3(x,Plan.TOP,46.+side*10.212)
   block(p+U*.107,Vector3(1.95,.192,9.664),JADE)
   box(p+U*.204,Vector3(1.73,.056,9.434),LAKE)
   for i in range(-3,4):
    var lily:=p+Vector3(.242*sin(i*2.1),.256,i*1.268)
    oval(lily,Vector3(.395,.034,.335),MINT)
    for j in 5:oval(lily+X.rotated(U,j*TAU*.2)*.152+U*.07,Vector3(.128,.1,.097),ROSE if i%2==0 else IVORY)
    oval(lily+U*.139,Vector3.ONE*.091,SUN)
 for x in [-48.16,-44.3]:
  for z in [42.07,49.78]:orchard(Vector3(x,0,z),true)
 # Edge parapets, with the east walk and the old cavern approaches left open.
 for segment in [[Vector3(-95.63,Plan.TOP,44.5),Vector3(.44,.74,50.4)],[Vector3(-75.,Plan.TOP,19.31),Vector3(41.58,.74,.44)],[Vector3(-75.,Plan.TOP,69.647),Vector3(41.58,.74,.44)]]:
  var p:Vector3=segment[0];var size_m:Vector3=segment[1]
  block(p+U*.37,size_m,JADE);box(p+U*.783,Vector3(size_m.x+.053,.103,size_m.z+.053),MARBLE)

const MARBLE:="ffdbaf"

func marquetry() -> void:
 # Wide sandstone bands stay legible on a handheld. Keep the guide inlays
 # above the field, with a full centimetre between horizontal surfaces.
 for ix in 17:
  for iz in 25:
   var p:=Vector3(-95.+ix*2.,Plan.TOP+.005,20.+iz*2.)
   if p.distance_to(Plan.HALL)<7.9 or p.distance_to(Plan.ORBIT)<5.71:continue
   box(p,Vector3(1.981,.011,1.981),["dfba96","eed2a3","e5c499","f2d6ac"][(ix+iz)%4])
 for point in [Plan.ORBIT,Plan.HALL]:
  var c:Vector3=point
  var inner:bool=point==Plan.HALL
  for i in 32:
   var f:=Transform3D(Basis(U,i*TAU/32.),c)
   var a:=4.136 if inner else 5.982
   if inner:
    kit.part(f,X*4.873+U*.017,Vector3(1.835,.013,.068),COPPER)
    kit.part(f*Transform3D(Basis(U,PI*.25),X*5.427+U*.023),Vector3.ZERO,Vector3(.43,.014,.43),MINT if i%2 else INDIGO)
   else:
    kit.part(f,X*3.794+U*.019,Vector3(.316,.014,.124),GOLD)
   kit.part(f,X*a+U*.022,Vector3(.214,.018,.079),NIGHT)
 for side:int in [-1,1]:
  for i in 6:
   var p:=Plan.HALL+Vector3(-3.53+.849*i,.018,side*3.135)
   box(p,Vector3(.829,.019,1.23),JADE if i%2==0 else MINT)
   box(p+U*.014,Vector3(.523,.018,.474),NIGHT)
   box(p+U*.028,Vector3(.215,.014,.217),GOLD)
  # Reading tables under the galleries leave both passageways clear.
  var desk:=Plan.HALL+Vector3(-1.87,0,side*4.417)
  block(desk+U*.329,Vector3(4.144,.638,.914),TEAK)
  box(desk+U*.669,Vector3(4.294,.118,.989),COPPER)
  for i in [-1,0,1]:
   var at:Vector3=desk+X*i*1.49
   for j in 3:box(at+Vector3(j*.024,.747+j*.037,.056),Vector3(.637,.029,.455),IVORY)
   pipe(at+X*.433,at+X*.433+U*1.189,.038,GOLD)
   oval(at+X*.433+U*1.214,Vector3(.197,.106,.159),SUN)
   box(at+Vector3(-.064,.284,side*.973),Vector3(.621,.473,.612),JADE)
   box(at+Vector3(-.064,.632,side*1.245),Vector3(.621,.622,.103),TEAK)
  for x in [-78.5,-85.7]:
   garden_light(Vector3(x,Plan.TOP,46.+side*6.26))
 for i in 12:
  var p:=Plan.HALL+X.rotated(U,i*PI/6.)*7.461
  if p.x>-77.:continue
  var q:=p+U*5.43
  pipe(q,q-U*(.69+(i%2)*.46),.031,BRASS)
  oval(q-U*(.91+(i%2)*.46),Vector3(.167,.394,.167),TIDE)
 # The sloping embankment and the port can be seen on final approach.
 for side:int in [-1,1]:
  for i in 6:
   var wall:=Vector3(-53.916,1.28,46.+side*(4.42+3.255*i))
   box(wall,Vector3(.13,1.943,2.973),JADE)
   box(wall+X*.068,Vector3(.068,1.62,2.733),NIGHT)
   for j in range(-2,3):
    box(wall+Vector3(.152,0,j*.508),Vector3(.074,.633+.37*cos(j),.112),TIDE if j==0 else MINT)
   box(wall+U*1.096,Vector3(.532,.17,3.25),IVORY)
   for j in 8:
    var p:=wall+Vector3(.176,1.21,-1.402+j*.389)
    oval(p,Vector3(.253,.293,.307),LEAF if j%3 else MINT)
    oval(p+X*.162+U*.098,Vector3.ONE*.157,ROSE if j%3 else CREAM)
 for i in 7:
  var p:=Vector3(-47.18,.021,51.21+2.52*i)
  box(p,Vector3(3.016,.018,2.39),INDIGO if i%2 else NIGHT)
  box(p+U*.014,Vector3(2.904,.012,2.251),"50868a")
  for side:int in [-1,1]:box(p+X*1.304*side+U*.024,Vector3(.083,.015,2.238),GOLD)
 # Reflect the traffic gate in the pillar rhythm on the far side.
 for i in 5:
  var p:=Vector3(-43.52,0,53.14+i*3.744)
  if i%2==0:orchard(p,false)
  else:garden_light(p)

# Park lights are a single switchable batch. No per-lamp shadow passes.
var evening:=Node3D.new()
func night_lights() -> void:
 parent.add_child(evening);evening.visible=false
 var fixed:=kit;kit=Settlement.new();kit.body.free()
 var c:=Plan.HALL
 for i in 16:
  var radius:=X.rotated(U,i*TAU/16.)
  for step in 9:
   var a:=step*1.486/10.
   var b:=(step+1)*1.486/10.
   var lo:=radius*8.683*cos(a)+U*(6.725+5.54*sin(a))
   var hi:=radius*8.683*cos(b)+U*(6.725+5.54*sin(b))
   luminous(c+lo,c+hi,.044,SUN)
 for i in 48:
  var dir:=X.rotated(U,TAU*i/48.)
  var end:=X.rotated(U,TAU*(i+1)/48.)
  luminous(c+U*6.382+dir*8.675,c+U*6.382+end*8.675,.061,TIDE)
  luminous(Plan.ORBIT+U*.294+dir*3.12,Plan.ORBIT+U*.294+end*3.12,.059,SUN)
 for i in 12:
  var radial:=X.rotated(U,(i+.5)*TAU/12.)
  for side:int in [-1,1]:
   var p:=c+radial*(8.54+.351*side)
   luminous(p+U*1.53,p+U*3.71,.058,SUN)
 for p:Vector3 in [Plan.RECORDS-Z*1.08,Plan.FORUM+Z*1.125,Plan.DESK-X*1.09]:
  var facing:Vector3=Z if p.z<40. else (-Z if p.z>50. else X)
  var across:=facing.cross(U)*(.5 if p.z>50. else 1.)
  for j in ([-1,0,1] if p.z>50. else [0]):
   var at:Vector3=p+facing*.36+X*j*3.58+U*.69
   luminous(at-across*2.,at+across*2.,.043,SUN)
 kit.flush(evening,artist,213.);kit=fixed

func luminous(a:Vector3,b:Vector3,r:float,tint:String) -> void:
 var d:=b-a
 var f:=Transform3D(Basis(Quaternion(U,d.normalized())),(a+b)*.5)
 kit.part(f,Vector3.ZERO,Vector3(r,d.length()+.008,r),tint)

func overlook() -> void:
 # A line of prisms along the lower walk marks the lip of the cavern.
 for i in 4:
  var c:=Vector3(-50.,0,21.51+i*4.117)
  var height:float=[2.9,3.88,3.4,2.166][i]
  pipe(c,c+U*.403,.952,JADE)
  pipe(c+U*.397,c+U*.461,1.041,GOLD)
  for j in 3:
   var rad:=X.rotated(U,j*TAU/3.+i*.97)
   var tilt:=Transform3D(Basis(U,-j*TAU/3.-i*.97)*Basis(Z,-.19),c+rad*.319)
   var h:=height*(1.-.167*j)
   kit.part(tilt,U*h*.5,Vector3(.451,h,.426),[MINT,INDIGO,JADE][j])
   kit.part(tilt,U*h,Vector3(.466,.141,.452),TIDE)
   kit.part(tilt*Transform3D(Basis(Z,PI*.25),U*(h+.214)),Vector3.ZERO,Vector3(.314,.314,.41),GOLD)
  solid(c+U*height*.5,Vector3(1.758,height,1.758))
  obstacle(c+U*height*.5,Vector3(2.,height+.824,2.))
 for end in [20.,36.47]:
  for x in [-52.789,-47.286]:garden_light(Vector3(x,0,end))
