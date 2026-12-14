# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Temporary sealed shell on the SDK body landmarks (+Z forward). The opaque
## helmet replaces the entire head presentation, including hair and hats.
const PEARL:=Color("ecf3fa")
const GRAPHITE:=Color("202939")
const SEAL:=Color("10192a")
const SILVER:=Color("a3b6c8")
const LIGHT:=Color("83faff")
const STYLES:=["Dawn","Tide"]
var style:=-1
var helmet:Node3D
var pack:Node3D
var hands:Array[Node3D]=[]
var arms:Array[Node3D]=[]
var legs:Array[Node3D]=[]
var vanes:Array[Node3D]=[]
var jets:Array[Node3D]=[]
var materials:={}
var sizes:={}

func sealed() -> bool:
 return style in [0,1] and is_instance_valid(helmet) and helmet.is_visible_in_tree() and pack.is_visible_in_tree() and hands.size()==2

func joint(root:Node3D,at:Vector3) -> Node3D:
 var n:=Node3D.new();root.add_child(n);n.position=at
 return n

func part(root:Node3D,at:Vector3,dims:Vector3,tint:Color,kind:="round") -> MeshInstance3D:
 var key:=[kind,dims]
 if not sizes.has(key):
  var mesh:PrimitiveMesh
  if kind=="panel":
   mesh=BoxMesh.new();mesh.size=dims
  elif kind=="ring":
   mesh=CylinderMesh.new();mesh.radial_segments=24;mesh.top_radius=dims.x;mesh.bottom_radius=dims.z;mesh.height=dims.y
  else:
   mesh=SphereMesh.new();mesh.radial_segments=32;mesh.rings=16
  sizes[key]=mesh
 if not materials.has(tint):
  var m:=StandardMaterial3D.new();m.albedo_color=tint
  m.metallic=.48 if tint in [SILVER,SEAL] else .13
  m.roughness=.19 if tint==SEAL else .47
  if tint==LIGHT:m.emission_enabled=true;m.emission=tint;m.emission_energy_multiplier=2.
  materials[tint]=m
 var n:=MeshInstance3D.new();root.add_child(n);n.position=at;n.mesh=sizes[key];n.material_override=materials[tint]
 if kind=="round":n.scale=dims
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return n

func fit(index:int) -> void:
 if index<0 or index>=STYLES.size() or style!=-1:return
 style=index
 var accent:=Color("e45565") if index==0 else Color("2884b0")
 var shell:=PEARL if index==0 else Color("c8dae9")
 # Gasket, shell, wraparound glass, reflected horizon and visor latches.
 part(self,Vector3(0,.658,0),Vector3(.109,.044,.101),GRAPHITE,"ring")
 part(self,Vector3(0,.668,0),Vector3(.112,.009,.112),accent,"ring")
 helmet=joint(self,Vector3(0,.818,.006))
 part(helmet,Vector3.ZERO,Vector3(.335,.322,.332),PEARL)
 part(helmet,Vector3(0,-.01,.052),Vector3(.332,.257,.283),GRAPHITE)
 part(helmet,Vector3(0,-.008,.063),Vector3(.324,.233,.281),SEAL)
 part(helmet,Vector3(-.047,.046,.169),Vector3(.105,.012,.014),SILVER).rotation_degrees=Vector3(-8,18,10)
 part(helmet,Vector3(.066,.045,.168),Vector3(.022,.011,.014),LIGHT)
 part(helmet,Vector3(0,-.132,.077),Vector3(.105,.034,.052),shell)
 part(self,Vector3(0,.533,0),Vector3(.219,.278,.162),GRAPHITE)
 part(self,Vector3(0,.56,0),Vector3(.094,.153,.081) if index==0 else Vector3(.109,.164,.093),shell,"ring")
 if index==1:
  part(self,Vector3(0,.586,.101),Vector3(.064,.059,.023),GRAPHITE,"panel")
  part(self,Vector3(0,.591,.116),Vector3(.043,.012,.003),LIGHT,"panel")
  part(helmet,Vector3(0,.15,-.039),Vector3(.058,.014,.146),accent,"panel").rotation.x=-.22
 else:
  part(self,Vector3(0,.528,.08),Vector3(.033,.033,.009),GRAPHITE,"panel").rotation.z=PI/4
  part(self,Vector3(0,.528,.087),Vector3(.017,.017,.008),LIGHT,"panel").rotation.z=PI/4
 part(self,Vector3(0,.439,0),Vector3(.208,.14,.157),GRAPHITE)
 part(self,Vector3(0,.472,0),Vector3(.097,.032,.096),SEAL,"ring")
 part(self,Vector3(0,.472,.094),Vector3(.044,.023,.014),SILVER,"panel")
 part(self,Vector3(0,.472,.103),Vector3(.026,.006,.004),LIGHT,"panel")
 pack=joint(self,Vector3(0,.552,-.111))
 part(pack,Vector3.ZERO,Vector3(.169,.215,.107),GRAPHITE,"panel")
 part(pack,Vector3(0,0,-.04),Vector3(.157,.191,.088),shell)
 part(pack,Vector3(0,.021,-.079),Vector3(.067,.123,.025),SEAL,"panel")
 for i in 4:
  part(pack,Vector3(0,.06-.023*i,-.093),Vector3(.051-.006*i,.008,.003),LIGHT if i==0 else accent,"panel")
 for side:float in [-1.,1.]:
  part(helmet,Vector3(.16*side,-.019,.008),Vector3(.048,.019,.048),accent,"ring").rotation.z=PI/2
  part(helmet,Vector3(.173*side,-.019,.008),Vector3(.039,.011,.039),shell,"ring").rotation.z=PI/2
  part(helmet,Vector3(.18*side,-.019,.008),Vector3(.004,.012,.035),SEAL,"panel")
  part(self,Vector3(.049*side,.582,.092),Vector3(.107,.024,.016),accent,"panel").rotation.z=side*(.50 if index==0 else .06)
  part(self,Vector3(.046*side,.541,.083),Vector3(.029,.008,.012),SEAL,"panel")
  var arm:=joint(self,Vector3(.113*side,.622,0));arms.append(arm)
  part(arm,Vector3(0,-.087,0),Vector3(.085,.236,.087),GRAPHITE)
  part(arm,Vector3(0,-.023,0),Vector3(.096,.14,.106) if index==0 else Vector3(.111,.147,.117),shell if index==0 else GRAPHITE)
  part(arm,Vector3(0,-.061,0),Vector3(.045,.019,.041),accent,"ring")
  part(arm,Vector3(0,-.154,.006),Vector3(.09,.122,.095),PEARL)
  part(arm,Vector3(0,-.189,.006),Vector3(.038,.02,.036),SEAL,"ring")
  var palm:=joint(arm,Vector3(0,-.218,.012));hands.append(palm)
  part(palm,Vector3.ZERO,Vector3(.064,.092,.075),GRAPHITE)
  part(palm,Vector3(-.024*side,0,.024),Vector3(.031,.048,.037),SEAL)
  var leg:=joint(self,Vector3(.055*side,.431,0));legs.append(leg)
  part(leg,Vector3(0,-.19,0),Vector3(.114,.427,.124),GRAPHITE)
  part(leg,Vector3(0,-.088,0),Vector3(.113,.196,.128),shell if index==0 else GRAPHITE)
  part(leg,Vector3(.052*side,-.093,0),Vector3(.012,.097,.038),accent,"panel")
  part(leg,Vector3(0,-.19,.039),Vector3(.091,.095,.052),SEAL)
  part(leg,Vector3(0,-.273,0),Vector3(.114,.154,.13),shell)
  part(leg,Vector3(0,-.33,0),Vector3(.044,.023,.046),accent,"ring")
  part(leg,Vector3(0,-.379,.023),Vector3(.107,.102,.181),SEAL)
  part(leg,Vector3(0,-.381,.057),Vector3(.102,.08,.119),shell)
  # Two folding booms with inset status strips and vectored exhaust pods.
  var wing:=joint(pack,Vector3(.086*side,.01,-.038));vanes.append(wing)
  part(wing,Vector3(.148*side,0,0),Vector3(.31,.041,.047),GRAPHITE,"panel")
  part(wing,Vector3(.17*side,.019,0),Vector3(.319,.04,.051),shell,"panel")
  part(wing,Vector3(.16*side,.019,-.027),Vector3(.23,.009,.005),accent,"panel")
  var pod:=joint(wing,Vector3(.333*side,-.025,0));pod.rotation.x=.69
  part(pod,Vector3.ZERO,Vector3(.098,.243,.113),shell)
  part(pod,Vector3(0,-.077,0),Vector3(.044,.049,.038),GRAPHITE,"ring")
  part(pod,Vector3(0,-.104,0),Vector3(.038,.011,.038),LIGHT,"ring")
  jets.append(part(pod,Vector3(0,-.148,0),Vector3(.031,.09,.005),LIGHT,"ring"))
 pose(0,0,0,0)

func pose(time:float,spread:float,thrust:float,reach:float) -> void:
 for i in 2:
  var side:=2.*i-1.
  var wave:=sin(time*2.+i*PI)
  arms[i].rotation=Vector3(-.07-spread*.36-(reach*1.13 if i==0 else 0.),-.54*reach if i==0 else 0.,side*(.18+.24*spread))
  legs[i].rotation=Vector3(spread*(.25+.18*wave),0,side*(.05+.13*spread))
  vanes[i].rotation.z=side*lerpf(-1.47,.3+.08*wave-reach*.98,spread)
  jets[i].visible=thrust>.03 and spread>.75
  jets[i].scale.y=1.+thrust*(2.6+.33*sin(time*43.))
  jets[i].position.y=-.11-.045*jets[i].scale.y
