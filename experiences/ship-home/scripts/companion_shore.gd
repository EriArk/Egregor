# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A visual passenger on walkable shores only. Query the same support and
## clearance as the pilot but never add a body, area, target or scan ID.
## All coordinates are in the local physics world, independent of region.
var site:=-1
var assigned:=false
var staying:=false
var anchor:=Vector3.INF
var goal:=Vector3.INF
var time_to_probe:=0.
var jam:=0.
var rest:=0.
var speed:=Vector3.ZERO
var airborne:=true
var normal:=Vector3.UP
var pointed:=false
var look_ahead:=0.
var hero
var nav
var query:PhysicsRayQueryParameters3D
var floor_query:PhysicsRayQueryParameters3D

static func available(h)->bool:
 if not h.outside or not h.viewing_exterior or h.harbour.active or h.visit_berth()<0:return false
 if h.eva.active or h.rover.driving or h.fighter.active or h.fold_space:return false
 return h.flight.mode==h.flight.Mode.BERTH and not h.ferry.Line.travelling(h.flight.avionics.world.passage)

func enter(h,link):
 hero=h;nav=link.travel
 site=h.visit_berth();assigned=false;staying=false
 pointed=false;look_ahead=0.
 speed=Vector3.ZERO;jam=0.;rest=.0;time_to_probe=0.
 goal=Vector3.INF;anchor=Vector3.INF
 var mask:int=h.flight.WALK_LAYER|h.Exterior.HULL_COLLISION
 link.fox.rig.feelers.bind(mask,h.walker.get_rid())
 query=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,mask,[h.walker.get_rid()])
 floor_query=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,mask,[h.walker.get_rid()])
 for piece in link.fox.find_children("*","GeometryInstance3D",true,false):piece.layers=1
 link.fox.hide()
 link.at_nest=false;link.at_helm=false;link.rail.hide()
 link.approached(false)
 nav.speed=Vector3.ZERO;nav.drop=0.;nav.on_pad=false
 nav.time_to_turn=0.;nav.settle=0.
 link.fox.rig.deck=link.fox.rig.FREE;normal=Vector3.UP
 link.fox.rig.ground=0.;link.fox.rig.prepare=0.;link.fox.rig.slope=normal
 link.fox.rest=0.;link.fox.lift=1.;link.fox.tilt=0.
 link.fox.reach=0.;link.fox.happy=0.

func leave(link):
 site=-1;assigned=false;staying=false
 for piece in link.fox.find_children("*","GeometryInstance3D",true,false):piece.layers=hero.Exterior.CABIN_LAYER
 link.fox.hide()
 nav.reset();link.at_nest=true

func clear_between(a:Vector3,b:Vector3)->bool:
 if a.distance_squared_to(b)<.001:return true
 query.from=a;query.to=b
 return hero.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func can_fly(a:Vector3,b:Vector3)->bool:
 var side:Vector3=Vector3.UP.cross(b-a).normalized()*.203
 for d in [Vector3.UP*.043,Vector3.UP*.416,Vector3.UP*.196+side,Vector3.UP*.196-side]:
  if not clear_between(a+d,b+d):return false
 return true

func surface(p:Vector3)->Vector3:
 floor_query.from=p+Vector3.UP*1.122
 floor_query.to=p-Vector3.UP*.966
 var contact:Dictionary=hero.get_world_3d().direct_space_state.intersect_ray(floor_query)
 if contact.is_empty() or contact.normal.y<.828:return Vector3.INF
 return contact.position+Vector3.UP*.007

func footing(p:Vector3)->bool:
 # Levitate above uneven rock or the lip of a pond. Planted tips need
 # contact all around the head and a clear arc for the next step.
 var gradient:=Vector3.ZERO
 for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
  var corner:=surface(p+direction*.206)
  if not corner.is_finite() or absf(corner.y-p.y)>.031:return false
  gradient+=direction*(corner.y-p.y)
 normal=(Vector3.UP-gradient/.412).normalized()
 return true

func at_side(foot:Vector3,right:Vector3,avoid:bool)->Vector3:
 var ahead:=Vector3.UP.cross(right)
 var side:=-1. if avoid else 1.
 var lead:=-.748 if avoid else .264
 for offset in [right*side*.957+ahead*lead,-right*side*.962+ahead*lead,-ahead*.972+right*.572,-ahead*.952-right*.536]:
  var tile:=surface(foot+offset)
  if not tile.is_finite() or absf(tile.y-foot.y)>.673:continue
  if clear_between(foot+Vector3.UP*.603,tile+Vector3.UP*.431) and can_fly(foot+Vector3.UP*.387,tile+Vector3.UP*.374):return tile
 return Vector3.INF

func facing()->Vector3:
 var right:Vector3=hero.walker.camera.global_basis.x
 right.y=0.
 return right.normalized()

func occluded(p:Vector3)->bool:
 var camera:Camera3D=hero.walker.camera
 for d in [Vector3.ZERO,Vector3.UP*.24,Vector3.DOWN*.216,camera.global_basis.x*.246,-camera.global_basis.x*.246]:
  var point:Vector3=p+Vector3.UP*.205+d
  if camera.is_position_in_frustum(point) and clear_between(camera.global_position,point):return false
 return true

func catch_up(foot:Vector3,right:Vector3)->Vector3:
 # Lost behind cover. Find an unseen stretch of trail leading to the
 # player. Probe only after prolonged obstruction and at low frequency.
 var back:=right.cross(Vector3.UP)
 for distance in [1.37,2.92,4.19]:
  for angle in [.0,-.52,.52,-1.174,1.174]:
   var ground:=surface(foot+back.rotated(Vector3.UP,angle)*distance)
   if not ground.is_finite() or absf(ground.y-foot.y)>.66:continue
   var p:=ground+Vector3.UP*.433
   if occluded(p) and can_fly(p,foot+Vector3.UP*.477):return p
 return Vector3.INF

func withdraw(link):
 assigned=false;link.fox.hide()
 anchor=Vector3.INF;goal=Vector3.INF;rest=.0;jam=.0;speed=Vector3.ZERO
 time_to_probe=0.

func hands_busy()->bool:
 var w=hero.walker
 return hero.kit.slot!=0 or w.field_aiming or hero.kit.held or hero.kit.charging or w.melee_time>0. or w.motor.crouched or hero.fishing.phase!=hero.fishing.Phase.AWAY or hero.mine.active or hero.garden.active or hero.foot.wheel

func tick(dt:float,link):
 var w=hero.walker
 var fox=link.fox
 var foot:Vector3=w.global_position
 var gap:float=foot.distance_to(fox.global_position)
 # Release contact on parkour, a fast dash, a leap or a moving platform.
 # There is no ground search through floors in an unfamiliar gravity field.
 if hero.riding or w.parkour.mode!="" or w.motor.gait in ["bullet_jump","jetpack"] or absf(w.field_gravity-1.)>.19 or w.diving or w.vitals.health<=0:
  if assigned:withdraw(link)
  return
 var away:=hands_busy()
 if link.memory.option_for("order")=="wait":
  if not assigned:return
  staying=true;look_ahead=0.;fox.reach=0.
  fox.rest=move_toward(fox.rest,.7,dt*.91)
  nav.face(dt,foot+Vector3.UP*1.18,.0)
  fox.rig.slope=fox.basis.orthonormalized().transposed()*normal
  fox.animate(dt)
  return
 if staying:staying=false;time_to_probe=0.;speed=Vector3.ZERO
 var right:=facing()
 time_to_probe-=dt
 if time_to_probe<=0.:
  time_to_probe=.094 if w.is_moving or away else .225
  var still:bool=not away and assigned and gap<1.43 and gap>.678 and not w.is_moving and Vector2(foot.x-fox.position.x,foot.z-fox.position.z).length()>.61
  if still:
   var at:=surface(fox.global_position)
   if at.is_finite() and absf(at.y-foot.y)<.62:anchor=at
   else:anchor=Vector3.INF
  else:anchor=Vector3.INF
  if not anchor.is_finite():anchor=at_side(foot,right,away)
  if not anchor.is_finite():
   if assigned and gap>2.61 and occluded(fox.global_position):withdraw(link)
   return
  if not assigned:
   if not w.is_on_floor():return
   # Begin near the lift, just above the first clear footprint.
   fox.global_position=anchor+Vector3.UP*.418
   fox.rotation=Vector3(0.,atan2(foot.x-anchor.x,foot.z-anchor.z),0.)
   fox.rig.started=false;fox.lift=1.;fox.rest=0.
   fox.show();assigned=true;gap=1.;speed=Vector3.ZERO
  var gap_xz:=Vector2(foot.x-fox.position.x,foot.z-fox.position.z).length()
  var plant:bool=w.is_on_floor() and gap_xz<1.58 and not away and w.velocity.length_squared()<1.47 and footing(anchor)
  if plant:rest+=.11
  else:rest=.0
  airborne=rest<.274
  var target:=anchor if not airborne else anchor+Vector3.UP*(.186 if away else .437)
  if can_fly(fox.global_position,target):
   goal=target;jam=0.
  elif can_fly(fox.global_position,fox.global_position+Vector3.UP*.456) and can_fly(fox.global_position+Vector3.UP*.456,target):
   goal=fox.global_position+Vector3.UP*.456
  else:
   goal=fox.global_position;speed=Vector3.ZERO;jam+=.12
   if jam>.39 and gap>1.581 and occluded(fox.global_position) and occluded(target):
    fox.global_position=target;fox.rig.started=false;jam=0.
   elif jam>.8 and gap>3. and occluded(fox.global_position):
    var behind:=catch_up(foot,right)
    time_to_probe=.34
    if not behind.is_finite():
     goal=Vector3.INF
    else:
     fox.global_position=behind;fox.rig.started=false
     fox.lift=1.;jam=0.;airborne=true;rest=.0
     goal=behind;time_to_probe=.0
 if not assigned or not goal.is_finite():return
 var path:Vector3=goal-fox.global_position
 var max_speed:=clampf(1.8+gap*1.36,1.85,8.6) if airborne else .346
 if absf(path.y)>.042:max_speed=maxf(1.26,max_speed)
 var desired:=path.normalized()*minf(max_speed,path.length()*6.)
 speed=speed.move_toward(desired,dt*(16.2 if airborne else 7.))
 if speed.dot(path)<.0:speed=Vector3.ZERO
 var stride:=speed*dt
 if stride.length_squared()>=path.length_squared():stride=path
 if stride.length_squared()>.00005 and not can_fly(fox.global_position,fox.global_position+stride):
  time_to_probe=0.;speed=Vector3.ZERO;return
 fox.global_position+=stride
 var lift:=clampf(maxf(absf(fox.position.y-goal.y)*4.,.0),.0,1.)
 fox.lift=move_toward(fox.lift,1. if airborne else lift,dt*3.64)
 fox.rest=move_toward(fox.rest,.0,dt*1.57)
 fox.tilt=sin(fox.clock*1.86)*.051
 var contacts:int=fox.rig.presses
 nav.speed=speed
 # A single invitation at rest, pointing at the actual next turn. A
 # scanner, a job or a crouch interrupts it without calling the pilot back.
 var gps=hero.beacons
 if not pointed and gps.pointing_pier and not away and not w.is_moving and gap<1.7 and w.is_on_floor():
  look_ahead=2.23;pointed=true
 if away or not gps.pointing_pier:look_ahead=0.
 var showing:bool=look_ahead>0. and gps.marker.is_finite()
 var aim:=foot+Vector3.UP*1.22
 if showing:
  look_ahead=maxf(.0,look_ahead-dt)
  aim=gps.marker+Vector3.UP*.47
  nav.watch=aim
 nav.face(dt,aim,.8)
 fox.rig.slope=fox.basis.orthonormalized().transposed()*normal
 fox.rig.prepare=0.;fox.rig.ground=0.
 if not airborne and anchor.is_finite():
  var surface_y:=anchor.y-.007-normal.dot((fox.position-anchor)*Vector3(1.,0.,1.))/normal.y
  var clearance:=maxf(.0,fox.position.y-surface_y)
  fox.rig.ground=-clearance/fox.UNIT
  fox.rig.prepare=1.-smoothstep(.03,.35,clearance)
 if showing or fox.reach>0.:nav.point(dt,showing and look_ahead<1.92)
 fox.animate(dt)
 if not away and fox.rig.on_deck and contacts!=fox.rig.presses:link.motor.play_cue("step")
