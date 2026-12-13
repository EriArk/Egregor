# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local and remote casts use the same renderer. All variation is cosmetic.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Art=preload("res://addons/avatar/items/tide_fx/casting.gd")
const E=Spell.Element
var seed:Vector3
var affinity:int
var previous:=-1
var elapsed:=0.
var decal:MeshInstance3D
var cord:MeshInstance3D
var arc:MeshInstance3D
var gust:MeshInstance3D
var flame:MeshInstance3D
var particles:Array[MeshInstance3D]=[]
var strike:=-1
var salt:=0

func setup(spell:Spell) -> void:
 seed=spell.start;affinity=spell.element
 salt=hash(spell.end)+Time.get_ticks_msec()
 var area:=spell.form==Spell.Form.RING
 var link:=spell.form==Spell.Form.LINK
 var pair:=Spell.Fields.parts(affinity)
 if area or link:decal=Art.seal(self,affinity,link)
 if link:cord=Art.stream(self,affinity,true)
 for kind in [pair.x,pair.y]:
  if kind<0:continue
  if kind!=E.ARC:particles.append(Art.motes(self,kind,link,area))
  if kind==E.ARC:arc=Art.lightning(self,kind)
  if area or link:continue
  match kind:
   E.FROST,E.GROWTH:
    if not cord:cord=Art.stream(self,kind,false)
   E.WIND:gust=Art.gust(self)
   E.FIRE:
    var size:=.32+spell.charge*.0015
    flame=Art.flames(self,PackedVector3Array([Vector3.DOWN*size*.45,Vector3.DOWN*size*.5+Vector3.LEFT*.07]),size,size*2.6)
 if area:
  position=spell.end
  ground_seal(get_parent(),decal,spell.end,spell.radius(0.))

static func ground_seal(scene,mesh:MeshInstance3D,point:Vector3,radius:float) -> void:
 var ground:Vector3=scene.floor_at(point)
 if not ground.is_finite() or absf(ground.y-point.y)>2.3:ground=point
 mesh.position=ground-point+Vector3.UP*.095
 # Fit the seal to the terrain. Reuse the sampled height grid for stationary
 # previews at maximum charge. This also works without a screen-depth texture.
 if mesh.has_meta("center") and ground.distance_squared_to(mesh.get_meta("center"))<.0064 and absf(mesh.get_meta("radius")-radius)<.05:return
 mesh.set_meta("center",ground);mesh.set_meta("radius",radius)
 const N:=8
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for z in N+1:
  for x in N+1:
   var uv:=Vector2(x,z)/N
   var offset:=Vector3(uv.x*2.-1.,0.,uv.y*2.-1.)*radius
   var sample:Vector3=scene.floor_at(ground+offset)
   if sample.is_finite() and absf(sample.y-ground.y)<radius*.8:offset.y=sample.y-ground.y
   st.set_uv(uv);st.add_vertex(offset)
   if x<N and z<N:
    var a:=z*(N+1)+x
    for index in [a,a+1,a+N+1,a+1,a+N+2,a+N+1]:st.add_index(index)
 mesh.mesh=st.commit()

static func paint_seal(mesh:MeshInstance3D,progress:float,power:float,pulse:float) -> void:
 var ink:ShaderMaterial=mesh.material_override
 ink.set_shader_parameter("progress",progress)
 ink.set_shader_parameter("power",power)
 ink.set_shader_parameter("pulse",pulse)

func update(spell:Spell,dt:float,origin:Vector3) -> void:
 elapsed+=dt
 var area:=spell.form==Spell.Form.RING
 var link:=spell.form==Spell.Form.LINK
 var mix:=1. if previous<0 else 1.-exp(-40.*dt)
 position=spell.end if area else position.lerp(spell.point,mix)
 previous=spell.age
 var delta:=position-origin
 var visible_time:=maxf(0.,spell.age-spell.arrival)*Spell.STEP
 var fade:=clampf((spell.duration()-spell.age)/6.,0.,1.)
 var size:=spell.radius(spell.age)
 var armed:=clampf(visible_time/(Spell.STEP*Spell.ARM),0.,1.)
 if area:
  var power:=.62 if spell.age<spell.arrival else .85+.55*exp(-visible_time*8.)
  paint_seal(decal,minf(1.,float(spell.age)/spell.arrival),power*fade,visible_time*2.4 if spell.age>=spell.arrival else -1.)
 elif link:
  decal.visible=spell.age>=spell.arrival
  decal.scale=Vector3.ONE*size*(.55+.45*armed)
  if spell.target:decal.rotation=Vector3(PI*.39,elapsed*.66,elapsed*.8)
  paint_seal(decal,.24+.76*armed,fade*(.6+.4*armed),armed)
 if cord:
  cord.position=-delta
  var mat:ShaderMaterial=cord.material_override
  mat.set_shader_parameter("delta",delta)
  mat.set_shader_parameter("power",(.42+.56*armed if link else 1.18)*fade)
  mat.set_shader_parameter("lift",.15 if link else (7.*delta.length_squared()/1800. if affinity==E.GROWTH or affinity==E.RIME else 0.))
 if gust:
  gust.position=-delta
  var mat:ShaderMaterial=gust.material_override
  mat.set_shader_parameter("delta",delta)
  mat.set_shader_parameter("power",fade)
  mat.set_shader_parameter("spread",size)
  mat.set_shader_parameter("travel",elapsed)
 if arc:
  var bolt:=Vector3.DOWN*3.8 if area else delta
  arc.position=decal.position-bolt if area else -delta
  arc.visible=not area or spell.age>=spell.arrival-2
  var next:=floori(elapsed*10.)
  if arc.visible and strike!=next and bolt.length()>.04:
   strike=next
   arc.mesh=Art.Stroke.bolt(bolt,salt,strike)
  arc.material_override.set_shader_parameter("power",fade*(.58+.48*pow(absf(cos(31.*elapsed)),2)))
 if flame:
  flame.material_override.set_shader_parameter("fade",fade)
  flame.material_override.set_shader_parameter("heat",1.-visible_time*.65)
 for batch in particles:
  batch.position=decal.position if area else -delta
  var mat:ShaderMaterial=batch.material_override
  mat.set_shader_parameter("delta",delta)
  mat.set_shader_parameter("travel",elapsed)
  mat.set_shader_parameter("spread",size)
  mat.set_shader_parameter("power",fade*(.09 if area and spell.age<spell.arrival else (.52 if link else .8)))
