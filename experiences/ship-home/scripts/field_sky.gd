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

static func field_bounds() -> AABB:
 # Both sky layers follow the observer in their shaders, including ferries
 # or a fighter several regions from the carrier.
 var reach:=2.*R.FLIGHT_RADIUS
 for origin:Vector3 in R.ORIGINS:reach=maxf(reach,2.*(origin.length()+R.FLIGHT_RADIUS))
 return AABB(Vector3.ONE*-reach,Vector3.ONE*2.*reach)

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
