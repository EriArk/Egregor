# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Integration checks for the visible model, live components and animation pivots.
const Fleet=preload("res://scripts/fleet.gd")
const Trim=preload("res://scripts/hull_trim.gd")
var failed:=PackedStringArray()
var ship

func check(ok:bool, message:String) -> void:
 if ok:return
 failed.append(message)
 push_error(message)

func _initialize() -> void:run.call_deferred()

func _bays(deck) -> void:
 var room:Node3D=deck.buggy_mount.get_parent()
 var count:=0
 for bay in room.get_children():
  if not bay.has_node("Sled"):continue
  count+=1
  var sled:Node3D=bay.get_node("Sled")
  var plate:MeshInstance3D=sled.get_node("TransferDeck")
  check(sled.transform.is_equal_approx(Transform3D.IDENTITY),"Parked lift at its actual zero")
  for mesh in sled.get_children():
   if not mesh is MeshInstance3D or mesh.get_meta(Trim.VARIANT,&"")!=Trim.SAUCER:continue
   var bounds:AABB=mesh.transform*mesh.get_aabb()
   check(bounds.position.x>=-1.34 and bounds.end.x<=1.34,"Sled stays inside side guides")
   check(bounds.position.z>=-1.51 and bounds.end.z<=1.48,"Sled clears both doors")
  var sill:MeshInstance3D=bay.get_node("Threshold")
  var position:Vector3=plate.global_position
  var fixed:Vector3=sill.global_position
  var delta:=Vector3.DOWN*.42
  sled.position+=delta
  check(plate.global_position.is_equal_approx(position+delta),"Plate follows lift carriage")
  check(sill.global_position.is_equal_approx(fixed),"Name strip and access slot are fixed")
  sled.position-=delta
 check(count==3,"One buggy, one jet and one spare carriage")
 var kite:MeshInstance3D=deck.parked_fighter.get_node("Kite")
 var envelope:=kite.get_aabb()
 check(envelope.position.x>=-1.34 and envelope.end.x<=1.34 and envelope.end.z<1.48,"Kite clears well")
 for mount in [deck.buggy_mount,deck.fighter_mount]:
  var vehicle:Node3D=deck.parked_buggy if mount==deck.buggy_mount else deck.parked_fighter
  var material:ShaderMaterial=mount.get_node("Sled/TransferDeck").get_surface_override_material(0)
  var visible:=vehicle.visible
  vehicle.hide()
  check(material.get_shader_parameter("cargo")==0,"No parked shadow after departure")
  vehicle.show()
  check(material.get_shader_parameter("cargo")== (1 if mount==deck.buggy_mount else 2),"Parked silhouette")
  vehicle.visible=visible

func _suspension(deck) -> void:
 var base:=Node3D.new()
 ship.add_child(base)
 var wheels:=[]
 deck.buggy(base,false,wheels)
 check(wheels.size()==4,"Four wheel pivots")
 for wheel:Node3D in wheels:
  var tire:MeshInstance3D=wheel.get_node("HubAndTire")
  var bounds:=tire.get_aabb()
  check(absf(bounds.size.y-.794)<.004 and absf(bounds.size.z-.794)<.004,"Wheel radius")
  var previous:=tire.global_basis
  wheel.rotate_x(.29)
  check(not tire.global_basis.is_equal_approx(previous),"Wheel tread follows axle")
 for s in [-1,1]:
  var hinge:Node3D=deck.side_rail(base,s,.67)
  var grip:MeshInstance3D=hinge.get_node("AccessBar")
  var before:=grip.global_basis
  hinge.rotate_x(.23)
  check(not grip.global_basis.is_equal_approx(before),"Hinged access bar")
 base.free()

func _lift(gate) -> void:
 var deck:MeshInstance3D=gate.plate.get_node("LiftTread")
 var drive:MeshInstance3D=gate.plate.get_node("LiftUnderside")
 var sill:MeshInstance3D=gate.head.get_node("LandingSill")
 var start:float=gate.platform.position.y
 var fixed:Vector3=sill.global_position
 var skin:AABB=deck.get_aabb()
 check(skin.end.y<=.014,"Passenger tread clears shoe height")
 for vertex:Vector3 in deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  if Vector2(vertex.x,vertex.z).length()>.836:
   check(false,"Passenger trolley clears shaft")
   break
 for vertex:Vector3 in sill.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  if Vector2(vertex.x,vertex.z).length()<.84:
   check(false,"Sill leaves an open bore")
   break
 ship._salon_visible(false)
 check(drive.is_visible_in_tree(),"Hoist below a sealed salon remains visible")
 gate.platform.position.y=gate.lower
 gate.update(0.)
 check(deck.is_visible_in_tree() and is_equal_approx(deck.global_position.y,gate.lower),"Moving tread reaches service deck")
 check(sill.global_position.is_equal_approx(fixed),"Sealing ring mounted to upper deck")
 gate.platform.position.y=start
 gate.update(0.)
 ship._salon_visible(true)
 check(sill.is_visible_in_tree(),"Sealing ring returns with the salon")

func _deployed() -> void:
 # Launchable vehicles are also built lazily on a Bison. The hull switch
 # must update both cockpits, the chassis and all of its live hinges.
 ship.show_hull(Fleet.INDUSTRIAL)
 var parts:Array[MeshInstance3D]=[]
 for craft in [ship.fighter,ship.crew.wing]:
  if not craft.camera:craft.build()
  parts.append(craft.find_child("Kite",true,false))
 var rover=ship.rover
 if not rover.payload:rover.build()
 parts.append(rover.find_child("RoverBody",true,false))
 for rail in rover.rails.values():parts.append(rail.get_node("AccessBar"))
 for wheel in rover.wheels:parts.append(wheel.get_node("HubAndTire"))
 check(parts.size()==9,"Both jets and a complete rover")
 for part in parts:check(not part.visible,"Bison keeps the original vehicle on launch")
 ship.show_hull(Fleet.HOME)
 for part in parts:check(part.visible,"Wayfarer restores the field model")

func _plant(machines) -> void:
 for id in ["shield-core","shift-core"]:
  var panel:Node3D=machines.panels[id]
  var ring:MeshInstance3D=panel.get_node("LiveCoil")
  check(ring.get_surface_override_material(0)==machines.circuits[id],"The real circuit drives "+id)
  check(machines.coils[id].has_node("Brushes"),"Rotating pickup follows "+id)
 for id in ["port-drive","starboard-drive"]:
  var led:MeshInstance3D=machines.panels[id].get_node("DriveRing")
  check(led.get_surface_override_material(0)==machines.drive_lamp,"Drive lamp follows bus")
 for rotor in machines.rotors:check(rotor.has_node("BladeEdges"),"Vane strips rotate with rotor")
 check(machines.chamber.tray.has_node("Drawer"),"Sample tray cannot leave its handle behind")
 var dials=machines.panels.switchboard.get_node("PanelMeters")
 check(dials.arms.size()==9,"Live meters at the board, core collars and tanks")
 var feed:MeshInstance3D=machines.feeds[3]
 var old_scale:=feed.scale
 var old_visible:=feed.visible
 feed.show();feed.scale.x=.25;dials._refresh(.1)
 check(is_equal_approx(dials.arms[0].rotation.z,.555),"Quarter-scale power")
 feed.hide();dials._refresh(.1)
 check(is_equal_approx(dials.arms[0].rotation.z,1.11),"Open circuit")
 feed.scale=old_scale;feed.visible=old_visible

func _hold(service) -> void:
 service.pack([{"units":1}],false,true)
 for i in service.bins.size():
  var box:MeshInstance3D=service.bins[i].get_node("Trunk")
  check(box.is_visible_in_tree()==(i==0),"Only the occupied cargo stack appears")
 service.pack([],false,false)
 for box in service.bins:check(not box.get_node("Trunk").is_visible_in_tree(),"Hold offline")
 service.sync(["scanner"],false)
 for item in service.payloads:
  var mesh:MeshInstance3D=service.payloads[item].get_node("ModuleCase")
  check(mesh.is_visible_in_tree()==(item=="scanner"),"Match the installed kit")
 check(not service.fields.get_node("Containment").is_visible_in_tree(),"Containment off with reader")
 service.sync([],true)

func run() -> void:
 ship=load("res://main.tscn").instantiate()
 root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://wayfarer-engine-"+str(Time.get_ticks_usec())
 ship._load_profile("captain")
 ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 ship._service_visible(true)
 ship.show_hull(Fleet.HOME)
 var studio=ship.studio
 var deck=studio.mission_deck
 _bays(deck)
 _suspension(deck)
 _deployed()
 _plant(studio.machines)
 _hold(studio.service)
 var plate:MeshInstance3D=deck.buggy_mount.get_node("Sled/TransferDeck")
 var cover:MeshInstance3D=deck.buggy_mount.get_parent().get_node("LiftDiffuser")
 var bounds:AABB=cover.global_transform*cover.get_aabb()
 var clearance:=Vector2(bounds.position.x-ship.Art.LIFT.x,bounds.position.z-ship.Art.LIFT.y).length()
 check(clearance>1.0,"Forward lamp clears the shaft rim")
 check(cover.get_surface_override_material(0)==ship.art.diffusers[1],"Lift light retains its source")
 _lift(studio.deck_gate)
 var handrail:MeshInstance3D=studio.dock_gate.plate.get_node("PassengerGrips")
 for id in [Fleet.INDUSTRIAL,Fleet.HOME]:
  ship.show_hull(id)
  var wayfarer:bool=id==Fleet.HOME
  check(plate.visible==wayfarer,"Bay surface follows model")
  check(studio.deck_gate.plate.get_node("LiftTread").visible==wayfarer,"Passenger floor follows model")
  check(handrail.visible==wayfarer,"Exterior grab bars follow model")
  check(ship.service_meshes.get_node("BusFittings").visible!=wayfarer,"One set of bus leads")
  check(ship.art.service_finish.shader==(Trim.WORK_DECK if wayfarer else Trim.ORIGINAL),"Correct floor shader")
  check(deck.parked_fighter.get_node("Kite").visible==wayfarer,"Hangar jet follows model")
 check(ship.art.service_finish.get_shader_parameter("radiance")!=null,"Retain the room reflection on return")
 check(ship.art.service_finish.get_shader_parameter("footings")!=null,"Retain floor contact shadows")
 ship._service_visible(false)
 check(not plate.visible,"Closed deck culls its geometry")
 ship._service_visible(true)
 check(plate.visible,"Open deck restores its geometry")
 if failed.is_empty():print("PASS: Wayfarer carriages, instruments, module and cargo visibility, Bison isolation.")
 quit(0 if failed.is_empty() else 1)
