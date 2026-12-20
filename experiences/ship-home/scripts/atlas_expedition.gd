# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Off-grid flight. The dispatcher's last safe coordinates remain the return
## anchor. Atlas IDs are never port indices, berths, cargo or network IDs.
const Chart=preload("atlas_catalog.gd")
const Plan=preload("atlas_region_plan.gd")
const Shape=preload("atlas_echo_mesh.gd")
const R=preload("egregore_regions.gd")
const Wire=preload("shared_flight.gd")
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
var bounds:Array[float]=[]
var following:=false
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

func blocker(f,id:int)->String:
 var a=f.avionics
 var home=f.get_parent()
 if not chart or id<0 or id>=chart.positions.size():return "Select an atlas region"
 if moving():return "Passage in progress"
 if id==region:return "Already here"
 if chart.ports.has(id) and (region<0 or id!=a.sector):return "Return to the jump network first"
 if id==a.sector and region>=0 and not f.remote_helm:return ""
 if f.remote_helm or home.crew.bridge.guest or home.crew.roster.size()>1:return "Solo helm required outside the network"
 if f.mode not in [f.Mode.FLYING,f.Mode.BERTH] or a.transit>0 or a.charge>0:return "Wait for the manoeuvre"
 if a.raid.block()!="":return a.raid.block()
 if f.autopilot.active():return "Disengage autopilot first"
 if a.deployed:return "Stow hardpoints first"
 var issue:String=f.launch_blocker()
 if issue!="":return issue
 if not a.enabled[4]:return "Power shift drive"
 if not chart.ports.has(id) and a.fuel<a.JUMP_COST:return "Need %d fuel · Return passage is free"%int(a.JUMP_COST)
 return ""

func request(f,catalog:Chart,id:int)->bool:
 var a=f.avionics
 chart=catalog
 if moving() and id==a.sector and target!=id:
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
 if not chart.ports.has(id):a.fuel-=a.JUMP_COST
 if (not a.save_campaign.is_valid() or not a.save_campaign.call()) and not chart.ports.has(id):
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
 if not a.world.whole(data.get("region"),-1,Chart.SETTLED+Chart.WILD-1) or not a.world.whole(data.get("target"),-1,Chart.SETTLED+Chart.WILD-1):return
 var here:=int(data.region)
 var dest:=int(data.target)
 if here<0 and dest<0:return
 if here>=0 and here<R.NAMES.size():return
 var retracing:bool=data.get("reversing")==true and dest==a.sector
 if dest>=0 and dest<R.NAMES.size() and ((here<0 and not retracing) or dest!=a.sector):return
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

func clear(f)->void:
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
 trace.clear();reversing=false
 selected=0;elapsed=0.;plan=null;chart=null;following=false;bounds.clear()

func transit(f)->void:
 var shell=f.passage
 if not shell.visible:
  shell.ink.set_shader_parameter("departure_axis",Vector3.FORWARD)
  shell.ink.set_shader_parameter("departure",chart.colour(region if region>=0 else f.avionics.sector))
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
   build(f)
   model.hide()
  if cover<.99 and model and plan_matches(target):
   model.transform=Transform3D(Basis.looking_at(-ARRIVE.normalized()),ARRIVE).inverse()
   model.show()

func plan_matches(id:int)->bool:return plan!=null and plan.id==id

func arrive(f)->void:
 var a=f.avionics
 if chart.ports.has(target):
  clear(f);f.sync_view()
  a.say("Back in "+a.SECTORS[a.sector]+" · "+str(a.CATALOG[f.autopilot.nearest_service(f)].name))
 else:
  region=target;target=-1;selected=0;point=ARRIVE
  if not plan_matches(region):build(f)
  trace.clear();f.passage.hide();f.passage.covered=false;f.passage.reflection=0.
  f.attitude=Basis.looking_at(vector(f).normalized())
  f.velocity=Vector3.ZERO;f.throttle=0.;f.stick=Vector2.ZERO
  model.show();view(f);a.say(chart.title(region)+" · Atlas for return")
 if not a.save_campaign.is_valid() or not a.save_campaign.call():a.say("Save failed · Retry from Home")

func build(f)->void:
 if model:model.hide();model.queue_free()
 var id:=target if moving() else region
 plan=Plan.new(chart,id)
 selected=clampi(selected,0,plan.echoes.size()-1)
 bounds.clear()
 model=Node3D.new();model.name="AtlasFlight"
 f.get_parent().add_child(model)
 var material:=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 for e in plan.echoes:
  if e.kind=="island":
   var land:Dictionary=e.land
   var ground:MeshInstance3D=f.coast.build(model,e.p,land.radius,land.radius*.74,land.angle,land.form)
   ground.get_parent().basis=Basis(Vector3.UP,e.turn)*Basis(Vector3.FORWARD,e.tilt)
   Plan.Biome.new(e.key,land.form).bind(ground.mesh,null)
   f.coast.plant_shore(ground,land.radius,land.angle,land.form)
   bounds.append(land.radius*3.17+12.)
   continue
  if e.kind=="station":
   outer_port(f.art,e)
   bounds.append(143.)
   continue
  var mesh:=MeshInstance3D.new()
  mesh.name=e.label
  mesh.mesh=Shape.new().build(e,f.coast)
  mesh.basis=Basis(Vector3.UP,e.turn)*Basis(Vector3.FORWARD,e.tilt)
  mesh.position=e.p;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  mesh.material_override=material
  model.add_child(mesh)
  var box:=mesh.mesh.get_aabb()
  bounds.append(box.get_center().length()+box.size.length()*.5+12.)
 f.get_parent().walker.pilot_camera.far=72000.
 f.art.field_streams.visit(id,chart.positions[id],plan.echoes[0].tint)
 f.hide()

# A distant settlement has a visible exterior but no working berth yet.
# One object per signal keeps the index shared by rendering and avoidance.
func outer_port(art,e:Dictionary)->void:
 var hub:=Node3D.new()
 model.add_child(hub);hub.name="OuterPort";hub.position=e.p;hub.rotation.y=e.turn
 var ceramic:=Color("d9ddcf")
 var frame:=Color("354454")
 var trim:=Color("c58e57")
 var light:=Color("98ecec")
 var stripe:Color=e.tint
 art.cylinder(hub,Vector3.ZERO,12,152,frame)
 for side in [-1.,1.]:
  art.cylinder(hub,Vector3.UP*side*66.,19,19,ceramic,12. if side>0 else 22.)
  art.cylinder(hub,Vector3.UP*side*79.,9,8,trim)
  art.beam(hub,Vector3.UP*side*78.,Vector3.UP*side*111.,1.6,ceramic)
  art.beam(hub,Vector3.UP*side*110.,Vector3.UP*side*113.,1.9,stripe,true)
 for deck in [-1.,0.,1.]:
  var y:float=deck*30.
  var radius:=78. if deck==0 else 58.
  art.cylinder(hub,Vector3.UP*y,21,14,ceramic)
  art.scope_arc(hub,Vector3.UP*y,21.1,0,TAU,light,1.)
  var ring:Array[Vector3]=[]
  for i in 73:
   var angle:=TAU*i/72.
   ring.append(Vector3(sin(angle)*radius,y,cos(angle)*radius))
  art.tube(hub,ring,5.,frame)
  art.scope_arc(hub,Vector3.UP*(y+4.3),radius+2.,0,TAU,stripe,.65)
  for i in 12:
   var bay:=Node3D.new()
   hub.add_child(bay);bay.rotation.y=TAU*i/12.;bay.position.y=y
   if i%2==0:
    art.box(bay,Vector3(0,0,radius*.5),Vector3(5,6,radius),frame)
    if deck!=0:
     art.beam(bay,Vector3(0,0,radius),Vector3(0,-y,78),2.,trim)
   var mid:=Vector3(0,0,radius)
   art.box(bay,mid,Vector3(19,13,14),ceramic)
   art.box(bay,mid+Vector3(0,0,7),Vector3(20,8,2),frame)
   for pane in [-1.,1.]:
    art.box(bay,mid+Vector3(pane*5.,1,8.2),Vector3(8,1.35,.6),light,false,true)
   art.box(bay,mid+Vector3(0,7,0),Vector3(12,1.4,10),trim if i%2 else frame)
 art.batch_static(hub)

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

func operate(f)->void:
 if moving():return
 if not following and holding(f):cycle(f);return
 following=not following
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
 a.advance_power(dt)
 if following and (brake or not axes.is_zero_approx() or absf(roll)+absf(power)>.01 or not strafe.is_zero_approx() or absf(f.throttle)>.01):
  following=false;a.cruise=false
 if following and not a.enabled[0]:
  following=false;a.cruise=false;a.say("Power thrusters")
 if following:
  var axis:=vector(f).normalized()
  var span:=vector(f).length()-bounds[selected]-55.
  a.cruise=span>140. and a.fuel>=1. and a.enabled[4]
  if span<=1:
   following=false;f.velocity=Vector3.ZERO;a.cruise=false;a.say("Holding position · "+title())
  else:
   var velocity:=minf(R.CRUISE_SPEED if a.cruise else 22.,sqrt(24.*span))
   f.velocity=f.velocity.move_toward(axis*velocity*a.drive_output(),dt*32.)
   if absf(axis.y)<.9999:f.attitude=f.attitude.slerp(Basis.looking_at(axis),minf(1.,dt*2.)).orthonormalized()
 else:f.manual_drive(dt,axes,roll,power,strafe,brake)
 if a.cruise:
  a.fuel=maxf(0.,a.fuel-dt*a.cruise_burn(1. if following else f.throttle))
  if a.fuel<1.:a.cruise=false
 var next:Vector3=point+f.velocity*dt
 if next.length()>R.FLIGHT_RADIUS or blocked(point,next):
  following=false;f.velocity=Vector3.ZERO;f.throttle=0.;a.cruise=false;a.boost=0.
  a.say("Hold · Steer clear or select another signal")
 else:point=next
 view(f)
