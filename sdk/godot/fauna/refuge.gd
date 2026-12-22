# SPDX-License-Identifier: GPL-3.0-or-later
extends "colony.gd"
## A spring or a stand of giant rain leaves. Keep the herd's approach open.
## All leaves, veins and stones share a single draw. Only petals move.
const Cycle=preload("rhythm.gd")
var flowers:Array[MultiMeshInstance3D]=[]
var flower_types:Array[int]=[]
var active:=Vector3(-1.,-1.,-1.)
var light_pool:MeshInstance3D
var water:=false
var lights:StandardMaterial3D
var glow:OmniLight3D
var tips:=PackedVector3Array()

func grow(id:String,pool:bool,leaf:Color,arid:bool,heights:PackedFloat32Array)->void:
 rng.seed=id.hash()
 water=pool
 moss=Color("287465").lerp(leaf,.31)
 if pool:well()
 else:canopy()
 for k in 6:
  var base:=Vector3.RIGHT.rotated(Vector3.UP,k*PI/3.)*1.78
  base.y=heights[k]-.05
  leaves(base,.48)
  sprig(base,base+Vector3.UP*.47,.038,moss)
  flower_types.append(k%(2 if arid else 3))
 assemble()
 if not tips.is_empty():
  for tip in tips:
   bead(tip,Vector3(.082,.127,.082),Color("fea044"))
   bead(tip-Vector3.UP*.048,Vector3(.092,.058,.092),Color("ffeda4"))
  assemble()
  lights=StandardMaterial3D.new()
  lights.vertex_color_use_as_albedo=true;lights.emission_enabled=true
  lights.emission=Color("ffad56")
  get_child(-1).material_override=lights
  glow=OmniLight3D.new()
  glow.position.y=1.45;glow.omni_range=3.15;glow.light_color=Color("ffbf77")
  glow.distance_fade_enabled=true;glow.distance_fade_begin=9.;glow.distance_fade_length=5.
  add_child(glow)
 for k in flower_types.size():
  var base:=Vector3.RIGHT.rotated(Vector3.UP,k*PI/3.)*1.78
  base.y=heights[k]+.42
  bud(base,flower_types[k])

func well()->void:
 bead(Vector3(0,-.161,0),Vector3(1.05,.292,1.05),Color("355366"))
 for j in 19:
  var a:=j*TAU/19.
  var turn:=Basis(Vector3.UP,a)
  var size:=rng.randf_range(.78,1.14)
  var p:=turn.z*.91
  bead(p,Vector3(.246,.207,.178)*size,Color("41586a").lerp(Color("ac927b"),rng.randf()),turn)
  if j%4==0:
   bead(p+Vector3.UP*.152,Vector3(.178,.082,.113),moss,turn)
   for k in 3:
    var tip:=p+turn.x*.081*(k-1)+turn.z*.163+Vector3.UP*(.22+.133*k)
    sprig(p,tip,.027,moss.lightened(.1*k))
    bead(tip,Vector3(.042,.083,.042),Color("ffd587"))
 light_pool=MeshInstance3D.new()
 var surface:=CylinderMesh.new()
 surface.top_radius=.92;surface.bottom_radius=.9;surface.height=.09;surface.radial_segments=40
 var mat:=ShaderMaterial.new()
 mat.shader=preload("spring.gdshader")
 surface.material=mat
 light_pool.mesh=surface;light_pool.position.y=.105
 add_child(light_pool)

func canopy()->void:
 # Crooked peripheral trunks support overlapping fan-shaped leaves.
 for j in 3:
  var turn:=Basis(Vector3.UP,TAU*(j+.5)/3.)
  var root_at:=turn.z*1.86
  var elbow:=root_at+Vector3.UP*1.14+turn.x*.18
  var top:=turn.z*.94+Vector3.UP*(2.08+j*.178)
  var trunk:=root_at-Vector3.UP*.53
  var root:=trunk
  for k in 6:
   var u:=(k+1)/6.
   var tip:=trunk.lerp(elbow,u).lerp(elbow.lerp(top,u),u)
   var bark:=Color("55434b").lerp(moss,u)
   sprig(root,tip,.129-.043*u,bark)
   bead(tip,Vector3.ONE*(.107-.035*u),bark)
   root=tip
   if k in [1,2,3]:
    for side in [-1.,1.]:
     var leaf:=turn*Basis(Vector3.FORWARD,side*.94)*Basis(Vector3.RIGHT,.39)
     bead(tip+leaf.y*.18,Vector3(.097,.28,.066),moss.lightened(.045*k),leaf)
  leaves(root_at,.65)
  for k in 10:
   var ray:=turn*Basis(Vector3.UP,k*TAU/10.)
   var axis:=ray*Basis(Vector3.RIGHT,.25+.052*sin(k*2.34))
   var tint:=moss.lightened(.07*(k%3))
   bead(top+axis.z*.628,Vector3(.414,.095,.84),tint,axis)
   sprig(top+Vector3.UP*.051,top+axis.z*1.25,.033,tint.lightened(.21))
   for s in [-1.,1.]:
    sprig(top+axis.z*.59-Vector3.UP*.086,top+axis.z*1.01+axis.x*.28*s-Vector3.UP*.061,.019,tint.lightened(.19))
   if k in [0,1,9]:
    var end:=top+axis.z*1.39-Vector3.UP*(.24+.26*rng.randf())
    sprig(top+axis.z*1.39,end,.015,moss)
    tips.append(end)
  bead(top+Vector3.UP*.065,Vector3(.22,.21,.22),Color("9ac75e"))

func bud(at:Vector3,variety:int)->void:
 var cluster:=MultiMeshInstance3D.new()
 cluster.position=at
 var models:=MultiMesh.new()
 models.transform_format=MultiMesh.TRANSFORM_3D
 models.use_colors=true;models.mesh=shell
 models.instance_count=[11,8,6][variety]
 var tint:Color=[Color("ff8960"),Color("8a94ff"),Color("39d6eb")][variety]
 for j in models.instance_count:
  var petal:=tint.lightened(.12+.25*(j%2))
  if j==0:petal=Color("fff297") if variety==0 else Color("c3fffc")
  models.set_instance_color(j,petal.srgb_to_linear())
 cluster.multimesh=models
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.emission_enabled=true
 mat.emission=tint.lightened(.26)
 cluster.material_override=mat
 cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(cluster);flowers.append(cluster)

func unfold(state:Cycle,detail:int)->void:
 if glow:
  var warmth:=1.-state.day+.31*state.rain
  glow.light_energy=.78*warmth
  glow.visible=detail>0 and warmth>.02
  lights.emission_energy_multiplier=.065+.82*warmth
 if active.distance_squared_to(state.blooms)<.000064:return
 active=state.blooms
 for k in flowers.size():
  var cluster:=flowers[k]
  var kind_id:=flower_types[k]
  var open:=active[kind_id]
  var models:=cluster.multimesh
  var axis:=Basis(Vector3.UP,k*2.4)*Basis(Vector3.RIGHT,.29+.12*(k%2))
  var core:=.044+.061*open
  models.set_instance_transform(0,Transform3D(axis.scaled(Vector3.ONE*core),axis.y*.045))
  for j in range(1,models.instance_count):
   var tilt:=lerpf(1.29,.13+.32*(j%2),open)
   var ray:=axis*Basis(Vector3.UP,TAU*j/(models.instance_count-1))*Basis(Vector3.RIGHT,-tilt)
   var size:=Vector3(.057+.026*kind_id,.038,.147+.031*open)
   models.set_instance_transform(j,Transform3D(ray*Basis.from_scale(size),ray.z*.127))
  cluster.material_override.emission_energy_multiplier=.035+open*(.46 if kind_id==1 else .19)
