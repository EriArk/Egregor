# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Fixed camera and local clock. Keep the berth resident across distance
## samples so unloading a district cannot masquerade as a geometry saving.
var folder:=OS.get_environment("SHIP_SCENERY_SHOTS")

func run() -> void:
 if folder.is_empty() or DisplayServer.get_name()=="headless":
  push_error("Set SHIP_SCENERY_SHOTS and use a display")
  quit(1);return
 if DirAccess.make_dir_recursive_absolute(folder)!=OK:
  push_error("Cannot create gallery")
  quit(1);return
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var a=f.avionics
 h.show()
 var cam:=Camera3D.new()
 h.add_child(cam);cam.near=.04;cam.far=7000.;cam.fov=62;cam.make_current()
 var video=root.get_node("GameDisplay")
 print("graphics ",video.preset()," ",video.values)
 for n:CanvasLayer in h.find_children("*","CanvasLayer",true,false):n.hide()
 h.walker.hide()
 h.Exterior.configure_camera(cam,true)
 await shot(f,cam,Vector3(0,1.6,2.05),Vector3(0,1.04,-3.7),"salon",false)
 await shot(f,cam,Vector3(-1.7,1.46,-.83),Vector3(1.61,.94,1.45),"lounge",false)
 f.reset(0);h._outside(true)
 h.Exterior.configure_camera(cam,false)
 await shot(f,cam,f.station_rooms[0].position+Vector3(-.26,1.36,13.6),f.station_rooms[0].position+Vector3(.18,1.06,22.8),"station")
 await shot(f,cam,Vector3(22,10,22),Vector3(0,0,0),"orbit")
 h._outside(false)
 for site in [1,15,14,12,13]:
  f.reset(site);h.store.berth=site;h._outside(true)
  h.walker.hide()
  for n:CanvasLayer in h.find_children("*","CanvasLayer",true,false):n.hide()
  var id:int=f.Regions.BERTH_CONTACT[site]
  var c=f.climates[id]
  var p:Vector3=f.BERTHS[site]+f.ISLAND_CENTER
  var r:float=f.Regions.ISLANDS[id][0]
  for hour in ([14.,17.66,21.5] if site!=12 else [14.,21.]):
   a.orbit_time=fposmod(hour-c.phase,24.)*c.period/24.
   var key:="%d-%02d"%[site,hour]
   if site==15:
    f.atoll.tick(a.world,h.passage_site(),a.orbit_time,c,true)
    await shot(f,cam,p+Vector3(-63.,3.6,16.3),p+Vector3(-63.,2.,36.),key)
   elif site==14:
    for i in 21:f.ranch.tick(a.world,h.passage_site(),true,.016)
    await shot(f,cam,p+Vector3(-51.,3.4,42.5),p+Vector3(-45.,2.,33.),key)
   elif site==1:
    await shot(f,cam,p+Vector3(-12.,10.,35.),p+Vector3(8.,1.,-5.),key)
   elif site==12:await shot(f,cam,p+Vector3(-30.,5.,43.),p+Vector3(-12.,7.,-31.),key)
   elif site==13:await shot(f,cam,p+Vector3(-3.,9.,24.),p+Vector3(5.,2.,-19.),key)
   if hour==14. and site!=13:
    for d in [210,650,1700,4200]:
     var eye:Vector3=p+Vector3(-.32,.6,.73).normalized()*d
     await shot(f,cam,eye,p,"%d-%d"%[site,d])
  h._outside(false)
 f.reset(0)
 h.queue_free()
 await process_frame;await process_frame;finish()

func shot(f,cam,eye:Vector3,target:Vector3,label:String,air:=true) -> void:
 if air:f.update_air(eye)
 cam.global_position=f.to_global(eye)
 cam.look_at(f.to_global(target));cam.make_current()
 for i in 6:await process_frame
 await RenderingServer.frame_post_draw
 var primitives:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
 var calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
 print("FRAME ",label," ",primitives," ",calls)
 check(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.96)==OK,"Capture "+label)
