# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Habitat=preload("res://scripts/island_biome.gd")
const Fen=preload("res://scripts/fen_layout.gd")
const R=preload("res://scripts/egregore_regions.gd")
var lens:Camera3D

func observe(contact:int,eye:Vector3,aim:Vector3,hour:float,label:String) -> void:
 var f=h.flight
 f.reset(R.CONTACTS[contact].site)
 check(f.sector_nodes[R.CONTACTS[contact].sector].visible,"Loaded sector "+label)
 var climate:Habitat=f.climates[contact]
 var zone:Vector4=f.air_zones[f.island_ids.find(contact)]
 var center:=Vector3(zone.x,zone.y,zone.z)
 f.avionics.orbit_time=fposmod(hour-climate.phase,24.)*climate.period/24.
 f.update_air(center+eye)
 check(f.air_contact==contact and f.local_air>.99,"Local envelope "+label)
 var ray:Vector3=climate.lighting(f.avionics.orbit_time).ray
 var sea:ShaderMaterial=f.coast.water
 check(is_equal_approx(sea.get_shader_parameter("local_air"),1.),"Water beneath local sky "+label)
 check(ray.is_equal_approx(sea.get_shader_parameter("vault_light")),"Sun on water "+label)
 check(ray.is_equal_approx(f.attitude*f.art.sun.basis.z),"Sun on ship and props "+label)
 check(sea.get_shader_parameter("hollow")== (climate.id=="fen"),"Correct canopy "+label)
 if out=="" or DisplayServer.get_name()=="headless":return
 lens.global_position=f.to_global(center+eye)
 lens.look_at(f.to_global(center+aim));lens.make_current()
 await frames(3)
 await shot("crown-"+label)

func run() -> void:
 await process_frame
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-biomes-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 await frames(6)
 var f=h.flight
 h.set_physics_process(false)
 h._set_ship_view(true)
 for layer in h.find_children("*","CanvasLayer",true,false):layer.hide()
 lens=Camera3D.new();h.add_child(lens)
 lens.far=3000
 var found:={}
 var mats:={}
 check(f.climates.size()==R.ISLANDS.size(),"Every island has a habitat")
 for contact:int in f.climates:
  var b:Habitat=f.climates[contact]
  var landform:String=R.ISLANDS[contact][2]
  var repeat:=Habitat.new(b.key,landform)
  check(b.id==repeat.id and b.tile_seed==repeat.tile_seed and repeat.phase==b.phase and repeat.period==b.period,"Stable habitat "+b.key)
  check(not mats.has(b.ground) and b.foliage!=null,"Distinct ground and active grove "+b.key)
  mats[b.ground]=true
  check(b.title(42.)==b.title(42.+b.period),"Local cycle "+b.key)
  if not found.has(b.id):found[b.id]=contact
  print(b.key," ",b.title(0.))
 check(found.size()==Habitat.PALETTES.size(),"All biomes in the live atlas")
 check(Habitat.describe("future","rift").biome=="prism","Generated frontier sites")
 check(Fen.cells.size()>1200,"Dense forest")
 for frame in Fen.cells.values():
  check(not Fen.lane(Vector2(frame.origin.x,frame.origin.z)),"Clear route")
 print("FEN trees ",Fen.cells.size())
 if not errors.is_empty():quit(1);return
 var fen:int=found.fen
 var air=f.art.sky_environment
 var eye:=Vector3(-30,2.5,6);var aim:=Vector3(-33,3.6,-23)
 await observe(fen,eye,aim,12.,"day")
 check(f.climates[fen].vapour.get_shader_parameter("presence")>.99,"Marsh illuminated")
 var noon:float=air.ambient_light_energy
 await observe(fen,eye,aim,1.,"night")
 check(air.fog_enabled and air.ambient_light_energy<noon,"Cycle while stationary")
 await observe(fen,Vector3(-24,2.,-3),Vector3(-49,4.,-13),18.2,"dusk")
 await observe(fen,Vector3(98,119,154),Vector3(8,12,-65),14.,"terraces")
 check(air.fog_depth_end>390.,"View across the island from flight")
 for kind:String in found:
  if kind=="fen":continue
  var contact:int=found[kind]
  var size_m:float=R.ISLANDS[contact][0]
  await observe(contact,Vector3(-.44,.32,.68)*size_m,Vector3(.14,.08,-.14)*size_m,12.,kind)
  if kind=="prism":
   await observe(contact,Vector3(-.44,.32,.68)*size_m,Vector3(.14,.08,-.14)*size_m,18.3,"sunset")
 if out!="":
  for hour in [6.,12.,18.,23.]:
   var side:=1. if hour>12. else -1.
   await observe(1,Vector3(side*85.,5.,-21.),Vector3(side*138.,1.,-64.),hour,"sea-%02d"%int(hour))
 f.update_air(Vector3(9e5,9e5,9e5))
 check(is_zero_approx(f.climates[fen].vapour.get_shader_parameter("presence")),"No abandoned marsh haze")
 check(is_zero_approx(f.coast.water.get_shader_parameter("local_air")),"No terrestrial sky reflection in space")
 check(f.air_contact==-1 and is_zero_approx(f.local_air) and not air.fog_enabled and f.art.field_layers.visible,"Space restored after traversal")
 print("BIOMES ", "PASS" if errors.is_empty() else str(errors))
 var closing=preload("res://scripts/ship_shutdown.gd").new()
 root.add_child(closing);closing.begin(h,int(not errors.is_empty()))
