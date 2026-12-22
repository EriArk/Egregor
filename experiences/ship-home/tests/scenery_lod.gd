# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Exercise both the prebuilt coasts and Ship Home's runtime generator with
## real staged berths. A display change must never remove the walkable ground.
func run() -> void:
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var video=root.get_node("GameDisplay")
 f.reset(15)
 await process_frame
 await process_frame
 var atlas:Dictionary={}
 for land:MeshInstance3D in f.find_children("Terrain","MeshInstance3D",true,false):
  if land.mesh.has_meta(&"relief_levels"):atlas[land.mesh]=land
 check(atlas.size()==f.Regions.ISLANDS.size(),"Every island has three levels")
 var start:Dictionary=video.values.duplicate()
 var previous:=0.
 var world:=hash(f.obstacles_by_berth)
 for preset:String in ["Near","Normal","Far"]:
  video.values["Scenery distance"]=preset
  video.apply()
  var sum:=0.
  for contact:int in f.Regions.ISLANDS:
   var real:Mesh=f.chart_islands[contact][0]
   if not atlas.has(real):
    check(false,"Lost chart mesh "+str(contact));continue
   var near:MeshInstance3D=atlas[real]
   var shelf:=near.get_node("../Shelf") as MeshInstance3D
   var horizon:=near.get_node("../Horizon") as MeshInstance3D
   check(near.custom_aabb==shelf.custom_aabb and near.custom_aabb==horizon.custom_aabb,"Common bounds")
   check(near.visibility_range_end==shelf.visibility_range_begin and shelf.visibility_range_end==horizon.visibility_range_begin,"Continuous "+preset)
   check(near.visibility_range_begin==0. and horizon.visibility_range_end==0. and near.visibility_range_end>2.*f.Regions.ISLANDS[contact][0],"Full coast on final approach")
   var paint=f.climates[contact].ground
   check(real.surface_get_material(0)==paint and shelf.material_override==paint and horizon.material_override==paint,"One clock after canopy bake")
   check(real.get_faces().size()>shelf.mesh.get_faces().size() and shelf.mesh.get_faces().size()>horizon.mesh.get_faces().size(),"Decreasing terrain cost")
   sum+=near.visibility_range_end
  check(sum>previous,"Display applies "+preset)
  previous=sum
 check(hash(f.obstacles_by_berth)==world,"Pilot and landing obstacles unchanged")
 courier_trip(h,video)
 video.values=start;video.apply()
 for site in [15,14,12,1,13]:
  f.reset(site)
  var id:int=f.Regions.BERTH_CONTACT[site]
  var sky=f.climates[id]
  var center:Vector3=f.BERTHS[site]+f.ISLAND_CENTER
  check(not sky.porches.is_empty(),"Lamps for "+sky.key)
  var day:=0.
  for hour in [12.,22.,12.]:
   f.avionics.orbit_time=fposmod(hour-sky.phase,24.)*sky.period/24.
   f.update_air(center+Vector3.UP*3.)
   var night:bool=hour==22.
   var local=sky.lighting(f.avionics.orbit_time)
   check(f.air_contact==id and f.local_air>.99,"Under local sky")
   check(sky.ground.get_shader_parameter("light_filter").is_equal_approx(local.light),"Turf follows local sky")
   if night:check(day>f.art.sky_environment.ambient_light_energy,"Night fill drops")
   else:day=f.art.sky_environment.ambient_light_energy
   for lamp in sky.porches:
    check(lamp.visible==night and (lamp.light_energy>0.)==night and not lamp.shadow_enabled,"Porch lights at dusk")
   for pane in sky.windows:check((pane.emission_energy_multiplier>.5)==night,"Warm windows")
   for tree in sky.canopies:check(tree.get_shader_parameter("light_filter").is_equal_approx(local.light),"Market leaves follow local sky")
  if site==13 and f.market:check(not sky.canopies.is_empty(),"Boardwalk trees")
 print("LOD · ",atlas.size()," islands · 3 ranges · 5 local clocks")
 h.queue_free()
 await process_frame;await process_frame
 finish()

func courier_trip(h,video) -> void:
 var town=h.flight.atoll
 var sky=h.flight.climates[h.flight.Regions.BERTH_CONTACT[15]]
 var courier=town.neighbours[0]
 var start:float=fposmod(9.-sky.phase,24.)*sky.period/24.
 start+=courier.period-fposmod(start+courier.offset,courier.period)
 var camera:=Camera3D.new()
 h.add_child(camera);camera.make_current()
 camera.global_position=town.parent.global_position+Vector3.UP*250.
 courier.step(start+courier.phases[2]+.1,sky,town.illustrator)
 var initial:Vector3=courier.position
 check(courier.visible and courier.carrying and not courier.animator.active and not courier.display.visible,"Distant delivery without rig")
 var middle:float=start+(courier.phases[2]+courier.phases[3])*.5
 courier.step(middle,sky,town.illustrator)
 check(initial.distance_to(courier.position)>2. and courier.carrying,"Clock advances while culled")
 camera.global_position=courier.global_position+Vector3.UP*(110.*video.scenery_scale())
 courier.step(middle,sky,town.illustrator)
 check(courier.animator.active and courier.display.visible and courier.basket.visible,"Resume on the bridge")
 camera.global_position+=Vector3.UP*4.
 courier.step(middle,sky,town.illustrator)
 check(courier.animator.active,"Distance hysteresis")
 camera.queue_free()
