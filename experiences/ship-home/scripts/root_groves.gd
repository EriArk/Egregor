# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One opaque mesh per formation. Only the load-bearing surfaces contribute
## collision faces, with the same vertices used by the game and the atlas.
const U:=Vector3.UP
const BARK:=Color("694037")
const GOLD:=Color("fdc967")
const ROCK:=Color("423752")
const DARK:=Color("251e3c")
const LAGOON:=Color("5beded")
const Target=preload("res://scripts/scan_target.gd")
var plan
var pen:=SurfaceTool.new()
var count:=0
var faces:=PackedVector3Array()
var foliage:Color
var lichen:Color
var rgb:Color
var clearance:Callable
var random:=RandomNumberGenerator.new()

func vertex(p:Vector3,c:Color,uv:=Vector2.ZERO) -> void:
 pen.set_color(c.srgb_to_linear());pen.set_uv(uv);pen.add_vertex(p);count+=1

func join_rows(prev:PackedVector3Array,row:PackedVector3Array,wrap:bool,solid:bool,previous_start:=-1) -> void:
 if prev.is_empty():return
 var n:=row.size()
 for i in (n if wrap else n-1):
  var j:=(i+1)%n
  var head:=count-2*n if previous_start<0 else previous_start
  var a:=head+i;var b:=head+j
  var tail:=count-n
  for idx in [a,b,tail+i,b,tail+j,tail+i]:pen.add_index(idx)
  if solid:faces.append_array(PackedVector3Array([prev[i],prev[j],row[i],prev[j],row[j],row[i]]))

func tube(path:Array,radii:Array,low:Color,high:Color,n:=7,glow:=0.,solid:=false) -> void:
 var last:=PackedVector3Array()
 var side:=Vector3.RIGHT
 for i in path.size():
  var axis:Vector3=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
  if absf(axis.dot(side))>.975:side=Vector3.FORWARD
  var front:=axis.cross(side).normalized()
  side=front.cross(axis)
  var row:=PackedVector3Array()
  var t:=float(i)/(path.size()-1)
  for j in n:
   var a:=TAU*j/n
   var radial:=side*cos(a)+front*sin(a)
   var tone:=low.lerp(high,t).darkened(.16+.12*cos(a*4.)-.12*radial.y)
   var point:Vector3=path[i]+radial*radii[i]*(1.+.091*sin(j*2.31+i*.6))
   row.append(point);vertex(point,tone,Vector2(0.,t*glow))
  join_rows(last,row,true,solid);last=row

func fan(a:float) -> Vector3:return Vector3(cos(a),0.,sin(a))

func shelf(node:Dictionary) -> void:
 var p:Vector3=node.p
 var r:float=node.r
 var seed:float=plan.sample("stone/"+node.kind)*TAU
 var prev:=PackedVector3Array()
 var shade:=1. if node.kind=="cave" else 0.
 # Tapered underside, broken columns and a continuous moss-covered landing.
 for k in 8:
  var row:=PackedVector3Array()
  var ratio:float=[.015,.32,.63,.91,1.,.93,.69,.001][k]
  var h:float=[-1.65,-1.18,-.81,-.49,-.17,0.,0.,0.][k]
  var tone:Color=[DARK,ROCK,ROCK.lightened(.12),ROCK,lichen.darkened(.44),lichen,lichen.lightened(.12),lichen][k]
  for j in 36:
   var a:=TAU*j/36.
   var m:=sin(a*7.+seed)+.68*cos(a*11.-seed)+.5*sin(a*4.)
   var v:=p+fan(a)*(r*ratio*(1.+.058*m))+U*h*r*(1.+.12*m)
   var shadow:=shade*(1.-smoothstep(.43,.99,ratio))
   row.append(v);vertex(v,tone.darkened(.09+.074*m+.06*cos(a)).lerp(DARK,shadow*.71))
  join_rows(prev,row,true,true);prev=row
 clearance.call(p-U*r*.76,Vector3(r*2.2,r*1.63,r*2.2))
 for j in 16:
  var a:=TAU*(float(j)+.4)/16.
  var d:=fan(a)
  var base:=p+d*r*.72-U*r*.12
  var curl:=d.cross(U)*cos(a*3.)*r*.18
  tube([base,base+d*r*.17-U*r*.32,base-d*r*.21+curl-U*r*.7,p+curl-U*r*(1.3+.65*absf(sin(a*3.)))],[.32,1.18,.56,.01],BARK,DARK,6)
  if j%2==0:
   var tip:=p+d*r*.9-U*1.64
   tube([tip-d*2.,tip+d*1.8,tip+d*2.6-U*3.2,tip+d*1.4-U*(6.+3.*cos(a*5.))],[.65,.41,.29,.01],lichen,foliage,6)
 for i in 37:
  var d:=fan(i*2.4+seed)
  var point:=p+d*r*random.randf_range(.61,.92)
  if near_path(point,3.25):continue
  if node.kind=="cave" and absf(d.z)<.64:continue
  if node.kind=="spring" and d.z>0. and absf(d.x)<.49:continue
  shrub(point,random.randf_range(.48,1.37))
  if i%7==0 and node.kind!="heart":
   sapling(point,random.randf_range(.74,1.6),d)
  if i%2==1:
   var foot:=p+d*r*.86
   tube([foot-U*1.6,foot+U*.28,foot+U*(1.15+.65*cos(i))],[1.47,1.14,.41],ROCK,lichen,6)
 if node.kind in ["garden","grove","perch"]:
  for j in 9:
   var point:=p+fan(TAU*j/9.)*r*.57
   if near_path(point,3.4):continue
   if node.kind=="perch":crystal(point,.81)
   else:sapling(point,1.32,fan(j))

func sapling(p:Vector3,h:float,d:Vector3) -> void:
 var crown:=p+(U*4.04+d*1.23)*h
 tube([p-U*.4,p+(U*1.42-d*.55)*h,p+(U*2.97+d*.62)*h,crown],[.49,.34,.26,.17],DARK,BARK,7)
 for j in 4:
  var at:=crown+(fan(j*2.4)*1.7+U*cos(j*4.3))*h
  tube([crown-U*h,at,at+U*h],[.21,.12,.03],BARK,lichen,5)
  tube([at-U*h,at-U*.5*h,at+U*.19*h,at+U*.94*h,at+U*1.35*h],[.24,1.89*h,2.39*h,1.77*h,.19],lichen.darkened(.47),foliage,8)
  for k in 4:
   var drop:=at+fan(k*1.61)*h*1.85
   tube([drop,drop-U*h,drop-U*h*(2.+.65*sin(k*4.))],[.23,.14,.01],lichen,foliage,4)

func near_path(p:Vector3,width:float) -> bool:
 return plan.guide.get_point_position(plan.guide.get_closest_point(p)).distance_to(p)<width

func shrub(at:Vector3,h:float) -> void:
 for i in 7:
  var d:=fan(i*2.4)
  var v:=h*(.74+.31*cos(i*4.1))
  tube([at-U*.14,at+(d*.47+U*.48)*v,at+(d*.91+U*.69)*v],[.04,.27*v,.004],lichen.darkened(.31),foliage,4)
 tube([at,at+U*h,at+U*(h+.44)],[.049,.12,.01],lichen,GOLD,5,1.12)

func crossing(span:Dictionary) -> void:
 var points:PackedVector3Array=span.points
 var side:Vector3=span.side
 var prev:=PackedVector3Array()
 var rails:=[[],[]]
 var widths:=[[],[]]
 var from:Dictionary=plan.nodes[span.a]
 var to:Dictionary=plan.nodes[span.b]
 var previous_start:=-1
 var reach:=points.size()-1
 for k in points.size():
  var p:=points[k]
  var t:=float(k)/reach
  var row:=PackedVector3Array()
  var lip:=minf(p.distance_to(from.p)-from.r*.68,p.distance_to(to.p)-to.r*.68)
  var openness:=smoothstep(0.,3.75,lip)
  var r:=2.12+.28*sin(k*.42)+.12*sin(k*1.3)
  var root:=p+U*(.046-.084*(1.-openness))
  for j in 20:
   # A broad, nearly level crown over a fluted elliptical underside.
   var a:=TAU*j/20.
   var y:=cos(a)
   var up:float=-pow(1.-y,2.)*.94
   var dx:=sin(a)*r*1.34
   var v:=root+side*dx+U*up
   var tone:=BARK.lerp(lichen,smoothstep(.28,.88,y)*.86)
   if y>.54:tone=BARK.lerp(lichen,.15+.45*absf(dx/r))
   row.append(v);vertex(v,tone.darkened(.1+.088*sin(j*10.+t*4.)),Vector2(-4.-dx,t*reach))
  join_rows(prev,row,true,true,previous_start);prev=row;previous_start=count-row.size()
  for j in 2:
   var dir:=2.*j-1.
   var twist:=.23*sin(k*.48+dir)+.1*cos(k*1.37)
   var rail:=root+side*dir*(r+twist)+U*(-1.1+openness*(1.24+twist+.15*sin(k*1.63+dir)))
   rails[j].append(rail);widths[j].append(.36+.08*sin(k*.62))
   if openness>.92 and (k+j)%2==0:
    shrub(rail+side*dir*.12,random.randf_range(.29,.74))
   if k%6==1 and openness>.92:
    var outer:=rail+side*dir*.55
    var end:=outer+side*dir*1.36-U*(2.73+2.1*absf(sin(k*2.)))
    tube([rail,outer+U*.51,outer+side*dir*1.2-U*.41,end],[.18,.21,.11,.017],BARK,lichen,5)
    tube([outer+U*.36,outer+U*.67,outer+U*.91],[.03,.175,.005],rgb,GOLD,6,1.7)
  if k%4==0 and openness>.1:clearance.call(root-U*.8,Vector3(6.4,3.4,6.4))
 for j in 2:
  tube(rails[j],widths[j],BARK,BARK.lightened(.28),8,0.,true)
  for strand in 3:
   var vine:=[]
   var widths2:=[]
   for i in rails[j].size():
    var a:float=strand*TAU/3.+i*.76
    vine.append(rails[j][i]+(side*cos(a)+U*sin(a))*.41)
    widths2.append(.11+.044*sin(i*.87))
   tube(vine,widths2,lichen if strand else BARK,GOLD if strand==1 else BARK,5,.19)
  for k in range(6,reach-6,7):
   var dir:Vector3=side*(1 if j else -1)
   var at:Vector3=rails[j][k]
   var outer:=at+dir*random.randf_range(1.2,2.16)
   tube([at,outer+U*1.4,outer+U*2.58-dir*.54,outer+U*3.71-dir*1.62],[.72,.48,.23,.027],BARK,lichen,7)
   for i in 3:
    var top:=outer+U*(2.48+i*.33)-dir*i*.41
    tube([top,top+dir*.39-U*.76,top-U*random.randf_range(1.3,2.26)],[.154,.11,.005],lichen,foliage,5)
   tube([outer,outer+U*1.24,outer+U*1.53],[.13,.22,.018],lichen,rgb,6,1.08)

func vault(node:Dictionary,along:Vector3) -> void:
 var p:Vector3=node.p
 var across:=along.cross(U)
 var r:float=node.r
 var prev:=PackedVector3Array()
 var previous_start:=-1
 # A through-cave with a varying inner arch and an outer rock shell.
 # The two rims share each cross section, leaving both entrances open.
 for k in 21:
  var t:=k*.05
  var center:=p+along*((t-.5)*r*1.54)
  var row:=PackedVector3Array()
  var wave:=sin(t*PI)
  for j in 34:
   var inside:=j<17
   var a:=PI*(j if inside else 33-j)/16.
   var ripple:=1.+.063*sin(k*.89+j*4.21)+.055*cos(j*1.92+k*.29)
   var w:float=(4.15+2.65*wave) if inside else (6.4+4.31*wave)
   var h:float=(5.7+2.58*wave) if inside else (8.21+4.85*wave)
   var v:=center+(across*cos(a)*w+U*sin(a)*h)*ripple-U*.28
   var tint:=DARK.lerp(ROCK.lightened(.17),.26+.22*cos(a*9.+t*7.))
   if inside:tint=tint.lerp(rgb,.095*wave+.081*sin(j*3.+k*.9)).darkened(wave*.28)
   else:tint=tint.lerp(lichen,maxf(0.,sin(a))*.76)
   vertex(v,tint);row.append(v)
  join_rows(prev,row,true,true,previous_start);prev=row;previous_start=count-row.size()
  if k in [0,20]:
   var rim:=PackedVector3Array()
   for v in row:
    rim.append(v+along*(-.52 if k==0 else .52))
    vertex(rim[-1],BARK)
   join_rows(row,rim,true,true)
   for j in 16:
    for idx in [j,j+1,33-j,33-j,j+1,32-j]:pen.add_index(count-34+idx)
    faces.append_array(PackedVector3Array([rim[j],rim[j+1],rim[33-j],rim[33-j],rim[j+1],rim[32-j]]))
   # Continue from this rim in the following strip.
   prev=rim;previous_start=count-rim.size()
  if k%2==0:
   var at:=center+U*(5.85+wave*2.22)+across*(sin(k*3.44)*2.)
   tube([at+U*1.37,at,at-U*(1.26+.41*cos(k))],[.63,.41,.008],DARK,rgb,6,1.15)
   for side:int in [-1,1]:
    var foot:=center+across*side*(3.74+wave*1.48)
    var edge:=foot+across*side*.66
    var cap:=edge+U*random.randf_range(1.59,3.39)
    tube([edge-U*.65,edge+U*.45,cap-U*.41,cap],[1.26,1.16,.82,.21],DARK,ROCK,7)
    if side<0 or absf(k-10.)>1.:
     crystal(foot-across*side*.63,random.randf_range(.37,1.04))
    if k in [0,20]:
     var outward:=along*(-1. if k==0 else 1.)
     for n in 4:
      var vine:=foot+outward*(.38+n*.22)
      tube([vine+across*side*1.78-U*.43,vine+U*2.,vine+U*4.76-across*side*1.42,center+U*5.98+outward*n*.31],[.62,.36,.25,.18],BARK,lichen,6)
      var peak:=center+U*5.69+across*side*(.57+n*.77)+outward*.74
      tube([peak,peak-U*.87,peak-U*(1.38+.35*n)],[.19,.09,.014],lichen,foliage,5)
     shrub(foot+outward*1.34,.89)
 clearance.call(p+U*6.,Vector3(r*1.72,14.,r*1.65))
 var heart:=p+across*2.87
 crystal(heart,1.04)
 tube([heart-U*.2,heart+U*1.4,heart+U*2.12],[.29,.57,.004],ROCK,LAGOON,7,1.94)
 Target.attach(plan.frame,"root-geode",heart+U*1.33-across*.38)

func crystal(at:Vector3,scale:float) -> void:
 for i in 6:
  var d:=fan(i*2.4)
  var head:=at+(d*.47+U*(.85+.51*cos(i*4.)))*scale
  tube([at+d*.31*scale-U*.13,head-U*.41*scale,head],[.21*scale,.25*scale,.004],ROCK,rgb,5,1.5)

func well(node:Dictionary) -> void:
 var p:Vector3=node.p
 var r:float=node.r
 var previous:=PackedVector3Array()
 # A shallow spring spills over the outward lip into the suspended reservoir.
 for i in 28:
  var t:=i/27.
  var edge:=minf(1.,t*1.64)
  var drop:=maxf(0.,t*1.64-1.)/.64
  var width:=1.68+sin(edge*PI)*2.97
  var center:=p+Vector3(sin(t*7.)*1.02,.067-drop*drop*(p.y+1.17),r*(.16+edge*.88)+drop*2.3)
  var row:=PackedVector3Array()
  for j in 11:
   var side:=(j-5)*.2
   var v:=center+Vector3(side*width,.038*cos(t*14.+j*6.),.31*sin(j+edge*1.2))
   vertex(v,LAGOON,Vector2(1.+side*.45,t*26.));row.append(v)
  join_rows(previous,row,false,false);previous=row
 for i in 14:
  var at:=p+Vector3((1. if i%2 else -1.)*(3.67+sin(i*.44)),0.,r*(.17+.049*i))
  shrub(at,.64+random.randf()*.88)
 Target.attach(plan.frame,"sky-well",p+Vector3(0.,.1,r*.42))

func great_tree(node:Dictionary) -> void:
 var p:Vector3=node.p+Vector3.LEFT*5.2
 var wood:=BARK.lightened(.12)
 tube([p-U*.45,p+U*2.,p+Vector3(-1,7,1),p+Vector3(1,13,0),p+Vector3(1.6,16,-1),p+U*23.],[3.31,2.78,2.2,2.47,1.53,.27],DARK,wood,14,0.,true)
 clearance.call(p+U*10.,Vector3(7.,22.,7.))
 clearance.call(p+U*20.,Vector3(32.,16.,32.))
 for i in 11:
  var d:=fan(i*2.4)
  var e:=d.cross(U)
  var soil:=p+d*6.42
  if d.x<.4:
   tube([p+U*4.,p+d*2.+U*1.4,soil+U*.6,soil+d*2.2-U*.6],[.93,1.34,.76,.075],wood,DARK,8,0.,true)
  var root:=p+U*(7.8+.98*i)
  var tip:=root+d*(10.9+2.22*sin(i*2.7))+U*6.32
  tube([root,root+d*4.+U*1.7,tip-d*3.3-U*3.,tip,tip+d*2.32+U*3.],[1.86,1.42,.91,.43,.01],DARK,wood,8)
  for j in 3:
   var at:=tip+e*(j-1)*3.67-d*(j%2)*4.+U*(2.*sin(i+j))
   var tint:=foliage.lerp(GOLD,random.randf()*.45)
   tube([at-U*2.1,at-U*.8,at+U*.67,at+U*2.62,at+U*3.2],[.11,4.8,5.8,3.91,.17],lichen.darkened(.44),tint,11,.33)
   for k in 5:
    var hang:=at+fan(k*1.26)*3.82
    var end:=hang-U*(random.randf_range(3.,8.7))+d*.85
    tube([hang,hang.lerp(end,.55)+e*.58,end],[.44,.27,.029],lichen,foliage,4)
    tube([end+U*.15,end-U*.37,end-U*.97],[.042,.26,.012],GOLD,rgb,6,1.68)
 for i in 6:
  var a:=TAU*i/6.
  var path:=[]
  for k in 20:
   var t:=k/19.
   path.append(p+U*t*13.+fan(a+t*4.1)*(3.01-.64*sin(t*PI))+Vector3(.7*cos(t*TAU),0.,.45))
  var sizes:=[];sizes.resize(path.size());sizes.fill(.29)
  tube(path,sizes,BARK,wood,6)
 var core:=p+Vector3.RIGHT*3.48
 tube([core,core+U*1.07,core+U*1.68,core+U*2.38],[.13,.63,.53,.023],GOLD,rgb,9,2.)
 Target.attach(plan.frame,"heart-tree",core+U*1.48+Vector3.RIGHT*.44)

func build(parent:Node3D,shape,climate,register:Callable,layer:int) -> ArrayMesh:
 plan=shape;clearance=register
 plan.frame=Node3D.new();plan.frame.name="RootArchipelago";parent.add_child(plan.frame)
 random.seed=int(plan.sample("dressing")*2147483647.)
 foliage=Color(climate.recipe.leaf)
 lichen=Color(climate.recipe.ground).lerp(Color("328787"),.55)
 rgb=Color("ffaf68") if climate.id=="autumn" else LAGOON
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(2,plan.nodes.size()):
  var node:Dictionary=plan.nodes[i]
  shelf(node)
  match node.kind:
   "cave":
    var axis:Vector3=plan.nodes[plan.stops.heart].p-plan.nodes[plan.stops.fork].p;axis.y=0.
    vault(node,axis.normalized())
   "spring":well(node)
   "heart":great_tree(node)
 for span in plan.spans:
  if span.kind!="path":crossing(span)
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/root_archipelago.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 climate.boughs=mat
 pen.set_material(mat)
 var model:=MeshInstance3D.new()
 model.mesh=pen.commit();model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 plan.frame.add_child(model)
 var body:=StaticBody3D.new()
 body.collision_layer=layer;body.collision_mask=0
 var surface:=ConcavePolygonShape3D.new()
 surface.backface_collision=true;surface.set_faces(faces)
 var wall:=CollisionShape3D.new();wall.shape=surface
 body.add_child(wall);plan.frame.add_child(body)
 return model.mesh
