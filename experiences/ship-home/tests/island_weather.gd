# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
const Habitat=preload("res://scripts/island_biome.gd")

func climates() -> void:
 for kind:String in Habitat.PALETTES:
  var front:=Habitat.Weather.new(7201,kind)
  var least:=1.
  var most:=0.
  var shower:=0.
  for i in range(0,1440,2):
   front.advance(i)
   least=minf(least,front.cloud)
   most=maxf(most,front.cloud)
   shower=maxf(shower,front.rain)
   check(front.wind.is_finite() and front.wind.length()<1.2,"Wind limit")
  check(most-least>.48,"Weather changes "+kind)
  if kind in ["fen","reed","orchard"]:check(shower>.35,"Passing shower "+kind)
  if kind in ["steppe","ember"]:check(is_zero_approx(shower),"Dry climate "+kind)
  front.advance(817.5)
  var copy:=Habitat.Weather.new(7201,kind)
  copy.advance(817.5)
  check(copy.offset==front.offset and copy.cloud==front.cloud and copy.wind==front.wind,"Revisit "+kind)

func run() -> void:
 climates()
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var video=root.get_node("GameDisplay")
 var original:Dictionary=video.values.duplicate()
 var sky:ShaderMaterial=f.art.sky_environment.sky.sky_material
 var water:ShaderMaterial=f.coast.water
 for site in [12,1,15]:
  f.reset(site)
  var id:int=f.Regions.BERTH_CONTACT[site]
  var habitat=f.climates[id]
  var center:Vector3=f.BERTHS[site]+f.ISLAND_CENTER
  var point:=Vector3(-63,2,25) if site==15 else Vector3(-30,4,6)
  for level:String in ["Full","Basic","Standard"]:
   video.values.Lighting=level;video.apply()
   var detail:int={"Full":2,"Standard":1,"Basic":0}[level]
   f.avionics.orbit_time=fposmod(14.-habitat.phase,24.)*habitat.period/24.
   f.update_air(center+point)
   check(f.air_contact==id and sky.get_shader_parameter("cloud_steps")==detail*4,"Local budget "+level)
   check(sky.get_shader_parameter("weather_front")==water.get_shader_parameter("weather_front") and water.get_shader_parameter("weather_front")==habitat.ground.get_shader_parameter("weather_front"),"Shared front")
   check(water.get_shader_parameter("lamp_count")==0,"Daylight")
   if site!=15:
    check(habitat.shafts!=null and habitat.shafts.visible==(detail>0),"Light through branches "+level)
    check(habitat.sward!=null and habitat.sward.get_shader_parameter("airflow")==habitat.foliage.get_shader_parameter("airflow"),"Grass and crowns")
    check(habitat.understory!=null and habitat.understory.get_shader_parameter("airflow")==habitat.sward.get_shader_parameter("airflow"),"Leaf sprays follow the local wind")
   f.update_air(center+point+Vector3.RIGHT)
   check(sky.get_shader_parameter("island_eye").is_equal_approx(point+Vector3.RIGHT),"Parallax before next clock tick")
   f.avionics.orbit_time=fposmod(21.5-habitat.phase,24.)*habitat.period/24.
   f.update_air(center+point)
   if site==15:check(water.get_shader_parameter("lamp_count")==3*detail,"Only nearby canal lamps "+level)
   else:check(not habitat.shafts.visible,"No sun shafts at night")
   if habitat.understory:check(habitat.understory.get_shader_parameter("light_filter")==habitat.ground.get_shader_parameter("light_filter"),"Brush and terrain share the night tint")
  if site==1:
   var base:=Habitat.Weather.base_height(f.Regions.ISLANDS[id][0])
   var bank:=Vector3.ZERO
   var front=habitat.weather
   for x in range(-120,121,10):
    for z in range(-120,121,10):
     var at:=Vector3(x,base*(1.+Habitat.Weather.DEPTH*.5),z)
     if front.density_at(at,base)>.92:
      bank=at;break
    if bank.y>0.:break
   check(bank.y>0.,"A real cloud on the night route")
   f.update_air(center+bank)
   var env=f.art.sky_environment
   check(f.cloud_sheet.visible and env.fog_density>.78 and env.fog_depth_end<126.,"The same bank veils the coast")
   bank.y=base-5.
   f.update_air(center+bank)
   check(not f.cloud_sheet.visible and env.fog_density<.6 and env.fog_depth_end>390.,"Clear view below the bank")
  f.update_air(Vector3(9e5,9e5,9e5))
  check(not f.cloud_sheet.visible and f.air_contact==-1 and water.get_shader_parameter("lamp_count")==0 and is_zero_approx(water.get_shader_parameter("shower")),"Clear local water effects in orbit")
  check(habitat.ground.get_shader_parameter("weather_front")==Vector4.ZERO,"Reset shadows on departure")
 video.values=original;video.apply()
 h.queue_free()
 await process_frame;await process_frame
 print("WEATHER · 7 climates, 3 lighting levels, forest, orchard, canal and space")
 finish()
