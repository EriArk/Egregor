# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The atlas is in field units, ships use local metres. The same eye determines
## the direction of the Source, its illumination and the other visible regions.
const R=preload("res://scripts/egregore_regions.gd")
const PALETTES:=[
 # Nebula, filament, light scattered through the local bank, field density.
 [Color("168989"),Color("ffc288"),Color("75efdb"),1.],
 [Color("6045ac"),Color("ff98ce"),Color("aba1ff"),1.12],
 [Color("ad303e"),Color("ffb061"),Color("ff9272"),.86],
 [Color("233866"),Color("acdbff"),Color("accdff"),.42]]
var eye_position:=Vector3.INF
var sector:=-1
var cloud:=Vector3.ZERO
var radius:=0.
var scatter:=0.
var light:=Color.WHITE
var neighbours:Array[int]=[]

static func stars() -> MultiMeshInstance3D:
 var node:=MultiMeshInstance3D.new()
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var quad:=QuadMesh.new()
 var ink:=ShaderMaterial.new()
 ink.render_priority=-8
 ink.shader=preload("res://shaders/starlight.gdshader")
 quad.material=ink
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_colors=true;batch.use_custom_data=true
 batch.mesh=quad;batch.instance_count=6500
 var rng:=RandomNumberGenerator.new();rng.seed=14112026
 var colours:=[Color("afd6ff"),Color("fbf3e4"),Color("d7deff"),Color("fbc298"),Color("9ee8ff")]
 # Interleave all strata so the handheld particle limit thins each equally.
 for i in batch.instance_count:
  var angle:=rng.randf_range(-PI,PI)
  var y:=rng.randf_range(-1.,1.)
  var layer:=i%5
  if layer<2:y=y*.15+.09*sin(3.*angle)+.04*sin(8.*angle)
  var r:=sqrt(1.-y*y)
  var point:=Vector3(cos(angle)*r,y,sin(angle)*r)
  var power:float=pow(rng.randf(),7.) if layer>=2 else rng.randf()*.13
  var depth:=.0 if layer>=2 else (.012 if layer==0 else .061)
  batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,point*1600.))
  batch.set_instance_color(i,colours[rng.randi_range(0,colours.size()-1)])
  batch.set_instance_custom_data(i,Color(power,depth,rng.randf()))
 # The observer is projected in the shaders and can be aboard a fighter or
 # at a ferry stop several sectors away from the carrier's local origin.
 var reach:=2.*R.FLIGHT_RADIUS
 for origin:Vector3 in R.ORIGINS:reach=maxf(reach,2.*(origin.length()+R.FLIGHT_RADIUS))
 node.custom_aabb=AABB(Vector3.ONE*-reach,Vector3.ONE*2.*reach)
 node.add_to_group("sky_particles");node.multimesh=batch
 return node

func configure(sky:ShaderMaterial,region:int) -> void:
 sector=region
 var palette:Array=PALETTES[sector] if sector<PALETTES.size() else [R.TINTS[sector],Color("e9d4ff"),R.TINTS[sector],.78]
 light=palette[2]
 sky.set_shader_parameter("field_seed",fmod(sector*2.399963,TAU))
 sky.set_shader_parameter("cluster_tint",R.TINTS[sector])
 sky.set_shader_parameter("mist_colour",palette[0])
 sky.set_shader_parameter("thread_colour",palette[1])
 sky.set_shader_parameter("bank_colour",light)
 sky.set_shader_parameter("density",palette[3])
 # Pick a long flight lane, keeping the volume well clear of the landing pads.
 var span:=Vector3.ZERO
 for id in R.ISLANDS:
  var entry:Dictionary=R.CONTACTS[id]
  if entry.sector==sector and entry.p.length_squared()>span.length_squared():span=entry.p
 radius=minf(4800.,span.length()*.155)
 cloud=R.ORIGINS[sector]+span*.51+Vector3.UP*radius*.48
 neighbours.clear()
 for i in R.CENTRES.size():
  if i!=sector:neighbours.append(i)
 neighbours.sort_custom(func(a:int,b:int):return R.CENTRES[sector].distance_squared_to(R.CENTRES[a])<R.CENTRES[sector].distance_squared_to(R.CENTRES[b]))
 neighbours.resize(mini(3,neighbours.size()))
 var dyes:=PackedVector3Array()
 dyes.resize(3)
 for i in neighbours.size():
  var tint:Color=R.TINTS[neighbours[i]].srgb_to_linear()
  dyes[i]=Vector3(tint.r,tint.g,tint.b)
 sky.set_shader_parameter("cluster_colours",dyes)

func visit(art:ShipInterior,id:int,pos:Vector3,eye:Vector3,tint:Color)->void:
 var sky:=art.sky_environment.sky.sky_material as ShaderMaterial
 if sector!=id:
  sector=id
  sky.set_shader_parameter("field_seed",fmod(id*2.399963,TAU))
  sky.set_shader_parameter("cluster_tint",tint)
  sky.set_shader_parameter("mist_colour",tint.darkened(.44))
  sky.set_shader_parameter("thread_colour",tint.lightened(.3))
  sky.set_shader_parameter("bank_colour",tint)
  sky.set_shader_parameter("density",.66)
  sky.set_shader_parameter("local_air",0.)
  sky.set_shader_parameter("bank_center",Vector3(0,0,64))
  sky.set_shader_parameter("cluster_positions",PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO]))
  art.field_streams.ink.set_shader_parameter("visibility",1.)
  art.cradle_belt.ink.set_shader_parameter("visibility",1.)
  art.field_stars.multimesh.mesh.material.set_shader_parameter("visibility",1.)
 art.field_streams.ink.set_shader_parameter("observer",pos/1000.)
 var offset:=pos/64000.
 art.field_stars.multimesh.mesh.material.set_shader_parameter("offset",offset)
 art.field_stars.multimesh.mesh.material.set_shader_parameter("local_angle",id*2.399963)
 sky.set_shader_parameter("sector_eye",offset)
 sky.set_shader_parameter("atlas_eye",eye)
 art.cradle_belt.ink.set_shader_parameter("atlas_eye",eye)
 sky.set_shader_parameter("source_bearing",-eye.normalized())

func update(art:ShipInterior,region:int,location:Vector3) -> Vector3:
 var sky:=art.sky_environment.sky.sky_material as ShaderMaterial
 eye_position=location
 if sector!=region:
  configure(sky,region)
  art.field_streams.configure(region)
 art.field_streams.ink.set_shader_parameter("observer",(location-R.ORIGINS[region])/1000.)
 var eye:=R.atlas_position(region,location)
 var bearing:=-eye.normalized()
 var offset:Vector3=(location-R.ORIGINS[region])/64000.
 var stars_mat:=art.field_stars.multimesh.mesh.material as ShaderMaterial
 stars_mat.set_shader_parameter("offset",offset)
 stars_mat.set_shader_parameter("local_angle",region*2.399963)
 sky.set_shader_parameter("sector_eye",offset)
 sky.set_shader_parameter("atlas_eye",eye)
 art.cradle_belt.ink.set_shader_parameter("atlas_eye",eye)
 sky.set_shader_parameter("source_bearing",bearing)
 var centres:=PackedVector4Array()
 centres.resize(3)
 for i in neighbours.size():
  var delta:Vector3=R.CENTRES[neighbours[i]]-eye
  var axis:=delta.normalized()
  centres[i]=Vector4(axis.x,axis.y,axis.z,minf(.125,2.65/maxf(1.,delta.length())))
 sky.set_shader_parameter("cluster_positions",centres)
 var bank:=(cloud-location)/radius if radius>1. else Vector3(0,0,64)
 sky.set_shader_parameter("bank_center",bank)
 scatter=1.-smoothstep(.0,1.,bank.length())
 return bearing
