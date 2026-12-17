# SPDX-License-Identifier: GPL-3.0-or-later
extends "../region_stream.gd"
## Offline lighting review. Each pose stays fixed for the complete A/S/B/C sequence.
const Study=preload("finish.gd")
var h
var f
var w
var cam:Camera3D
var dest:=OS.get_environment("SHIP_SCENERY_SHOTS")
var count:=0

func capture(label:String,eye:Vector3,at:Vector3,angle:float) -> void:
 cam.make_current()
 cam.global_position=eye
 cam.look_at(at)
 cam.fov=angle
 for layer in h.find_children("*","CanvasLayer",true,false):layer.hide()
 for k in 3:await process_frame
 check(w.visual.is_visible_in_tree() and w.skeleton!=null,"Missing avatar in "+label)
 var mode=h.process_mode
 h.process_mode=Node.PROCESS_MODE_DISABLED
 var speed:=Engine.time_scale
 Engine.time_scale=0.
 var look:=Study.new()
 look.stage(h,w)
 check(not look.surfaces.is_empty(),"Missing game materials in "+label)
 check(look.contacts!=null and w.shadow.rig==w.skeleton,"Contact rig in "+label)
 check(look.shadows==h.outside,"Exterior shadow state in "+label)
 if root.get_node("GameDisplay").forward_plus:check(look.ao,"Missing ambient occlusion in "+label)
 var original:PackedByteArray
 var shadowed:PackedByteArray
 for code in ["C","A","S","B","restore"]:
  if code!="C":look.apply(code)
  for j in 7:await RenderingServer.frame_post_draw
  var im:=root.get_texture().get_image()
  var pixels:=im.get_data()
  if code=="restore":
   check(original==pixels,label+" did not return to the original frame")
   break
  if code=="C":original=pixels
  if code=="S":shadowed=pixels
  if code=="B":check(pixels!=shadowed and pixels!=original and original!=shadowed,"Inactive shading in "+label)
  var written:=im.save_png(dest.path_join(label+"-"+code+".png"))==OK
  check(written,"Save "+label+"-"+code)
  if written:count+=1
 Engine.time_scale=speed
 h.process_mode=mode
 print("Captured ",label)

func face(at:Vector3,angle:float) -> void:
 w.global_position=at;w.velocity=Vector3.ZERO
 w.yaw=angle;w.visual.rotation.y=angle+PI;w.pitch=0.
 w.walking=true;w.require_neutral=false;w.show()
 for i in 9:await process_frame

func run() -> void:
 var file:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not FileAccess.file_exists(file) or not dest.is_absolute_path() or FileAccess.file_exists(dest) or DirAccess.make_dir_recursive_absolute(dest)!=OK or DisplayServer.get_name()=="headless":
  push_error("Use a display, SHIP_TEST_DESCRIPTOR and SHIP_SCENERY_SHOTS")
  quit(1);return
 var desc=JSON.parse_string(FileAccess.get_file_as_string(file))
 if not desc is Dictionary:
  push_error("Invalid avatar descriptor");quit(1);return
 var video=root.get_node("GameDisplay")
 for i in video.QUALITY.size():video.values[video.QUALITY[i]]=video.profiles.High[i]
 video.values["Adaptive resolution"]="Off"
 video.values["Vertical sync"]="Off"
 video.values["Display mode"]="Windowed"
 video.apply()
 root.size=Vector2i(1920,1080)
 h=await staged_ship()
 if not h:return
 h.show();h.set_process(false)
 desc.profile="test"
 h._appearance(desc)
 h._pause(false)
 f=h.flight
 w=h.walker
 if not w.skeleton:
  push_error("No pilot skeleton found");quit(1);return
 for i in 6:await process_frame
 cam=Camera3D.new()
 root.add_child(cam);cam.far=8000;cam.near=.045;cam.make_current()
 h.training.dismiss_intro()
 h.Exterior.configure_camera(cam,true)
 await face(Vector3(.9,.065,.32),-.32)
 var p=w.global_position
 await capture("salon",p+Vector3(.78,1.10,-2.60),p+Vector3(.27,.77,0),36.)
 await capture("portrait",p+Vector3(-.24,1.20,-1.36),p+Vector3(-.061,1.11,0),32.)
 f.reset(0);f.mode=f.Mode.FLYING;f.location=Vector3(-160,30,181)
 f.attitude=Basis.looking_at(Vector3(.99,.09,-.34));f.sync_view()
 w.sit();w.walking=true
 for k in 14:await process_frame
 w.steer(Vector2(.31,.21),.64)
 p=h.art.helm_root.global_position
 await capture("helm",p+Vector3(-1.21,1.32,-.84),p+Vector3(.0,1.064,.22),40.)
 w.stand(Vector3.ZERO)
 await retire_pilot()
 var id=f.Regions.BAZAAR_CONTACT
 var site=f.Regions.CONTACTS[id].site
 f.reset(site);h.store.berth=site;h._outside(true);h.training.dismiss_intro()
 h.Exterior.configure_camera(cam,false)
 var m=f.market
 var c=f.climates[id]
 for hour in [16.8,21.7]:
  f.avionics.orbit_time=fposmod(hour-c.phase,24.)*c.period/24.
  await face(m.to_global(Vector3(-.48,.1,21.6 if hour<18 else 25.94)),-.15)
  f.update_air(f.to_local(w.global_position))
  p=w.global_position
  await capture("quay" if hour<18 else "night",p+m.global_basis*Vector3(1.18,.93,-2.42),p+Vector3(-.19,.754,.0),36.)
  if hour<18:
   await capture("market",p+m.global_basis*Vector3(-.27,1.24,-1.68),p+Vector3(.17,1.057,0),34.)
   await capture("walk",p+m.global_basis*Vector3(-.77,1.61,3.35),p+Vector3(.37,.84,-.29),46.)
 await retire_pilot()
 h._outside(false)
 await forest()
 await retire_pilot()
 # Leave the outdoor camera and give the renderer a frame to retire its
 # exterior geometry before disposing of the cabin lights.
 h._outside(false)
 f.reset(0)
 h.Exterior.configure_camera(cam,true)
 for i in 4:await RenderingServer.frame_post_draw
 h.queue_free()
 for i in 4:await process_frame
 check(count==32,"Expected 32 captures")
 print("Lighting study ",count," / ",failures)
 quit(0 if failures.is_empty() else 1)

func retire_pilot() -> void:
 # Unpair the visible meshes before a teleport changes their light layers.
 w.hide()
 for i in 2:await RenderingServer.frame_post_draw

func forest() -> void:
 f.reset(12);h.store.berth=12;h._outside(true);h.training.dismiss_intro()
 var e=h.echoes
 var c=f.climates[f.Regions.BERTH_CONTACT[12]]
 f.avionics.orbit_time=fposmod(15.6-c.phase,24.)*c.period/24.
 for k in 7:await physics_frame
 if e.stage_pending>0:e.find_clearing()
 var point=e.floor_at(Vector3(-29.4,0.,26.07))
 if not point.is_finite():point=Vector3(-29.4,.75,26.07)
 await face(e.to_global(point)+Vector3.UP*.05,PI-.32)
 f.update_air(f.to_local(w.global_position))
 h.kit.select_slot(h.kit.WAND);w.equipment.finish_switch()
 var p=w.global_position
 for j in 10:await process_frame
 await capture("grove",p+Vector3(.62,1.38,1.84),p+Vector3(-.20,.947,.0),36.)
