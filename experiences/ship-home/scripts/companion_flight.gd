# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Navigation only for a small non-blocking cabin companion. All steering
## is in metres in the hull frame. Lost companions can catch up only
## while occluded at both ends. Never move the captain or the platform.
const Art=preload("interior.gd")
const Model=preload("companion_model.gd")
const Port=preload("companion_cradle.gd")
const ABOVE:=1.056
const EXIT:=Vector3(1.247,.98,-.933)
const PANEL:=Vector3(1.068,.96,-4.898)
const HATCH:=Vector3(Art.LIFT.x,0.,Art.LIFT.y)
const RAIL:=Vector3(.424,.979,.147)
const RAMP:=Vector3(1.618,1.156,-2.501)
var ship
var model
var port
var speed:=Vector3.ZERO
var desired:=Vector3.ZERO
var time_to_turn:=0.
var blocked:=false
var on_pad:=false
var nav:=Vector3.ZERO
var wants_lift:=false
var watch:=Vector3.ZERO
var settle:=0.
var detour:=Vector3.INF
# Steering stays on the same plane so the two decks are never confused
# while her feet are planted. Render and interaction use the true height.
var drop:=0.
var pause_at_feet:=0.
var try_again:=0.
var probe_in:=0.
var soles_clear:=false
var out_of_reach:=0.
var walk_speed:=.342

func setup(h,body,cradle):
 ship=h;model=body;port=cradle
 reset()

func reset():
 model.rig.feelers.bind(Art.DECOR_LAYER|3,ship.walker.get_rid(),port)
 speed=Vector3.ZERO;blocked=false;on_pad=false
 settle=0.;wants_lift=false
 detour=Vector3.INF;time_to_turn=0.
 model.rig.started=false
 if port and port.is_inside_tree():perch(false)
 watch=Vector3.ZERO

func perch(dashboard:bool):
 drop=0.;pause_at_feet=0.;probe_in=0.;out_of_reach=0.;soles_clear=false
 model.position=PANEL if dashboard else port.position
 model.rotation=Vector3(0.,-.831 if dashboard else port.rotation.y,0.)
 model.rig.started=false
 model.rig.deck=model.rig.BRIDGE if dashboard else model.rig.NEST
 model.rig.ground=-.005 if dashboard else -.021
 model.rig.slope=Vector3.UP;model.rig.prepare=0.;model.rig.brace=0.
 speed=Vector3.ZERO
 model.rest=.79 if dashboard else 1.;model.lift=0.
 model.reach=0.;model.awake=0.;model.tilt=.0;model.focus=Vector2.ZERO
 model.animate(.016)
 on_pad=true

func free_space(a:Vector3,b:Vector3)->bool:
 if a.distance_squared_to(b)<.001:return true
 var ray:=PhysicsRayQueryParameters3D.create(a+Vector3.UP*.218,b+Vector3.UP*.218,Art.DECOR_LAYER|3,[ship.walker.get_rid()])
 var space:PhysicsDirectSpaceState3D=ship.get_world_3d().direct_space_state
 var across:=(b-a).cross(Vector3.UP).normalized()*.132
 for offset in [Vector3.ZERO,across,-across,Vector3.UP*.16,Vector3.DOWN*.19]:
  ray.from=a+Vector3.UP*.218+offset
  ray.to=b+Vector3.UP*.218+offset
  if not space.intersect_ray(ray).is_empty():return false
 return true

func steer(goal:Vector3)->Vector3:
 var here:Vector3=model.position
 blocked=false
 if free_space(here,goal):detour=Vector3.INF;return goal
 var best:=INF
 var winner:=here
 var deck:=Art.LOWER_Y if here.y<0. else .0
 var points:=[Vector3(-1.688,ABOVE,-.314),Vector3(.0,ABOVE,.528),Vector3(1.873,ABOVE,-.562),
 Vector3(.0,ABOVE,-2.35),RAMP,Vector3(-1.789,ABOVE,-2.496),Vector3(-2.755,ABOVE,1.79)]
 if detour.is_finite():points.push_front(detour-Vector3.UP*deck)
 if here.distance_to(goal)>.35:
  var lateral:=(goal-here).cross(Vector3.UP).normalized()*.796
  points.append(here.lerp(goal,.46)+lateral-Vector3.UP*deck)
  points.append(here.lerp(goal,.46)-lateral-Vector3.UP*deck)
 for raw in points:
  var via:Vector3=raw+Vector3.UP*deck
  var cost:=here.distance_to(via)+via.distance_to(goal)
  if via==detour:cost-=.3
  if cost>=best or via.distance_squared_to(here)<.029 or not free_space(here,via) or not free_space(via,goal):continue
  best=cost;winner=via
 blocked=not is_finite(best)
 detour=Vector3.INF if blocked else winner
 return winner

func shoulder()->Vector3:
 var w=ship.walker
 var y:float=(Art.LOWER_Y if w.position.y< -1. else .0)+ABOVE
 var right:Vector3=w.camera.global_basis.x
 right.y=0.;right=right.normalized()
 var forward:=Vector3.UP.cross(right)
 for s in [1.,-1.]:
  var p:Vector3=w.position+right*s*.818+forward*.233;p.y=y
  if p.y>.0:
   if not Art.inside_hull(Vector2(p.x,p.z),.599):continue
  elif Vector2(p.x,p.z-.55).length()>4.04:continue
  if free_space(Vector3(w.position.x,p.y,w.position.z),p):return p
 return model.position

func board()->bool:
 var spot:=shoulder()
 if spot.y>=0.:return false
 model.position=spot
 model.rotation=Vector3(.0,atan2(ship.walker.position.x-spot.x,ship.walker.position.z-spot.z),.0)
 model.rig.deck=model.rig.FREE
 model.lift=1.;model.rest=.0;model.rig.started=false;on_pad=false
 nav=spot;desired=spot
 model.animate(.016)
 return true

func landing_clear(location:Vector3)->bool:
 var spot:=Vector2(location.x,location.z)
 if spot.distance_squared_to(Art.LIFT)<1.46 or not Art.inside_hull(spot,.43):return false
 if location.y<0. and spot.distance_squared_to(ship.studio.EXIT_CENTER)<1.26:return false
 var floor_y:=.0 if location.y>.0 else Art.LOWER_Y
 var ground:=Vector3(location.x,floor_y,location.z)
 var space:PhysicsDirectSpaceState3D=ship.get_world_3d().direct_space_state
 var ray:=PhysicsRayQueryParameters3D.create(ground,ground,Art.DECOR_LAYER|3,[ship.walker.get_rid()])
 for offset in [Vector3.ZERO,Vector3.RIGHT*.225,Vector3.LEFT*.225,Vector3.FORWARD*.217,Vector3.BACK*.217]:
  ray.from=ground+Vector3.UP*1.366+offset
  ray.to=ground-Vector3.UP*.063+offset
  var contact:=space.intersect_ray(ray)
  if contact.is_empty() or absf(contact.position.y-floor_y)>.043 or contact.normal.y<.96:return false
 return true

func begin_stride():
 model.position.y+=drop

func end_stride(dt:float,can_land:bool,staying:bool):
 # Check the next footprint, not just the centre under the head. Never
 # step on a pallet, low stool, hatch or player-placed decoration.
 var old:=drop
 if can_land and not wants_lift and not blocked and absf(speed.y)<.1:
  var gap:float=Vector2(model.position.x-ship.walker.position.x,model.position.z-ship.walker.position.z).length()
  if gap<.54 or (not staying and gap>1.965) or speed.length()>.5:can_land=false
 else:can_land=false
 if can_land:
  probe_in-=dt
  if probe_in<=.0:
   soles_clear=landing_clear(model.position) and (speed.length_squared()<.018 or landing_clear(model.position+speed*.54))
   probe_in=.128 if speed.length_squared()>.025 else .43
  if soles_clear:pause_at_feet+=dt
  else:pause_at_feet=0.
 else:pause_at_feet=0.;probe_in=0.
 # The takeoff rail and aquarium hover pads are not at ABOVE.
 var plane:float=Art.LOWER_Y if model.position.y<0. else .0
 var feet:=maxf(.0,model.position.y-plane-.005)
 var target:=feet if pause_at_feet>.624 else 0.
 # The landing surface stays under the feet while the head compresses.
 # Begin spreading the arms before the motor stops, easing the last 18 cm.
 var remaining:=maxf(0.,feet-drop)
 var descent:=clampf(remaining*6.8,.125,1.85)
 drop=move_toward(drop,target,dt*(descent if target>0. else 2.628))
 model.rig.prepare=0.;model.rig.ground=0.
 if not on_pad:model.rig.deck=model.rig.FREE
 if old>0. or drop>0.:
  model.position.y-=drop
  model.rig.ground=(plane-model.position.y)/Model.UNIT
  model.lift=smoothstep(.0,.277,feet-drop)
  if target>0.:model.rig.prepare=1.-smoothstep(.055,.523,feet-drop)

func hidden(p:Vector3)->bool:
 var camera:Camera3D=ship.get_viewport().get_camera_3d()
 if not camera:return false
 var eye:=camera.global_position
 var across:=camera.global_basis.x*.264
 for offset in [Vector3.ZERO,across,-across,Vector3.UP*.263,Vector3.DOWN*.25]:
  var check:Vector3=p+Vector3.UP*.218+offset
  if not camera.is_position_in_frustum(check):continue
  var ray:=PhysicsRayQueryParameters3D.create(eye,check,Art.DECOR_LAYER|3,[ship.walker.get_rid()])
  if ship.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return false
 return true

func recover(dt:float,retiring:bool)->bool:
 var captain:Vector3=ship.walker.position
 var lost:bool=(model.position.y<0. if retiring else (captain.y< -1.)!=(model.position.y<0.))
 if not (lost or blocked) or ship.lift_passage.active or absf(speed.y)>.2:
  out_of_reach=0.;return false
 out_of_reach+=dt;try_again-=dt
 if out_of_reach<1.32 or try_again>0.:return false
 try_again=.429
 if not hidden(model.position-Vector3.UP*drop):return false
 if retiring and hidden(port.position):
  perch(false)
  return true
 var y:=ABOVE+(.0 if retiring or captain.y> -1. else Art.LOWER_Y)
 var forward:Vector3=ship.walker.camera.global_basis.z
 forward.y=.0;forward=forward.normalized()
 var start:=Vector3(captain.x,y,captain.z)
 if retiring:start=EXIT
 for distance in [1.53,2.87,4.091]:
  for angle in [.0,.91,-.91,1.573,-1.573]:
   var p:Vector3=start+forward.rotated(Vector3.UP,angle)*distance
   if p.distance_to(start)<.7 or not Art.inside_hull(Vector2(p.x,p.z),.723):continue
   if y<.0 and Vector2(p.x,p.z-.55).length()>4.134:continue
   if not hidden(p) or not free_space(start,p):continue
   model.position=p;model.rig.started=false;model.lift=1.
   drop=0.;out_of_reach=0.;time_to_turn=0.;pause_at_feet=0.
   speed=Vector3.ZERO;detour=Vector3.INF;blocked=false
   return true
 return false

func at_lift()->Vector3:
 return ship.studio.lift.global_position+RAIL

func find_target(facts,guide:String,following:bool)->Vector3:
 var w=ship.walker
 watch=w.position+Vector3.UP*1.212;wants_lift=false
 var low:bool=w.position.y< -1.
 if not following and guide=="":
  nav=model.position;speed=Vector3.ZERO;time_to_turn=.0
  return model.position
 if ship.lift_passage.active and ship.lift_passage.gate==ship.studio.deck_gate and ship.lift_passage.occupied:
  wants_lift=true
  return at_lift()
 if low!=(model.position.y<.0):
  # A shortcut can put the captain below without sending the car.
  # Wait by the opening. Never travel through a closed deck.
  wants_lift=true
  return HATCH+RAIL+Vector3.UP*(Art.LOWER_Y if model.position.y<0. else .0)
 if guide!="":
  var id:String=facts.goal(guide)
  watch=facts.subject(id)
  if id=="lift":
   wants_lift=true
   return HATCH+Vector3(.649,ABOVE,-.394)+Vector3.UP*(Art.LOWER_Y if low else .0)
  if id in ship.studio.service.targets:
   var station:Vector3=watch
   var vec:=Vector3(-station.x,0.,.55-station.z).normalized()
   station.y=ABOVE+Art.LOWER_Y
   return station+vec*.557+Vector3.UP.cross(vec)*.297
  match id:
   "pilot":return Vector3(.641,ABOVE,-3.143)
   "tank":return ship.studio.aquarium.to_global(Vector3(-.52,.976,.953))
   "computer":return Vector3(-.985,1.019,-.892)
   _:return EXIT
 if Vector2(w.position.x-HATCH.x,w.position.z-HATCH.z).length()<.7:
  wants_lift=true
  return HATCH+RAIL+Vector3.UP*(Art.LOWER_Y if low else .0)
 var distance:float=Vector2(w.position.x-model.position.x,w.position.z-model.position.z).length()
 if distance<1.38 and distance>.569 and not w.is_moving:return model.position
 return shoulder()

func move(dt:float,goal:Vector3,free:bool=false):
 var here:Vector3=model.position
 time_to_turn-=dt
 if free or time_to_turn<=0. or desired.distance_squared_to(goal)>.457:
  desired=goal
  time_to_turn=.198
  nav=desired if free else steer(goal)
  if free:blocked=false
 var towards:=nav-here
 var limit:float=clampf(towards.length()*4.4,.0,2.04)
 if drop>.001:
  limit=minf(limit,walk_speed)
  if pause_at_feet<.1:limit=.0
 var proposed:=towards.normalized()*limit
 speed=speed.move_toward(proposed,dt*6.38)
 if blocked:speed=Vector3.ZERO
 elif speed.length_squared()*dt*dt>towards.length_squared():speed=towards/maxf(dt,.0001)
 model.position+=speed*dt
 if model.position.distance_squared_to(desired)<.018:settle+=dt
 else:settle=0.

func face(dt:float,at:Vector3,motion:float):
 var p:Vector3=at-model.position-Vector3.UP*.202
 var aim_now:Vector3=p.lerp(speed.normalized(),motion) if speed.length_squared()>.19 else p
 if Vector2(aim_now.x,aim_now.z).length()<.025:return
 var ahead:=atan2(aim_now.x,aim_now.z)
 model.rotation.y=lerp_angle(model.rotation.y,ahead,1.-exp(-dt*4.088))
 var toward:=atan2(p.x,p.z)
 model.focus=Vector2(clampf(wrapf(toward-model.rotation.y,-PI,PI),-1.,1.),clampf(p.y/maxf(.279,p.length())*2.027,-1.,1.))

func point(dt:float,yes:bool):
 if yes:
  model.rig.contact=model.to_local(watch)
  var pilot:Vector3=model.to_local(ship.walker.global_position)
  model.rig.audience=clampf(pilot.x*.23,-1.,1.)
  model.rig.pointing=true
 model.reach=move_toward(model.reach,1. if yes else .0,dt*2.119)
 if model.reach==.0:model.rig.pointing=false
