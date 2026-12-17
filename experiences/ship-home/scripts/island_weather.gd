# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same front follows the island through unloading, time skips and
## return visits. Only the pilot's clock and the existing habitat seed matter.
const HUMIDITY:={"fen":.18,"reed":.14,"orchard":.045,"autumn":.0,"prism":-.045,"steppe":-.16,"ember":-.21}
const MAX_LIGHTS:=6
const FieldNoise=preload("field_noise.gd")
const DEPTH:=.21 # Fraction of cloud-base altitude, shared with cloud_sky.
var axis:Vector2
var phase:float
var humidity:float
var dry:bool
var cloud:float
var rain:float
var wind:Vector2
var offset:Vector2
var velocity:Vector2

func _init(seed_id:int,biome:String) -> void:
 axis=Vector2.from_angle(TAU*(seed_id%1531)/1531.)
 phase=TAU*(seed_id%967)/967.
 humidity=HUMIDITY[biome]
 dry=biome in ["steppe","ember"]

static func base_height(radius:float) -> float:
 return clampf(radius*1.24,65.,224.)

# The scanner samples ahead on the same wave. Looking ahead must never
# move the actual rain, clouds, wind or foliage to the forecast time.
func cloud_at(clock:float)->float:
 return clampf(.44+humidity+.31*sin(clock*.018+phase)+.19*sin(clock*.0367+phase*4.),.06,1.)

func shower_at(cover:float)->float:
 return 0. if dry else smoothstep(.74,.96,cover)

func change_in(clock:float)->int:
 if dry:return 0
 var wet:=rain>.08
 for ahead in range(1,91):
  if (shower_at(cloud_at(clock+ahead))>.08)!=wet:return ahead
 return 0

func advance(clock:float) -> void:
 var front:=clock*.018+phase
 var gust:=clock*.081+phase*3.
 cloud=cloud_at(clock)
 rain=shower_at(cloud)
 wind=axis*(.48+.32*cloud+.19*cos(gust))+.16*axis.orthogonal()*cos(front)
 # Integrate gusts, don't multiply the current velocity by elapsed time.
 velocity=axis*(.72+.19*cos(gust))+.16*axis.orthogonal()*cos(front)
 var distance:=clock*.72+2.35*sin(gust)
 var side:=8.89*sin(front)
 offset=Vector2(fposmod(axis.x*distance+axis.y*side,720.),fposmod(axis.y*distance-axis.x*side,720.))

# Sample the original tile only while crossing the cloud band. The sky
# is drawn behind geometry, so the same bank needs to veil the shore too.
static func noise_at(uv:Vector2) -> float:
 var map:=FieldNoise.samples
 var q:=uv*map.get_width()-.5*Vector2.ONE
 var pixel:=q.floor()
 var a:=Vector2i(pixel.posmod(map.get_width()))
 var b:=Vector2i((pixel+Vector2.ONE).posmod(map.get_width()))
 var weight:=q-pixel
 return lerpf(lerpf(map.get_pixel(a.x,a.y).r,map.get_pixel(b.x,a.y).r,weight.x),
  lerpf(map.get_pixel(a.x,b.y).r,map.get_pixel(b.x,b.y).r,weight.x),weight.y)

func density_at(eye:Vector3,ceiling:float) -> float:
 var h:=(eye.y-ceiling)/(ceiling*DEPTH)
 if h<=0. or h>=1.:return 0.
 var uv:=(Vector2(eye.x,eye.z)-offset-wind*h*9.)/720.
 var field:=.74*noise_at(uv)+.26*noise_at(uv*3.+Vector2(.31,.57)+Vector2(.038,.061)*h)+cloud*.30
 return smoothstep(.623,.808,field-.17*pow(absf(2.*h-1.),1.5))*smoothstep(0.,.18,minf(h,1.-h))

func temper(s:Dictionary) -> void:
 var overcast:=smoothstep(.40,.95,cloud)
 s.power*=1.-.43*overcast
 s.light*=1.-.18*overcast
 s.fill*=1.+.13*overcast
 s.haze=s.haze.lerp(Color("253652").lerp(Color("849da9"),s.day),.47*overcast)
 s.sun=s.sun.lerp(s.ambient,.54*overcast)
 s.mist=lerpf(s.mist,.96,.46*rain)
 s.reach*=1.-.29*rain

func bind(mat:ShaderMaterial,height:float) -> void:
 mat.set_shader_parameter("weather_front",Vector4(offset.x,offset.y,cloud,height))
 mat.set_shader_parameter("shower",rain)

func drift(mat:ShaderMaterial,clock:float) -> void:
 mat.set_shader_parameter("air_current",Vector3(velocity.x,velocity.y,clock))
 mat.set_shader_parameter("breeze",wind)

# Local metre coordinates. The same water material is shared across berths.
# Limit fragment work to nearby lamps which are still emitting.
static func reflect_lamps(water:ShaderMaterial,porches:Dictionary,eye:Vector3,world_eye:Vector3,axes:Basis,detail:int) -> void:
 var positions:=PackedVector4Array()
 var colours:=PackedVector3Array()
 var count:=0
 if detail>0 and eye.y<42. and not porches.is_empty():
  var nearest:Array[OmniLight3D]=[]
  var weights:Array[float]=[]
  var budget:=MAX_LIGHTS if detail==2 else 3
  for lamp:OmniLight3D in porches:
   if not lamp.visible or lamp.light_energy<=.001:continue
   var dist:=lamp.global_position.distance_to(world_eye)
   var reach:=lamp.distance_fade_begin
   if dist>=reach+lamp.distance_fade_length:continue
   var slot:=weights.bsearch(dist)
   if slot>=budget:continue
   nearest.insert(slot,lamp);weights.insert(slot,dist)
   if nearest.size()>budget:nearest.pop_back();weights.pop_back()
  count=nearest.size()
  if count:
   positions.resize(MAX_LIGHTS);colours.resize(MAX_LIGHTS)
   for i in count:
    var lamp:=nearest[i]
    var at:=eye+axes.transposed()*(lamp.global_position-world_eye)
    var reach:=lamp.distance_fade_begin
    var tint:=lamp.light_color.srgb_to_linear()
    positions[i]=Vector4(at.x,at.y,at.z,lamp.omni_range)
    colours[i]=Vector3(tint.r,tint.g,tint.b)*lamp.light_energy*(1.-smoothstep(reach,reach+lamp.distance_fade_length,weights[i]))
   water.set_shader_parameter("lamp_points",positions)
   water.set_shader_parameter("lamp_glow",colours)
 water.set_shader_parameter("lamp_count",count)
