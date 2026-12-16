# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Lore:=preload("res://scripts/beacon_lore.gd")
const Director:=preload("res://scripts/region_director.gd")
const Region:=preload("res://scripts/atlas_region_plan.gd")
const Chart:=preload("res://scripts/sector_chart.gd")
const Model:=preload("res://scripts/beacon_model.gd")
class Flight extends Node3D:
 enum Mode { BERTH, FLYING, LANDING }
 var mode:=Mode.FLYING
 var remote_helm:=false
 var sector_nodes:Array[Node3D]=[]
 var avionics:=preload("res://scripts/ship_avionics.gd").new()
 var coast:=preload("res://scripts/island_coast.gd").new()
 var autopilot:=preload("res://scripts/passage_pilot.gd").new()
 var location:=Vector3.ZERO
 var chart_islands:={}
 var turn_rate:=Vector3.ZERO
 var air_zones:=[]
 var attitude:=Basis.IDENTITY
 var stick:=Vector2.ZERO
 var velocity:=Vector3.ZERO
 var throttle:=0.
 func hits_structure(_a,_b):return false
 func hits_island(_a):return false
class Sticks:
 func look_stick():return Vector2.ZERO
 func move_stick():return Vector2.ZERO
var f:=Flight.new()
var a=f.avionics
var pilot:={"sticks":Sticks.new()}
var prompts
var cursor:=0
var page:="Chart"
var failures:=[]
var writable:=true
var closed:=false
func open(_page):closed=true
func shortcut(_key):return "Enter"
func save_game():return writable
func check(ok:bool,msg:String):
 if not ok:failures.append(msg);push_error(msg)

func _initialize():call_deferred("exercise")

func exercise():
 for action in ["walk_key_left","walk_key_right","walk_key_forward","walk_key_back","pilot_fire","pilot_thrust"]:
  if not InputMap.has_action(action):InputMap.add_action(action)
 root.add_child(f)
 f.add_child(a.path_line);f.add_child(a.receiver)
 for region in Lore.R.NAMES:
  var cluster:=Node3D.new()
  f.add_child(cluster);f.sector_nodes.append(cluster)
 Model.install(f)
 for cluster in f.sector_nodes:check(cluster.get_child_count()==2,"Beacon pair per sector")
 a.save_campaign=save_game
 var c:=Chart.new()
 root.add_child(c);c.setup(self);c.show_page(true)
 var atlas=c.scene.catalog
 var legacy:Dictionary=a.world.snapshot()
 legacy.erase("beacons")
 check(Director.valid_save(legacy),"Old save")
 for invalid in [{"unknown":1},{"bell":2.5},{"bell":6},{"bell":0},{"bell":true},[]]:
  legacy.beacons=invalid
  check(not Director.valid_save(legacy),"Reject invalid records")
 var unique:={}
 for s in Lore.FILES:
  check(not unique.has(s.id) and atlas.zones[s.id]<0 and not atlas.ports.has(s.id),"Unique wild sector")
  unique[s.id]=true
  var base:=Region.new(atlas,s.id)
  var names:=base.echoes.map(func(e):return e.label)
  check(names.count(s.pair[0])==1 and names.count(s.pair[1])==1 and s.pair[0]!=s.pair[1],"Clue pair "+s.key)
  if failures.size():quit(1);return
  a.sector=s.sector;f.location=Lore.R.ORIGINS[s.sector]
  c.browse(a,a.sector)
  c.act(c.controls().find("Beacons"))
  var desk:=c.archive
  check(desk.active,"Archive opens")
  if desk.index!=Lore.FILES.find(s):desk.navigate(c,"Ship",false)
  check(desk.index==Lore.FILES.find(s),"Select relay")
  check(not c.pointer(InputEventKey.new()),"Keys reach helm")
  check(Lore.record(f,s)!="","Remote scan blocked")
  closed=false;desk.navigate(c,"Power",false);desk.navigate(c,"",true)
  check(closed and f.autopilot.active() and f.autopilot.mark_sector==s.sector,"Flight requested")
  for tick in 18000:
   if not f.autopilot.active():break
   f.autopilot.steer(f,1./30.)
  check(not f.autopilot.active(),"Autopilot reaches holding position")
  check(f.location.distance_to(Lore.position_of(s))<Lore.RANGE,"Inside receiver range")
  f.remote_helm=true;check(Lore.record(f,s)!="","Guest");f.remote_helm=false
  a.enabled[2]=false;check(Lore.record(f,s)!="","Sensors");a.enabled[2]=true
  a.transit=1.;check(Lore.record(f,s)!="","In transit");a.transit=0.
  writable=false;check(Lore.record(f,s)!="" and Lore.stage(a,s)==0,"Rollback scan");writable=true
  desk.open(c)
  c.tap(c.row(0).get_center())
  check(Lore.stage(a,s)==1,"Scan")
  c.tap(c.row(3).get_center())
  check(desk.guide,"Guide stays available")
  await process_frame
  c.tap(c.row(3).get_center())
  await process_frame
  c.tap(c.row(0).get_center())
  check(c.sounding.plan.id==s.id and c.sounding.meshes.size()==names.size(),"Chart fragment")
  c.sounding.choose(c,names.find(s.pair[1]))
  c.tap(c.row(2).get_center())
  check(Lore.stage(a,s)==1 and c.sounding.notice!="","Out of order")
  for bearing in s.pair:
   c.sounding.choose(c,names.find(bearing))
   c.tap(c.row(2).get_center())
   await process_frame
   var data=JSON.parse_string(JSON.stringify(a.world.snapshot()))
   check(Director.valid_save(data),"Round trip")
   a.world.restore(data)
  check(Lore.stage(a,s)==3 and c.sounding.meshes.size()==names.size()+1,"Hidden contact")
  check(c.sounding.meshes.back().mesh.get_surface_count()>0,"Landmark mesh")
  check(c.sounding.actions(c).size()==4,"Answer choices")
  writable=false;c.sounding.action(c,2);writable=true
  check(Lore.stage(a,s)==3,"Rollback ending")
  var pending:Dictionary=a.world.snapshot()
  for choice in [0,1]:
   c.tap(c.row(2+choice).get_center())
   check(Lore.stage(a,s)==4+choice and c.sounding.actions(c).size()==2,"Permanent ending")
   check(Lore.record(f,s,s.site,1-choice)!="","No repeat")
   await process_frame
   c.end_sounding()
   if choice==0:a.world.restore(pending)
   c.start_sounding()
   check(c.sounding.plan.echoes.back().kind=="memory","Revisit")
  c.end_sounding()
  check(Region.new(atlas,s.id).echoes.size()==names.size(),"No change to shared plan")
  check(f.autopilot.mark_sector==s.sector and a.route==-1,"No wild region in autopilot")
 check(a.world.beacons.size()==8,"Complete set")
 print("beacons: ",unique.size()," wild regions, both endings, ",failures.size()," failures")
 f.queue_free();c.queue_free()
 await process_frame
 quit(int(not failures.is_empty()))
