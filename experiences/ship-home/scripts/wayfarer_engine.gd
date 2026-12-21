# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The engineering deck shares MissionDeck's pivots and Machinery's live
## instruments. Only the fixed housings and surface finishes are replaced.
const Trim = preload("res://scripts/hull_trim.gd")
const Kit = preload("res://scripts/wayfarer_engine_kit.gd")
const SLED = preload("res://assets/wayfarer_engine/_sled.res")
const SADDLE = preload("res://assets/wayfarer_engine/_saddle.res")
const GUIDES = preload("res://assets/wayfarer_engine/_guides.res")
const DOOR = preload("res://assets/wayfarer_engine/_door.res")
const REEL = preload("res://assets/wayfarer_engine/_reel.res")
const PLATE = preload("res://assets/wayfarer_engine/_plate.res")
const SOCKET = preload("res://assets/wayfarer_engine/_socket.res")
const BOLLARD = preload("res://assets/wayfarer_engine/_bollard.res")
const LIFT_SKIN = preload("res://assets/wayfarer_engine/_upper_tread.res")
const SILL = preload("res://assets/wayfarer_engine/_upper_sill.res")
const HOIST = preload("res://assets/wayfarer_engine/_hoist.res")
const TREAD = preload("res://assets/wayfarer_engine/_tread.res")
const COLLARS = preload("res://assets/wayfarer_engine/_collars.res")
const HANDRAILS = preload("res://assets/wayfarer_engine/_handrails.res")
const PANELS = preload("res://assets/wayfarer_engine/panels.res")
const CEILING = preload("res://assets/wayfarer_engine/ceiling.res")
const MAINS = preload("res://assets/wayfarer_engine/mains.res")
const PORT = preload("res://assets/wayfarer_engine/_port.res")
const DRIVE = preload("res://assets/wayfarer_engine/_drive.res")
const ARC = preload("res://assets/wayfarer_engine/_drive_lamp.res")
const VANES = preload("res://assets/wayfarer_engine/_blade_rims.res")
const BUS = preload("res://assets/wayfarer_engine/_bus.res")
const CORE = preload("res://assets/wayfarer_engine/_core.res")
const COLLECTOR = preload("res://assets/wayfarer_engine/_collector.res")
const SHIFT = preload("res://assets/wayfarer_engine/_shift.res")
const SHIELD = preload("res://assets/wayfarer_engine/_shield.res")
const HELIX = preload("res://assets/wayfarer_engine/_shift_lamp.res")
const FIELD = preload("res://assets/wayfarer_engine/_shield_lamp.res")
const MANIFOLD = preload("res://assets/wayfarer_engine/_manifold.res")
const TRAY = preload("res://assets/wayfarer_engine/_tray.res")
const Meters = preload("res://scripts/wayfarer_engine_meters.gd")
const HOLD = preload("res://assets/wayfarer_engine/_hold.res")
const WORKSHOP = preload("res://assets/wayfarer_engine/workshop.res")
const FIELDS = preload("res://assets/wayfarer_engine/_fields.res")
const SOCKETS = preload("res://assets/wayfarer_engine/_sockets.res")
const CASES = [
 preload("res://assets/wayfarer_engine/_case00.res"),
 preload("res://assets/wayfarer_engine/_case01.res"),
 preload("res://assets/wayfarer_engine/_case02.res"),
 preload("res://assets/wayfarer_engine/_case03.res"),
 preload("res://assets/wayfarer_engine/_case04.res"),
 preload("res://assets/wayfarer_engine/_case05.res"),
 preload("res://assets/wayfarer_engine/_case06.res"),
 preload("res://assets/wayfarer_engine/_case07.res"),
 preload("res://assets/wayfarer_engine/_case08.res"),
 preload("res://assets/wayfarer_engine/_case09.res"),
 preload("res://assets/wayfarer_engine/_case10.res"),
 preload("res://assets/wayfarer_engine/_case11.res"),
]
const MODULES = {
 "economiser":preload("res://assets/wayfarer_engine/_economiser.res"),
 "capacitor":preload("res://assets/wayfarer_engine/_capacitor.res"),
 "scanner":preload("res://assets/wayfarer_engine/_scanner.res"),
 "radiator":preload("res://assets/wayfarer_engine/_radiator.res"),
 "inductor":preload("res://assets/wayfarer_engine/_inductor.res"),
 "regulator":preload("res://assets/wayfarer_engine/_regulator.res"),
}
var kit := Kit.new()

func _engrave(label:Label3D, at:Vector3, scale:float, tilt:=0.) -> void:
 var copy:=label.duplicate(0) as Label3D
 Trim.mark(label,Trim.HAULER)
 Trim.mark(copy,Trim.SAUCER)
 copy.position=at
 copy.rotation.x=tilt
 copy.font_size=32
 copy.pixel_size=scale/32.
 label.get_parent().add_child(copy)

func _bay(base:Node3D, mission) -> void:
 var sled:Node3D=base.get_node("Sled")
 kit.replace(base)
 for item in base.get_children():
  if item is Label3D:_engrave(item,Vector3(-.082,.083,1.688),.070)
 var shutter:=kit.fit(base,"Shutter",DOOR)
 var lacquer:=kit.coat.duplicate() as ShaderMaterial
 lacquer.set_shader_parameter("shutter",true)
 shutter.set_surface_override_material(0,lacquer)
 kit.fit(base,"Threshold",PLATE)
 kit.fit(sled,"TransferDeck",SLED)
 if base==mission.buggy_mount:
  kit.fit(sled,"WheelGuides",GUIDES)
 else:
  kit.fit(sled,"LandingSaddle",SADDLE)
 if base==mission.buggy_mount or base==mission.fighter_mount:
  kit.fit(base,"ReaderHousing",SOCKET)
  kit.fit(base,"HoseDrum",REEL,Vector3(1.525,0,0))

static func _shadow(loadout:Node3D, finish:ShaderMaterial, type:int) -> void:
 finish.set_shader_parameter("cargo",type if loadout.visible else 0)

func _contact(base:Node3D, loadout:Node3D, type:int) -> void:
 var sled:MeshInstance3D=base.get_node("Sled/TransferDeck")
 var lacquer:=kit.coat.duplicate() as ShaderMaterial
 sled.set_surface_override_material(0,lacquer)
 loadout.visibility_changed.connect(_shadow.bind(loadout,lacquer,type))
 _shadow(loadout,lacquer,type)

func _liner(art:ShipInterior, room:Node3D, machines) -> void:
 # The room holds the original pressure hull, floor, overhead cable runs
 # and ribs. Device housings are separate local assemblies. Keep the floor
 # and the live diffusers with their original power controls.
 for piece in room.get_children():
  if piece.has_meta(Trim.VARIANT):continue
  if piece is MeshInstance3D:
   if piece.name=="ServiceFloor":continue
   if art.diffusers.has(piece.material_override):
    if piece.position.z<0.:continue
    # Shorten the warm light at the lift shaft without detaching its
    # electrical feed. The wider Bison bar retains its original dimensions.
    var cover:=MeshInstance3D.new()
    cover.name="LiftDiffuser"
    cover.transform=piece.transform
    cover.scale.x=1.04/1.61
    cover.mesh=piece.mesh
    cover.set_surface_override_material(0,piece.material_override)
    Trim.mark(cover,Trim.SAUCER)
    room.add_child(cover)
   Trim.mark(piece,Trim.HAULER)
  elif piece.get_class()=="Node3D":
   if piece.position.y>2.08 or piece.position.length()>6.32:
    kit.replace(piece)
 for emitter:Node3D in machines.emitter_hubs:
  var frame:Node3D=emitter.get_parent()
  kit.replace(frame)
  kit.fit(frame,"GravityHousing",PORT)
 kit.fit(room,"PressureLiner",PANELS)
 kit.fit(room,"Overhead",CEILING)
 kit.fit(room,"FeedAndReturn",MAINS)
 kit.fit(room,"ToolLockers",WORKSHOP)

func _plant(machines) -> void:
 for key in machines.panels:
  var socket:Node3D=machines.panels[key]
  kit.replace(socket)
  if key.ends_with("-drive"):
   kit.fit(socket,"Intake",DRIVE)
   var ring:=kit.fit(socket,"DriveRing",ARC)
   ring.set_surface_override_material(0,machines.drive_lamp)
  elif key=="switchboard":
   kit.fit(socket,"Bus",BUS)
   for part in socket.get_children():
    if part is Label3D and part.text=="MAIN BUS":
     _engrave(part,Vector3(0,1.783,.322),.061)
  elif key=="fuel-loop":
   kit.fit(socket,"FuelAndSplitter",MANIFOLD)
  elif key.ends_with("-core"):
   var shield:bool=key=="shield-core"
   kit.fit(socket,"CoreShell",CORE)
   kit.fit(socket,"Windings",SHIELD if shield else SHIFT)
   var winding:=kit.fit(socket,"LiveCoil",FIELD if shield else HELIX)
   winding.set_surface_override_material(0,machines.circuits[key])

func build(art:ShipInterior, studio, room:Node3D) -> void:
 kit.floor_finish(art.service_finish)
 _liner(art,room,studio.machines)
 _plant(studio.machines)
 var service=studio.service
 kit.replace(service.cargo)
 kit.replace(service.sockets)
 kit.fit(service.cargo,"CargoCase",HOLD)
 kit.fit(service.sockets,"Rack",SOCKETS)
 for base in room.get_children():
  if base is Node3D and base.has_node("Sled"):_bay(base,studio.mission_deck)
 for label:Label3D in studio.find_children("*","Label3D",true,false):
  if label.text=="DOCK LIFT":
   kit.replace(label.get_parent())
   _engrave(label,Vector3(0,.310,.097),.049,-.27)
   kit.fit(label.get_parent(),"LiftCall",BOLLARD)
 kit.fit(room,"LiftThresholds",COLLARS)

func _inventory(service) -> void:
 # Keep visibility on the original owner so stock transfers, cartridge
 # insertion and workshop changes show exactly their actual contents.
 kit.replace(service.fields)
 kit.fit(service.fields,"Containment",FIELDS)
 for i in mini(CASES.size(),service.bins.size()):
  var bin:Node3D=service.bins[i]
  kit.replace(bin)
  kit.fit(bin,"Trunk",CASES[i])
 for key in MODULES:
  if not service.payloads.has(key):continue
  var module:Node3D=service.payloads[key]
  kit.replace(module)
  kit.fit(module,"ModuleCase",MODULES[key])

func _cabin_lift(gate) -> void:
 var plate:Node3D=gate.plate
 # Keep the pressure disk, the folding guard and the two shutters intact.
 for part in plate.get_children():
  if part is MeshInstance3D and part.position.y>=0.:Trim.mark(part,Trim.HAULER)
 kit.fit(gate.head,"LandingSill",SILL)
 # The car crosses both rooms and can be seen from underneath a sealed
 # ceiling. Cull the stationary sill with the salon, never the moving car.
 kit.fit(plate,"LiftTread",LIFT_SKIN).set_meta(&"wayfarer_lift",true)
 kit.fit(plate,"LiftUnderside",HOIST).set_meta(&"wayfarer_lift",true)

func moving(studio) -> void:
 _inventory(studio.service)
 var mission=studio.mission_deck
 _contact(mission.buggy_mount,mission.parked_buggy,1)
 _contact(mission.fighter_mount,mission.parked_fighter,2)
 var machines=studio.machines
 for rotor in machines.rotors:kit.fit(rotor,"BladeEdges",VANES)
 for pickup in machines.coils.values():kit.fit(pickup,"Brushes",COLLECTOR)
 kit.fit(machines.chamber.tray,"Drawer",TRAY)
 Meters.new().install(kit,machines)
 # The lift's plate, unlike its collapsible safety guard, carries the
 # permanent grab bars. Respect the interior and exterior viewing layers.
 _cabin_lift(studio.deck_gate)
 var plate:Node3D=studio.dock_gate.plate
 for part in plate.get_children():
  if part is MeshInstance3D and part.position.y>.2:
   Trim.mark(part,Trim.HAULER)
 var handles:=kit.fit(plate,"PassengerGrips",HANDRAILS)
 var hull=preload("res://scripts/ship_exterior.gd")
 handles.layers=hull.CABIN_LAYER|hull.OWNER_HULL_LAYER
 kit.fit(plate,"PassengerTread",TREAD).layers=handles.layers
