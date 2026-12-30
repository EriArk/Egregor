# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A surface recipe, independent of landform, settlements and encounter seeds.
## Keys survive a reorder of the chart. Frontier sites use the same resolver.
const Seed=preload("res://scripts/region_generator.gd")
const REV:=1
const PALETTES:={
 "fen":{"name":"Hollow fen","trees":"willow","ground":"344a44","rock":"453952","water":"146664","haze":"568e91","leaf":"436763","mist":.91,"reach":84.},
 "reed":{"name":"Reed marsh","trees":"willow","ground":"98ac69","rock":"918376","water":"438e83","haze":"9acbc4","leaf":"89ad55","mist":.54,"reach":146.},
 "prism":{"name":"Glass reef","trees":"crystal","ground":"7497b8","rock":"525279","water":"368dd0","haze":"a8a8ee","leaf":"82fbfa","mist":.46,"reach":183.},
 "ember":{"name":"Ash caldera","trees":"basalt","ground":"844838","rock":"3b3041","water":"456373","haze":"cc7965","leaf":"ff9150","mist":.58,"reach":155.},
 "steppe":{"name":"Ochre mesas","trees":"spire","ground":"cf9955","rock":"a25137","water":"468999","haze":"edbb85","leaf":"ffd87e","mist":.31,"reach":251.},
 "orchard":{"name":"Orchard","trees":"orchard","ground":"81ac65","rock":"a39180","water":"4ec3bf","haze":"b0d7ef","leaf":"a2ce66","mist":.21,"reach":240.},
 "autumn":{"name":"Amber grove","trees":"orchard","ground":"c9a660","rock":"ad6b5b","water":"39989b","haze":"ffce92","leaf":"ef733d","mist":.34,"reach":187.}
}
const ANCHORS:={
 "orchard":"orchard","crown-isle":"fen","cinder-garden":"autumn","twin-spurs":"autumn",
 "kiln-caldera":"ember","ember-isle":"ember","glass-atoll":"prism","meridian-rift":"prism",
 "table":"steppe","reedwater-delta":"reed",
 "threshold-isle":"orchard","long-window":"autumn","spindle-heath":"steppe"
}
const COMPATIBLE:={"crown":["fen"],"ridge":["orchard","autumn"],"delta":["reed"],
 "spurs":["autumn","prism","orchard"],"summit":["ember","autumn"],"mesa":["steppe"],"rift":["prism"],"caldera":["ember"]}
var recipe:Dictionary
var id:String
var key:String
var phase:float
var period:float
var boughs:ShaderMaterial
var vapour:ShaderMaterial
var ground:ShaderMaterial
var foliage:ShaderMaterial
const FruitFocus=preload("fruit_focus.gd")
var fruit:FruitFocus
const Rhythm=preload("res://addons/avatar/fauna/rhythm.gd")
const Weather=preload("island_weather.gd")
var weather:Weather
const Shafts=preload("canopy_shafts.gd")
var shafts:Shafts
var sward:ShaderMaterial
var understory:ShaderMaterial
var tile_seed:int
const FieldWalk=preload("fieldwalk/route.gd")
var fieldwalk:FieldWalk
var habitat_ready:=false
var habitat_cut:=Rect2()
var habitat_layout:={}
var trunks:=PackedVector3Array()
var porches:Dictionary[OmniLight3D,float]={}
var canopies:Array[ShaderMaterial]=[]
var windows:Array[StandardMaterial3D]=[]

# Bind at construction, never traverse the town during a clock tick.
func bind_lights(place:Node) -> void:
 for lamp:OmniLight3D in place.find_children("*","OmniLight3D",true,false):
  if lamp.is_in_group("street_lamp") and not porches.has(lamp):porches[lamp]=lamp.light_energy
 for batch:MultiMeshInstance3D in place.find_children("*","MultiMeshInstance3D",true,false):
  if understory and batch.is_in_group("local_foliage"):batch.material_override=understory
  if batch.is_in_group("lit_windows") and not windows.has(batch.material_override):
   windows.append(batch.material_override)

func clear_lights() -> void:
 if fruit:
  fruit.release()
  fruit=null
 habitat_ready=false;trunks.clear();habitat_layout={}
 porches.clear()
 windows.clear()
 canopies.clear()
 shafts=null;sward=null;understory=null


static func describe(place:String,form:String) -> Dictionary:
 var stream:=place+"/habitat/v"+str(REV)
 var choices:Array=COMPATIBLE.get(form,["orchard"])
 var biome:String=ANCHORS.get(place,choices[floori(Seed.sample(stream+"/kind")*choices.size())])
 # A long workday at the academy. Clock and all other habitats keep their
 # existing deterministic timebases. No lesson waits for a particular hour.
 var school:=place=="threshold-isle"
 return {"revision":REV,"key":place,"biome":biome,"seed":int(Seed.sample(stream+"/grove")*2147483647.),
  "offset":8.4 if school else snappedf(24.*Seed.sample(stream+"/meridian"),.01),"cycle":16800 if school else 1800+roundi(Seed.sample(stream+"/cycle")*18.)*60}

func _init(place:String,form:String) -> void:
 var plan:=describe(place,form)
 key=place;id=plan.biome;recipe=PALETTES[id]
 tile_seed=plan.seed;phase=plan.offset;period=plan.cycle
 weather=Weather.new(tile_seed,id)

func hour(clock:float) -> float:return fposmod(phase+fposmod(clock,period)*24./period,24.)

func observe(state:Rhythm,clock:float,front:Weather)->void:
 front.advance(clock)
 state.observe(hour(clock),front.cloud,front.rain,front.wind,front.dry)

func title(clock:float) -> String:
 var t:=floori(hour(clock)*60.+.000001)%1440
 return "%s  ·  %02d:%02d"%[recipe.name,floori(t/60.),t%60]

func bind(mesh:Mesh,leaves:ShaderMaterial) -> void:
 ground=mesh.surface_get_material(0).duplicate()
 mesh.surface_set_material(0,ground)
 ground.set_shader_parameter("turf_tint",Color(recipe.ground))
 ground.set_shader_parameter("stone_tint",Color(recipe.rock))
 ground.set_shader_parameter("bog",id=="fen" or id=="reed")
 ground.set_shader_parameter("marsh",id=="reed")
 ground.set_shader_parameter("scoria",id=="ember")
 foliage=leaves

func lighting(clock:float) -> Dictionary:
 # A local echo in the sky, independent of the one Source in open space.
 var a:float=(hour(clock)-6.)*TAU/24.
 var height:=sin(a)
 var day:=Rhythm.light_at(hour(clock))
 var edge:=(1.-smoothstep(.04,.51,absf(height)))
 var haunted:=id=="fen"
 var haze:=Color("263860").lerp(Color(recipe.haze),day)
 var ambient:=Color("8494db").lerp(Color("ccdef3"),day).lerp(Color("fed2bd"),edge*.57)
 var key_light:=Color("82acff").lerp(Color("ffe6bd"),day).lerp(Color("ff9866"),edge*.83)
 var intensity:=Vector3(.19,.26,.48).lerp(Vector3.ONE,day).lerp(Vector3(1.02,.62,.46),edge*.67)
 if haunted:
  haze=Color("34536e").lerp(Color("69a29a"),day).lerp(Color("896989"),edge*.45)
  ambient=Color("79aaca").lerp(Color("b5ddcf"),day)
  key_light=Color("89f6f3").lerp(Color("d2ffd2"),day)
  intensity=Vector3(.28,.42,.62).lerp(Vector3(.58,.78,.66),day)
 var light:={"day":day,"edge":edge,"haze":haze,"ambient":ambient,"sun":key_light,
  "ray":Vector3(-cos(a),absf(height)*.82+.08,-.45).normalized(),"light":intensity,
  "power":lerpf(.32,.68 if haunted else 1.09,day),"fill":lerpf(.155,.22 if haunted else .265,day),
  "mist":recipe.mist,"reach":recipe.reach,"haunted":haunted}
 weather.advance(clock)
 weather.temper(light)
 return light

func shade(s:Dictionary,amount:float,detail:=0,axes:=Basis.IDENTITY,ceiling:=120.) -> void:
 var wind:=axes*Vector3(weather.wind.x,0.,weather.wind.y)*amount
 if shafts:shafts.illuminate(s,detail,amount,weather.cloud)
 if sward:sward.set_shader_parameter("airflow",wind)
 if foliage and recipe.trees in ["orchard","willow"]:foliage.set_shader_parameter("airflow",wind)
 if understory:understory.set_shader_parameter("airflow",wind)
 if vapour:vapour.set_shader_parameter("airflow",wind)
 for tree in canopies:tree.set_shader_parameter("airflow",wind)
 var evening:float=amount*(1.-smoothstep(.19,.97,s.day))
 for lamp:OmniLight3D in porches:
  lamp.visible=evening>.005
  lamp.light_energy=porches[lamp]*evening*1.72
 for pane in windows:pane.emission_energy_multiplier=lerpf(.09,.98,evening)
 var tone:=Vector3.ONE.lerp(s.light,amount)
 if ground:
  ground.set_shader_parameter("light_filter",tone)
  ground.set_shader_parameter("key_direction",s.ray)
  if amount>.001:weather.bind(ground,ceiling)
  else:
   ground.set_shader_parameter("weather_front",Vector4.ZERO)
   ground.set_shader_parameter("shower",0.)
 if vapour:
  vapour.set_shader_parameter("presence",amount)
  vapour.set_shader_parameter("mist",s.haze)
 if boughs:boughs.set_shader_parameter("light_filter",tone)
 for tree in canopies:tree.set_shader_parameter("light_filter",tone)
 if foliage:foliage.set_shader_parameter("light_filter",tone)
 if understory:understory.set_shader_parameter("light_filter",tone)
