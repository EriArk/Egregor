# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Close-up metalwork for the cabin. Bake each assembly as one indexed surface.
## Static parts belong to the deck visibility groups, not the moving controls.
const STEEL=Color("83959b")
const LIP=Color("bdc6bb")
const IRON=Color("394e57")
const DARK=Color("182b31")
const RUBBER=Color("101e23")
const GOLD=Color("dbab69")
const COPPER=Color("b36d49")
const PAINT=Color("23656a")
const RED=Color("ad493a")
const Z=Vector3.BACK
const Y=Vector3.UP
const X=Vector3.RIGHT
var tool:=SurfaceTool.new()
var metal:=StandardMaterial3D.new()

func _init() -> void:
 metal.vertex_color_use_as_albedo=true
 metal.vertex_color_is_srgb=true
 metal.metallic=.42
 metal.roughness=.38
 tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func install(art:ShipInterior,machines,service:Node3D,salon:Node3D) -> void:
 var ports:Dictionary=machines.panels
 var key:=rocker(STEEL)
 for i in machines.switches.size():
  var axle:Node3D=machines.switches[i]
  fit(axle,axle,rocker(RED) if i==0 else key,"Key")
 var shroud:=drive()
 fit(service,ports["port-drive"],shroud,"PortHousing")
 fit(service,ports["starboard-drive"],shroud,"StarboardHousing")
 var bus:=fit(service,ports.switchboard,board(machines.switches,ports.switchboard),"BusFittings")
 art.Trim.mark(bus,art.Trim.HAULER)
 fit(service,ports["fuel-loop"],fuel(),"FuelFittings")
 var mount:=Node3D.new()
 mount.name="PilotSeat"
 salon.add_child(mount)
 fit(mount,art.helm_root,seat(),"SeatHardware")
 art.register_helm_body(mount)
 art.Trim.original_visuals(mount)

func finish() -> ArrayMesh:
 tool.index()
 var mesh:=tool.commit()
 tool.clear()
 tool.begin(Mesh.PRIMITIVE_TRIANGLES)
 return mesh

func fit(parent:Node3D,anchor:Node3D,mesh:ArrayMesh,label:String) -> MeshInstance3D:
 var part:=MeshInstance3D.new()
 part.name=label
 part.mesh=mesh
 part.material_override=metal
 part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 part.transform=parent.global_transform.affine_inverse()*anchor.global_transform
 parent.add_child(part)
 return part

# A pair of rings with independent end radii. Bevels are real facets.
# Depth runs along the joint axis, positive towards the visible cap.
func ring(at:Vector3,axis:Vector3,r:float,end_r:float,depth:float,ink:Color,n:=12,start:=0.,span:=TAU) -> void:
 var u:Vector3=axis.cross(Y if absf(axis.y)<.95 else Z).normalized()
 var v:=axis.cross(u)
 var last:=u*cos(start)+v*sin(start)
 var slope:=axis*(r-end_r)
 var normal:=(last*depth+slope).normalized()
 tool.set_color(ink)
 for i in n:
  var angle:float=start+span*(i+1)/n
  var next:=u*cos(angle)+v*sin(angle)
  var next_normal:=(next*depth+slope).normalized()
  var a:=at+last*r
  var b:=at+next*r
  var c:=at+axis*depth+next*end_r
  var d:=at+axis*depth+last*end_r
  if r>0:
   tool.set_normal(normal);tool.add_vertex(a)
   tool.set_normal(next_normal);tool.add_vertex(c);tool.add_vertex(b)
  if end_r>0:
   tool.set_normal(normal);tool.add_vertex(a);tool.add_vertex(d)
   tool.set_normal(next_normal);tool.add_vertex(c)
  normal=next_normal;last=next

func sleeve(at:Vector3,axis:Vector3,r:float,h:float,ink:Color,n:=12) -> void:
 ring(at,axis,0.,r,0.,ink,n)
 ring(at,axis,r,r,h,ink,n)
 ring(at+axis*h,axis,r,0.,0.,ink,n)

func stud(at:Vector3,axis:Vector3,r:float,ink:=GOLD) -> void:
 ring(at,axis,r,r*.81,r*.35,ink,6)
 ring(at+axis*r*.35,axis,r*.81,r*.39,0.,ink,6)
 ring(at+axis*r*.35,axis,r*.39,0.,0.,DARK,6)

# Extrude a rectangular strap between rigid attachment points.
func strap(a:Vector3,b:Vector3,front:Vector3,width:float,thick:float,ink:Color) -> void:
 var run:=b-a
 var side:=run.cross(front).normalized()*width*.5
 var face:=side.cross(run).normalized()*thick*.5
 var corners:=[side+face,side-face,-side-face,-side+face]
 tool.set_color(ink)
 for i in 4:
  var p:Vector3=corners[i]
  var q:Vector3=corners[(i+1)%4]
  var normal:Vector3=(q-p).cross(run).normalized()
  tool.set_normal(normal)
  for point in [a+p,b+q,a+q,a+p,b+p,b+q]:tool.add_vertex(point)
 tool.set_normal(-run.normalized())
 for i in [0,1,2,0,2,3]:tool.add_vertex(a+corners[i])
 tool.set_normal(run.normalized())
 for i in [0,2,1,0,3,2]:tool.add_vertex(b+corners[i])

# Parallel-transport the tube section to avoid twists at a tight bend.
func hose(a:Vector3,b:Vector3,c:Vector3,d:Vector3,r:float,ink:Color,steps:=10) -> void:
 var t:=(b-a).normalized()
 var u:=t.cross(Y if absf(t.y)<.95 else X).normalized()
 var v:=t.cross(u)
 var p:=a
 tool.set_color(ink)
 for k in steps:
  var f:=float(k+1)/steps
  var next:=a.bezier_derivative(b,c,d,f).normalized()
  var nu:=v.cross(next).normalized()
  var nv:=next.cross(nu)
  var q:=a.bezier_interpolate(b,c,d,f)
  var lo:=u;var hi:=nu
  for j in 8:
   var angle:float=TAU*(j+1)/8.
   var l:=cos(angle)*u+sin(angle)*v
   var h:=cos(angle)*nu+sin(angle)*nv
   tool.set_normal(lo);tool.add_vertex(p+lo*r)
   tool.set_normal(h);tool.add_vertex(q+h*r)
   tool.set_normal(l);tool.add_vertex(p+l*r)
   tool.set_normal(lo);tool.add_vertex(p+lo*r)
   tool.set_normal(hi);tool.add_vertex(q+hi*r)
   tool.set_normal(h);tool.add_vertex(q+h*r)
   lo=l;hi=h
  p=q;u=nu;v=nv

func plug(p:Vector3,axis:Vector3,r:float) -> void:
 sleeve(p,axis,r*2.1,r*1.2,STEEL,8)
 sleeve(p+axis*r,axis,r*1.62,r*1.2,GOLD)
 ring(p+axis*r*2.2,axis,r*1.48,r*.99,r*1.8,RUBBER,10)

# Annular intake. Four fixed bridges reach past the light ring to the
# outer casting, above the rotating blades. The other eight lugs are dogs.
func drive() -> ArrayMesh:
 var o:=Vector3(0,1.17,.35)
 ring(o+Z*.225,Z,.45,.45,.034,IRON,64)
 ring(o+Z*.259,Z,.45,.464,.0,LIP,64)
 ring(o+Z*.259,Z,.464,.473,-.029,IRON,64)
 for j in 12:
  var a:float=TAU*j/12
  var d:=Vector3(cos(a),sin(a),0)
  var p:=o+d*.583
  # Twelve short recessed panels between the outer retaining dogs.
  var angle:=a+PI+.044
  var span:=TAU/12.-.088
  ring(o+Z*.134,Z,.633,.620,.051,DARK,6,angle,span)
  ring(o+Z*.185,Z,.620,.608,.007,STEEL,6,angle,span)
  ring(o+Z*.192,Z,.608,.577,0.,PAINT,6,angle,span)
  ring(o+Z*.192,Z,.577,.563,-.033,IRON,6,angle,span)
  if j%3==0:
   strap(o+d*.463+Z*.23,o+d*.62+Z*.23,Z,.080,.097,IRON)
   strap(o+d*.11+Z*.31,o+d*.558+Z*.256,Z,.053,.044,STEEL)
   strap(o+d*.19+Z*.325,o+d*.46+Z*.292,Z,.019,.006,DARK)
   sleeve(p+Z*.268,Z,.044,.024,STEEL)
   stud(p+Z*.292,Z,.032)
  else:
   strap(o+d*.544+Z*.18,o+d*.621+Z*.18,Z,.051,.061,IRON)
   stud(p+Z*.21,Z,.025)
 # Bolted access cap with a recessed hex drive and a slim insulating ring.
 ring(o+Z*.341,Z,.132,.121,.019,STEEL,32)
 ring(o+Z*.36,Z,.121,.09,0.,DARK,32)
 ring(o+Z*.36,Z,.09,.078,.012,GOLD,32)
 ring(o+Z*.372,Z,.078,.06,0.,COPPER,32)
 sleeve(o+Z*.35,Z,.06,.026,IRON,24)
 stud(o+Z*.376,Z,.042,LIP)
 for i in 8:
  var angle:float=TAU*i/8.
  stud(o+Vector3(cos(angle)*.105,sin(angle)*.105,.36),Z,.009,STEEL)
 # Pipe saddles bolt into the shroud. Each sensor tail ends in a gland.
 for sign_x in [-1.,1.]:
  var x:float=sign_x*.768
  for y in [.42,.78,1.53,1.8]:
   var center:=Vector3(x,y,.50)
   strap(center-Z*.163,center,Y,.117,.064,IRON)
   sleeve(center-Y*.038,Y,.068,.076,DARK)
   ring(center-Y*.026,Y,.071,.071,.052,STEEL)
   stud(center+Z*.070,Z,.021)
  for y in [.54,1.66]:
   var at:=Vector3(x,y,.50)
   sleeve(at-Y*.055,Y,.056,.11,GOLD,8)
   sleeve(at-Y*.031,Y,.062,.062,IRON)
   plug(at+Z*.05,Z,.015)
   var end:=Vector3(sign_x*.561,y+(.197 if y<1 else -.197),.469)
   # The cable lands outside the round casting. Carry the coupling back
   # to the flat bulkhead, with the threaded shoulder against the seal.
   sleeve(end-Z*.142,Z,.049,.136,IRON,8)
   sleeve(end-Z*.032,Z,.054,.028,COPPER,8)
   plug(end-Z*.006,Z,.015)
   hose(at+Z*.059,at+Z*.287,end+Z*.24,end+Z*.021,.015,RUBBER)
 return finish()

# A concave thumb pad. The white witness mark and ridges rotate on
# the same axis as the original control, without extra moving children.
func rocker(ink:Color) -> ArrayMesh:
 var contour:=[Vector2(-.056,-.030),Vector2(-.065,-.014),Vector2(-.065,.041),
  Vector2(-.057,.050),Vector2(-.022,.040),Vector2(.022,.040),
  Vector2(.057,.050),Vector2(.065,.041),Vector2(.065,-.014),Vector2(.056,-.030)]
 for i in contour.size():
  var a:Vector2=contour[i]
  var b:Vector2=contour[(i+1)%contour.size()]
  var p:=Vector3(0,a.x,a.y)
  var q:=Vector3(0,b.x,b.y)
  var wing:=X*.054
  tool.set_color(ink)
  tool.set_normal(X.cross(q-p).normalized())
  for point in [p-wing,q+wing,p+wing,p-wing,q-wing,q+wing]:tool.add_vertex(point)
  for side in [-1.,1.]:
   var axis:Vector3=X*side
   var end:=axis*.054
   tool.set_normal(axis)
   tool.add_vertex(end)
   tool.add_vertex(end+(p if side>0 else q))
   tool.add_vertex(end+(q if side>0 else p))
 for i in [-1,0,1]:
  var c:=Vector3(0,i*.015,.042)
  strap(c-X*.041,c+X*.041,Z,.006,.006,IRON)
 var mark:=Vector3(0,.045,.047)
 strap(mark-X*.024,mark+X*.024,Z,.008,.005,Color("fff4da"))
 return finish()

func board(switches:Array[Node3D],panel:Node3D) -> ArrayMesh:
 for lever in switches:
  var p:Vector3=panel.to_local(lever.global_position)
  # A dark socket behind the rocker, an axle, and a pair of guards.
  sleeve(p-Z*.045,Z,.092,.018,RUBBER,16)
  sleeve(p-X*.094,X,.019,.188,GOLD)
  for side in [-1.,1.]:
   var flank:Vector3=p+X*side*.087
   strap(flank-Y*.062,flank+Y*.062,Z,.027,.082,STEEL)
   stud(flank+Z*.041,Z,.011)
   var lip:Vector3=p+X*side*.088+Y*.12-Z*.036
   stud(lip,Z,.010,STEEL)
 # Fasten the ceramic board at the edges, clear of its text and meters.
 for s in [-1.,1.]:
  for y in [.466,1.35,1.776]:
   var at:=Vector3(s*.478,y,.286)
   sleeve(at,Z,.022,.006,IRON)
   stud(at+Z*.006,Z,.017,LIP)
 # The wiring returns to the cable duct below the board in six soft bends.
 for i in 6:
  var a:=Vector3((i-2.5)*.09,.415,.285)
  var b:=Vector3((i-2.5)*.062,.108,.277)
  plug(a,Z,.018);plug(b,Z,.018)
  hose(a+Z*.036,a+Z*.247,b+Z*.203,b+Z*.036,.018,COPPER if i%2 else RUBBER)
  sleeve(a+Z*.063,Z,.021,.021,GOLD if i%2 else PAINT)
 return finish()

func fuel() -> ArrayMesh:
 for side in [-1.,1.]:
  var axis:=Vector3(.35*side,1,.235)
  for s in [-1.,1.]:
   var at:Vector3=axis+Y*.39*s
   # Feet tie the two band clamps to the rear wall.
   for edge in [-1.,1.]:
    var lug:Vector3=at+X*edge*.236
    strap(lug-Z*.034,lug+Z*.045,Y,.045,.066,IRON)
    stud(lug+Z*.045,Z,.017,LIP)
   for dy in [-.022,.022]:ring(at+Y*(dy-.004),Y,.231,.231,.008,IRON,32)
   var latch:=at+Z*.228
   strap(latch-X*.051,latch+X*.051,Z,.07,.026,IRON)
   strap(latch-X*.017,latch+X*.017,Z,.052,.036,STEEL)
   for dx in [-.035,.035]:stud(latch+X*dx+Z*.013,Z,.011)
   var valve:Vector3=axis+Y*.707*s
   sleeve(valve-Y*.055,Y,.094,.11,IRON,8)
   sleeve(valve-Y*.028,Y,.098,.056,GOLD,8)
   sleeve(valve+Z*.071,Z,.056,.049,DARK)
   if s>0:stud(valve+Z*.120,Z,.047,STEEL)
   else:plug(valve+Z*.116,Z,.011)
  # Pressure return to the gauge. Stay out of the level strip and legend.
  var start:=axis-Y*.707+Z*.133
  var end:=Vector3(side*.063,.455,.345)
  plug(end,Z,.011)
  hose(start,start+Z*.225,end+Z*.146,end+Z*.014,.011,RUBBER)
 return finish()

func seat() -> ArrayMesh:
 # Telescopic damper and travel stops on the two longitudinal rails.
 var base:=Vector3(0,.083,.34)
 sleeve(base,Y,.248,.045,DARK,32)
 ring(base+Y*.045,Y,.248,.216,.025,STEEL,32)
 ring(base+Y*.069,Y,.219,.219,.036,IRON,32)
 for i in 4:
  ring(base+Y*(.11+i*.032),Y,.215-i*.008,.21-i*.008,.015,GOLD if i==0 else DARK,32)
 sleeve(base+Y*.231,Y,.214,.038,STEEL,32)
 for side in [-1.,1.]:
  var out:Vector3=X*side
  var foot:=Vector3(.25*side,.098,.3)
  strap(foot-Z*.35,foot+Z*.35,Y,.039,.009,RUBBER)
  for z in [-.372,.372]:
   var stop:Vector3=foot+Z*z
   strap(stop-Z*.034,stop+Z*.034,Y,.092,.024,STEEL)
   stud(stop+Y*.012,Y,.026)
  # Recline bearing. The lower clevis and polished piston share an axis.
  var pivot:=Vector3(side*.343,.495,.588)
  var pin:=Vector3(side*.25,.143,.535)
  var leg:=(pivot-pin).normalized()
  var socket:=(pivot-pin).length()
  sleeve(pin-X*.06,X,.052,.12,IRON)
  stud(pin+out*.06,out,.029)
  sleeve(pin,leg,.040,socket*.58,IRON)
  sleeve(pin+leg*.16,leg,.047,.044,GOLD)
  sleeve(pin+leg*.204,leg,.025,socket-.204,LIP)
  sleeve(pivot-out*.123,out,.103,.143,DARK,18)
  sleeve(pivot+out*.02,out,.085,.012,STEEL,18)
  sleeve(pivot+out*.032,out,.064,.009,PAINT,18)
  stud(pivot+out*.041,out,.04)
  # The wiring is restrained at its midpoint instead of trailing into
  # the aisle. The short loop allows the back and pan to move apart.
  var a:=Vector3(side*.143,.31,.208).rotated(X,.16)+Vector3(0,.47,.50)
  var b:=Vector3(side*.148,.421,.756)
  plug(a,Z,.015);plug(b,Z,.015)
  var first:=a+Z*.028;var last:=b+Z*.033
  var high:=a+Z*.111;var low:=b+Z*.114
  hose(first,high,low,last,.015,RUBBER)
  var mid:=first.bezier_interpolate(high,low,last,.5)
  strap(mid-Z*.177,mid,Y,.043,.027,DARK)
  sleeve(mid-Y*.015,Y,.025,.03,STEEL)
  ring(mid-Y*.007,Y,.026,.026,.014,GOLD)
  var support:=Vector3(side*.285,.91,.653)
  strap(pivot,support,out,.044,.046,IRON)
  sleeve(support-out*.031,out,.04,.063,STEEL)
  stud(support+out*.032,out,.024)
  var rim:=Vector3(side*.22,.61,.204).rotated(X,.16)+Vector3(0,.47,.50)
  for edge in [-.045,.045]:stud(rim+X*edge+Z*.009,Z,.012,LIP)
  # Rails around the back service hatch follow its rake.
  var hatch:=Vector3(side*.186,.417,.21).rotated(X,.16)+Vector3(0,.47,.5)
  var upright:=Y.rotated(X,.16)
  strap(hatch-upright*.178,hatch+upright*.178,Z.rotated(X,.16),.02,.017,STEEL)
  for dy in [-.147,.147]:stud(hatch+upright*dy+Z*.008,Z,.008)

  # Connect the sloped walnut pod to the actual lever pivot. Leave the
  # full pitch/roll and reverse-throttle arcs above the rubber boot.
  var mount:=Vector3(side*.265,.715,.18)
  sleeve(mount-Y*.116,Y,.072,.086,DARK,20)
  ring(mount-Y*.066,Y,.074,.074,.020,GOLD,20)
  ring(mount-Y*.031,Y,.072,.063,.022,STEEL,20)
  ring(mount-Y*.009,Y,.063,.057,.023,IRON,20)
  ring(mount+Y*.014,Y,.057,.033,.018,RUBBER,20)
  for i in 4:
   var angle:float=TAU*i/4.+PI/4.
   stud(mount+Vector3(cos(angle)*.047,.023,sin(angle)*.047),Y,.006,LIP)
 return finish()
