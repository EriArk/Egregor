# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Check the installed cabin with the actual labels, seats, readers and deck
## retirement. A visibility flag alone does not catch a fascia across a label.
const Fleet = preload("res://scripts/fleet.gd")
const Trim = preload("res://scripts/hull_trim.gd")
const Counter = preload("res://scripts/galley_counter.gd")
var errors := PackedStringArray()
var ship
var parts:Array[MeshInstance3D] = []

func _initialize() -> void:
 run.call_deferred()

func check(ok:bool, message:String) -> void:
 if not ok:
  errors.append(message)
  push_error(message)

func assembly(parent:Node3D, title:String) -> MeshInstance3D:
 var body:MeshInstance3D = parent.get_node(title)
 check(body.visible and body.get_meta(Trim.VARIANT,&"")==Trim.SAUCER,title+" follows Wayfarer")
 check(body.get_surface_override_material(0) is ShaderMaterial,title+" uses the live cabin shader")
 for i in range(1,body.mesh.get_surface_count()):
  check(body.get_surface_override_material(i) is ShaderMaterial,title+" retains transparent panes")
 check(body.transform.is_equal_approx(Transform3D.IDENTITY),title+" uses the original interaction frame")
 parts.append(body)
 return body

# Ignore the transparent guards. The first surface holds all solid trim.
func clear(body:MeshInstance3D, eye:Vector3, target:Vector3) -> bool:
 var geometry := body.mesh.surface_get_arrays(0)
 var points:PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
 var faces:PackedInt32Array = geometry[Mesh.ARRAY_INDEX]
 for i in range(0,faces.size(),3):
  if Geometry3D.segment_intersects_triangle(eye,target,points[faces[i]],points[faces[i+1]],points[faces[i+2]])!=null:
   return false
 return true

func seating(deck) -> void:
 check(deck.seats.size()==8 and deck.occupied.size()==8,"Both banks keep four passenger places")
 deck.sync(8)
 for i in 2:
  var unit := assembly(deck.saloons[i],"StarboardSettee" if i==0 else "PortSettee")
  # Probe across each foot separately. A single bounding box misses a
  # suspended table if either of the bench plinths touches the deck.
  check(not clear(unit,Vector3(.21,.002,0),Vector3(.21,.002,.34)),"The pedestal reaches the deck")
  for side in [-1,1]:
   check(not clear(unit,Vector3(.31,.002,1.02*side),Vector3(.31,.002,.61*side)),"Bench plinth at "+str(side))
  for j in 4:
   var led:MeshInstance3D = deck.occupied[4*i+j]
   check(led.is_visible_in_tree(),"Occupied lamp stays live")
   check(clear(unit,Vector3(-2.4,1.22,0),unit.to_local(led.global_position)),"Headrest below seat lamp %d"%(4*i+j))
 deck.sync(0)
 for light in deck.occupied:check(not light.visible,"An empty seat is unlit")

func service(studio) -> void:
 var bench := assembly(studio.machines.workshop_back,"PortWorkshop")
 for x in [-1.26,-.62,.13,.63,1.34,1.86]:
  check(not clear(bench,Vector3(x,.002,-.39),Vector3(x,.002,.53)),"Port plinth at "+str(x))
 for label:Label3D in studio.machines.fabrication:
  var target := bench.to_local(label.global_position)
  var eye := Vector3(target.x,1.21,1.61)
  check(label.is_visible_in_tree() and clear(bench,eye,target),"Unobstructed work order "+label.text)
 for key in ["refinery","workbench"]:
  var reader:Node3D = studio.readers[key].slot
  var target := bench.to_local(reader.global_position)
  check(clear(bench,Vector3(target.x,.93,1.17),target),"Reach the "+key+" slot")
 check(studio.toolhead.has_node("ScanBeam"),"The scan probe remains on the original slide")
 var counter := assembly(ship.art.galley_room,"Galley")
 for x in [-.75,0.,.72]:
  var toe := bench.to_local(counter.to_global(Vector3(x,.002,.63)))
  var back := bench.to_local(counter.to_global(Vector3(x,.002,-.13)))
  check(not clear(bench,toe,back),"Shared plinth reaches galley at "+str(x))
 for target:Vector3 in [Counter.BOARD,Counter.RING,ship.passengers.cup.position,ship.passengers.pot.position]:
  check(clear(counter,target+Vector3.UP*.14,target+Vector3.UP*.002),"Clear work surface at "+str(target))
 check(ship.galley_knife.position.distance_to(Counter.BOARD)<.01,"The removable knife rests on the board")

func cabins(studio) -> void:
 var bed := assembly(studio.bed_niche,"SleepingBay")
 check(not clear(bed,Vector3(0,.002,.92),Vector3(0,.002,.38)),"Bed plinth reaches the deck")
 for key in [studio.SHELF_POS,ship.trophies.POS]:
  var p := bed.to_local(key)+Vector3.UP*.01
  check(clear(bed,p+Vector3(0,.14,1.43),p),"Keep the middle display ledge clear")
 var closet := assembly(studio.booth,"Wardrobe")
 check(clear(closet,Vector3(0,.09,0),Vector3(0,1.98,0)),"Free standing space for fitting")
 var reader := closet.to_local(studio.readers.wardrobe.slot.global_position)
 check(clear(closet,Vector3(.84,.77,1.17),reader),"Reach the wardrobe chip reader")
 for i in 6:
  var p:Vector3 = studio.dye_socket_position(i)
  check(clear(closet,Vector3(.12,1.13,1.71),p),"Open dye socket %d"%i)
 var tank := assembly(studio.aquarium,"AquariumCabinet")
 check(not clear(tank,Vector3(0,.002,.69),Vector3(0,.002,.21)),"Aquarium cabinet reaches the deck")
 check(studio.aquarium.get_node("WaterGarden").is_visible_in_tree(),"Original planted bed remains active")
 for panel:Node3D in studio.species_plates.values():
  check(clear(tank,panel.position+Vector3(0,.14,1.06),panel.position),"Species plaque clears the drawer")
 for i in range(4):
  var p:=Vector3(0,1.047+.135*i,.049)
  check(clear(tank,p+Vector3.LEFT*.86,p+Vector3.RIGHT*.86),"Clear lane "+str(i))

func partitions(solid:bool) -> void:
 # Sweep the actual pilot capsule from the aisle through the visible
 # wall, also from the fitting position and over the top of the pot.
 var walker=ship.walker
 for route in [
  [Vector3(3.09,.04,3.09),Vector3(3.57,.04,3.37),"Tank return"],
  [Vector3(2.45,.08,3.95),Vector3(3.14,.08,3.97),"Booth lining"],
  [Vector3(-3.15,.66,3.73),Vector3(-3.15,.66,5.01),"Above planter"],
 ]:
  var origin:=Transform3D(Basis.IDENTITY,route[0])
  var hit:=KinematicCollision3D.new()
  var contact:bool=walker.test_move(origin,route[1]-route[0],hit)
  check(walker.can_stand(route[0]),route[2]+" has a clear approach")
  check(contact==solid,route[2]+" stops the walker only on Wayfarer")
  if contact:check(hit.get_travel().length()>.12,route[2]+" leaves the aisle open")

func run() -> void:
 ship=load("res://main.tscn").instantiate()
 root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://wayfarer-living-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot")
 ship._pause(false)
 ship.show_hull(Fleet.HOME)
 var studio=ship.studio
 seating(studio.mission_deck)
 service(studio)
 cabins(studio)
 await physics_frame
 partitions(true)
 var lamp:Light3D=studio.booth.get_node("DressingLamp").get_child(0)
 for id in [Fleet.INDUSTRIAL,Fleet.HOME]:
  ship.show_hull(id)
  await physics_frame
  partitions(id==Fleet.HOME)
  for open in [false,true]:
   ship._salon_visible(open)
   var enabled:bool=open and id==Fleet.HOME
   check(lamp.is_visible_in_tree()==enabled,"Booth light follows hull and upper deck")
   for body in parts:
    check(body.is_visible_in_tree()==enabled,body.name+" follows hull and upper deck")
 # Rearrange the movable pot to expose the panel at foot height.
 var plant:int=ship.rows.find_custom(func(row):return row.item=="plant" and row.z>4.)
 check(plant>=0,"Planter is present")
 if plant>=0:
  ship.rows.remove_at(plant);ship._draw_furniture();await physics_frame
  check(ship.walker.can_stand(Vector3(-3.15,.04,4.35)),"Stand where the plant was")
  check(not ship.walker.can_stand(Vector3(-3.15,.04,4.96)),"Fixed wall remains after moving the planter")
 for id in ["tank","wardrobe","galley","trophies"]:
  check(ship.approach_station(id) and ship._station()==id,"Clear approach to "+id)
 if errors.is_empty():print("PASS: Wayfarer seats, clear apertures, readers, plate, dressing lamp and hull isolation.")
 quit(0 if errors.is_empty() else 1)
