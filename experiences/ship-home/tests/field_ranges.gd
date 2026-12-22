# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
## Probe actual island collisions and budgets, not just the list of species.
const Fauna=preload("res://scripts/field_fauna.gd")
const Guide=preload("res://scripts/field_catalogue.gd")
const Species=Fauna.Species
const Form=Fauna.Habitat.Animal.Form
var found:={}
var forms:={}
var patches:=0

func run()->void:
 await prepare_islands()
 var wild=Fauna.new()
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site)
  var c:int=f.Regions.BERTH_CONTACT[site]
  var climate=f.climates[c]
  f.avionics.orbit_time=fposmod(13.-climate.phase,24.)*climate.period/24.
  f.update_air(f.location)
  h.store.berth=site;h._outside(true);w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  await frames(4)
  var dock:Vector3=f.BERTHS[site]+Vector3.UP*f.GROUND_Y
  wild.berth=site
  var before:=patches
  var native:=Species.local_keys(climate.id)
  var pitch:=20. if climate.id=="orchard" else 30.
  for x in range(-5,6):
   for z in range(-6,4):
    var guest:Vector3=f.to_global(dock+Vector3(pitch*x,0.,pitch*z))
    wild.clear()
    wild.island(f,1.,guest)
    if not wild.group:continue
    patches+=1
    var group=wild.group
    check(group.animals.size()>=2 and group.animals.size()<=3,"Energy cap "+wild.grid_id)
    # Observe all first sightings on the same clock. Advancing 11 seconds
    # per resident meant later subjects could already have been eaten.
    var checks:={}
    for actor in group.animals:
     var id:String=actor.genes.key
     if Species.KINDS.has(id) and not found.has(id):checks[actor]=[actor.position,actor.form.head.global_transform,false,false]
    if checks.is_empty():continue
    for j in 330:
     group.step(1./30.,Vector3.ONE*99.,false)
     for subject in checks:
      var stats:Array=checks[subject]
      if subject.position.distance_to(stats[0])>.4:stats[2]=true
      if subject.behavior=="Feeding":stats[3]=true
    for actor in checks:
     var key:String=actor.genes.key
     if not Species.KINDS.has(key):continue
     check(key in native,"Range "+key)
     if found.has(key):continue
     found[key]=wild.grid_id
     var record:=Guide.entry(key)
     check(record.size()==3 and record[0]=="Wildlife" and record[1]==key.capitalize(),"Field guide "+key)
     check(actor.form!=null and actor.eye_level>.05 and actor.pace>.0,"Active form "+key)
     forms[actor.genes.rig]=true
     var first:Transform3D=checks[actor][1]
     check(checks[actor][2] and checks[actor][3],"Movement and feeding "+key)
     check(actor.form.head.global_transform.is_finite() and not first.is_equal_approx(actor.form.head.global_transform),"Pose "+key)
     group.step(.05,actor.position,true)
     check(actor.behavior=="Fleeing","Flee "+key)
     var clone:=Fauna.new()
     clone.make(f,group.position,group.sites,wild.grid_id,climate.id,false)
     # Several turns must still produce a bounded angle on the wire.
     actor.rotation.y+=TAU*3.
     var state:=wild.snapshot()
     clone.follow(state)
     if not clone.targets.is_empty():clone.smooth(.1)
     check(clone.targets.size()==group.animals.size(),"Peer snapshot "+key)
     for k in group.animals.size():
      check(clone.group.animals[k].genes==group.animals[k].genes,"Peer identity "+key)
     clone.leave()
  print("RANGE ",climate.key," · ",patches-before," patches · ",found.size()," new species so far")
  wild.leave()
  h._outside(false)
 for key in Species.KINDS:check(found.has(key),"Unreachable "+key)
 for family in [Form.GRAZERS,Form.LIZARDS,Form.SNAKES,Form.INSECTS,Form.BIRDS,Form.ODDITIES]:
  for kind in family:check(forms.has(kind),"Missing body plan "+kind)
 var saved={"goldwing":0}
 for key in found:saved[key]=saved.size()%3
 h.store.field_scans=saved.duplicate()
 h.store.last_scan="kiln-ram"
 check(h.store.save(h.rows),"Save bestiary "+h.store.error)
 h.store.load_home("trial")
 check(h.store.writable and h.store.field_scans.size()==saved.size() and saved.keys().all(func(key):return h.store.field_scans.get(key,-1)==saved[key]) and h.store.last_scan=="kiln-ram","Reload existing and new scans "+h.store.error)
 print("FIELD RANGES ",found.size()," species / ",forms.size()," forms / ",patches," patches · ", "PASS" if errors.is_empty() else str(errors).left(450))
 h.queue_free();await process_frame
 quit(int(not errors.is_empty()))
