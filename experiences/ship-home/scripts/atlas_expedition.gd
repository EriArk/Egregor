# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Off-grid flight. The dispatcher's last safe coordinates remain the return
## anchor. Atlas IDs are never port indices, berths, cargo or network IDs.
const Chart=preload("atlas_catalog.gd")
const Plan=preload("atlas_region_plan.gd")
const Shape=preload("atlas_echo_mesh.gd")
const R=preload("egregore_regions.gd")
const Wire=preload("shared_flight.gd")
const Landscape=preload("biome_landscape.gd")
const Page=preload("atlas_paging.gd")
const Ports=preload("anchorages/port.gd")
const Coach=preload("timetabled/train.gd")
const Approach=preload("atlas_approach.gd")
const HOP:=4.0
const ARRIVE:=Vector3(0,320,1600)
var chart:Chart
var region:=-1
var pending:=-1
var target:=-1
var origin:=Vector3.ZERO
var point:=Vector3.ZERO
var selected:=0
var plan:Plan
var model:Node3D
var train:Coach
var checked_line:=false
var survey:Page
var dressing:Page
var projection:Shape
# Only one task at a time. Keep island survey accounting separate.
var worker:=-1
var projection_job:=-1
var current:=Thread.new()
var arrival:=preload("dial_maps.gd").new()
var rock_maps:Array[Resource]=[]
var map_jobs:Array[String]=[]
var staging_frame:=-1
var echo_material:StandardMaterial3D
var bounds:Array[float]=[]
var following:=false
var bends:=PackedVector3Array()
var elapsed:=0.
var hops:=0
var trace:=PackedVector3Array()
var reversing:=false
var far:=0.
var original:=Basis.IDENTITY

func away()->bool:return region>=0 or target>=0
func moving()->bool:return target>=0

static func legs(start:Vector3,end:Vector3)->int:
 return maxi(1,ceili(start.distance_to(end)/R.JUMP_RANGE))

# Use a reachable region near the next fix when possible. In an empty gap
# the drive must still stop and recharge at an intermediate field coordinate.
static func path(atlas:Chart,start:Vector3,end:Vector3)->PackedVector3Array:
 var route:=PackedVector3Array([start])
 var remaining:=legs(start,end)
 while remaining>1:
  var next:=start.lerp(end,1./remaining)
  var distance:=11.*11.
  for candidate in atlas.positions:
   var score:=next.distance_squared_to(candidate)
   if score>=distance or start.distance_to(candidate)>R.JUMP_RANGE:continue
   if candidate.distance_to(end)>(remaining-1)*R.JUMP_RANGE:continue
   route.append(candidate);distance=-1.;break
  if distance>0.:route.append(next)
  start=route[-1];remaining-=1
 route.append(end)
 return route

func eye(f)->Vector3:
 if moving():
  var at:=clampf(elapsed/HOP,0.,hops)
  var step:=mini(floori(at),hops-1)
  return trace[step].lerp(trace[step+1],smoothstep(.06,.94,at-step))
 if region>=0:return chart.positions[region]+point*R.MAP_SCALE
 return R.atlas_position(f.avionics.sector,f.location)

func destination(f)->Vector3:
 if chart.ports.has(target):return R.atlas_position(f.avionics.sector,f.location)
 return chart.positions[target]

func title()->String:
 if moving():return chart.title(target)
 return plan.echoes[selected].label if plan else ""

func line(f)->String:
 if moving():
  return "%s   ·   Jump %d / %d   ·   %d s"%[title(),mini(hops,1+floori(elapsed/HOP)),hops,ceili(hops*HOP-elapsed)]
 var hud=f.get_parent().instruments
 var atlas:String="↑" if hud.prompts.gamepad else (hud.prompts.bindings.caption(1,26) if hud.prompts.bindings else "R")
 return "%s   ·   %s  Target signal   ·   %s  Atlas / Return   ·   %d fuel"%[chart.title(region),hud.shortcut("target"),atlas,floori(f.avionics.fuel)]

func vector(f)->Vector3:
 if moving():return (destination(f)-origin).normalized()*1000.
 return plan.echoes[selected].p-point if plan else Vector3.FORWARD

func cost(f,id:int)->float:
 if chart and chart.ports.has(id):return 0.
 return 0. if f.get_parent().store.frontier.paid_for(id) else f.avionics.JUMP_COST

func blocker(f,id:int)->String:
 var a=f.avionics
 var home=f.get_parent()
 if not chart or id<0 or id>=chart.positions.size():return "Select an atlas region"
 if moving():return "Passage in progress"
 if id==region:return "Already here"
 if chart.ports.has(id) and (region<0 or id!=Chart.chart_id(a.sector)):return "Return to the jump network first"
 if id==Chart.chart_id(a.sector) and region>=0 and not f.remote_helm:return ""
 if f.remote_helm or home.crew.bridge.guest or home.crew.roster.size()>1:return "Solo helm required outside the network"
 if f.mode not in [f.Mode.FLYING,f.Mode.BERTH] or a.transit>0 or a.charge>0:return "Wait for the manoeuvre"
 if a.raid.block()!="":return a.raid.block()
 if f.autopilot.active():return "Disengage autopilot first"
 if a.deployed:return "Stow hardpoints first"
 var issue:String=f.launch_blocker()
 if issue!="":return issue
 if not a.enabled[4]:return "Power shift drive"
 if a.fuel<cost(f,id):return "Need %d fuel · Return passage is free"%int(a.JUMP_COST)
 return ""

func request(f,catalog:Chart,id:int)->bool:
 var a=f.avionics
 chart=catalog
 if moving() and id==Chart.chart_id(a.sector) and target!=id:
  origin=eye(f);target=id;elapsed=0.;reversing=true
  trace=path(chart,origin,destination(f));hops=trace.size()-1
  if not a.save_campaign.call():a.say("Save unavailable · Returning to network")
  return true
 var issue:=blocker(f,id)
 if issue!="":a.say(issue);return false
 if f.mode==f.Mode.BERTH:
  f.interact()
  if f.mode!=f.Mode.DEPARTING:return false
 pending=id
 return true

func departure(f,dt:float,manual:bool)->bool:
 var a=f.avionics
 if manual:
  pending=-1;a.say("Route cancelled · Manual helm");return false
 if f.mode==f.Mode.DEPARTING:return false
 var id:=pending
 var issue:=blocker(f,id)
 if issue!="" or f.mode!=f.Mode.FLYING:
  pending=-1;a.say(issue if issue!="" else "Launch first");return false
 if region<0 and a.mass_locked():
  var next:Vector3=f.location+Vector3.UP*dt*22.
  if f.hits_structure(f.location,next) or f.hits_island(next):
   pending=-1;a.say("Clear the overhead obstruction");return false
  f.location=next;f.velocity=Vector3.UP*22.;f.throttle=0.
  a.say("Clearing local mass · "+chart.title(id));a.advance(dt);f.sync_view();return true
 pending=-1
 origin=eye(f)
 if region<0:
  original=f.attitude
  far=f.get_parent().walker.pilot_camera.far
 target=id;elapsed=0.;reversing=false
 trace=path(chart,origin,destination(f));hops=trace.size()-1
 var previous:float=a.fuel
 var book=f.get_parent().store.frontier
 var ticket:bool=book.crew_pass(id)
 var stamp:int=0 if ticket else book.yards.ticket(id)
 var invitation:int=0 if ticket or stamp else book.passengers.ticket(id)
 a.fuel-=cost(f,id)
 # A launch pays its carrier in the very same write as the course.
 # A failed write leaves the retained ticket and the old balance together.
 var funded:bool=ticket and book.get(&"launches")!=null
 var saved:=false
 if funded:
  saved=book.launches.redeem(f.get_parent(),id,book.launches.active().get("serial",-1))
 else:
  if ticket:book.passage=false
  elif stamp:book.yards.records[book.yards.order]|=stamp
  elif invitation:book.passengers.used|=invitation
  saved=a.save_campaign.is_valid() and a.save_campaign.call()
 if not saved and (funded or not chart.ports.has(id)):
  if ticket and not funded:book.passage=true
  elif stamp:book.yards.records[book.yards.order]&=~stamp
  elif invitation:book.passengers.used&=~invitation
  target=-1;a.fuel=previous;a.say("Save failed · No fuel spent");return false
 following=false
 f.velocity=Vector3.ZERO;f.turn_rate=Vector3.ZERO;f.throttle=0.;a.boost=0.;a.cruise=false
 a.lock_id=-1;a.clear_ordnance()
 f.passage.hide()
 return true

func capture()->Dictionary:
 if not away():return {}
 return {"version":Chart.VERSION,"region":region,"point":Wire.coords(point),"selected":selected,
  "target":target,"origin":Wire.coords(origin),"elapsed":elapsed,"reversing":reversing}

func restore(f,data:Dictionary)->void:
 if data.get("version")!=Chart.VERSION or f.mode!=f.Mode.FLYING:return
 var a=f.avionics
 if not a.world.whole(data.get("region"),-1,Chart.size()-1) or not a.world.whole(data.get("target"),-1,Chart.size()-1):return
 var here:=int(data.region)
 var dest:=int(data.target)
 if here<0 and dest<0:return
 if Chart.sector_id(here)>=0:return
 var retracing:bool=data.get("reversing")==true and dest==Chart.chart_id(a.sector)
 if Chart.sector_id(dest)>=0 and ((here<0 and not retracing) or dest!=Chart.chart_id(a.sector)):return
 if not data.get("point") is Array or not data.get("origin") is Array:return
 for coords:Array in [data.point,data.origin]:
  if coords.size()!=3:return
  for n in coords:
   if not (n is float or n is int) or not is_finite(n):return
 if Wire.vector(data.point).length()>R.FLIGHT_RADIUS+.1:return
 if not data.get("elapsed") is float and not data.get("elapsed") is int:return
 if not is_finite(data.elapsed) or not a.world.whole(data.get("selected"),0,5):return
 chart=Chart.new()
 point=Wire.vector(data.point)
 origin=Wire.vector(data.origin)
 var start:Vector3=chart.positions[here]+point*R.MAP_SCALE if here>=0 else R.atlas_position(a.sector,f.location)
 if dest>=0 and not retracing and start.distance_to(origin)>.1:return
 if retracing and origin.length()>Chart.RADIUS+R.FLIGHT_RADIUS*R.MAP_SCALE+10.:return
 reversing=retracing
 region=here;target=dest;selected=int(data.selected)
 original=f.attitude;far=f.get_parent().walker.pilot_camera.far
 if moving():
  trace=path(chart,origin,destination(f));hops=trace.size()-1;elapsed=clampf(data.elapsed,0.,hops*HOP)
  transit(f)
 else:
  build(f)
  if blocked(point,point):point=ARRIVE
  view(f)

# Decode surface textures while the jump is covered. Keep the shared
# maps through connected jumps and release them back at the jump network.
func prepare_maps(blocking:=false)->void:
 if not map_jobs.is_empty() or rock_maps.size()==Landscape.MAPS.size():return
 for i in range(rock_maps.size(),Landscape.MAPS.size()):
  var path:=Landscape.TILES+str(Landscape.MAPS[i])+".res"
  if ResourceLoader.has_cached(path):rock_maps.append(load(path))
  elif ResourceLoader.load_threaded_request(path)==OK:
   map_jobs.append(path)
   # Bound contention and the work that a reversal has to drain. A direct
   # restore can still load all maps in parallel with synchronous geometry.
   if not blocking:return
  else:rock_maps.append(load(path))

func collect_maps(blocking:bool,drain_only:=false)->bool:
 if not drain_only:prepare_maps(blocking)
 while not map_jobs.is_empty():
  var path:=map_jobs[-1]
  if not blocking and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return false
  rock_maps.append(ResourceLoader.load_threaded_get(path))
  map_jobs.pop_back()
  if not drain_only:prepare_maps(blocking)
 return true

func _join_signal(blocking:bool)->bool:
 var job:=worker if worker>=0 else projection_job
 if job<0:return true
 if not blocking and not WorkerThreadPool.is_task_completed(job):return false
 WorkerThreadPool.wait_for_task_completion(job)
 worker=-1
 projection_job=-1
 return true

func stop_build()->void:
 if survey:survey.cancel.post()
 arrival.clear()
 collect_maps(true,true)
 if current.is_started():current.wait_to_finish()
 _join_signal(true)
 # The hidden island does not have a published bound yet. Drop it along
 # with its pending patches, leaving only complete signals in the model.
 if dressing and is_instance_valid(dressing.ground):dressing.ground.get_parent().free()
 dressing=null
 survey=null
 projection=null

# This car belongs to the timetable, not a second pilot or a chart signal.
# Only a landing can change serviced piers. Resolve the line once per lift-off.
func close_line()->void:
 if is_instance_valid(train):
  train.hide();train.queue_free()
 train=null
 checked_line=false

func traffic(f)->void:
 if moving() or not plan or not model or not model.visible:return
 if not checked_line:
  checked_line=true
  var book=f.get_parent().store.frontier
  for i in plan.echoes.size():
   var stops:Array[int]=book.connected(plan,i)
   if stops.is_empty():continue
   stops.push_front(i)
   var car:=Coach.new()
   model.add_child(car,false,Node.INTERNAL_MODE_BACK)
   if car.build(self,stops):train=car
   else:car.queue_free()
   break
 if train:
  var world=f.avionics.world
  train.tick(world.now+world.fraction,f.get_parent().walker.pilot_camera)

func clear(f)->void:
 close_line()
 stop_build()
 rock_maps.clear()
 if model:
  model.hide();model.queue_free();model=null
 if away():
  f.get_parent().walker.pilot_camera.far=far
  f.show();f.passage.hide();f.passage.reflection=0.;f.passage.covered=false
  f.last_location=Vector3.INF;f.last_attitude=Basis.IDENTITY;f.sky_sector=-1
  f.vista.sector=-1;f.art.field_streams.show()
  f.attitude=original;f.velocity=Vector3.ZERO;f.turn_rate=Vector3.ZERO;f.throttle=0.
  f.avionics.cruise=false;f.avionics.boost=0.
  f.art.field_stars.basis=original.transposed()
  f.art.sky_environment.sky_rotation=original.transposed().get_euler()
 region=-1;target=-1;pending=-1;point=Vector3.ZERO;origin=Vector3.ZERO
 trace.clear();bends.clear();reversing=false
 selected=0;elapsed=0.;plan=null;chart=null;following=false;bounds.clear()

func transit(f)->void:
 if train:close_line()
 var shell=f.passage
 if not shell.visible:
  shell.ink.set_shader_parameter("departure_axis",Vector3.FORWARD)
  shell.ink.set_shader_parameter("departure",chart.colour(region if region>=0 else Chart.chart_id(f.avionics.sector)))
  shell.ink.set_shader_parameter("arrival",chart.colour(target))
  shell.show()
 var progress:=elapsed/(hops*HOP)
 var cover:=smoothstep(0.,.85,elapsed)*(1.-smoothstep(hops*HOP-.8,hops*HOP,elapsed))
 shell.ink.set_shader_parameter("charge",1.-smoothstep(0.,.85,elapsed))
 shell.ink.set_shader_parameter("progress",progress)
 shell.ink.set_shader_parameter("elapsed",elapsed)
 shell.ink.set_shader_parameter("cover",cover)
 var wave:=pow(.5+.5*cos(TAU*elapsed/HOP),4.)
 var colour:=chart.colour(target)
 shell.ink.set_shader_parameter("arrival",colour.lightened(wave*.32))
 shell.reflection=(.22+.18*wave)*cover;shell.tint=colour
 shell.covered=cover>.99
 if elapsed>=.85:
  f.hide()
  if model:model.hide()
  if not chart.ports.has(target) and not plan_matches(target):
   if not plan or plan.id!=target:begin_region(f,target)
   # Multiple physics ticks can share a draw on a handheld.
   if Engine.get_process_frames()!=staging_frame:
    staging_frame=Engine.get_process_frames()
    build_next(f,false)
   model.hide()
  if cover<.99 and model and plan_matches(target):
   model.transform=Transform3D(Basis.looking_at(-ARRIVE.normalized()),ARRIVE).inverse()
   model.show()

func plan_matches(id:int)->bool:return plan!=null and plan.id==id and bounds.size()==plan.echoes.size() and not current.is_started()

func arrive(f)->void:
 var a=f.avionics
 if chart.ports.has(target):
  clear(f);f.sync_view()
  a.say("Back in "+a.SECTORS[a.sector]+" · "+str(a.CATALOG[f.autopilot.nearest_service(f)].name))
 else:
  region=target;target=-1;selected=0;point=ARRIVE
  if not plan_matches(region):build(f)
  selected=f.get_parent().store.frontier.bearing(region,plan.echoes)
  trace.clear();f.passage.hide();f.passage.covered=false;f.passage.reflection=0.
  f.attitude=Basis.looking_at(vector(f).normalized())
  f.velocity=Vector3.ZERO;f.throttle=0.;f.stick=Vector2.ZERO
  model.show();view(f);a.say(chart.title(region)+" · Atlas for return")
 if not a.save_campaign.is_valid() or not a.save_campaign.call():a.say("Save failed · Retry from Home")

func begin_region(f,id:int,blocking:=false)->void:
 close_line()
 stop_build()
 if model:model.hide();model.queue_free()
 plan=Plan.new(chart,id)
 prepare_maps(blocking)
 bounds.clear()
 model=Node3D.new();model.name="AtlasFlight"
 model.hide()
 f.get_parent().add_child(model)
 if not echo_material:
  echo_material=StandardMaterial3D.new()
  echo_material.vertex_color_use_as_albedo=true
  echo_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  echo_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 f.get_parent().walker.pilot_camera.far=72000.
 var weave:=preload("field_streams.gd")._weave.bind(id,chart.positions[id],plan.echoes[0].tint)
 if current.start(weave,Thread.PRIORITY_LOW)!=OK:
  f.art.field_streams.visit(id,chart.positions[id],plan.echoes[0].tint)
 f.hide()

# While the main thread dresses one island, the single worker may prepare
# the next signal. Keep at most one survey OR relic tool ahead of bounds.
func _queue_signal()->bool:
 if survey or projection:return false
 var index:=bounds.size()+int(dressing!=null)
 if index>=plan.echoes.size():return false
 var e:Dictionary=plan.echoes[index]
 match e.kind:
  "island":
   survey=Page.new()
   if survey.warm(e):
    # Known widths: skip the separate probe and directly measure the shelf.
    survey.start(e)
    worker=WorkerThreadPool.add_task(survey.scan,false,"Atlas coast")
   else:
    worker=WorkerThreadPool.add_task(survey.probe_job(e.land),false,"Atlas lattice")
   if worker<0:survey=null
  "relic":
   # As for the currents, populate a private SurfaceTool on the worker.
   # Commit the mesh and derive bounds on the main thread after joining.
   projection=Shape.new()
   projection.pen.begin(Mesh.PRIMITIVE_TRIANGLES)
   projection_job=WorkerThreadPool.add_task(projection._relic.bind(e.duplicate(true)),false,"Atlas relic")
   if projection_job<0:projection=null
 return worker>=0 or projection_job>=0

# The hidden model and bounds advance in signal order. A blocking handoff
# can finish any in-flight stage without repeating the previous stages.
func build_next(f,blocking:bool)->void:
 if bounds.size()==plan.echoes.size():
  if current.is_started() and (blocking or not current.is_alive()):
   f.art.field_streams.visit(plan.id,chart.positions[plan.id],plan.echoes[0].tint,current.wait_to_finish())
  return
 var e:Dictionary=plan.echoes[bounds.size()]
 if not blocking:
  collect_maps(false)
  # First-use model generation may have used this frame's upload budget.
  if dressing and survey and not survey.prepared:
   # The first-use lattice of the next island can finish while the
   # previous island is still sending patches. Warm only on the main
   # thread. Reuse the one worker slot after joining that exact lattice.
   var before:=Time.get_ticks_usec()
   var next:Dictionary=plan.echoes[bounds.size()+1]
   if survey.warm(next) and _join_signal(false):
    survey.start(next)
    worker=WorkerThreadPool.add_task(survey.scan,false,"Atlas coast")
    if worker<0:survey=null
   if Time.get_ticks_usec()-before>=Page.PATCH_US:return
  elif _queue_signal() and (not dressing or (survey and not survey.prepared)):return
 match e.kind:
  "island":
   if not dressing:
    if not survey:survey=Page.new()
    if not survey.prepared:
     if not blocking and not survey.warm(e):return
     if not _join_signal(blocking):return
     survey.start(e)
     if not blocking:
      worker=WorkerThreadPool.add_task(survey.scan,false,"Atlas coast")
      if worker>=0:return
     survey.measure()
    if not _join_signal(blocking) or not collect_maps(blocking):return
    dressing=survey
    survey=null
   if not dressing.upload(f.coast,model,blocking):return
   dressing.ground.get_parent().basis=Basis(Vector3.UP,e.turn)*Basis(Vector3.FORWARD,e.tilt)
   bounds.append(e.land.radius*3.17+12.)
   dressing=null
  "station":
   Ports.mount_distant(model,e)
   bounds.append(143.)
  _:
   if not _join_signal(blocking):return
   var mesh:=MeshInstance3D.new()
   mesh.name=e.label
   mesh.mesh=projection.pen.commit() if projection else Shape.new().build(e,f.coast)
   projection=null
   mesh.basis=Basis(Vector3.UP,e.turn)*Basis(Vector3.FORWARD,e.tilt)
   mesh.position=e.p;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   mesh.material_override=echo_material
   model.add_child(mesh)
   var box:=mesh.mesh.get_aabb()
   bounds.append(box.get_center().length()+box.size.length()*.5+12.)

func build(f)->void:
 var id:=target if moving() else region
 if not plan or plan.id!=id or plan_matches(id):begin_region(f,id,true)
 while not plan_matches(id):build_next(f,true)
 selected=clampi(selected,0,plan.echoes.size()-1)
 model.show()

func blocked(start:Vector3,end:Vector3)->bool:
 for i in bounds.size():
  var centre:Vector3=plan.echoes[i].p
  var closest:=Geometry3D.get_closest_point_to_segment(centre,start,end) if start!=end else start
  if closest.distance_squared_to(centre)<bounds[i]*bounds[i]:return true
 return false

func view(f)->void:
 var frame:Basis=f.attitude.transposed()
 model.transform=Transform3D(f.attitude,point).inverse()
 f.transform=Transform3D(f.attitude,f.location).inverse()
 f.art.field_stars.basis=frame
 f.art.sky_environment.sky_rotation=frame.get_euler()
 f.vista.visit(f.art,region,point,eye(f),plan.echoes[0].tint)
 f.art.sun.basis=frame*Basis.looking_at(eye(f).normalized(),Vector3.UP)
 f.art.field_stars.show()

func choose(f,index:int)->void:
 if following:
  f.avionics.cruise=false;f.velocity=Vector3.ZERO
 selected=index;following=false
 f.avionics.say(title())

func holding(f)->bool:
 return not moving() and plan!=null and vector(f).length()<=bounds[selected]+56.

func cycle(f)->void:
 if moving() or not plan:return
 choose(f,posmod(selected+1,plan.echoes.size()))

func aim(f)->void:
 if moving() or not plan:return
 var sight=preload("contact_sight.gd").cockpit(f,point)
 for i in plan.echoes.size():
  sight.consider(i,plan.echoes[i].p,bounds[i]*.4)
 if sight.best<0:f.avionics.say("No signal in sight");return
 if sight.best!=selected:choose(f,sight.best)
 else:f.avionics.say(title())

func prime_landing(f)->void:
 if arrival.complete() or moving() or not plan or selected<0 or selected>=bounds.size():return
 var near:bool=plan.echoes[selected].kind=="island" and vector(f).length()<=bounds[selected]+250.
 arrival.advance(near)

func can_land(f)->bool:
 return holding(f) and plan.echoes[selected].kind in ["island","station","relic","tear","knot"]

func command(f)->String:
 if moving():return ""
 if following:return "Manual helm"
 if not holding(f):return "Approach"
 return "Land" if can_land(f) else "Next signal"

func operate(f)->void:
 if moving():return
 if not following and holding(f):
  if can_land(f):f.get_parent().frontier.begin(f.get_parent())
  else:cycle(f)
  return
 following=not following
 if following:
  bends=Approach.course(point,plan.echoes,bounds,selected)
  f.velocity=Vector3.ZERO
 f.throttle=0.;f.avionics.cruise=false;f.avionics.boost=0.
 if not following:f.velocity=Vector3.ZERO

func tick(f,dt:float,axes:Vector2,roll:float,power:float,strafe:Vector2,brake:bool)->void:
 var a=f.avionics
 a.world.advance(dt,a.sector);a.reply_time=maxf(0.,a.reply_time-dt)
 if moving():
  elapsed+=dt
  if elapsed>=hops*HOP:arrive(f)
  else:transit(f)
  return
 prime_landing(f)
 a.advance_power(dt)
 if following and (brake or not axes.is_zero_approx() or absf(roll)+absf(power)>.01 or not strafe.is_zero_approx() or absf(f.throttle)>.01):
  following=false;a.cruise=false
 if following and not a.enabled[0]:
  following=false;a.cruise=false;a.say("Power thrusters")
 # Resolve this after all manual overrides and loss of thruster power.
 var covered:bool=following and f.get_parent().store.frontier.approach_paid(region*6+selected)
 if following:
  if not bends.is_empty() and point.distance_squared_to(bends[0])<1.:
   bends.remove_at(0)
   f.velocity=Vector3.ZERO
  var axis:=vector(f).normalized() if bends.is_empty() else point.direction_to(bends[0])
  var span:=vector(f).length()-bounds[selected]-Approach.STOP if bends.is_empty() else point.distance_to(bends[0])
  a.cruise=span>140. and (covered or a.fuel>=1.) and a.enabled[4]
  if span<=1. and bends.is_empty():
   following=false;f.velocity=Vector3.ZERO;a.cruise=false;a.say("Holding position · "+title())
  else:
   var velocity:=minf(R.CRUISE_SPEED if a.cruise else 22.,sqrt(24.*span))
   f.velocity=f.velocity.move_toward(axis*velocity*a.drive_output(),dt*32.)
   # No overshooting the tangent at low update rates.
   if f.velocity.length()*dt>=span:f.velocity=axis*(span/maxf(dt,.0001))
   if absf(axis.y)<.9999:f.attitude=f.attitude.slerp(Basis.looking_at(axis),minf(1.,dt*2.)).orthonormalized()
 else:f.manual_drive(dt,axes,roll,power,strafe,brake)
 if a.cruise and not covered:
  a.fuel=maxf(0.,a.fuel-dt*a.cruise_burn(1. if following else f.throttle))
  if a.fuel<1.:a.cruise=false
 var next:Vector3=point+f.velocity*dt
 if next.length()>R.FLIGHT_RADIUS or blocked(point,next):
  following=false;f.velocity=Vector3.ZERO;f.throttle=0.;a.cruise=false;a.boost=0.
  a.say("Hold · Steer clear or select another signal")
 else:point=next
 view(f)
 traffic(f)
