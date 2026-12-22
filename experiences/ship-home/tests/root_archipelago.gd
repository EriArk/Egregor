# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Roots=preload("res://scripts/root_formation.gd")
var f
var lens:Camera3D
const Trail=preload("res://scripts/island_trail.gd")
var formation:Trail

func view(eye:Vector3,aim:Vector3,label:String) -> void:
 if out=="" or DisplayServer.get_name()=="headless":return
 var shown:=[]
 for layer in h.find_children("*","CanvasLayer",true,false):
  if layer.visible:shown.append(layer);layer.hide()
 lens.global_position=formation.frame.to_global(eye)
 lens.look_at(formation.frame.to_global(aim));lens.make_current()
 f.update_air(f.to_local(lens.global_position))
 await frames(3)
 await shot(label)
 for layer in shown:layer.show()

func floor_hit(p:Vector3,up:=1.58,down:=2.) -> Dictionary:
 var ray:=PhysicsRayQueryParameters3D.create(formation.frame.to_global(p+Vector3.UP*up),formation.frame.to_global(p-Vector3.UP*down),f.WALK_LAYER)
 return formation.frame.get_world_3d().direct_space_state.intersect_ray(ray)

func verify(site:int) -> void:
 f.reset(site);h._outside(true)
 formation=f.trails[site]
 var nodes:=formation.nodes
 var c:int=f.Regions.BERTH_CONTACT[site]
 var habitat=f.climates[c]
 f.avionics.orbit_time=fposmod(13.-habitat.phase,24.)*habitat.period/24.
 f.update_air(f.location)
 check(f.chart_islands[c].size()==4,"Archipelago visible in the atlas")
 var site_pos:Vector3=f.to_local(formation.frame.to_global(formation.nodes[-2].p))
 check(f.hits_structure(site_pos+Vector3.UP*40.,site_pos-Vector3.UP*5.),"Flight clearance at upper island")
 check(not f.hits_structure(f.BERTHS[site]+Vector3.UP*65.,f.BERTHS[site]+Vector3.UP*8.),"Clear final approach")
 var replay:=Roots.new()
 replay.build(formation.key,f.coast,f.Regions.ISLANDS[c])
 check(replay.nodes==nodes and replay.spans==formation.spans,"Stable canonical paths")
 var exit_point:Vector3=nodes[-2].p
 var chamber:Vector3=nodes[-3].p
 var fork:Vector3=nodes[-4].p
 var spring:Vector3=nodes[-1].p
 var walk:=formation.route(Roots.PAD,nodes.size()-2)
 check(walk.size()>44 and walk[-1]==exit_point,"Connected summit")
 print(formation.key," ",fork," ",chamber," ",exit_point," ",spring)
 await frames(3)
 var missed:=0
 var worst:=0.
 for span in formation.spans:
  var previous:Vector3=span.points[0]
  for at:Vector3 in span.points:
   var gap:=at-previous
   worst=maxf(worst,absf(gap.y)/maxf(.01,Vector2(gap.x,gap.z).length()))
   previous=at
   var hit:=floor_hit(at)
   if hit.is_empty() or absf(formation.frame.to_local(hit.position).y-at.y)>.29 or hit.normal.y<.72:
    if missed<3:print("BAD ",at," ",span.kind," ",hit.get("normal")," ",formation.frame.to_local(hit.position) if not hit.is_empty() else "no floor")
    missed+=1
 print("Path misses ",missed," grade ",worst)
 check(missed==0 and worst<.82,"Traversable ramp "+formation.key)
 var top:=floor_hit(chamber,18.,-3.)
 check(not top.is_empty(),"Solid grotto roof")
 var angle:Vector3=(chamber-fork).normalized();angle.y=0.;angle=angle.normalized()
 w.set_physics_process(false)
 for span in formation.spans:
  for reverse in [false,true]:check(traverse(span,reverse),"Walk "+str(span.a)+" / "+str(span.b)+" "+str(reverse))
 w.set_physics_process(true)
 if site==13:await exercise()
 if site==17:
  w.camera.make_current();place(Roots.PAD+Vector3(-6.,0.,8.))
  await frames(3);h._open_walk_menu();await frames(3);await shot("upper-map");h.computer.close()
 await view(fork+Vector3(35,66,95),fork.lerp(exit_point,.51)+Vector3.UP*5.,formation.key)
 if site==13:
  await view(chamber-angle*8.+Vector3.UP*2.42,chamber+Vector3.UP*2.9,"cavern")
  await view(fork.lerp(chamber,.28)+Vector3.UP*3.5,chamber+Vector3.UP*3.2,"span")
  await view(spring+Vector3(12,3.24,23),spring-Vector3.UP*1.67,"water")
  await view(exit_point+Vector3(23,4.4,16),exit_point+Vector3.UP*10.7,"heart")
 h._outside(false)

func prepare_islands() -> void:
 await process_frame
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-groves-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 await frames(6)
 f=h.flight;w=h.walker
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 lens=Camera3D.new();lens.far=3000.;h.add_child(lens)
 h.set_physics_process(false)

func run() -> void:
 await prepare_islands()
 for site in [13,9,17]:await verify(site)
 print("ROOTS ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func place(p:Vector3) -> void:
 w.global_position=formation.frame.to_global(p+Vector3.UP*.07)
 w.velocity=Vector3.ZERO;w.reset_physics_interpolation()

func traverse(span:Dictionary,reverse:bool,reset_start:=true) -> bool:
 var line:PackedVector3Array=span.points.duplicate()
 if reverse:line.reverse()
 if reset_start:place(line[0])
 for pt in line:
  var target:=formation.frame.to_global(pt)
  for step in 95:
   var diff:=target-w.global_position;diff.y=0.
   if diff.length()<.082:break
   w.velocity=diff.normalized()*4.2+Vector3.DOWN*2.
   w.move_and_slide()
   if step==94 or absf(target.y-w.global_position.y)>2.4:
    print("BLOCK ",formation.key," at ",formation.frame.to_local(w.global_position)," to ",pt)
    for k in w.get_slide_collision_count():
     var hit:=w.get_slide_collision(k)
     print("CONTACT ",hit.get_collider().get_path()," ",hit.get_normal()," ",formation.frame.to_local(hit.get_position()))
    return false
 return true

func exercise() -> void:
 var pc=h.computer
 place(Roots.PAD+Vector3(-6.,0.,8.))
 w.camera.make_current()
 await frames(5)
 h._open_walk_menu();await frames(3)
 check(pc.visible and pc.page==pc.PORT_MAP and pc.port_chart.trail==formation,"Map opened on the right island")
 var idx:int=pc.items.find_custom(func(row):return row.id=="trail-heart")
 check(idx>=0,"Selectable summit")
 if idx<0:return
 pc.select(idx);await frames(2);await shot("map")
 pc.activate();await frames(3)
 check(not pc.visible and formation.destination==formation.nodes.size()-2 and formation.next_step.is_finite(),"Route selected")
 var middle:Vector3=formation.nodes[-3].p
 formation.update_guide(middle)
 check(formation.next_step.x<middle.x,"Guide goes through, not back")
 var at:Vector3=formation.nodes[-2].p
 formation.update_guide(at)
 check(formation.destination==-1,"Guide clears on arrival")
 var targets:={"root-geode":middle,"heart-tree":at+Vector3.RIGHT*2.3,"sky-well":formation.nodes[-1].p+Vector3.BACK*1.4}
 await scan_samples(targets)
 var span:Dictionary=formation.spans.filter(func(v):return v.b==formation.stops.cave)[0]
 place(span.points[span.points.size()/2]);face(formation.frame.to_global(middle+Vector3.UP*1.85))
 h.message_time=0
 formation.track(formation.nodes.size()-2,formation.frame.to_local(w.global_position))
 h.kit.tick(.02);h.echo_hud.refresh()
 Input.action_press("walk_forward")
 await frames(24)
 Input.action_release("walk_forward")
 await shot("walk")

func scan_samples(targets:Dictionary,area:Node3D=null) -> void:
 if area==null:area=formation.frame
 for identity:String in targets:
  var mark:Node3D
  for child in area.find_children("*","Marker3D",true,false):
   if child.get("key")==identity:mark=child
  check(mark!=null,"Scanner anchor "+identity)
  if not mark:continue
  place(targets[identity]);await frames(6);h.kit.select_slot(1);await frames(6)
  var axis:=w.pivot.global_position.direction_to(mark.global_position).cross(Vector3.UP).normalized()
  var direction:=w.pivot.global_position.direction_to(mark.global_position-axis*w.camera.h_offset)
  w.yaw=atan2(-direction.x,-direction.z);w.pitch=asin(direction.y)
  await frames(21)
  h.message_time=0
  h.kit.tick(.02)
  trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
  await frames(3)
  for j in 25:h.kit.tick(1./60.)
  await frames(2);await shot(identity)
  var key:String=h.kit.scan_target()
  check(key==identity,"Scanner can see "+identity)
  if key==identity:
   for j in 110:h.kit.tick(1./60.)
   check(h.kit.known(key),"Recorded "+identity)
   var reload:=preload("res://scripts/layout_store.gd").new()
   reload.directory=h.store.directory;reload.load_home("trial")
   check(reload.field_scans.has(key) and reload.writable,"Saved scan restored "+identity)
  trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
  h.kit.select_slot(0)
