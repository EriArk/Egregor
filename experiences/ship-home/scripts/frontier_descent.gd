# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Island-only flight controls. The prepared route never builds the terrain
## index. A preview is disposable and cannot reserve a ship, move a marker,
## spend fuel or change the free-flight anchor recorded on entry.
const Ground=preload("frontier_ground.gd")
const GroundFX=preload("frontier_groundfx.gd")
const Downwash=preload("frontier_downwash.gd")
const Clearing=preload("ground/clearing.gd")
const Skids=preload("frontier_skids.gd")
const Sight=preload("frontier_reticle.gd")
const L=preload("game_language.gd")
const CENTRE:=Vector2(30.,-48.)
const LIFT_TIME:=4.2
const MIN_RANGE:=28.
const MAX_RANGE:=138.
const SPEED:=23.
const TURN_RATE:=1.44
const GOLDEN_ANGLE:=2.39996323
const LOCAL_STEPS:=160
const INLAND_START:=60.
const STEPS:=512
const REASONS:={
 "grade":"Too steep for the landing gear","water":"Water under the hull",
 "unsupported":"A foot is off the edge","reserved":"Keep the harbour clear",
 "obstruction":"Obstacle in the flight path","clearance":"Too little room under the hull",
 "access":"Boarding lift blocked","wildlife":"Keep the lookout clear"}
var path:=preload("frontier_landpath.gd").new()
var aiming:=false
var rising:=false
var returning:=false
var pad_spawn:Vector3
var pad_gate:Vector3
var site:Dictionary
var ground:Ground
var view:Sight
var legs:Skids
var groundfx:GroundFX
var wash:Downwash
var heading:=0.
var target:=Vector2.ZERO
var distance:=46.
var warning:=0.
var _inland:=-1
var _sample_order:=PackedVector2Array()
var _survey:Clearing
var seeking:=-1:
 set(value):
  seeking=value
  if value<0:
   _inland=-1
   _survey=null
   _sample_order.clear()
var seed_xz:Vector2
var seed_yaw:=0.
var tried:=false
var old_pose:Transform3D
var old_fov:float
var mouse:int
var active_finger:=-1
var held:=""
var drag:=Vector2.ZERO
var waiting:=false
var last_height:=0.
var turning:=0.
var alt_turn:=false

static func t(msg:String)->String:return L.t(msg,"frontier-descent")

func applied()->bool:return legs!=null

func can_pick(v)->bool:
 if v.ride or v.film or v.room or v.recording.watching or v.entry.kind!="island" or aiming or rising or applied():return false
 return not v.visiting or v.local().distance_squared_to(v.shore.gate)<=16.

func open(v)->bool:
 if not can_pick(v):return false
 abort_pointer()
 var shore=v.shore
 ground=Ground.new()
 if not ground.build(shore.terrain,v.entry):
  ground=null;v.notify(t("Surface scan unavailable"));return false
 v.close_menu()
 var ship=v.ship
 var w=ship.walker
 alt_turn=false
 if ship.prompts.bindings:
  var slots:Array=ship.prompts.bindings.slots[0]
  # If Q or E now moves the ship or starts a search, use the player's
  # previous/next pair. The stick is independent of keyboard remaps.
  alt_turn=slots.find(KEY_Q) in [0,1,2,3,4,16] or slots.find(KEY_E) in [0,1,2,3,4,16]
 ship.prompts.clear_world();ship.prompts.actions([])
 w.stop_maneuvers();w.walking=false;w.stationary=true
 mouse=Input.mouse_mode
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 old_pose=shore.lens.transform;old_fov=shore.lens.fov
 shore.hull.hide()
 view=Sight.new();shore.add_child(view);view.build(shore.hull.industrial)
 aiming=true;waiting=true;warning=0.;tried=false;distance=46.
 v.decay=0.;v.message=""
 shore.lens.make_current()
 aim(v,CENTRE+Vector2(-8.,12.),0.)
 if not site.ok:assist()
 last_height=site.center.y
 oversee(v,0.)
 shore.lens.reset_physics_interpolation()
 return true

func abort_pointer()->void:
 active_finger=-1;held="";turning=0.;drag=Vector2.ZERO

func discard(keep_path:=false)->void:
 abort_pointer()
 if not keep_path:path.clear()
 if is_instance_valid(groundfx):groundfx.stop()
 if is_instance_valid(view):view.free()
 view=null;ground=null
 aiming=false;seeking=-1

func cancel(v)->void:
 if not aiming:return
 discard()
 v.shore.hull.show()
 v.shore.lens.transform=old_pose;v.shore.lens.fov=old_fov
 if v.visiting:
  var w=v.ship.walker
  w.walking=true;w.stationary=false;w.require_neutral=true
  w.camera.make_current()
 else:v.shore.lens.reset_physics_interpolation()
 if DisplayServer.get_name()!="headless":Input.mouse_mode=mouse
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.ship.foot.reset()
 v.panel.reset()

func inspect(v,xz:Vector2,yaw:float)->Dictionary:
 var pose:=ground.query(xz,yaw,v.shore.hull.industrial)
 if pose.ok and v.shore.overlook and v.shore.Overlook.reserved(xz,Ground.Airspace.REACH):
  pose.ok=false;pose.reason="wildlife"
 return pose

func aim(v,xz:Vector2,yaw:float)->void:
 if not aiming or not xz.is_finite() or not is_finite(yaw):return
 var bounds:=ground.bounds()
 target=xz.clamp(bounds.position,bounds.end)
 heading=wrapf(yaw,-PI,PI)
 site=inspect(v,target,heading)
 view.aim(site,Traits.current(v.ship))
 seeking=-1;tried=false;warning=0.

func assist()->void:
 # Stop at the first suitable patch. Try small corrections first. Scanning
 # never accepts a position for the player or blocks the main thread.
 if not aiming or seeking>=0:return
 seeking=0;tried=false;warning=0.
 seed_xz=target;seed_yaw=heading

func _search_radius(i:int,bounds:Rect2)->float:
 var span:=float(i)/STEPS
 return 4.+sqrt(span)*(46.+span*minf(190.,bounds.size.length()*.5))

func _island_sample(i:int,width:float)->Vector2:
 var a:=float(i)*GOLDEN_ANGLE
 return CENTRE+Vector2.from_angle(a)*sqrt(float((i*89)%347)/347.)*width*.44

# Far from the centre the next island sample may be all the way across
# the bay. After local corrections, try the same poses nearest first.
func _order_samples(width:float,until:int)->bool:
 while _sample_order.size()<STEPS-LOCAL_STEPS:
  if Time.get_ticks_usec()>=until:return false
  var i:=LOCAL_STEPS+_sample_order.size()
  _sample_order.append(Vector2(_island_sample(i,width).distance_squared_to(seed_xz),i))
 _sample_order.sort()
 return true

# Only refine an already viable distant proposal. Stop before its
# distance so this extra arc cannot displace a nearer clearing. A true
# result ends the slice (busy or found); otherwise recheck the original.
func _probe_inland(v,bounds:Rect2,reach:float,until:int)->bool:
 var inward:=seed_xz.direction_to(CENTRE)
 while _inland<48:
  var radius:=INLAND_START+_inland*3.
  if radius>=reach:break
  if Time.get_ticks_usec()>=until:return true
  var angle:=wrapf(float(_inland)*GOLDEN_ANGLE,-PI,PI)*.5
  var xz:=seed_xz+inward.rotated(angle)*radius
  var yaw:=wrapf(seed_yaw+(STEPS+_inland)*.437,-PI,PI)
  _inland+=1
  if bounds.has_point(xz) and inspect(v,xz,yaw).ok:
   aim(v,xz,yaw);return true
 return false

func search(v)->void:
 if not aiming or seeking<0:return
 var remaining:=Time.get_ticks_usec()+1150
 var bounds:=ground.bounds()
 if not bounds.has_area():
  seeking=-1;tried=true;return
 while seeking>=0 and Time.get_ticks_usec()<remaining:
  var i:=seeking
  var xz:Vector2
  var yaw:float
  if i<STEPS:
   if i<LOCAL_STEPS:
    xz=seed_xz+Vector2.from_angle(float(i)*GOLDEN_ANGLE)*_search_radius(i,bounds)
   else:
    var width:=minf(bounds.size.x,bounds.size.y)
    if i==LOCAL_STEPS and _inland<0 and seed_xz.distance_to(CENTRE)>_search_radius(i,bounds):
     if not _order_samples(width,remaining):return
    if not _sample_order.is_empty():i=int(_sample_order[i-LOCAL_STEPS].y)
    xz=_island_sample(i,width)
    if _inland>=0 and _probe_inland(v,bounds,seed_xz.distance_to(xz),remaining):return
   yaw=seed_yaw if i<70 else wrapf(seed_yaw+i*.437,-PI,PI)
   if not bounds.has_point(xz) or Clearing.reserved(v.shore,xz):
    _inland=-1;seeking+=1;continue
  else:
   if not _survey:
    _sample_order.clear()
    _survey=Clearing.new(bounds,v.shore,seed_xz,seed_yaw)
   if i==STEPS and not _survey.prepare(ground,v.shore,remaining):return
   xz=_survey.position(i-STEPS)
   if not xz.is_finite():
    seeking=-1;tried=true;return
   yaw=_survey.heading(i-STEPS)
  if inspect(v,xz,yaw).ok:
   if _inland<0 and not _sample_order.is_empty() and seed_xz.distance_to(xz)>INLAND_START:
    _inland=0;continue
   aim(v,xz,yaw);return
  _inland=-1;seeking+=1

func motion()->Vector2:
 return Input.get_vector("walk_left","walk_right","walk_forward","walk_back",.20)

func steer()->float:
 var rotation:=Input.get_axis("field_prev","field_next") if alt_turn else Input.get_axis("rotate_left","rotate_right")
 return clampf(rotation+Input.get_axis("look_left","look_right")+turning,-1.,1.)

func tick(v,dt:float)->void:
 var step:=minf(dt,.09)
 warning=maxf(0.,warning-dt)
 var move:=motion()
 var yaw:=steer()
 var zoom:=clampf(Input.get_axis("previous_item","next_item")+Input.get_axis("look_up","look_down"),-1.,1.)
 if waiting and move.is_zero_approx() and is_zero_approx(yaw) and is_zero_approx(zoom):waiting=false
 if not waiting:
  distance=clampf(distance+zoom*step*55.,MIN_RANGE,MAX_RANGE)
  var speed:=SPEED*clampf(distance/46.,.60,2.1)*(2.15 if (Input.is_action_pressed("walk_run") or (InputMap.has_action("run_key") and Input.is_action_pressed("run_key"))) else 1.)
  var shift:=move*step*speed+drag
  if not shift.is_zero_approx() or not is_zero_approx(yaw):
   aim(v,target+shift,heading-yaw*step*TURN_RATE)
 drag=Vector2.ZERO
 if seeking>=0:search(v)
 if seeking<0:path.survey(v.shore,ground,site,dt)
 else:path.clear()
 view.tick(dt)
 oversee(v,step)

func oversee(v,dt:float)->void:
 var lens:Camera3D=v.shore.lens
 var at:Vector3=site.center
 last_height=lerpf(last_height,at.y,1.-exp(-dt*14.))
 at.y=last_height+1.9
 lens.fov=49.
 lens.position=at+Vector3(0.,.951,.309)*distance
 lens.look_at(at+v.ORIGIN)

func accept(v)->bool:
 if not aiming:return false
 # Always query again on confirmation. The visible preview has no authority.
 if seeking>=0 or not site.get("ok",false):
  warning=.8
  if v.ship.sound:v.ship.sound.cue("warn",-15.)
  return false
 var pose:=inspect(v,target,heading)
 if not pose.ok:
  site=pose;view.aim(site,Traits.current(v.ship));warning=.8;return false
 var kit:=Skids.new()
 v.shore.add_child(kit)
 if not kit.build(v.shore.hull,pose):
  kit.free();site.ok=false;site.reason="access";view.aim(site,Traits.current(v.ship));warning=.8
  return false
 path.survey(v.shore,ground,pose,0.,true)
 legs=kit;site=pose
 wash=Downwash.new()
 legs.add_child(wash)
 wash.build(v,ground)
 discard(true)
 groundfx=GroundFX.new();legs.add_child(groundfx)
 var shore=v.shore
 pad_spawn=shore.spawn;pad_gate=shore.gate
 shore.spawn=pose.spawn;shore.gate=pose.gate;shore.away=true
 var w=v.ship.walker
 if v.visiting:w.sit()
 w.stationary=true;w.walking=false
 v.visiting=false;v.elapsed=0.;v.decay=0.
 shore.hull.show();shore.lens.make_current()
 pose_hull(v,0.)
 shore.hull.reset_physics_interpolation();shore.lens.reset_physics_interpolation()
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 if DisplayServer.get_name()!="headless":Input.mouse_mode=mouse
 return true

func settle(v)->void:
 var hull=v.shore.hull
 hull.transform=Transform3D(Basis(Vector3.UP,site.yaw),site.hull)
 hull.set_propulsion(1.,0.)
 legs.tick(1.)
 if wash:wash.tick(1.,false)
 if groundfx:groundfx.settle()
 v.shore.ground_light(site,0.,1.)

func near_ship(v)->bool:
 return v.visiting and applied() and not rising and v.local().distance_squared_to(v.shore.gate)<=16.

func return_to_pad(v)->void:
 if not near_ship(v):return
 v.close_menu()
 returning=true
 takeoff(v)

func depart(v)->void:
 if not returning:
  v.finish(false);return
 # Same island, same visit and same orbit. Release the field kit and
 # restore the berth before starting its ordinary approach camera.
 var shore=v.shore
 discard()
 legs.free();legs=null
 shore.clear_ground_light()
 shore.gate=pad_gate;shore.spawn=pad_spawn;shore.away=false
 shore.hull.basis=Basis.IDENTITY
 v.guide="";v.decay=0.;v.elapsed=0.
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.descent=v.Descent.new()
 v.approach()
 shore.hull.reset_physics_interpolation()
 shore.lens.reset_physics_interpolation()
 v.ship.sound.cue("approach",-10.)

func takeoff(v)->void:
 if not applied() or not v.visiting or rising:return
 rising=true;v.elapsed=0.;v.decay=0.
 var w=v.ship.walker
 w.stop_maneuvers();w.sit();w.walking=false;w.stationary=true
 v.visiting=false
 v.shore.lens.make_current()
 pose_hull(v,1.)
 v.shore.lens.reset_physics_interpolation()
 v.ship.prompts.clear_world();v.ship.prompts.actions([])

func pose_hull(v,progress:float)->void:
 var hull=v.shore.hull
 var lens:Camera3D=v.shore.lens
 var dock:=smoothstep(0.,1.,progress)
 # Touch down before lowering the ramp. Only vertical travel has swept
 # clearance. The supporting terrain is never flattened to fit the hull.
 var height:=28.*(1.-smoothstep(.02,.86,progress))
 var frame:=Basis(Vector3.UP,site.yaw)
 hull.transform=Transform3D(frame,site.hull+Vector3.UP*height)
 hull.set_propulsion(dock,.62*(1.-dock))
 legs.tick(dock)
 if wash:wash.tick(progress,rising)
 v.shore.ground_light(site,height,dock)
 var offset:=Vector3(-17.,24.,37.).lerp(Vector3(15.,9.,19.),dock)
 lens.position=hull.position+frame*offset
 lens.fov=lerpf(55.,60.,dock)
 lens.look_at(v.ORIGIN+hull.position+frame*Vector3(1.4,-1.5,-1.5))
 if groundfx:groundfx.pose(v,progress)
