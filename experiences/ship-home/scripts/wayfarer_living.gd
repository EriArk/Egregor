# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each assembly is a single static, light-baked mesh in its existing
## interaction frame. The collision, seating and live instruments stay put.
const Trim = preload("res://scripts/hull_trim.gd")
const FINISH = preload("res://shaders/wayfarer_living.gdshader")
const STARBOARD = preload("res://assets/wayfarer_living/_starboard.res")
const PORT = preload("res://assets/wayfarer_living/_port.res")
const BERTH = preload("res://assets/wayfarer_living/_berth.res")
const WARDROBE = preload("res://assets/wayfarer_living/_wardrobe.res")
const TANK = preload("res://assets/wayfarer_living/_aquarium.res")
const GALLEY = preload("res://assets/wayfarer_living/_galley.res")
const WORKSHOP = preload("res://assets/wayfarer_living/_workshop.res")
const WATER = preload("res://shaders/wayfarer_living_water.gdshader")
const GLASS = preload("res://shaders/wayfarer_living_glass.gdshader")

var varnish := ShaderMaterial.new()

func build(art:ShipInterior, studio:Node3D) -> void:
 varnish.shader = FINISH
 varnish.set_shader_parameter("grain", art.Finish.MASKS)
 varnish.set_shader_parameter("veneer", art.Finish.VENEER)
 var saloons:Array[Node3D] = studio.mission_deck.saloons
 for i in saloons.size():
  Trim.original_visuals(saloons[i])
  _install(saloons[i], "PortSettee" if i else "StarboardSettee", PORT if i else STARBOARD)
 Trim.original_visuals(studio.bed_niche)
 _install(studio.bed_niche, "SleepingBay", BERTH)
 Trim.original_visuals(art.galley_room)
 _install(art.galley_room, "Galley", GALLEY)
 _workshop(studio)
 _wardrobe(art,studio)
 _aquarium(art,studio)

func _workshop(studio:Node3D) -> void:
 var machines = studio.machines
 # Job labels and their pressure plates stay with the original machines.
 # The head, scan beam and chip readers are added later in build_moving.
 for machine:Node3D in [studio.printer,studio.refinery]:
  var display:Node3D = machines.printer_display if machine==studio.printer else machines.refinery_display
  for part:MeshInstance3D in machine.find_children("*","MeshInstance3D",true,false):
   if not display.is_ancestor_of(part):Trim.mark(part,Trim.HAULER)
 Trim.original_visuals(machines.workshop_back)
 var bench := _install(machines.workshop_back, "PortWorkshop", WORKSHOP)
 var glass := ShaderMaterial.new()
 glass.shader = GLASS
 bench.set_surface_override_material(1,glass)

func _wardrobe(art:ShipInterior, studio:Node3D) -> void:
 _install(studio.booth, "Wardrobe", WARDROBE)
 # Keep the key above the model inside a hull-specific holder. Main deck
 # visibility operates directly on the child lights, including this one.
 var holder := Node3D.new()
 holder.name = "DressingLamp"
 Trim.mark(holder, Trim.SAUCER)
 studio.booth.add_child(holder)
 var key := art.fixture_light(holder,Vector3(.066,1.981,.427),Vector3(0,.981,-.055),
  Color("ffe1b7"),.59,1.96,58.)
 key.light_specular = .32

func _aquarium(art:ShipInterior, studio:Node3D) -> void:
 # Retain the moving garden, original glass, water and the equipment above
 # the lid. The fish and species plates are mounted after the static batch.
 var tank:Node3D = studio.aquarium
 for part:MeshInstance3D in tank.find_children("*","MeshInstance3D",true,false):
  if not part.material_override is StandardMaterial3D and not art.finishes.owns(part.material_override):
   continue
  if tank.to_local(part.to_global(part.get_aabb().get_center())).y < 1.84:
   Trim.mark(part,Trim.HAULER)
 var cabinet := _install(tank, "AquariumCabinet", TANK)
 var aquatic := varnish.duplicate() as ShaderMaterial
 aquatic.set_shader_parameter("aquarium",true)
 cabinet.set_surface_override_material(0,aquatic)
 var water := ShaderMaterial.new()
 water.shader = WATER
 water.set_shader_parameter("grain",art.Finish.MASKS)
 cabinet.set_surface_override_material(1,water)

func _install(anchor:Node3D, title:String, mesh:ArrayMesh) -> MeshInstance3D:
 var body := MeshInstance3D.new()
 body.name = title
 body.mesh = mesh
 # Keep the small buttons and variable light across the padded channels.
 body.lod_bias = 1.04 if mesh==BERTH or mesh==WARDROBE else .45
 body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 body.set_surface_override_material(0,varnish)
 Trim.mark(body,Trim.SAUCER)
 anchor.add_child(body)
 return body
