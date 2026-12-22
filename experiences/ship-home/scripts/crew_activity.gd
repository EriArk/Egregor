# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Visual state only. A peer never selects animation names, paths or inventory IDs.
const Kit=preload("res://scripts/field_kit.gd")
const Fish=preload("res://scripts/shore_catch.gd")
const Parkour=preload("res://addons/avatar/avatar_parkour.gd")
const Gear=preload("res://addons/avatar/character_equipment.gd")
const Behavior=preload("res://addons/avatar/avatar_behavior.gd")
const FX=preload("res://scripts/echo_fx.gd")
const Bloom=preload("res://scripts/crown_bloom.gd")
const GAITS=["idle","walk","run","sprint","crouch","roll","slide","bullet_jump","jetpack"]
const TASKS=["","Fishing","Mining","Harvesting","Scanning","Charging","Wardrobe","Printing","Terminal","Field link","Map","Interacting","Resting","Aiming","Reading","Decorating","Lift","Survey","Helm","Navigation","Systems","Fighter","Aquarium"]
const EVENTS=[&"",&"pulse",&"surge",&"prism",&"crescent",&"breaker",&"fall",&"arc",&"frost",&"channel",&"pickup",&"interact",&"shield",&"hurt",&"greet",&"succeed",&"air_step"]
const EMPTY=[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
const HELM_MOVE:=99
var serial:=0
var until:=0
var kind:=0
var target:=Vector3.ZERO

func event(move:StringName,offset:=Vector3.ZERO):
 var i=EVENTS.find(move)
 if i<=0 or not offset.is_finite():return
 serial=1+serial%60000;kind=i;target=offset.limit_length(40.)
 until=Time.get_ticks_msec()+440

static func task(h)->int:
 if h.walker.resting_in_bed:return 12
 if h.walker.seated:return 18
 if h.crew.seat:return 18+h.crew.seat
 if h.riding:return 16
 if h.comms.visible:return 9
 if h.fitting.active:return 6
 if h.fabricator.visible:return 7
 if h.editing:return 15
 if h.computer.visible:return 10 if h.computer.portable else 8
 if h.garden.active:return 3
 if h.mine.active:return 2
 if h.survey.visible:return 17
 if h.fishing.phase==h.fishing.Phase.AQUARIUM:return 22
 if h.fishing.phase!=h.fishing.Phase.AWAY:return 1
 if h.kit.charging:return 5
 if h.kit.held and h.kit.slot==1:return 4
 if h.walker.field_aiming:return 13
 if h.paused or h.quick.visible:return 14
 if h.walker.motion and h.walker.motion.gesturing():return 11
 return 0

func capture(h,yaw:float)->Array:
 var w=h.walker
 var slot=maxi(0,Kit.ITEMS.find(w.equipment.definition))
 var d:Vector3=w.motor.ground_velocity.rotated(Vector3.UP,-yaw)
 var active=Time.get_ticks_msec()<until
 var axes:Vector2=w.last_axes if w.seated and w.last_axes.is_finite() else Vector2.ZERO
 var thrust:float=w.last_power if w.seated and is_finite(w.last_power) else 0.
 var data=[maxi(0,GAITS.find(w.motor.gait)),int(w.motor.crouched),slot,task(h),
  clampi(roundi(w.pitch*100),-160,160),clampi(roundi(w.velocity.y*10),-500,500),
  roundi(atan2(d.x,d.z)*100),int(h.kit.affinity()) if slot==Kit.WAND else 0,
  serial,kind if active else 0]+(Bloom.pack(target) if active else [0,0,0])+[clampi(roundi(axes.x*100),-100,100),clampi(roundi(axes.y*100),-100,100),clampi(roundi(thrust*100),-100,100)]

 # The final three values describe the sticks only at the helm. On
 # foot reuse them for pose, progress and wall side. Older clients
 # still see the same 16 integers and an ordinary airborne pilot.
 if w.helm_transfer.active:
  var path=w.helm_transfer
  # On foot with gear stowed. Reuse the idle gesture target for the
  # starting step so a guest joining halfway can reconstruct both feet.
  return [0,0,0,18,data[4],0,0,0,serial,0]+Bloom.pack(path.start)+[HELM_MOVE,roundi(path.t*100.),path.side]
 if w.seated:data[6]=clampi(roundi(w.yaw*100.),-140,140)
 if w.motor.gait in Parkour.GAITS and not w.seated:
  data[13]=-1-Parkour.GAITS.find(w.motor.gait)
  data[14]=roundi(w.parkour.phase*100.)
  data[15]=int(w.parkour.side)
 if data[3]==1:
  var f=h.fishing
  var tip=f.pole.global_basis.y.normalized()
  var end=f.float_root.global_position
  var fish=-1
  if is_instance_valid(f.caught_model):
   fish=Fish.SPECIES.keys().find(f.specimen.get("species",""))
   end=f.caught_model.global_position
  data.append_array([int(f.line.visible),fish]+Bloom.pack(tip)+Bloom.pack((end-w.global_position).limit_length(38.)))
 return data

static func helm_move(a:Array)->bool:
 return a.size()==16 and a[3]==18 and a[9]==0 and a[13]==HELM_MOVE and a[14]>=0 and a[14]<=100 and absi(a[15])==1 and Bloom.unpack(a.slice(10)).distance_to(ShipWalker.PILOT_ORIGIN)<2.

static func valid(a)->bool:
 if not a is Array or a.size() not in [16,24] or not Bloom.integers(a,a.size()) or not Bloom.Session.numbers(a.slice(13,16),3,100):return false
 if a.size()==24:
  if a[3]!=1 or a[16]<0 or a[16]>1 or a[17]<-1 or a[17]>=Fish.SPECIES.size():return false
  if absf(Bloom.unpack(a.slice(18)).length()-1.)>.02 or Bloom.unpack(a.slice(21)).length()>38.02:return false
 for i in [0,1,2,3,7,8,9]:
  if a[i]<0:return false
 return a[0]<GAITS.size() and a[1]<=1 and a[2]<Kit.ITEMS.size() and a[3]<TASKS.size() and absf(a[4])<=160 and absf(a[5])<=500 and absf(a[6])<=315 and a[7]<Kit.Spell.Fields.COLORS.size() and a[8]<=60000 and a[9]<EVENTS.size() and Bloom.unpack(a.slice(10)).length()<=40.02

static func bind(actor):
 actor.gear=Gear.new();actor.body.add_child(actor.gear)
 actor.behavior=Behavior.new();actor.behavior.setup(actor.body,actor.rig)
 actor.gear.animate_switches=true
 actor.rod=null;actor.slot=0;actor.tone=-1;actor.repeat=0.
 actor.helm=preload("res://scripts/pilot_pose.gd").new()
 actor.helm.bind(actor.rig);actor.stick=[]

static func play(actor,a,fx):
 if actor.serial==a[8]:return
 actor.serial=a[8]
 var at:Vector3=actor.root.global_position
 var end=at+Bloom.unpack(a.slice(10))
 var motion=actor.motion
 var move=EVENTS[int(a[9])]
 match move:
  &"pulse",&"surge",&"prism",&"arc":
   var tint=FX.GOLD if move==&"pulse" else (FX.ICE if move==&"surge" else FX.VIOLET)
   fx.thread(at+Vector3.UP*.95,end,tint,move in [&"arc",&"prism"])
  &"breaker",&"crescent":
   motion.action("Punch_Cross" if move==&"breaker" else "Punch_Jab")
   fx.sweep(at+Vector3.UP*.83,actor.root.global_rotation.y+PI,move==&"breaker",false)
  &"fall",&"frost":fx.ripple(at+Vector3.UP*.15,4.5 if move==&"fall" else 8.,FX.GOLD if move==&"fall" else FX.ICE)
  &"channel":
   var wand=actor.gear.equipped_model()
   if wand and wand.has_method("resonate"):wand.resonate()
   fx.burst(at+Vector3.UP,Kit.Spell.Fields.COLORS[int(a[7])],5)
  &"pickup",&"interact":motion.gesture(move==&"pickup")
  &"shield":fx.veil(actor.root,FX.ICE)
  &"hurt":actor.behavior.hurt();fx.veil(actor.root,FX.HOT)
  &"greet":actor.behavior.greet(at+actor.root.global_basis.z*1.5+Vector3.UP)
  &"succeed":actor.behavior.discover()
  &"air_step":
   var seal:=preload("res://addons/avatar/air_seal.gd").new()
   actor.root.add_child(seal)
   seal.ignite(seal.sole(actor.rig,at))
   motion.reset_air()

static func stow(actor):
 if not actor.rod:return
 actor.rod.hide();actor.rod.queue_free();actor.rod=null

static func fish_pose(actor,a,h,dt):
 if not actor.rod:
  actor.rod=Node3D.new();actor.body.add_child(actor.rod)
  actor.pole=h.fishing.pole.duplicate()
  actor.line=h.fishing.line.duplicate()
  actor.bob=h.fishing.float_root.duplicate()
  for model in [actor.pole,actor.line,actor.bob]:
   actor.rod.add_child(model);model.top_level=true
  actor.catch_id=-1;actor.fish=null
 var anchor=actor.root.global_position
 var dir=actor.root.global_basis.z
 var side=dir.cross(Vector3.UP)
 var hand=anchor+Vector3.UP*.89+side*.17+dir*.29
 actor.behavior.carry("R",hand,0.)
 actor.behavior.carry("L",hand+Vector3.UP*.09+dir*.07-side*.06,0.)
 var pole:Node3D=actor.pole
 pole.show()
 pole.global_position=actor.rig.to_global(actor.helm.point(actor.helm.bones["hand.R"]))
 pole.global_basis=Basis(Quaternion(Vector3.UP,Bloom.unpack(a.slice(18)).normalized()))
 var tip=pole.to_global(Vector3.UP*1.64)
 var end=anchor+Bloom.unpack(a.slice(21))
 if actor.catch_id!=a[17]:
  if actor.fish:actor.fish.queue_free();actor.fish=null
  actor.catch_id=int(a[17])
  if actor.catch_id>=0:
   actor.fish=h.studio.make_fish(actor.rod,{"id":"000600","species":Fish.SPECIES.keys()[actor.catch_id]})
   for marker in actor.fish.get_children():
    if marker.is_in_group(&"field_scan_targets"):marker.remove_from_group(&"field_scan_targets")
   actor.fish.top_level=true
 if actor.fish:
  actor.fish.global_position=end;actor.fish.rotation.z=1.05
 actor.bob.visible=bool(a[16]) and not actor.fish
 actor.bob.global_position=end if actor.bob.global_position.distance_to(end)>4 else actor.bob.global_position.lerp(end,minf(1.,dt*16))
 if actor.bob.visible:end=actor.bob.global_position
 actor.line.visible=bool(a[16]) and tip.distance_to(end)>.01
 if actor.line.visible:
  actor.line.global_position=(tip+end)*.5
  actor.line.quaternion=Quaternion(Vector3.UP,(end-tip).normalized())
  actor.line.scale.y=tip.distance_to(end)

static func movement(a) -> String:
 if a.size()==16 and a[13]<0 and a[13]>=-Parkour.GAITS.size() and a[14]>=0 and absi(a[15])<=1:
  return Parkour.GAITS[-1-int(a[13])]
 return GAITS[int(a[0])]

static func animate(actor,a,speed:float,dt:float,airborne:bool,h):
 var fx=h.echoes.fx
 var gear=actor.gear
 var fishing=a.size()==24
 var slot=0 if fishing else int(a[2])
 if slot!=actor.slot:
  if slot==0:gear.unequip()
  elif not gear.equip(Kit.IDS[slot],Kit.ITEMS[slot],actor.rig):return
  actor.slot=slot;actor.tone=-1
 var gait=movement(a)
 var guided:bool=gait in Parkour.GAITS
 var wall:bool=gait=="wall_run"
 var dir=Vector2.DOWN if guided else Vector2(sin(a[6]*.01),cos(a[6]*.01))
 play(actor,a,fx)
 actor.repeat-=dt
 if actor.repeat<=0 and a[3] in [2,3,6,7,8,9,10,15,17] and speed<.2:
  actor.motion.gesture(a[3]==3);actor.repeat=1.7
 actor.motion.advance(dt,speed,true,bool(a[1]),wall if guided else not airborne,"run" if wall else gait,dir,a[5]*.1)
 var behavior=actor.behavior
 behavior.advance(dt,actor.motion,speed)
 if actor.motion.gesturing() and actor.motion.one_shot=="PickUp_Table":
  behavior.interact(actor.motion,actor.rig.to_global(Vector3(.09,.06,.28)),null,true)
 if guided:
  stow(actor)
  gear.stow_for_traversal()
  Parkour.pose(behavior,gait,a[14]*.01,float(a[15]))
  behavior.correctives.apply(dt)
  return
 var belt=gear.advance_switch(dt)
 var item=gear.presented_item
 if fishing:fish_pose(actor,a,h,dt)
 else:stow(actor)
 if not fishing and item!=null and gait not in ["slide","roll","bullet_jump","jetpack"]:
  var side="L" if item.socket=="hand.L" else "R"
  var view:Basis=actor.root.global_basis*Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,a[4]*.01)
  if item.action in [&"scan",&"channel"]:
   var aligned=behavior.carry_device(side,view,belt)
   if item.action==&"channel":
    aligned=aligned*Basis(Vector3.BACK,-.28)*Basis(Vector3.RIGHT,-.72 if a[3] in [5,13] else -.4)
    var wand=gear.equipped_model()
    if wand and wand.has_method("tint") and actor.tone!=a[7]:
     wand.tint(Kit.Spell.Fields.COLORS[int(a[7])]);actor.tone=a[7]
   gear.orient_model(aligned,1.-belt,behavior.palm_offset(side))
  else:behavior.carry(side,actor.root.global_position+Vector3.UP*.9+view.x*.19-view.z*.32,belt)
 behavior.correctives.apply(dt)
