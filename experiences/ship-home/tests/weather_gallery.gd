# SPDX-License-Identifier: GPL-3.0-or-later
extends "scenery_gallery.gd"
## Same cameras, real clock and wind on each renderer. No weather overrides.
func run() -> void:
 if folder.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(folder)!=OK:
  push_error("Set SHIP_SCENERY_SHOTS and use a display");quit(1);return
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var a=f.avionics
 h.show()
 var cam:=Camera3D.new()
 h.add_child(cam);cam.near=.04;cam.far=7000.;cam.fov=60;cam.make_current()
 var video=root.get_node("GameDisplay")
 print("graphics ",video.preset()," ",video.values)
 h.Exterior.configure_camera(cam,false)
 for site in [1,12,15,13]:
  f.reset(site);h.store.berth=site;h._outside(true)
  h.walker.hide()
  for n:CanvasLayer in h.find_children("*","CanvasLayer",true,false):n.hide()
  var id:int=f.Regions.BERTH_CONTACT[site]
  var c=f.climates[id]
  var p:Vector3=f.BERTHS[site]+f.ISLAND_CENTER
  var noon:float=fposmod(14.-c.phase,24.)*c.period/24.
  a.orbit_time=noon
  if site==1:
   for day in [0,3,5]:
    a.orbit_time=noon+day*c.period
    await shot(f,cam,p+Vector3(85.,5.,-21.),p+Vector3(138.,28.,-64.),"sea-"+str(day))
    print("Cloud and rain ",day," ",c.weather.cloud," ",c.weather.rain)
   for height in [170,129,80]:
    await shot(f,cam,p+Vector3(29,height,53),p,"crossing-"+str(height))
   a.orbit_time=fposmod(17.-c.phase,24.)*c.period/24.
   await shot(f,cam,p+Vector3(-12.,10.7,35.),p+Vector3(18.,21.,-5.),"west")
  elif site==12:
   for hour in [14.,16.,21.]:
    a.orbit_time=fposmod(hour-c.phase,24.)*c.period/24.
    await shot(f,cam,p+Vector3(-30.,2.5,6.),p+Vector3(-33.,3.6,-23.),"grove-"+str(int(hour)))
  elif site==15:
   a.orbit_time=fposmod(21.5-c.phase,24.)*c.period/24.
   f.atoll.tick(a.world,h.passage_site(),a.orbit_time,c,true)
   await shot(f,cam,p+Vector3(-63.,2.9,24.82),p+Vector3(-63.,1.9,39.),"canal")
  elif site==13:
   await shot(f,cam,p+Vector3(-2.,4.,22.),p+Vector3(9.,10.,-19.),"bazaar")
  h._outside(false)
 f.reset(0);h._outside(true)
 await shot(f,cam,Vector3(22,10,22),Vector3(0,0,0),"orbit")
 h.queue_free()
 await process_frame;await process_frame;finish()
