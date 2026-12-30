# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Derive a sparse field from sector coordinates, never from the number of
## suit launches. Only instantiate the nearby, reachable pieces during EVA.
const CELL:=58.
const RANGE:=110.
const ROCK:="bauxite"
const WRECK:="magnetite"
var sites:Array[Dictionary]=[]
const G=preload("drift_generator.gd")
const Rescue=preload("siskin/rescue.gd")
var home
var zone:Dictionary={}
var centre:=Vector3.ZERO
var model
var room:=""
var exit_point:=Vector3.INF
var exit_label:="Exit"
var detail:=preload("drift_detail.gd").new()
var last_clock:=-1
var next_ready:=0
var incident

# Keep the hull in place along the entire reel path. Release synchronously
# before queue_free so a second launch cannot inherit the previous lock.
func detach() -> void:
 if incident:
  incident.boarding=false
  incident=null

func _exit_tree() -> void:
 detach()

func available(site:Dictionary) -> bool:
 return home.store.drift.wait_for(site,home.flight.avionics.world.now)==0

func update(at:Vector3) -> void:
 var f=home.flight
 var now:int=f.avionics.world.now
 if last_clock!=now:
  last_clock=now;next_ready=0
  for site in sites:
   var wait:int=home.store.drift.wait_for(site,now)
   if wait>0 and (next_ready==0 or wait<next_ready):next_ready=wait
   if model and model.lamps.has(site.key):model.lamps[site.key].visible=wait==0
 if zone.is_empty():return
 if zone.kind!="wreck":detail.update(self,at,Vector3i.ZERO);return
 var local:Vector3=f.to_local(at)-centre
 var cell:=Vector3i(((local-G.ENTRY)/G.STEP).round())
 if not zone.plan.rooms.has(cell):
  room="";exit_point=f.to_global(centre+G.ENTRY+Vector3.BACK*6.)
  detail.update(self,at,cell)
  return
 room="Deck %d   /   %s"%[cell.y+1,zone.plan.rooms[cell]]
 if detail.rescue and is_instance_valid(model):room=Rescue.t("Deck %d   /   %s")%[cell.y+1,model.room_name(cell)]
 var parent:Vector3i=zone.plan.route[cell]
 var next:=G.ENTRY+Vector3(parent)*G.STEP
 exit_label="Down" if parent.y<cell.y else ("Up" if parent.y>cell.y else "Exit")
 if detail.rescue:exit_label=Rescue.t(exit_label)
 if cell==Vector3i.ZERO:next+=Vector3.BACK*8.
 exit_point=f.to_global(centre+next)
 detail.update(self,at,cell)

func attach_courier(f,a) -> bool:
 var w=a.world
 if a.sector!=0 or not w.siskin.stranded():return false
 var id:int=w.R.SISKIN
 var hull=a.bodies.get(id)
 if not is_instance_valid(hull) or not hull.is_visible_in_tree():return false
 var origin:Vector3=a.position_of(id)
 var e=home.eva
 if a.range_to(id)>e.LIMIT+G.ENTRY.length():return false
 if not w.siskin.known():
  if a.range_to(id)<145.:
   e.message=Rescue.t("Hail Siskin for a position fix");e.message_time=4.
  return false
 if f.to_global(origin+G.ENTRY).distance_to(e.HATCH)>e.LIMIT or not Rescue.in_range(e,origin):
  e.message=Rescue.t("Short tether · Park nearer Siskin");e.message_time=4.
  return false
 if home.crew.bridge.guest or f.remote_helm or f.autopilot.active():return false
 centre=origin;model=hull
 model.track(a.range_to(id),true,int(w.siskin.book.get("step",0)))
 zone={"kind":"wreck","name":Rescue.t("Siskin"),"plan":model.plan,"siskin":true}
 incident=w.siskin;incident.boarding=true
 detail.mount(self,id)
 return true

func attach_zone(f,a) -> bool:
 if attach_courier(f,a):return true
 for id in range(f.Regions.settled.size(),f.Regions.RAID_START):
  var row:Dictionary=a.CATALOG[id]
  if row.sector!=a.sector or a.range_to(id)>218.:continue
  zone=row;centre=a.position_of(id);model=a.bodies.get(id)
  if model:model.track(a.range_to(id))
  detail.mount(self,id)
  for source in row.plan.nodes:
   var site:Dictionary=source.duplicate()
   site.at=f.to_global(centre+source.at)
   if site.at.distance_to(home.eva.HATCH)-site.radius<home.eva.LIMIT:sites.append(site)
  return true
 return false

func remaining(sku:String) -> bool:
 var sample:Dictionary=home.store.field_cargo(sku).get(sku,{})
 return sample.get("last",-1)!=home.garden.today()

func clear_at(pos:Vector3) -> bool:
 var f=home.flight
 var offset:Vector3=f.to_global(pos)
 if offset.length()<12. or offset.length()>RANGE:return false
 if f.hits_island(pos) or f.hits_structure(f.location,pos):return false
 for site in sites:
  if site.at.distance_to(offset)<8.:return false
 return true

func populate(ship) -> void:
 home=ship
 var f=home.flight;var a=f.avionics
 # A disabled craft sheds a section at the actual point of impact. Its
 # orbiting parent can recover before the pilot has left the airlock.
 if a.debris.has(a.sector) and clear_at(a.debris[a.sector]):
  place(a.debris[a.sector],WRECK,"Drive wreckage",112)
 for id in a.contacts():
  if a.CATALOG[id].kind=="salvage" and clear_at(a.position_of(id)):
   # The story owns this mesh. Sampling its loose cargo does not complete the contract.
   sites.append({"at":f.to_global(a.position_of(id)),"title":"Freight case","sku":ROCK,"radius":2.8,"key":"case-"+str(id),"ambient":true})
 var sun:=DirectionalLight3D.new();add_child(sun)
 sun.light_cull_mask=1 << 16;sun.light_energy=1.22
 sun.light_color=Color("ffd6b2");sun.rotation=Vector3(-.76,.48,.1)
 if attach_zone(f,a):return
 var cell:=Vector3i((f.location/CELL).floor())
 var rng:=RandomNumberGenerator.new()
 for sku in [ROCK,WRECK]:
  if sites.any(func(existing):return existing.sku==sku):continue
  var best:=INF;var candidate:=Vector3.ZERO;var key:=0
  for x in range(-1,2):
   for y in range(-1,2):
    for z in range(-1,2):
     var c:=cell+Vector3i(x,y,z)
     var seed_id:=hash([a.sector,c,sku])
     rng.seed=seed_id
     if sku==WRECK and rng.randf()<.8:continue
     var pos:=(Vector3(c)+Vector3(rng.randf(),rng.randf(),rng.randf()))*CELL
     var distance:float=f.location.distance_squared_to(pos)
     if distance<best and clear_at(pos):
      best=distance;candidate=pos;key=seed_id
  if best<INF:place(candidate,sku,"Asteroid" if sku==ROCK else "Derelict",key)

func place(pos:Vector3,sku:String,title:String,seed_id:int) -> void:
 var node:=Node3D.new();add_child(node);node.position=home.flight.to_global(pos)
 var rng:=RandomNumberGenerator.new();rng.seed=seed_id
 node.rotation=Vector3(rng.randf(),rng.randf()*TAU,rng.randf())
 var radius:=2.16 if sku==ROCK else 2.42
 sites.append({"at":node.position,"title":title,"sku":sku,"radius":radius,"key":"loose-%d-%s-%s"%[home.flight.avionics.sector,sku,str(pos.round())],"ambient":true})
 var art=home.art
 if sku==ROCK:
  # Flat facets share displaced vertices so the asteroid has no open seams.
  var sphere:=SphereMesh.new();sphere.radial_segments=11;sphere.rings=7
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
  for vertex:Vector3 in sphere.get_faces():
   var v:=vertex.normalized()
   st.add_vertex(v*Vector3(1.97,1.56,1.85)*(1.+.12*sin(v.x*13+v.z*5)*cos(v.y*7)))
  st.generate_normals()
  var stone:=MeshInstance3D.new();stone.mesh=st.commit();node.add_child(stone)
  stone.material_override=art.material(Color("655669"))
  for i in 40:
   var n:=Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)).normalized()
   var shard=art.cylinder(node,n*Vector3(1.87,1.47,1.78),.22,.76,art.COPPER,.04)
   shard.quaternion=Quaternion(Vector3.UP,n)
   if i%4==0:shard.material_override=art.material(Color("ffa56c"),true)
 else:
  node.look_at(Vector3.ZERO,Vector3.RIGHT if absf(node.position.normalized().y)>.97 else Vector3.UP)
  node.rotate_y(.91);node.rotate_x(-.4)
  # Severed nacelle, shattered spar and fragments of the other wing.
  art.box(node,Vector3.ZERO,Vector3(1.24,.86,3.21),art.NIGHT)
  art.box(node,Vector3(0,.41,-.27),Vector3(1.02,.24,2.64),art.ENAMEL)
  for s in [-1,1]:
   var span:=1.56 if s==1 else .54
   art.box(node,Vector3(s*(.52+span*.5),0,.23),Vector3(span,.19,.92),art.COPPER).rotation.y=-s*.36
  for i in 5:
   art.cylinder(node,Vector3(.8,0,-.88+.46*i),.52,.36,art.NIGHT if i%2 else art.ENAMEL).rotation.x=PI/2
  art.cylinder(node,Vector3(.8,0,1.18),.43,.28,art.NIGHT,.32).rotation.x=PI/2
  art.box(node,Vector3(.8,0,1.34),Vector3(.51,.074,.04),art.SEA_GLASS,false,true)
  for i in 4:
   art.box(node,Vector3(.26,.19,-1.29+.098*i),Vector3(.91,.39,.066),art.SEA_GLASS if i==0 else art.NIGHT,false,i==0)
  for i in 9:
   art.box(node,Vector3(rng.randf_range(-2.6,-1.),rng.randf_range(-.8,.8),rng.randf_range(-1.,1.)),Vector3(.18,.1,.43),art.COPPER).rotation=Vector3(rng.randf(),rng.randf()*TAU,rng.randf())
 art.batch_static(node)
 for mesh in node.find_children("*","MeshInstance3D",true,false):mesh.layers=1 << 16
