# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An invited settler has a temporary work seat, outside the paying and
## rescue manifests. The stored journey is the only authority for it.
const Seat:=preload("../boarder/cabin.gd")
const Ledger:=preload("manifest.gd")
const Aboard:=preload("../conversations/aboard.gd")
const KEY:="specialist"
var actor:Seat
var target:=-1
var camera:Camera3D
var portrait_time:=0.
var start:Vector3

# Only this seat moves its portrait. Speech owns the modal input and
# calls back on both Done and interruption, including a change of pilot.
func _release(_answer:String,ship)->void:
 if not is_instance_valid(camera):return
 var w=ship.walker
 if is_instance_valid(w):
  if w.counter_camera==camera:w.counter_camera=null
  if camera.current and is_instance_valid(w.camera) and w.camera.is_inside_tree():w.camera.make_current()
 camera.queue_free();camera=null;portrait_time=0.

func end(ship)->void:
 if camera:ship.speech.interrupt()

func clear(ship)->void:
 end(ship)
 if actor:actor.hide();actor.queue_free()
 actor=null;target=-1

func refit(ship)->void:
 if not actor:return
 end(ship)
 if not actor.refit(ship):clear(ship)

func eligible(ship)->bool:
 return not ship.profile.is_empty() and ship.profile==ship.store.owner and ship.store.frontier.available(ship) and ship.store.frontier.passengers.aboard()

func nearby(ship)->bool:
 return actor!=null and not ship.frontier.active and not ship.harbour.active and not ship.outside and eligible(ship) and actor.nearby(ship.walker.global_position)

func _alive(ship)->bool:
 var w=ship.walker
 return is_instance_valid(camera) and camera.current and w.counter_camera==camera and not w.seated \
  and not ship.paused and not ship.editing and not ship.riding and not ship.fitting.active and not ship.viewing_exterior \
  and w.global_position.distance_squared_to(start)<=.0324 and target==ship.store.frontier.passengers.target and nearby(ship)

func step(ship,dt:float)->void:
 if not actor and not ship.store.frontier.passengers.arrived:return
 if not eligible(ship):
  if actor:clear(ship)
  return
 var book=ship.store.frontier
 var id:int=book.passengers.target
 if target!=id and actor:clear(ship)
 if ship.frontier.active or ship.harbour.active or ship.outside:
  if actor:actor.hide();end(ship)
  return
 if not actor:
  if ship.paused or not ship.cabin_ready:return
  target=id
  actor=Seat.new()
  actor.name="TravellingSpecialist"
  ship.salon_meshes.add_child(actor)
  actor.build(ship,Ledger.identity(target),Ledger.role(book,target))
  if not actor.guest:clear(ship);return
 actor.show()
 var w=ship.walker
 if camera:
  if not _alive(ship):end(ship)
  else:
   portrait_time+=dt
   camera.global_transform=actor.portrait(portrait_time)
 if ship.paused or not actor.is_visible_in_tree():return
 actor.tick(dt,w.global_position if not w.seated else Vector3.INF,camera!=null)

func caption(ship)->String:
 return Ledger.caption(ship.store.frontier,target)

func talk(ship)->void:
 var w=ship.walker
 if camera or ship.speech.visible or ship.paused or not w.can_explore() or not nearby(ship):return
 if not w.camera.current or w.counter_camera:return
 var book=ship.store.frontier
 if target!=book.passengers.target:return
 var role:=Ledger.role(book,target)
 var options:={"role":role,"camera":false,"alive":_alive.bind(ship),"done":_release.bind(ship),
  "note":Ledger.garden("%s is aboard. Next stop, the village office at %s")%[Ledger.person(target),book.address(target)]}
 w.acknowledge(actor.target())
 if not Aboard.begin(ship,Ledger.identity(target),caption(ship),"specialist",actor.guest,{"role":role},
  options,Ledger.t(Ledger.NEED[role])):return
 start=w.global_position;portrait_time=0.
 camera=Camera3D.new();camera.name="WindowPortrait"
 camera.fov=50.;camera.near=.045;camera.far=w.camera.far
 camera.environment=w.camera.environment
 ship.salon_meshes.add_child(camera)
 camera.cull_mask=w.camera.cull_mask
 ship.Exterior.configure_camera(camera,true)
 camera.global_transform=actor.portrait()
 w.counter_camera=camera
 camera.reset_physics_interpolation();camera.make_current()
