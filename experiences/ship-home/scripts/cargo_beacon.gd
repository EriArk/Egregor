# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One reusable set of magnets on the nearest working cargo cradle.
## A guest observes service from the host leg. A native traffic manifest
## supersedes local commercial vessels, just as it does in the scope.
const RANGE:=460.
const AMBER:=Color("ffc372")
const MINT:=Color("70f4d3")
var group:Node3D
var lights:StandardMaterial3D
var arrestors:Node3D
var port:=-1
var vessel:=""
var phase:=""
var waiting:=-1
var seconds:=-1

func _build(f)->void:
 var art=f.art
 group=Node3D.new();f.add_child(group)
 var line:=Node3D.new();group.add_child(line)
 for side in [-1.,1.]:
  for i in 4:
   var at:=Vector3(side*3.94,-2.04,4.5-3.*i)
   art.beam(line,at,at+Vector3(side*.69,0.,.85),.089,MINT,true)
   art.beam(line,at,at+Vector3(-side*.69,0.,.85),.089,MINT,true)
  for end in [-1.,1.]:
   var p:=Vector3(side*1.1,-2.04,end*1.5)
   var ring:Array[Vector3]=[]
   for i in 21:ring.append(p+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/20.)*.62)
   art.tube(line,ring,.064,MINT,true)
 art.batch_static(line)
 lights=art.material(MINT,true).duplicate()
 for part:MeshInstance3D in line.find_children("*","MeshInstance3D",true,false):
  part.material_override=lights
 arrestors=Node3D.new();group.add_child(arrestors)
 for side in [-1.,1.]:
  for end in [-1.,1.]:
   var p:=Vector3(side*1.1,0.,end*1.5)
   art.cylinder(arrestors,p+Vector3.DOWN*.68,.33,1.36,art.NIGHT,.28)
   art.cylinder(arrestors,p,.45,.24,Color("d5b67a"))
   art.cylinder(arrestors,p+Vector3.UP*.13,.4,.08,MINT).material_override=art.material(MINT,true)
 art.batch_static(arrestors)

func _select(a,id:int,ship_name:String,point:Vector3,age:float,rack:=false)->void:
 var berth:Vector3=a.Regions.contact_position(id,0)+a.Director.MOORING
 if berth.distance_squared_to(a.f.location)>RANGE*RANGE:return
 var gap:=point.distance_to(berth)
 var docked:=gap<.14
 phase="Cargo transfer" if docked else ("Outbound" if age>a.Director.SERVICE_TIME*.5 else "Inbound")
 if age>=0.:seconds=ceili(maxf(0.,a.Director.SERVICE_TIME-age))
 port=id;vessel=ship_name
 if not group:_build(a.f)
 # The cross-sector lighter has two narrower keel rails. Align the
 # same four magnets to the rails without rotating the port itself.
 group.basis=Basis.looking_at(a.feeder.MOOR.slide(Vector3.UP).normalized()) if rack else Basis.IDENTITY
 arrestors.scale.x=.85/1.1 if rack else 1.
 group.position=berth;group.show()
 var colour:=MINT if docked else AMBER
 if lights.albedo_color!=colour:
  lights.albedo_color=colour;lights.emission=colour
 arrestors.position.y=lerpf(-2.14,-1.14 if rack else -.83,1.-smoothstep(.12,1.85,gap))

func refresh(f)->void:
 port=-1;vessel="";phase="";seconds=-1;waiting=-1
 if not f.art or not f.is_inside_tree():return
 var a=f.avionics
 if f.traffic.native_fleet:
  for key in f.traffic.tracks:
   var row:Dictionary=f.traffic.tracks[key]
   if not key.begins_with("npc/") or not f.traffic.models.has(key) or row.port<0 or row.get("underway",false):continue
   var cradle:Vector3=a.Regions.contact_position(row.port,0)+a.Director.MOORING
   if row.end.distance_squared_to(cradle)>.2:continue
   _select(a,row.port,row.name,f.traffic.contact_position(key),-1.)
   if port>=0:
    waiting=f.traffic.port_status(port).get("waiting",-1)
    break
 else:
  for id in a.bodies:
   if not a.Director.FLEET.has(id) or not a.bodies[id].visible:continue
   var remote:bool=a.sky!=null and a.sky.has(id)
   var site:int
   var time:float
   if remote:
    var leg:Array=a.sky.lanes[id]
    if leg[3]!=2:continue
    site=int(leg[1])
    time=(leg[4]+clampi(Time.get_ticks_msec()-a.sky.stamp,0,550))*.001
   else:
    var ship:Dictionary=a.world.vessel(id)
    if ship.phase!="service":continue
    site=ship.site;time=a.world.now+a.world.fraction-ship.start
   _select(a,site,a.CATALOG[id].name,a.bodies[id].position,time)
   if port>=0:
    if not remote:waiting=maxi(0,a.world.ports[str(port)].queue.size()-1)
    break
 if port<0 and a.feeder.servicing():
  var site:int=a.feeder.berth()
  var w=a.world
  _select(a,site,"Meridian Rift",a.feeder.craft.position,w.now+w.fraction-a.feeder.arrival(),true)
  if port>=0:waiting=w.ports[str(port)].queue.size()
 if port<0 and group:group.hide()

func summary(pad,contact:int)->String:
 if port<0 or contact!=port:return ""
 var parts:PackedStringArray=[pad.t("Cargo 02"),vessel,pad.t(phase)]
 if seconds>=0:parts.append(pad.t("%d s")%seconds)
 if waiting>0:parts.append(pad.t("Waiting %d")%waiting)
 return "  ·  ".join(parts)
