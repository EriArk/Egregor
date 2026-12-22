# SPDX-License-Identifier: GPL-3.0-or-later
extends "scenery_gallery.gd"
## Island cover and port interiors from fixed eye positions in the real world.
## Find the nearest usable clearings from the navigation data, never the mesh.

func run() -> void:
 if folder.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(folder)!=OK:
  push_error("Use a display and a writable SHIP_SCENERY_SHOTS directory")
  quit(1);return
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 h.show()
 var cam=Camera3D.new()
 h.add_child(cam);cam.near=.04;cam.far=7000.;cam.fov=62;cam.make_current()
 h.Exterior.configure_camera(cam,false)
 for site in [1,12,13,9,15,3,0,6,14,5]:
  f.reset(site);h.store.berth=site;h._outside(true)
  h.walker.hide()
  for n:CanvasLayer in h.find_children("*","CanvasLayer",true,false):n.hide()
  var id:int=f.Regions.BERTH_CONTACT[site]
  if site in [0,6]:
   var station_p=f.station_rooms[site].position
   await shot(f,cam,station_p+Vector3(-.26,1.36,13.6),station_p+Vector3(.18,1.06,22.8),"hall"+str(site))
   await shot(f,cam,station_p+Vector3(-1.2,1.22,20.),station_p+Vector3(1.,1.06,26.),"lab"+str(site))
  else:
   var c=f.climates[id]
   var p:Vector3=f.BERTHS[site]+f.ISLAND_CENTER
   f.avionics.orbit_time=fposmod(15.7-c.phase,24.)*c.period/24.
   print("BIOME ",site," ",c.id," ",c.trunks.size())
   check(c.habitat_ready,"Navigation survey "+str(site))
   if site==12:
    await shot(f,cam,p+Vector3(-30.,2.5,6.),p+Vector3(-33.,3.6,-23.),"fen")
    await shot(f,cam,p+Vector3(-30.,5.,43.),p+Vector3(-12.,8.,-31.),"crown")
    await shot(f,cam,p+Vector3(-25.,3.,-6.),p+Vector3(-32.,11.,-15.),"willow")
   else:
    if site==13:await shot(f,cam,p+Vector3(-3.,9.,24.),p+Vector3(5.,2.,-19.),"bazaar")
    if site==1:await shot(f,cam,p+Vector3(-12.,10.,35.),p+Vector3(8.,1.,-5.),"orchard")
    await shot(f,cam,p+Vector3(46.,33.,100.),p+Vector3(0.,7.,2.),"isle"+str(site))
    var k:=0
    var terrain=f.Regions.ISLANDS[id]
    for trunk:Vector3 in c.trunks:
     if trunk.y<.1:continue
     var eye=trunk+Vector3(7,0,11).rotated(Vector3.UP,k*1.67)
     var y=f.coast.shore_height(Vector2(eye.x,eye.z),terrain[0],terrain[1],terrain[2])
     if not is_finite(y) or absf(y-trunk.y)>3.0:continue
     eye.y=y+1.58
     await shot(f,cam,p+eye,p+trunk+Vector3.UP*3.6,"ground"+str(site)+"-"+str(k))
     k+=1
     if k>=(4 if site in [1,13] else 2):break
     if k==1 and site in [1,9,14]:
      f.avionics.orbit_time=fposmod(21.-c.phase,24.)*c.period/24.
      await shot(f,cam,p+eye,p+trunk+Vector3.UP*3.6,"night"+str(site))
      f.avionics.orbit_time=fposmod(15.7-c.phase,24.)*c.period/24.
  h._outside(false)
 h.queue_free();await process_frame;await process_frame;finish()
