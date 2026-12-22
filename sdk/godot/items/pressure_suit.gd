# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Sealed EVA kit. SDK landmarks in metres, +Z forward. The airlock hides
## the entire dressed avatar until return, including hair and headwear.
const STYLES:=["Dawn","Tide"]
const PEARL:=Color("f2f1e9")
const GRAPHITE:=Color("243246")
const SEAL:=Color("101a2c")
const SILVER:=Color("99b6c7")
const LIGHT:=Color("83faff")
var style:=-1
var helmet:Node3D
var pack:Node3D
var hands:Array[Node3D]=[]
var arms:Array[Node3D]=[]
var legs:Array[Node3D]=[]
var vanes:Array[Node3D]=[]
var jets:Array[Node3D]=[]
var materials:={}
var accent:Color
var shell:Color

func sealed() -> bool:
 return style in [0,1] and is_instance_valid(helmet) and helmet.is_visible_in_tree() and pack.is_visible_in_tree() and hands.size()==2

func joint(root:Node3D,at:Vector3) -> Node3D:
 var n:=Node3D.new();root.add_child(n);n.position=at
 return n

func surface(root:Node3D,mesh:Mesh,tint:Color,painted:=false) -> MeshInstance3D:
 var key:=[tint,painted]
 if not materials.has(key):
  var m:=StandardMaterial3D.new();m.albedo_color=tint
  m.vertex_color_use_as_albedo=painted
  m.metallic=.52 if tint in [SILVER,SEAL] else .1
  m.roughness=.19 if tint==SEAL else .48
  if tint==LIGHT:m.emission_enabled=true;m.emission=tint;m.emission_energy_multiplier=1.55
  materials[key]=m
 var n:=MeshInstance3D.new();root.add_child(n);n.mesh=mesh;n.material_override=materials[key]
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return n

func panel(root:Node3D,at:Vector3,dims:Vector3,tint:Color) -> MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=dims*.001
 var n:=surface(root,mesh,tint);n.position=at*.001
 return n

# Tailoring sections from bottom to top in mm: height, lateral and sagittal
# radii, centre Z, colour to the next seam. Adjacent panels share normals,
# but keep separate colours. One draw per moving piece, even for pinstripes.
func cut(root:Node3D,rows:Array,side:=0.,piping:=false,power:=.86,steps:=28) -> MeshInstance3D:
 var rings:Array[PackedVector3Array]=[]
 for row in rows:
  var ring:=PackedVector3Array()
  for j in steps:
   var a:=j*TAU/steps
   var x:=signf(sin(a))*pow(absf(sin(a)),power)
   var z:=signf(cos(a))*pow(absf(cos(a)),power)
   ring.append(Vector3(x*row[1],row[0],row[3]+z*row[2])*.001)
  rings.append(ring)
 var normals:Array[PackedVector3Array]=[]
 for i in rows.size():
  var strip:=PackedVector3Array()
  for j in steps:
   var across:=rings[i][(j+1)%steps]-rings[i][j-1]
   var up:=rings[mini(i+1,rows.size()-1)][j]-rings[maxi(i-1,0)][j]
   strip.append(across.cross(up).normalized())
  normals.append(strip)
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in rows.size()-1:
  for j in steps:
   var tint:Color=rows[i][4]
   if piping and tint==shell:
    var outside:=sin((j+.5)*TAU/steps)*side
    if outside>.97:tint=accent
    elif outside>.86 or outside<-.58:tint=GRAPHITE
   st.set_color(tint)
   for corner in [0,2,1,1,2,3]:
    var r:int=i+(corner>>1);var k:int=(j+(corner&1))%steps
    st.set_normal(normals[r][k]);st.add_vertex(rings[r][k])
 st.index()
 return surface(root,st.commit(),Color.WHITE,true)

# The face shield follows the crown and wraps towards the two pivots.
# Its centre projects only a few mm past the chin guard.
func shield(width:float,height:float,lift:float,tint:Color) -> void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 9:
  for j in 32:
   for corner in [0,2,1,1,2,3]:
    var u:float=(j+(corner&1))/16.-1.
    var v:float=(i+(corner>>1))/4.5-1.
    var a:=u*(width-.085*pow(absf(v),5.))
    var bulge:=1.-.084*v*v
    var p:=Vector3((128.+lift)*bulge*sin(a),7.+v*height*(1.-.32*u*u)+11.*u*u,9.+(135.+lift)*bulge*cos(a))
    if tint==SEAL:
     var sky:=Color("387486") if style else Color("395779")
     var color:=Color("0b172c").lerp(sky,smoothstep(-14.,68.,p.y))
     st.set_color(color.lerp(SILVER,.26*smoothstep(32.,52.,p.y)*smoothstep(.3,.85,-u)))
    st.set_normal(Vector3(sin(a),v*.58,cos(a)).normalized())
    st.add_vertex(p*.001)
 st.index()
 var glass:=surface(helmet,st.commit(),Color.WHITE if tint==SEAL else tint,tint==SEAL)
 if tint==SEAL:
  var m:StandardMaterial3D=glass.material_override.duplicate()
  m.metallic=.34;m.roughness=.16;glass.material_override=m

func fit(index:int) -> void:
 if index<0 or index>=STYLES.size() or style!=-1:return
 style=index
 accent=Color("e33d51") if style==0 else Color("19b6ce")
 shell=PEARL if style==0 else Color("405f83")
 var yoke:=PEARL
 helmet=joint(self,Vector3(0,.802,.001))
 cut(helmet,[
  [-120,1,1,2,SEAL],[-118,85,87,4,SEAL],[-111,94,100,9,accent],
  [-105,99,110,15,PEARL],[-86,109,120,16,PEARL],[-61,118,126,11,PEARL],
  [-32,122,121,6,PEARL],[12,124,121,2,PEARL],[46,119,118,0,PEARL],
  [75,105,107,-4,PEARL],[99,82,85,-6,PEARL],[115,51,53,-7,PEARL],[122,1,1,-7]
 ],0,false,.9,40)
 shield(1.40,61.,0.,GRAPHITE);shield(1.32,53.,3.,SEAL)
 panel(helmet,Vector3(0,-80,136),Vector3(49,10,4),GRAPHITE)
 panel(helmet,Vector3(0,-80,139),Vector3(31,3,2),LIGHT)
 # The waist and chest are a continuous jumpsuit. Side panels cross the
 # hip seam without a raised belt or separate inflated chest plates.
 cut(self,[
  [394,1,1,0,GRAPHITE],[403,79,54,0,shell],[426,96,65,0,shell],
  [453,91,62,0,SEAL],[470,84,58,0,accent],[475,83,58,0,shell],
  [501,80,56,0,shell],[552,87,62,1,shell],[593,99,69,0,shell],
  [613,107,65,0,shell],[635,100,60,0,GRAPHITE],[655,62,50,0,SEAL],
  [670,60,53,0,accent],[676,61,54,0,SEAL],[690,64,57,0,SEAL],[693,1,1,0]
 ],0,false,.78)
 for side:float in [-1.,1.]:
  var latch:=joint(helmet,Vector3(.122*side,.014,.018));latch.rotation.z=-side*PI/2
  cut(latch,[[-9,22,22,0,SEAL],[3,23,23,0,accent],[8,19,19,0,SILVER],[10,12,12,0,SEAL],[11,1,1,0]])
  for i in 3:
   var angle:float=side*(.73+i*.09)
   var vent:=panel(helmet,Vector3(119*sin(angle),-59+2*i,11+127*cos(angle)),Vector3(5,17,3),GRAPHITE)
   vent.rotation=Vector3(-.22,angle,-side*.22)
  var seam:=panel(helmet,Vector3(123*side,-11,-18),Vector3(3,6,49),accent)
  seam.rotation.y=-.085*side
  # Flat contrasting lapel and side seams woven over the curved chest.
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for j in 12:
   for k in ([0,2,1,1,2,3] if side>0 else [0,1,2,1,3,2]):
    var t:float=(j+(k&1))/12.
    var x:=t*.096
    var y:float=(.566+.051*t if style==0 else .592+.009*t)+(k>>1)*.018
    var radius:=.099+.008*(y-.593)/.020 if y>.593 else .099+.012*(y-.593)/.041
    var depth:=.069-.004*(y-.593)/.020 if y>.593 else .069+.006*(y-.593)/.041
    var z:float=.0014+depth*pow(maxf(0.,1.-pow(x/radius,2.56)),.39)
    st.set_normal(Vector3(side*t*.85,0,1).normalized());st.add_vertex(Vector3(x*side,y,z))
  surface(self,st.commit(),accent)
  var arm:=joint(self,Vector3(.113*side,.620,0));arms.append(arm)
  cut(arm,[
   [-213,21,23,6,SEAL],[-196,27,28,6,accent],[-188,28,29,6,shell],
   [-151,34,35,0,shell],[-128,33,35,-2,GRAPHITE],[-112,32,34,-3,GRAPHITE],
   [-96,34,35,-2,shell],[-70,37,38,0,shell],[-45,39,40,0,accent],
   [-38,40,41,0,yoke],[-11,40,41,0,yoke],[9,36,37,0,yoke],[23,25,25,0,yoke],[29,1,1,0]
  ],side,true)
  var hand:=joint(arm,Vector3(0,-.218,.008));hands.append(hand)
  cut(hand,[[-44,3,5,8,SEAL],[-37,20,26,8,SEAL],[-17,24,32,3,GRAPHITE],[9,25,27,0,SEAL],[20,23,23,0]])
  var thumb:=joint(hand,Vector3(-.017*side,-.009,.024));thumb.rotation.x=-.27
  cut(thumb,[[-19,1,1,0,SEAL],[-15,10,10,0,SEAL],[11,11,11,0,SEAL],[16,1,1,0]],0,false,1.,12)
  var leg:=joint(self,Vector3(.049*side,.431,0));legs.append(leg)
  cut(leg,[
   [-431,1,1,24,SEAL],[-431,37,62,24,SEAL],[-427,42,74,27,SEAL],[-415,44,75,27,yoke],
   [-403,43,74,27,yoke],[-393,42,65,18,GRAPHITE],[-373,37,40,0,GRAPHITE],
   [-348,35,37,0,accent],[-341,35,37,0,shell],[-307,38,41,-3,shell],
   [-269,42,46,-5,shell],[-238,41,44,-2,shell],[-217,39,42,2,GRAPHITE],
   [-197,40,45,4,GRAPHITE],[-180,41,46,2,shell],[-129,46,51,0,shell],
   [-73,49,55,0,shell],[-41,49,56,0,shell],[-8,47,54,0,shell],[16,33,46,0,GRAPHITE],[22,1,1,0]
  ],side,true,.78)
 var zip:=[Vector2(475,58),Vector2(501,56),Vector2(552,63),Vector2(593,69),Vector2(613,65),Vector2(635,60)]
 for i in zip.size()-1:
  var middle:Vector2=(zip[i]+zip[i+1])*.5
  panel(self,Vector3(0,middle.x,middle.y+.55),Vector3(4,zip[i].distance_to(zip[i+1])+.35,1.7),GRAPHITE).rotation.x=zip[i].angle_to_point(zip[i+1])
 panel(self,Vector3(0,464,61),Vector3(33,15,4),SILVER)
 panel(self,Vector3(-39,622,61),Vector3(30,12,5),SEAL).rotation.y=-.27
 panel(self,Vector3(-39,622,64),Vector3(19,4,3),LIGHT).rotation.y=-.27
 _flight_pack(yoke)
 pose(0,0,0,0)

func _flight_pack(yoke:Color) -> void:
 pack=joint(self,Vector3(0,.55,-.09))
 cut(pack,[[-94,1,1,0,GRAPHITE],[-89,60,29,0,GRAPHITE],[-70,75,36,0,yoke],
  [57,75,36,0,yoke],[75,68,31,0,GRAPHITE],[85,50,20,0,GRAPHITE],[86,1,1,0]],0,false,.46)
 panel(pack,Vector3(0,1,-36),Vector3(63,123,7),SEAL)
 for i in 4:
  panel(pack,Vector3(0,44-19*i,-41),Vector3(46-6*i,6,3),LIGHT if i==0 else accent)
 for side:float in [-1.,1.]:
  var wing:=joint(pack,Vector3(.071*side,.01,-.038));vanes.append(wing)
  panel(wing,Vector3(151*side,0,0),Vector3(308,27,35),GRAPHITE)
  panel(wing,Vector3(162*side,15,0),Vector3(310,19,39),yoke)
  panel(wing,Vector3(160*side,15,-21),Vector3(232,6,3),accent)
  var pod:=joint(wing,Vector3(.324*side,-.016,0));pod.rotation.x=.69
  cut(pod,[[-103,1,1,0,LIGHT],[-103,30,30,0,LIGHT],[-95,31,31,0,GRAPHITE],[-70,36,36,0,SEAL],
   [-61,36,36,0,yoke],[52,37,38,0,yoke],[77,34,34,0,accent],[86,30,30,0,GRAPHITE],[96,1,1,0]])
  var jet:=CylinderMesh.new();jet.top_radius=.027;jet.bottom_radius=.003;jet.height=.09;jet.radial_segments=16
  jets.append(surface(pod,jet,LIGHT))

func pose(time:float,spread:float,thrust:float,reach:float) -> void:
 for i in 2:
  var side:=2.*i-1.
  var wave:=sin(time*2.+i*PI)
  arms[i].rotation=Vector3(-.07-spread*.36-(reach*1.13 if i==0 else 0.),-.54*reach if i==0 else 0.,side*(.13+.29*spread))
  legs[i].rotation=Vector3(spread*(.25+.18*wave),0,side*(.04+.14*spread))
  # Retract the rails against the pack when the pilot is in the locker.
  vanes[i].scale.x=lerpf(.54,1.,spread)
  vanes[i].rotation.z=side*lerpf(-1.47,.3+.08*wave-reach*.98,spread)
  jets[i].visible=thrust>.03 and spread>.75
  jets[i].scale.y=1.+thrust*(2.6+.33*sin(time*43.))
  jets[i].position.y=-.11-.045*jets[i].scale.y
