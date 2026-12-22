# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
const Ark=preload("res://scripts/ruin_ark.gd")
const Fauna=preload("res://scripts/field_fauna.gd")
var observed:={}

func run()->void:
 await prepare_islands()
 var wild=h.wildlife
 for site in [1,3,9,10,11,15]:
  f.reset(site);h._outside(true)
  var c:int=f.Regions.BERTH_CONTACT[site]
  var climate=f.climates[c]
  f.avionics.orbit_time=fposmod(13.-climate.phase,24.)*climate.period/24.
  f.update_air(f.location)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  h._physics_process(.017)
  print("WILD ",site," ",climate.id," ",wild.grid_id)
  if site==1:check(wild.group!=null,"Orchard supports wildlife")
  if wild.group:
   formation=Trail.new();formation.frame=wild.group
   await visit(wild,site)
   formation=null
  h._outside(false)
  check(wild.group==null,"Despawn at boarding")
 for ark:Ark in f.arks:
  var site:int=h.store.BERTH_KEYS.find(ark.key)
  f.reset(site);h._outside(true);formation=ark
  var p:Vector3=ark.nodes[ark.tier[0].nest].p
  place(p);await frames(4);h._physics_process(.02)
  check(wild.group==null,"Dormant gallery")
  await use(ark,ark.tier[0].pump)
  place(p);await frames(4)
  for i in 210:
   ark.habitat_tick(1./60.,w.global_position)
   wild.tick(h,1./60.,ark)
  check(wild.group!=null and ark.biology.habitats[0].visits>0,"Pollinators sustain the habitat")
  if wild.group:
   print("WILD ",site," ",ark.key," ",wild.grid_id)
   await visit(wild,site)
  var last:Dictionary=wild.group.food.sample(wild.clock,wild.visits)
  place(Vector3.ZERO)
  wild.tick(h,.016,ark)
  check(wild.group==null,"Out of range releases wildlife")
  place(p);wild.tick(h,.016,ark)
  check(wild.group!=null and wild.group.food.patches[0].stock<=last.stock[0]+.001,"No replenishment on reentry")
  h._outside(false)
 for kind in Fauna.LABELS:
  check(observed.has(kind),"Original rig missing "+kind)
 check(observed.size()>Fauna.LABELS.size(),"New wildlife reached the scanner")
 print("FAUNA ", "PASS" if errors.is_empty() else str(errors).left(650))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func visit(wild,site:int)->void:
 var area=wild.group
 check(not area.animals.is_empty() and area.animals.size()<=3,"Active area bounded")
 for i in 400:area.step(.033,Vector3.ONE*18.,false)
 check(area.food.meals>0,"Residents ate on site "+str(site))
 for actor in area.animals:
  var kind:String=actor.genes.rig
  var p:Vector3=actor.position+Vector3.UP*actor.eye_level
  var aim:Vector3=formation.frame.to_local(area.to_global(p))
  var facing:Vector3=actor.basis.z
  var right:Vector3=actor.basis.x
  var camera:=aim+facing*.76+right*1.23+Vector3.UP*.265
  if kind=="spider":camera=aim+facing*.49+right*.66+Vector3.UP*.32
  if kind=="snake":camera=aim+facing*.32+right*1.04+Vector3.UP*.43
  if kind=="fish":camera=aim+facing*.36+right*.82+Vector3.UP*.16
  if not observed.has(kind) or site>=22:
   await view(camera,aim,"%d-"%site+kind)
   w.camera.make_current()
  if not observed.has(kind):
   observed[kind]=true
   var location:Vector3=area.position if site>=22 else Vector3.ZERO
   if location.distance_to(aim)<2.1:location-=right*2.6
   location.y=0. if site>=22 else .02
   await scan_samples({actor.genes.key:location})
   h.kit.select_slot(1);h.kit.tick(.02)
   check(h.kit.animal_focus!=null and h.kit.readout.text.contains(h.kit.observation) and h.kit.observation!="","Visible scanner behaviour")
   await frames(3)
   check(not h.prompts.bubble.visible,"Looking at a creature must not offer a seat")
   await shot(kind+"-known");h.kit.select_slot(0)
  if kind in Fauna.LABELS:
   check(actor.gait.is_playing() and actor.rig.get_bone_count()>=20,"Articulated gait "+kind)
  if actor.form:
   var pose:Transform3D=actor.form.head.global_transform
   actor.animate(.17,.06)
   check(not pose.is_equal_approx(actor.form.head.global_transform),"Moving head "+kind)
  else:check(kind in Fauna.LABELS,"Missing procedural form "+kind)
 var first=area.animals[0]
 area.step(.02,first.position,true)
 check(first.behavior=="Fleeing","Alarm response")
