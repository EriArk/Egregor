# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Deeds = preload("pilot_deeds/deeds.gd")
const Channel=preload("res://scripts/field_channel.gd")
const Words=preload("game_language.gd")
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Island rifts and the shared, always active Crown Isle. All points are relative to Flight's moving frame.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const SpellView=preload("spell_view.gd")
var local_spell:Spell
var spell_time:=0.
var spell_views:={}
var guide:MeshInstance3D
var guide_kind:=-1
var fields:=Spell.Fields.new()
var traces:=preload("spell_garden_view.gd").new()
var next_echo:=0
var deeds = Deeds.Rift.new()
var watch:=preload("rift_watch/watch.gd").new()
var _paying:=false
var _settled:=false
const Bloom=preload("res://scripts/crown_bloom.gd")
const Flora=preload("res://scripts/crown_flora.gd")
const FenMoth=preload("res://scripts/fen_moth.gd")
var flora:=Flora.new()
var tracked:=0
var next_use:=0.
var retry_loot:=0.
const Combat=preload("res://addons/avatar/character_combat.gd")
const FX=preload("res://scripts/echo_fx.gd")
const Pools=preload("res://addons/avatar/character_vitals.gd")
const RADIUS:=21.0
const WARNING_TIME:=1.45
const BLAST:=1.95
class Echo:
 var id:=0
 var scout:=-1
 var bud:=false
 var blast:=0
 var visual:Node3D
 var warning:MeshInstance3D
 var pools:=Pools.new()
 var state:=Combat.new(pools)
 var elder:=false
 var delay:=0.
 var warning_left:=0.
 var phase:=0.
 var anchor:=Vector3.ZERO
 var gust_end:=Vector3.INF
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
 ship.flight.add_child(self);ship.add_child(fx);fx.sound=ship.sound
 pilot.shield_pulse.connect(func():fx.veil(pilot,FX.ICE))
 pilot.suit_impact.connect(func():hurt_flash=Traits.stagger(Traits.current(ship),.27);fx.veil(pilot,FX.HOT))
 pilot.vitals.defeated.connect(_defeated)

func _defeated() -> void:
 if watch.active():watch.rescue(self)
 deeds.clear()
 if not shared():clear_wave()
 moves.reset();hurt_flash=0;cancel_plunge()

func cancel_plunge() -> void:
 plunge.clear();pilot.diving=false

func clear_wave() -> void:
 watch.reset()
 _settled=false
 deeds.clear()
 local_spell=null;spell_time=0.
 fields.beds.clear();traces.clear()
 for view in spell_views.values():view.queue_free()
 spell_views.clear()
 clear_guide()
 for foe in foes:
  foe.visual.queue_free();foe.warning.queue_free()
 foes.clear();started=false;wave=0;intermission=0
 if is_instance_valid(gate):gate.visible=rest<=0

func leave() -> void:
 if not pilot:return
 watch.leave()
 tracked=0
 if on_crown():ship.region_session.garden.pending.clear()
 clear_wave();cancel_plunge()
 if is_instance_valid(gate):gate.queue_free()
 position=Vector3.ZERO;gate=null;spots.clear();site=-1;stage_pending=0;rest=0
 moves.reset();hit_flash=0;hurt_flash=0;recovering=false
 for child in fx.get_children():child.queue_free()

func enter(berth:int) -> void:
 leave()
 if berth<0 or berth==preload("nearshore/channel.gd").BERTH:return
 var world=ship.flight.Regions
 if not world.ISLANDS.has(world.BERTH_CONTACT[berth]):return
 site=berth
 if on_crown():
  position=ship.flight.BERTHS[site]+world.ISLAND_OFFSET
  next_use=0.;retry_loot=0.
 else:stage_pending=2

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
  if ship.flight.market and ship.flight.Regions.BERTH_CONTACT[site]==ship.flight.Regions.BAZAAR_CONTACT:
   var point:Vector2=Vector2(offset.x,offset.z)+ship.flight.coast.PAD_FROM_CENTER
   if ship.flight.coast.MARKET_PLOTS.any(func(area:Rect2):return area.grow(7.).has_point(point)):continue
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
  watch.mount(self)
  return

func close_to_gate() -> bool:
 return gate!=null and not started and rest<=0 and pilot.global_position.distance_to(global_position)<3.45 and ship.kit.available()

func open() -> void:
 if not close_to_gate():return
 if not _personal_kit() and ship.kit.slot not in [3,4,ship.kit.WAND]:ship.kit.select_slot(3)
 ship.notify("Echo rift   ·   Evade the red circles")
 if shared():link().rift.open_id+=1
 else:begin_wave()

func link():return ship.region_session.shore

func shared()->bool:
 return gate!=null and link().site==site and not link().lead.is_empty() and not on_crown()

func begin_wave():
 if started:return
 if watch.post and not watch.active():watch.post.hide()
 started=true;gate.hide();spawn()
 deeds.begin(self)

func dock_point()->Vector3:
 return ship.flight.to_global(ship.flight.landing_point(site)+Vector3.UP*ship.flight.GROUND_Y)

func active_here()->bool:
 return pilot.global_position.distance_to(global_position)<=RADIUS and pilot.global_position.distance_to(dock_point())>=9. and pilot.vitals.health>0

func reward() -> bool:
 if _paying or _settled or not started or not active_here():return false
 if not shared() and (wave!=2 or not foes.is_empty()):return false
 var escort:=watch.active()
 if escort and not watch.confirming(self):return false
 _paying=true
 var v=pilot.vitals
 var prior:=[v.health,v.shield,v.energy,v.mana]
 var port:int=ship.flight.Regions.BERTH_CONTACT[site]
 var world=ship.flight.avionics.world
 pilot.vitals.refill()
 # Recheck the signed return after the suit's synchronous changed signal.
 # No signals between taking the personal sample and debiting the port.
 var deed = Deeds.watch(ship,"rift")
 var missing:bool=escort and (not watch.confirming(self) or not deed.watching())
 var paid:=0
 if not missing:paid=watch.settle(self) if escort else world.pay_local(port,world.RIFT_FEE)
 if missing or (escort and paid<=0) or (deed.watching() and not deed.save()):
  if escort:watch.undo(self)
  else:world.undo_local_payment(port,paid)
  v.health=prior[0];v.shield=prior[1];v.energy=prior[2];v.mana=prior[3];v.changed.emit()
  _paying=false
  if missing:ship.notify(watch.Orders.t("Report unavailable · Check your pilot record"))
  else:ship.notify(watch.Orders.t("Save failed · Retry at the post") if escort else ship.store.error)
  return false
 _settled=true;_paying=false
 fx.veil(pilot,FX.ICE);fx.cue("clear")
 if escort:ship.notify(watch.summary(paid,deed.changes))
 else:ship.notify("Rift cleared   ·   Suit restored"+("   ·   +%d cr"%paid if paid else ""))
 return true

func make_echo(id:int,elder:bool,at:Vector3)->Echo:
 var foe:=Echo.new()
 foe.id=id;foe.elder=elder
 foe.pools.configure(105 if elder else 48,10 if elder else 0,32 if elder else 0)
 foe.visual=fx.sigil(self,false,elder)
 foe.warning=fx.part(self,"ring",Vector3.ZERO,Vector3.ONE,FX.HOT)
 foe.warning.hide();foe.anchor=at;foe.visual.position=at
 foes.append(foe)
 fx.burst(foe.visual.global_position,FX.VIOLET)
 return foe

func spawn() -> void:
 wave+=1
 for i in (2 if wave==1 else 3):
  var index:=i*2+wave-1 if spots.size()>=5 else i+wave-1
  if watch.active():index=watch.position_index(self,i)
  next_echo+=1
  var foe:=make_echo(next_echo,wave==2 and i==0,spots[index%spots.size()]+Vector3.UP*1.1)
  foe.phase=i*TAU/3;foe.delay=1.2+i*1.25
  if watch.active():watch.assign(self,foe,i)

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
 var online=shared()
 if watch.active():watch.check_visit(self)
 elif online and watch.post:watch.post.hide()
 if not ship.kit.available():
  if pilot.diving:cancel_plunge()
  if not online:return
 if not plunge.is_empty() and pilot.is_on_floor():
  var effect:=plunge.duplicate();cancel_plunge()
  ship.crew.bridge.activity.event(&"fall")
  area(effect,4.5,FX.GOLD)
 if on_crown():
  project_garden(dt)
  display_spells(ship.region_session.garden.spells,dt)
  traces.draw(self,ship.region_session.garden.fields,clock)
  return
 if online:
  if link().lead==link().me:link().rift.drive(dt)
  link().rift.show_frame(dt)
  if started and link().lead!=link().me:return
 elif local_spell or not fields.beds.is_empty():advance_spell(dt)
 if not gate:return
 if not started:
  gate.visible=rest<=0
  watch.idle(self)
  if gate.visible:
   gate.position.y=1.3+.1*sin(clock*2.1);_face(gate)
   gate.rotation.z=sin(clock)*.12
  return
 if online:
  if link().rift.aims.is_empty():
   if link().rift.empty_time>1.25:clear_wave()
   return
 elif watch.active():
  watch.tick(self,dt)
  if not started or foes.is_empty():return
 elif not active_here():
  clear_wave();ship.notify("Left the echo rift");return
 if foes.is_empty():
  if wave<2:
   intermission+=dt
   if intermission>=1.35:intermission=0;spawn()
  else:
   if active_here():reward()
   clear_wave();rest=14;gate.hide()
  return
 for foe in foes:
  foe.state.step(dt);foe.hurt=maxf(0.,foe.hurt-dt)
  if foe.gust_end.is_finite():
   var shift_to:=foe.visual.position.move_toward(foe.gust_end,dt*12.)
   foe.visual.position=shift_to
   if shift_to.is_equal_approx(foe.gust_end):foe.gust_end=Vector3.INF
   else:continue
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
  var target:=to_local(pilot.global_position)
  var grounded:=pilot.is_on_floor()
  if online:
   var key=link().rift.closest(pos)
   target=link().rift.pilots[key];grounded=link().rift.aims[key]
  elif watch.active() and foe.scout>=0:
   target=watch.scouts[foe.scout].body.position;grounded=true
  var goal:=target+Vector3.UP*1.03
  var dir:=pos.direction_to(goal);dir.y=0
  var gap:=pos.distance_to(goal)
  var shift:=dir*clampf(gap-(2.4 if foe.elder else 1.6),-.7,1.85)+dir.cross(Vector3.UP)*sin(foe.phase*1.3)*.72
  if online:
   for spell in link().rift.spells.values():
    if spell.binds(foe.id):shift*=.45
  elif local_spell and local_spell.binds(foe.id):shift*=.45
  var terrain:Spell.Fields=link().rift.fields if online else fields
  var candidate:=pos+shift*dt*terrain.stride(pos)
  var ground:=floor_at(candidate)
  if not ground.is_finite():
   ground=pos-Vector3.UP*1.03;candidate=pos
  candidate.y=lerpf(pos.y,ground.y+1.03+.16*sin(foe.phase*2.2),minf(dt*5,1))
  if ship.kit.obstruction(to_global(pos),to_global(candidate+shift*.23)).is_empty():foe.visual.position=candidate
  foe.delay-=dt
  if foe.delay<=0 and gap<11 and grounded and spell_path(goal,pos):
   foe.warning.position=target+Vector3.UP*.11
   foe.warning.visible=true;foe.warning_left=WARNING_TIME;fx.cue("warn")

func detonate(foe:Echo) -> void:
 foe.warning.hide();foe.delay=2.85 if foe.elder else 4.2
 foe.blast+=1
 impact(foe)
 if watch.active():watch.blast(self,foe)

func impact(foe:Echo):
 var origin:=foe.warning.global_position
 fx.ripple(origin,BLAST,FX.HOT);fx.thread(foe.visual.global_position,origin,FX.HOT,true)
 var offset:=pilot.global_position-origin
 if offset.y>.66 or Vector2(offset.x,offset.z).length()>BLAST or moves.evade>0 or not clear_path(foe):return
 var amount:=33. if foe.elder else 21.
 if _personal_kit():amount=ship.weapons.defend(foe.visual.global_position,amount)
 if amount>0.:pilot.damage(amount)

func movement(dt:float) -> void:
 var motor=pilot.motor
 if motor.started_mobility==&"roll":moves.evade=.34
 var gait:String="glide" if motor.gliding else motor.gait
 var feet:=pilot.global_position+Vector3.UP*.13
 if gait in ["slide","roll","glide","jetpack"]:
  next_trail-=dt
  if next_trail<=0:
   next_trail=.095
   fx.ripple(feet,.24 if gait=="slide" else .39,FX.GOLD if gait=="jetpack" else FX.ICE,.22)
 if recovering and pilot.shield_delay<=0:fx.veil(pilot,FX.ICE)
 recovering=pilot.shield_delay>0 and pilot.vitals.shield<pilot.vitals.max_shield

func clear_path(foe:Echo) -> bool:
 return ship.kit.obstruction(pilot.global_position+Vector3.UP*.94,foe.visual.global_position).is_empty()

func focus_target(distance:float,angle:float,wand:=false) -> Echo:
 var best:Echo
 var score:=-INF
 var camera:=pilot.camera
 var eye:=camera.get_camera_transform().origin if wand else camera.global_position
 for foe in foes:
  if foe.pools.health<=0:continue
  var to:=foe.visual.global_position-eye
  if pilot.global_position.distance_to(foe.visual.global_position)>distance:continue
  var dot:float=-camera.global_basis.z.dot(to.normalized())
  var cone:=maxf(angle,atan2(1.33,to.length())) if foe.bud else angle
  if dot<cos(cone) or dot<=score or not clear_path(foe):continue
  if not ship.kit.obstruction(eye,foe.visual.global_position).is_empty():continue
  best=foe;score=dot
 return best

func apply(foe:Echo,effect:Dictionary) -> void:
 if on_crown():
  ship.region_session.garden.intend(foe.id,effect)
  return
 if shared():
  if effect.move not in Deeds.Rift.WEAPON:deeds.untyped(self)
  link().rift.intend(foe.id,effect)
  return
 damage(foe,effect,true)

func damage(foe:Echo,effect:Dictionary,own:bool,cast=null):
 var lost:=foe.state.receive(effect)
 if lost<=0:return
 if own:deeds.hit(self,foe,effect,lost,cast)
 foe.hurt=.54;foe.amount=roundi(lost)
 if own:hit_flash=.17
 var point:=foe.visual.global_position
 if effect.move==&"prism":fx.cue("mark")
 elif effect.move not in [&"arc",&"frost"]:fx.cue("hit")
 fx.burst(point,FX.ICE if foe.pools.shield>0 else FX.GOLD,5)
 if foe.pools.health>0:return
 fx.ripple(point,1.04,FX.VIOLET)
 foes.erase(foe);foe.visual.queue_free();foe.warning.queue_free()
 if own:pilot.vitals.restore(&"mana",4)

func action(move:StringName) -> Dictionary:
 var problem:=moves.blocked(move)
 if not problem.is_empty():
  if problem!="Recovering":ship.notify(Channel.blocked(problem,move,moves))
  return {}
 var effect:=moves.begin(move)
 if Combat.MOVES[move].has("energy"):pilot.energy_delay=Traits.value(Traits.current(ship),"rescue","strain_time",1.5)
 return effect

func _personal_kit()->bool:
 return is_instance_valid(ship) and ship.get(&"weapons")!=null and ship.weapons.managed()

func ranged(move:StringName,endpoint:Vector3) -> bool:
 if _personal_kit():return false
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
 var game:Vector3=ship.kit.hunt.shoot(ship) if not foe and move in [&"pulse",&"surge"] else Vector3.INF
 if game.is_finite():endpoint=game
 elif move in [&"pulse",&"surge",&"prism"]:ship.wildlife.shoot(start,endpoint)
 ship.crew.bridge.activity.event(move,endpoint-pilot.global_position)
 pilot.sight.kick=1.
 fx.thread(pilot.sight.emitter(start),endpoint,tone,move==&"prism")
 return true

func area(effect:Dictionary,radius:float,tone:Color) -> void:
 fx.ripple(pilot.global_position+Vector3.UP*.16,radius,tone,.52)
 fx.ripple(pilot.global_position+Vector3.UP*.58,radius*.83,tone,.46)
 for foe in foes.duplicate():
  if pilot.global_position.distance_to(foe.visual.global_position)<radius and clear_path(foe):apply(foe,effect)

func clear_guide() -> void:
 if is_instance_valid(guide):guide.queue_free()
 guide=null;guide_kind=-1

func preview_wand(form:int,element:int,charge:int) -> int:
 var ground:Spell.Fields=ship.region_session.garden.fields if on_crown() else (link().rift.fields if shared() else fields)
 if form!=Spell.Form.RING and (ground.beds.is_empty() or element>=Spell.ELEMENTS.size()):return element
 var spell:=aim_wand(form,element,charge,true)
 if not spell:clear_guide();return element
 var kind:=ground.preview(element,spell.end,floor_at,spell_path) if not ground.beds.is_empty() else element
 if form==Spell.Form.RING:
  if not guide or guide_kind!=kind:
   clear_guide()
   guide_kind=kind;guide=SpellView.Art.seal(self,kind,false)
  SpellView.ground_seal(self,guide,spell.end,spell.radius(0.))
  guide.position+=spell.end
  SpellView.paint_seal(guide,.26+.006*charge,.55,-1.)
 return kind

func aim_wand(form:int,element:int,charge:int,preview:=false) -> Spell:
 var start:=pilot.global_position+Vector3.UP
 var reach:=Spell.reach(form,charge)
 var camera:=pilot.camera
 var eye:=camera.get_camera_transform().origin
 var target:=focus_target(reach,Traits.inverse(Traits.current(ship),"magic","cast_error",.12 if ship.prompts.gamepad else .08),true)
 var point:=eye-camera.global_basis.z*(reach+eye.distance_to(start))
 if target:
  if preview and form!=Spell.Form.RING:return null
  point=target.visual.global_position
 else:
  var hit:Dictionary=ship.kit.obstruction(eye,point)
  if not hit.is_empty():point=hit.position+hit.normal*.15
 if form==Spell.Form.RING:
  var floor_point:=floor_at(to_local(start+(point-start).limit_length(reach-.13)))
  if not floor_point.is_finite():return null
  point=to_global(floor_point+Vector3.UP*.25)
 var wall:Dictionary=ship.kit.obstruction(start,point)
 if not wall.is_empty():
  point=wall.position+wall.normal*.15;target=null
 if start.distance_to(point)<.25:return null
 var offset:=point-start
 if form==Spell.Form.FLOW and target:offset=offset.normalized()*reach
 return Spell.new(form,element,charge,to_local(start),global_basis.inverse()*offset,target.id if target else 0)

signal channeled(form:int,charge:int)

func cast_wand(form:int,element:int,charge:int) -> void:
 if _personal_kit() and not ship.weapons.allows_magic():return
 if not ship.kit.available() or pilot.vitals.health<=0:return
 if site<0:ship.notify(Channel.t("Use the wand on an island"));return
 if (on_crown() and ship.region_session.garden.pending.size()>=3) or (shared() and link().rift.pending.size()>=3):
  ship.notify(Channel.t("Waiting for the island"));return
 var spell:=aim_wand(form,element,charge)
 if not spell:
  if form==Spell.Form.RING:ship.notify(Channel.t("Aim at open ground"))
  return
 if action(&"channel").is_empty():return
 if on_crown():ship.region_session.garden.request_spell(spell,Bloom.wand_slot(ship) if _personal_kit() else -1)
 elif shared():
  deeds.untyped(self)
  link().rift.request_spell(spell,Bloom.wand_slot(ship) if _personal_kit() else -1)
 else:local_spell=spell;spell_time=0.
 ship.crew.bridge.activity.event(&"channel",to_global(spell.end)-pilot.global_position)
 channeled.emit(form,charge)
 var wand:=pilot.equipment.equipped_model()
 if wand and wand.has_method("resonate"):
  pilot.sight.kick=.6
  wand.resonate()
  wand.tint(Spell.Fields.COLORS[element])

func spell_path(a:Vector3,b:Vector3) -> bool:
 return a.is_equal_approx(b) or ship.kit.obstruction(to_global(a),to_global(b)).is_empty()

func advance_spell(dt:float) -> void:
 spell_time+=minf(dt,.25)
 while spell_time>=Spell.STEP:
  spell_time-=Spell.STEP
  fields.step()
  if not local_spell:continue
  if not local_spell.maintains(to_local(pilot.global_position+Vector3.UP),spell_path):
   local_spell=null;continue
  resolve_cast(local_spell,fields,true)
  if local_spell.done:local_spell=null
 display_spells({"self":local_spell} if local_spell else {},dt)
 traces.draw(self,fields,clock)

func resolve_cast(cast:Spell,ground:Spell.Fields,own:bool,actor:=""):
 var positions:={}
 for foe in foes:
  if foe.state.evade<=0:positions[foe.id]=foe.visual.position
 var contacts:=cast.advance(positions,spell_path)
 if cast.landed:
  cast.element=ground.settle(cast.element,cast.point,floor_at,spell_path,cast.footprint())
 for foe in foes.duplicate():
  if foe.id not in contacts:continue
  var effect:=cast.resolve(foe.state.frozen)
  damage(foe,effect,own,cast)
  if actor:link().rift.record_hit(actor,foe.pools.health<=0)
  if foe.pools.health<=0:continue
  if effect.has("thaw"):foe.state.frozen=0.
  if effect.has("freeze"):foe.state.frozen=maxf(foe.state.frozen,effect.freeze)
  if effect.has("freeze") or effect.has("interrupt"):
   foe.warning.hide();foe.warning_left=0;foe.delay=effect.get("interrupt",1.)
  if effect.has("push"):
   foe.gust_end=cast.displace(foe.visual.position,floor_at,spell_path)
 if own and cast.done:deeds.released(self,cast)

func display_spells(active:Dictionary,dt:float) -> void:
 for key in spell_views.keys():
  var old:SpellView=spell_views[key]
  if active.has(key) and active[key].age>=old.previous and active[key].start==old.seed:continue
  old.queue_free();spell_views.erase(key)
 for key in active:
  var cast:Spell=active[key]
  var prev:int=spell_views[key].previous if spell_views.has(key) else -1
  # A reaction changes the material on the landing tick, but not the cast clock.
  if prev>=0 and spell_views[key].affinity!=cast.element:
   spell_views[key].queue_free();spell_views.erase(key)
  if not spell_views.has(key):
   var view:=SpellView.new()
   add_child(view);view.setup(cast)
   spell_views[key]=view
  var origin:=cast.start
  var local:bool=key=="self" or key==ship.region_session.actor or (shared() and key==link().me)
  # Only sound a fresh cast. Late room joins and state handoff must not replay it.
  if prev<0 and cast.age<=3:ship.sound.cast(cast,local,to_global(origin),false)
  var arm:int=cast.arrival+(Spell.ARM if cast.form==Spell.Form.LINK else 0)
  if prev>=0 and prev<arm and cast.age>=arm:ship.sound.cast(cast,local,to_global(cast.point),true)
  if local:
   var wand:=pilot.equipment.equipped_model()
   if wand and wand.has_method("resonate") and (cast.form==Spell.Form.LINK or cast.start.distance_to(to_local(wand.global_position))<1.9):
    origin=to_local(pilot.sight.emitter(wand.to_global(wand.CORE)))
  spell_views[key].update(cast,dt,origin)

func magic(index:int) -> void:
 if _personal_kit() and not ship.weapons.allows_magic():return
 if not ship.kit.available():return
 var first:=focus_target(20,.65) if index==2 else null
 if index==2 and not first:ship.notify("Arc   ·   Face a rift echo");return
 var effect:=action(&"arc" if index==2 else &"frost")
 if effect.is_empty():return
 fx.cue("frost" if index==3 else "arc")
 if index==3:
  ship.crew.bridge.activity.event(&"frost")
  area(effect,8,FX.ICE)
  for foe in foes:
   if foe.state.frozen>0:
    foe.warning.hide();foe.warning_left=0;foe.delay=1.
    fx.ripple(foe.visual.global_position,.85,FX.ICE)
  return
 var origin:=pilot.global_position+Vector3.UP
 var point:=first.visual.global_position
 ship.crew.bridge.activity.event(&"arc",point-pilot.global_position)
 fx.thread(origin,point,FX.VIOLET,true);apply(first,effect)
 for foe in foes.duplicate():
  var target:Vector3=foe.visual.global_position
  if foe!=first and point.distance_to(target)<8.5 and ship.kit.obstruction(point,target).is_empty():
   fx.thread(point,target,FX.VIOLET,true);apply(foe,effect)

func melee(heavy:bool) -> void:
 if _personal_kit():return
 if pilot.diving:return
 var falling:bool=ship.kit.available() and not pilot.is_on_floor()
 var effect:=action(&"fall" if falling else (&"breaker" if heavy else &"crescent"))
 if effect.is_empty():return
 if falling:
  plunge=effect;pilot.diving=true;return
 ship.crew.bridge.activity.event(&"breaker" if heavy else &"crescent")
 pilot.melee_time=.28
 if pilot.motion:pilot.motion.action("Punch_Cross" if heavy or effect.step==2 else "Punch_Jab")
 var wide:bool=heavy or effect.step==3
 var point:=pilot.global_position+Vector3.UP*.83
 var forward:Vector3=-pilot.camera.global_basis.z
 fx.sweep(point,pilot.yaw,wide,effect.step==2)
 for foe in foes.duplicate():
  var delta:Vector3=foe.visual.global_position-point
  if delta.length()<(3. if wide or foe.bud else 2.2) and (wide or forward.dot(delta.normalized())>.15) and clear_path(foe):apply(foe,effect)
 if ship.outside and ship.hare.is_visible_in_tree() and ship.hare.animal.visible:
  var offset:Vector3=ship.hare.animal.global_position-point
  if offset.length()<2 and forward.dot(offset)>0:ship.hare.spook()

func on_crown() -> bool:return site==Bloom.SITE

func appearance(id:int,e:Dictionary) -> Echo:
 var foe:=Echo.new()
 foe.id=id;foe.elder=e.kind==1;foe.bud=e.kind==2;foe.blast=e.blast
 foe.pools.configure(Bloom.health(e.kind))
 if foe.bud:
  foe.visual=flora.flower(self,id,fx)
 else:
  foe.visual=FenMoth.new(foe.elder)
  add_child(foe.visual)
 preload("res://scripts/scan_target.gd").attach(foe.visual,"crown-bud" if foe.bud else "crown-moth")
 foe.visual.position=e.p
 foe.warning=fx.part(self,"ring",Vector3.ZERO,Vector3.ONE,FX.HOT)
 foe.warning.hide();foes.append(foe)
 if not foe.bud:fx.burst(foe.visual.global_position,FX.VIOLET,5)
 return foe

func project_garden(dt:float) -> void:
 var garden:Bloom=ship.region_session.garden
 var actor:String=ship.region_session.actor
 garden.confirmation.show(garden,self,actor)
 if tracked>0 and not garden.entities.has(tracked):tracked=0
 var seen:={}
 var at:=to_local(pilot.global_position)
 if tracked<0:
  var goal:Vector3=Bloom.Lodge.PAD if tracked==-1 else Bloom.Lodge.STOPS[tracked][1]
  if at.distance_to(goal)<2.2:tracked=0
 var removed:={}
 for event in garden.opened:
  var id:=int(event[0])
  removed[id]=true
  if not garden.claimed.has(id) and actor in event[2] and clock>=retry_loot:
   if grant(id,garden.unpack(event[1]).y):garden.claimed[id]=true
   else:retry_loot=clock+5.
 for id in garden.claimed.keys():
  if not removed.has(id):garden.claimed.erase(id)
 for foe in foes.duplicate():
  if garden.entities.has(foe.id) and at.distance_squared_to(foe.visual.position)<140.*140.:
   seen[foe.id]=foe
   continue
  foes.erase(foe);foe.warning.queue_free()
  if foe.bud and removed.has(foe.id):
   flora.release(foe.visual,fx,foe.id)
   fx.burst(foe.visual.global_position,Flora.GOLD,11)
  else:
   if not foe.bud and at.distance_squared_to(foe.visual.position)<32.*32.:
    fx.ripple(foe.visual.global_position,.91,FX.VIOLET)
    pilot.vitals.restore(&"mana",4)
   foe.visual.queue_free()
 for id in garden.entities:
  var e:Dictionary=garden.entities[id]
  if at.distance_squared_to(e.p)>135.*135.:continue
  var foe:Echo=seen[id] if seen.has(id) else appearance(id,e)
  foe.hurt=maxf(0,foe.hurt-dt)
  if e.hp<foe.pools.health:
   foe.hurt=.54;foe.amount=roundi(foe.pools.health-e.hp);hit_flash=.17
   fx.burst(foe.visual.global_position,FX.GOLD,5);fx.cue("hit")
  foe.pools.health=e.hp
  foe.state.marked=e.mark;foe.state.frozen=e.frost
  if foe.bud:
   foe.visual.get_node("bud").rotation.y=.13*sin(clock+id)
   continue
  foe.visual.position=foe.visual.position.lerp(e.p,minf(dt*14.,1.))
  _face(foe.visual)
  (foe.visual as FenMoth).flutter(clock+id*.47,0. if e.frost>0. else 1.)
  if e.blast>foe.blast:
   foe.blast=e.blast
   if garden.tick-e.blast<9:
    foe.warning.position=e.aim
    detonate(foe)
    if pilot.vitals.health<=0 or not foes.has(foe):return
  if e.warning>0 and foe.warning_left==0:fx.cue("warn")
  foe.warning_left=e.warning
  foe.warning.visible=e.warning>0
  if e.warning>0:
   foe.warning.position=e.aim
   foe.warning.scale=Vector3(BLAST,.65+e.warning,BLAST)
 if clock>=next_use:use_reserve()

func grant(id:int,height:float) -> bool:
 var store:ShipLayoutStore=ship.store
 var prior:=store.bloom_pack.duplicate()
 var main:=Bloom.primary(id)
 var other:=(main+1)%3
 var count:=2+int(height>35.)+int(height>68.)
 store.bloom_pack[main]=mini(999999,store.bloom_pack[main]+count)
 store.bloom_pack[other]=mini(999999,store.bloom_pack[other]+1)
 var text:="%s +%d   ·   %s +1"%[Words.t(Bloom.NAMES[main],"goods"),count,Words.t(Bloom.NAMES[other],"goods")]
 # Deposit one still-available field sample via the regular per-day journal.
 # The bag and sample share the same atomic layout write and retry policy.
 var day:int=ship.garden.today()
 var saved:=false
 for i in Bloom.SAMPLES.size():
  var sku:String=Bloom.SAMPLES[(id+i)%Bloom.SAMPLES.size()]
  var entry:Dictionary=store.field_cargo(sku).get(sku,{})
  if entry.get("last",-1)>=day or entry.get("days",[]).has(day):continue
  saved=ship.keep_sample(sku,day)==""
  if saved:text+="   ·   "+Words.t(sku.capitalize(),"goods")+" +1"
  break
 if not saved and not store.save(ship.rows):
  store.bloom_pack=prior;ship.notify(Words.t("Bloom pack · Could not save, retrying","field-day"))
  return false
 for index in [main,other]:ship.finds.reserve(index,store.bloom_pack[index]-prior[index])
 next_use=clock+3.
 ship.notify(text);fx.cue("clear")
 return true

func use_reserve() -> void:
 next_use=clock+.5
 var store:ShipLayoutStore=ship.store
 var bag:=store.bloom_pack
 var v:=pilot.vitals
 for i in 3:
  var pool:StringName=Bloom.SAP[i]
  var max_value:float=v.get("max_"+pool)
  var before:float=v.get(pool)
  if bag[i]<=0 or max_value<=0 or before>max_value*.2:continue
  # Publish the suit change only once the dose and the suit are saved together.
  var blocked:=v.is_blocking_signals()
  v.set_block_signals(true)
  var used:=v.restore(pool,max_value*.55)
  v.set_block_signals(blocked)
  if not used:continue
  var cached:=store.suit
  var applied:=pilot.suit_state()
  bag[i]-=1
  var saved:=store.save(ship.rows)
  if not saved:bag[i]+=1
  if ship.store!=store or not is_same(store.bloom_pack,bag) or pilot.vitals!=v:return
  if not saved:
   # Home.saving replaces the cached suit. Leave unrelated changes alone.
   var key:=str(pool)
   if v.get(pool)==applied[key]:v.set(pool,before)
   if store.suit==applied:store.suit=cached
   elif not is_same(store.suit,cached) and store.suit.get(key)==applied[key]:
    if cached.has(key):store.suit[key]=cached[key]
    else:store.suit.erase(key)
   ship.notify(Words.t("Bloom pack · Could not save, retrying","field-day"))
   return
  next_use=clock+12.
  v.changed.emit()
  fx.veil(pilot,Flora.SAP[i]);ship.notify(Words.t("%s   ·   %s restored","field-day")%[Words.t(Bloom.NAMES[i],"goods"),Words.t(str(pool).capitalize(),"notebook")])
  return
