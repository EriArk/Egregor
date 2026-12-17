# SPDX-License-Identifier: GPL-3.0-or-later
extends "scenery_gallery.gd"
## Isolated art review. No encounter, chart entry, save or network event.
const Lumi=preload("res://addons/avatar/lumi/citizen.gd")
var f
var cam:Camera3D
var world:=Node3D.new()
var center:Vector3
var trio:Array[Lumi]=[]
var lens:=CameraAttributesPractical.new()
var angle:=2.47+3.*PI/4.
var right:=Vector3.RIGHT.rotated(Vector3.UP,angle)
var front:=Vector3.BACK.rotated(Vector3.UP,angle)

func run()->void:
 if folder.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(folder)!=OK:
  push_error("Use SHIP_SCENERY_SHOTS with a display")
  quit(1);return
 var h=await staged_ship()
 if not h:return
 f=h.flight
 f.reset(1);h.store.berth=1;h._outside(true);h.show()
 h.walker.hide()
 h.set_process(false)
 for n in h.find_children("*","CanvasLayer",true,false):n.hide()
 cam=Camera3D.new()
 h.add_child(cam);cam.near=.035;cam.far=7000.;cam.fov=37;cam.make_current()
 h.Exterior.configure_camera(cam,false)
 for i in 5:await physics_frame
 center=f.BERTHS[1]+f.ISLAND_CENTER+Vector3(-42.18014,0.,53.58606)+Vector3(-1.85,0.,.64).rotated(Vector3.UP,2.47)-front*1.39+right*.06
 f.add_child(world);world.position=center
 var c=f.climates[1]
 f.avionics.orbit_time=fposmod(17.65-c.phase,24.)*c.period/24.
 f.update_air(center)
 if RenderingServer.get_current_rendering_method()!="gl_compatibility":
  cam.attributes=lens;lens.dof_blur_far_enabled=true;lens.dof_blur_far_transition=7.;lens.dof_blur_amount=.129
 var visitor:=world.to_global(front*2.+Vector3.UP*(.99+floor_y(Vector3.ZERO)))
 for i in 3:
  var person:=Lumi.new()
  world.add_child(person)
  person.position=place(.79*(i-1),.09*absf(i-1))
  person.rotation.y=angle+.28*(1-i)
  check(person.configure(i,i,["wake","foam","reed"][i]),"Build citizen %d"%i)
  person.floor_contact(person.basis.inverse()*ground_normal(person.position))
  person.equip(true)
  person.attend(visitor)
  trio.append(person)
 var mid:=place(0.)+Vector3.UP*.54
 view(mid+front*2.23+Vector3.UP*.175,mid)
 for i in 28:advance()
 await capture("arrival")
 for i in 3:
  for person in trio:person.visible=person.branch==i
  var target:=trio[i].position+Vector3.UP*.702
  view(target+front*1.32+Vector3.UP*.092+right*(1-i)*.16,target)
  await capture(["navigator","merchant","keeper"][i])
 for person in trio:person.show()
 var path:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not path.is_empty():
  if not h.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(path))) or not h.walker.motion:
   check(false,"Install test pilot");h.queue_free();finish();return
  h.walker.visual.reparent(world)
  h.walker.visual.position=place(-1.53,.03)
  h.walker.visual.rotation.y=angle+.64
  h.walker.motion.pose_at_rest()
  var point:=mid-right*.38+Vector3.UP*.121
  view(point+front*2.88+Vector3.UP*.173,point)
  await capture("scale")
  h.walker.visual.reparent(h.walker)
  h.walker.visual.hide()
 if OS.get_environment("LUMI_FILM")=="1":
  await encounter(mid,visitor)
 for i in 3:
  for person in trio:
   person.dress((person.branch+i)%3)
   person.attend(visitor)
   person.equip(false)
  view(mid+front*2.23+Vector3.UP*.175,mid)
  for j in 24:advance()
  await capture("work%d"%i)
 h.queue_free()
 await process_frame;await process_frame;finish()

func encounter(mid:Vector3,visitor:Vector3)->void:
 for i in 210:
  match i:
   14:
    trio[0].react("welcome")
    trio[0].say(1.55)
    trio[1].attend(trio[0].head.global_position+world.global_basis*front*.35)
   60:
    trio[1].attend(visitor);trio[1].react("succeed");trio[1].say(1.15)
   91:
    var beacon:=trio[2].instrument.global_position+world.global_basis*front*.25
    for person in trio:person.attend(beacon)
    trio[2].react("discover")
    trio[2].signal_light(Lumi.Phrase.CALL)
   102:
    trio[0].react("discover")
    trio[1].react("startled",.91)
   127:
    trio[0].signal_light(Lumi.Phrase.REPLY)
   135:
    trio[1].signal_light(Lumi.Phrase.REPLY)
    trio[2].say(1.08);trio[2].attend(visitor)
    trio[2].react("succeed",2.)
   158:
    trio[1].attend(visitor);trio[1].react("welcome")
   169:
    trio[0].attend(visitor);trio[0].react("succeed")
  advance()
  var blend:=smoothstep(0.,1.,i/209.)
  var p:=mid+Vector3.UP*(.05+.144*sin(PI*blend))
  view(p+front*(2.41-.32*sin(PI*blend))+right*lerpf(-.69,.69,blend)+Vector3.UP*.135,p+right*lerpf(-.12,.12,blend))
  await capture("m%04d"%i,1)

func advance()->void:
 for person in trio:person.step(1./30.)

func view(at:Vector3,target:Vector3)->void:
 cam.global_position=world.to_global(at);cam.look_at(world.to_global(target));cam.make_current()
 lens.dof_blur_far_distance=at.distance_to(target)+.45

func capture(label:String,frames:=3)->void:
 for i in frames:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)==OK,label)

func place(x:float,z:=0.)->Vector3:
 var p:=right*x+front*z
 return p+Vector3.UP*(floor_y(p)+.005)

func ground_normal(p:Vector3)->Vector3:
 return ground_hit(p).get("normal",Vector3.UP)

func floor_y(p:Vector3)->float:
 var hit:=ground_hit(p)
 return 0. if hit.is_empty() else f.to_local(hit.position).y-center.y

func ground_hit(p:Vector3)->Dictionary:
 var q=PhysicsRayQueryParameters3D.create(f.to_global(center+p+Vector3.UP*10.),f.to_global(center+p-Vector3.UP*6.),f.WALK_LAYER)
 var hit=f.get_world_3d().direct_space_state.intersect_ray(q)
 check(not hit.is_empty(),"Solid ground")
 return hit
