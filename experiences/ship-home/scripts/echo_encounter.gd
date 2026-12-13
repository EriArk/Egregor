# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Optional, local island encounter. All points are relative to Flight's moving frame.
const Combat=preload("res://addons/avatar/character_combat.gd")
const FX=preload("res://scripts/echo_fx.gd")
const Pools=preload("res://addons/avatar/character_vitals.gd")
const RADIUS:=21.0
const WARNING_TIME:=1.45
const BLAST:=1.95
class Echo:
 var visual:Node3D
 var warning:MeshInstance3D
 var pools:=Pools.new()
 var state:=Combat.new(pools)
 var elder:=false
 var delay:=0.
 var warning_left:=0.
 var phase:=0.
 var anchor:=Vector3.ZERO
 var hurt:=0.
 var amount:=0

var ship
var pilot:ShipWalker
var moves:Combat
var fx:=FX.new()
var gate:Node3D
var foes:Array[Echo]=[]
var site:=-1
var spots:Array[Vector3]=[]
var started:=false
var wave:=0
var intermission:=0.
var rest:=0.
var clock:=0.
var hit_flash:=0.
var hurt_flash:=0.
var next_trail:=0.
var plunge:Dictionary={}
var recovering:=false
var stage_pending:=0

func setup(scene) -> void:
 ship=scene;pilot=ship.walker;moves=Combat.new(pilot.vitals)
 ship.flight.add_child(self);ship.add_child(fx)
 pilot.shield_pulse.connect(func():fx.veil(pilot,FX.ICE))
 pilot.suit_impact.connect(func():hurt_flash=.27;fx.veil(pilot,FX.HOT))
 pilot.vitals.defeated.connect(_defeated)

func _defeated() -> void:
 clear_wave();moves.reset();hurt_flash=0;cancel_plunge()

func cancel_plunge() -> void:
 plunge.clear();pilot.diving=false

func clear_wave() -> void:
 for foe in foes:
  foe.visual.queue_free();foe.warning.queue_free()
 foes.clear();started=false;wave=0;intermission=0
 if is_instance_valid(gate):gate.visible=true

func leave() -> void:
 if not pilot:return
 clear_wave();cancel_plunge()
 if is_instance_valid(gate):gate.queue_free()
 position=Vector3.ZERO;gate=null;spots.clear();site=-1;stage_pending=0;rest=0
 moves.reset();hit_flash=0;hurt_flash=0;recovering=false
 for child in fx.get_children():
  if child is AudioStreamPlayer:child.stop()
  else:child.queue_free()

func enter(berth:int) -> void:
 leave()
 if berth<0:return
 var world=ship.flight.Regions
 if not world.ISLANDS.has(world.BERTH_CONTACT[berth]):return
 site=berth;stage_pending=2

func floor_at(point:Vector3) -> Vector3:
 var ray:=PhysicsRayQueryParameters3D.create(to_global(point+Vector3.UP*9),to_global(point-Vector3.UP*8),ship.flight.WALK_LAYER)
 var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
 if hit.is_empty() or hit.normal.y<.86 or not hit.collider.is_in_group(&"island_ground"):return Vector3.INF
 return to_local(hit.position)

func find_clearing() -> void:
 stage_pending=0
 var berth:Vector3=ship.flight.BERTHS[site]+Vector3.UP*ship.flight.GROUND_Y
 # Search further inland first. Steep rim islands have a level approach apron.
 for i in 64:
  var turn:=(i+site*3)%16
  var angle:float=.10+turn*.087 if i<16 else (-.64+turn*.17)
  if i>=48:angle=PI*.5+turn*PI/15.
  var radius:float=27+turn%3*3 if i<16 else (21 if i<32 else (17 if i<48 else 15.5))
  var offset:=Vector3(sin(angle),0,-cos(angle))*radius
  var here:=floor_at(berth+offset)
  if not here.is_finite() or here.y<berth.y-.42 or here.y>berth.y+4:continue
  if ship.flight.island_depots.has(site) and here.distance_to(ship.flight.island_depots[site])<12:continue
  spots.clear()
  for j in 8:
   var pos:=floor_at(here+offset.normalized().rotated(Vector3.UP,j*PI/4)*5.4)
   if not pos.is_finite() or pos.y<berth.y-.46 or absf(pos.y-here.y)>2.2 or pos.distance_to(berth)<11:continue
   if not ship.kit.obstruction(to_global(here+Vector3.UP),to_global(pos+Vector3.UP)).is_empty():continue
   spots.append(pos)
  if spots.size()< (5 if i<32 else 3):continue
  position=here
  for j in spots.size():spots[j]-=here
  gate=fx.sigil(self,true);gate.position=Vector3.UP*1.32
  fx.part(gate,"ring",Vector3.DOWN*1.04,Vector3(.85,.38,.85),FX.ICE)
  return

func close_to_gate() -> bool:
 return gate!=null and not started and rest<=0 and pilot.global_position.distance_to(global_position)<3.45 and ship.kit.available()

func open() -> void:
 if not close_to_gate():return
 started=true;gate.hide()
 if ship.kit.slot not in [3,4]:ship.kit.select_slot(3)
 ship.notify("Echo rift   ·   Evade the red circles")
 spawn()

func spawn() -> void:
 wave+=1
 for i in (2 if wave==1 else 3):
  var foe:=Echo.new()
  foe.elder=wave==2 and i==0
  foe.pools.configure(105 if foe.elder else 48,10 if foe.elder else 0,32 if foe.elder else 0)
  foe.visual=fx.sigil(self,false,foe.elder)
  foe.warning=fx.part(self,"ring",Vector3.ZERO,Vector3.ONE,FX.HOT)
  foe.warning.hide()
  var index:=i*2+wave-1 if spots.size()>=5 else i+wave-1
  foe.anchor=spots[index%spots.size()]+Vector3.UP*1.1
  foe.visual.position=foe.anchor
  foe.phase=i*TAU/3;foe.delay=1.2+i*1.25
  foes.append(foe)
  fx.burst(foe.visual.global_position,FX.VIOLET)

func _face(node:Node3D) -> void:
 var target:=pilot.global_position
 target.y=node.global_position.y
 if node.global_position.distance_squared_to(target)>.001:node.look_at(target,Vector3.UP,true)

func step(dt:float) -> void:
 # Sector activation and collision transforms commit at the next physics boundary.
 if stage_pending>0:
  stage_pending-=1
  if stage_pending==0:find_clearing()
 clock+=dt;moves.step(dt)
 hurt_flash=maxf(0,hurt_flash-dt);hit_flash=maxf(0,hit_flash-dt)
 rest=maxf(0,rest-dt)
 if pilot.can_explore():
  movement(dt)
 if not ship.kit.available():
  if pilot.diving:cancel_plunge()
  return
 if not plunge.is_empty() and pilot.is_on_floor():
  var effect:=plunge.duplicate();cancel_plunge()
  area(effect,4.5,FX.GOLD)
 if not gate:return
 if not started:
  gate.visible=rest<=0
  if gate.visible:
   gate.position.y=1.3+.1*sin(clock*2.1);_face(gate)
   gate.rotation.z=sin(clock)*.12
  return
 var dock:Vector3=ship.flight.to_global(ship.flight.landing_point(site)+Vector3.UP*ship.flight.GROUND_Y)
 if pilot.global_position.distance_to(global_position)>RADIUS or pilot.global_position.distance_to(dock)<9.:
  clear_wave();ship.notify("Left the echo rift");return
 if foes.is_empty():
  if wave<2:
   intermission+=dt
   if intermission>=1.35:intermission=0;spawn()
  else:
   clear_wave();rest=14;gate.hide();pilot.vitals.refill();fx.veil(pilot,FX.ICE);fx.cue("clear")
   ship.notify("Rift cleared   ·   Suit restored")
  return
 for foe in foes:
  foe.state.step(dt);foe.hurt=maxf(0.,foe.hurt-dt)
  if foe.state.frozen>0:continue
  foe.phase+=dt
  _face(foe.visual)
  if foe.warning_left>0:
   foe.warning_left=maxf(0,foe.warning_left-dt)
   foe.warning.scale=Vector3(BLAST,.65+foe.warning_left,BLAST)
   if foe.warning_left<=0:
    detonate(foe)
    if not started:return
   continue
  var pos:=foe.visual.position
  var goal:=to_local(pilot.global_position)+Vector3.UP*1.03
  var dir:=pos.direction_to(goal);dir.y=0
  var gap:=pos.distance_to(goal)
  var shift:=dir*clampf(gap-(2.4 if foe.elder else 1.6),-.7,1.85)+dir.cross(Vector3.UP)*sin(foe.phase*1.3)*.72
  var candidate:=pos+shift*dt
  var ground:=floor_at(candidate)
  if not ground.is_finite():
   ground=pos-Vector3.UP*1.03;candidate=pos
  candidate.y=lerpf(pos.y,ground.y+1.03+.16*sin(foe.phase*2.2),minf(dt*5,1))
  if ship.kit.obstruction(to_global(pos),to_global(candidate+shift*.23)).is_empty():foe.visual.position=candidate
  foe.delay-=dt
  if foe.delay<=0 and gap<11 and pilot.is_on_floor() and clear_path(foe):
   foe.warning.position=to_local(pilot.global_position)+Vector3.UP*.11
   foe.warning.visible=true;foe.warning_left=WARNING_TIME;fx.cue("warn")

func detonate(foe:Echo) -> void:
 var origin:=foe.warning.global_position
 foe.warning.hide();foe.delay=2.85 if foe.elder else 4.2
 fx.ripple(origin,BLAST,FX.HOT);fx.thread(foe.visual.global_position,origin,FX.HOT,true)
 var offset:=pilot.global_position-origin
 if offset.y>.66 or Vector2(offset.x,offset.z).length()>BLAST or moves.evade>0 or not clear_path(foe):return
 pilot.damage(33 if foe.elder else 21)

func movement(dt:float) -> void:
 var motor=pilot.motor
 if motor.started_mobility==&"roll":moves.evade=.34
 var gait:String="glide" if motor.gliding else motor.gait
 var feet:=pilot.global_position+Vector3.UP*.13
 if motor.started_mobility in [&"bullet_jump",&"air_step"]:fx.ripple(feet,.93,FX.ICE)
 if gait in ["slide","roll","glide","jetpack","bullet_jump"]:
  next_trail-=dt
  if next_trail<=0:
   next_trail=.095
   fx.ripple(feet,.24 if gait=="slide" else .39,FX.GOLD if gait=="jetpack" else FX.ICE,.22)
 if recovering and pilot.shield_delay<=0:fx.veil(pilot,FX.ICE)
 recovering=pilot.shield_delay>0 and pilot.vitals.shield<pilot.vitals.max_shield

func clear_path(foe:Echo) -> bool:
 return ship.kit.obstruction(pilot.global_position+Vector3.UP*.94,foe.visual.global_position).is_empty()

func focus_target(distance:float,angle:float) -> Echo:
 var best:Echo
 var score:=-INF
 var camera:=pilot.camera
 for foe in foes:
  if foe.pools.health<=0:continue
  var to:=foe.visual.global_position-camera.global_position
  if pilot.global_position.distance_to(foe.visual.global_position)>distance:continue
  var dot:float=-camera.global_basis.z.dot(to.normalized())
  if dot<cos(angle) or dot<=score or not clear_path(foe):continue
  if not ship.kit.obstruction(camera.global_position,foe.visual.global_position).is_empty():continue
  best=foe;score=dot
 return best

func apply(foe:Echo,effect:Dictionary) -> void:
 var lost:=foe.state.receive(effect)
 if lost<=0:return
 foe.hurt=.54;foe.amount=roundi(lost);hit_flash=.17
 var point:=foe.visual.global_position
 if effect.move==&"prism":fx.cue("mark")
 elif effect.move not in [&"arc",&"frost"]:fx.cue("hit")
 fx.burst(point,FX.ICE if foe.pools.shield>0 else FX.GOLD,5)
 if foe.pools.health>0:return
 fx.ripple(point,1.04,FX.VIOLET)
 foes.erase(foe);foe.visual.queue_free();foe.warning.queue_free()
 pilot.vitals.restore(&"mana",4)

func action(move:StringName) -> Dictionary:
 var problem:=moves.blocked(move)
 if not problem.is_empty():
  if problem!="Recovering":ship.notify(problem)
  return {}
 var effect:=moves.begin(move)
 if Combat.MOVES[move].has("energy"):pilot.energy_delay=1.5
 return effect

func ranged(move:StringName,endpoint:Vector3) -> bool:
 var effect:=action(move)
 if effect.is_empty():return false
 var foe:=focus_target(26 if move==&"surge" else 18,.115 if ship.prompts.gamepad else .081)
 var start:=pilot.global_position+Vector3.UP*.95+pilot.camera.global_basis.x*.25
 var tone:=FX.VIOLET if move==&"prism" else (FX.ICE if move==&"surge" else FX.GOLD)
 if foe:
  endpoint=foe.visual.global_position
  apply(foe,effect)
 else:
  var hit:Dictionary=ship.kit.obstruction(start,endpoint)
  if not hit.is_empty():endpoint=hit.position
 fx.thread(start,endpoint,tone,move==&"prism")
 return true

func area(effect:Dictionary,radius:float,tone:Color) -> void:
 fx.ripple(pilot.global_position+Vector3.UP*.16,radius,tone,.52)
 fx.ripple(pilot.global_position+Vector3.UP*.58,radius*.83,tone,.46)
 for foe in foes.duplicate():
  if pilot.global_position.distance_to(foe.visual.global_position)<radius and clear_path(foe):apply(foe,effect)

func magic(index:int) -> void:
 if not ship.kit.available():return
 var first:=focus_target(20,.65) if index==2 else null
 if index==2 and not first:ship.notify("Arc   ·   Face a rift echo");return
 var effect:=action(&"arc" if index==2 else &"frost")
 if effect.is_empty():return
 fx.cue("frost" if index==3 else "arc")
 if index==3:
  area(effect,8,FX.ICE)
  for foe in foes:
   if foe.state.frozen>0:
    foe.warning.hide();foe.warning_left=0;foe.delay=1.
    fx.ripple(foe.visual.global_position,.85,FX.ICE)
  return
 var origin:=pilot.global_position+Vector3.UP
 var point:=first.visual.global_position
 fx.thread(origin,point,FX.VIOLET,true);apply(first,effect)
 for foe in foes.duplicate():
  var target:Vector3=foe.visual.global_position
  if foe!=first and point.distance_to(target)<8.5 and ship.kit.obstruction(point,target).is_empty():
   fx.thread(point,target,FX.VIOLET,true);apply(foe,effect)

func melee(heavy:bool) -> void:
 if pilot.diving:return
 var falling:bool=ship.kit.available() and not pilot.is_on_floor()
 var effect:=action(&"fall" if falling else (&"breaker" if heavy else &"crescent"))
 if effect.is_empty():return
 if falling:
  plunge=effect;pilot.diving=true;return
 pilot.melee_time=.28
 if pilot.motion:pilot.motion.action("Punch_Cross" if heavy or effect.step==2 else "Punch_Jab")
 var wide:bool=heavy or effect.step==3
 var point:=pilot.global_position+Vector3.UP*.83
 var forward:Vector3=-pilot.camera.global_basis.z
 fx.sweep(point,pilot.yaw,wide,effect.step==2)
 for foe in foes.duplicate():
  var delta:Vector3=foe.visual.global_position-point
  if delta.length()<(3. if wide else 2.2) and (wide or forward.dot(delta.normalized())>.15) and clear_path(foe):apply(foe,effect)
 if ship.outside and ship.hare.is_visible_in_tree() and ship.hare.animal.visible:
  var offset:Vector3=ship.hare.animal.global_position-point
  if offset.length()<2 and forward.dot(offset)>0:ship.hare.spook()
