# SPDX-License-Identifier: GPL-3.0-or-later
extends "territories.gd"
## Exercise the same crossing in port, in the field, over the shore protocol
## and in the pilot's journal. No live account or server is required.
const Flock=Ranges.Flock
const Tide=Flock.Tide
const Species=Flock.Species
var flights:=0
var saved:=0

func check_bindings()->void:
 var cue=h.prompts
 var original:=[cue.family,cue.gamepad]
 var layouts:={"playstation":["△","R2"],"nintendo":["X","ZR"],"xbox":["Y","RT"]}
 cue.gamepad=true
 for profile in layouts:
  cue.family=profile
  check([cue.glyph("field_swap"),cue.glyph("tool_primary")]==layouts[profile],"Pulse shortcuts "+profile)
 if cue.bindings:
  var bindings=cue.bindings
  var previous:Array=bindings.slots[2].duplicate()
  var toggle:int=previous.find(JOY_BUTTON_Y)
  var alt:int=previous.find(JOY_BUTTON_A)
  bindings.slots[2][toggle]=JOY_BUTTON_A;bindings.slots[2][alt]=JOY_BUTTON_Y
  check(cue.glyph("field_swap")=="A","Remapped Pulse shortcut")
  bindings.slots[2]=previous
  cue.gamepad=false
  check(cue.glyph("field_swap")=="Z" and cue.glyph("tool_primary")=="LMB","Keyboard and mouse")
 cue.family=original[0];cue.gamepad=original[1]

func run()->void:
 await prepare_islands()
 check_bindings()
 var port:=Flock.new()
 h.add_child(port)
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site);h.store.berth=site;h._outside(true)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  var wild:Wild=h.wildlife
  wild.tick(h,.016,null)
  var land:=wild.ranges
  land.plan.work(2000000)
  wild.tick(h,.016,null)
  var m:=land.model
  var base:=m.snapshot()
  for i in Species.ARRIVALS.size():
   check(m.accept(base),"Reset island "+str(site))
   var flow:=m.migration
   var departure:=i*Tide.PERIOD
   port.harbour(.03,departure-7.,1)
   var young:Dictionary=port.members[2].genes
   port.harbour(.03,departure+5.,1)
   check(port.members[2].genes==young and port.family==i,"Depart through the hoops")
   port.harbour(.03,departure+25.,1)
   check(port.members.is_empty(),"Quiet harbour")
   flow.index=-1;flow.seed(m,departure+Tide.travel(m.key))
   check(flow.family()==i and m.links[flow.first].has(flow.second),"Connected stops")
   m.advance(13.)
   var at:=land.to_global(m.points[flow.first]+Vector3.UP*7.)
   w.global_position=at;land.refresh=0.
   for j in 9:land.tick(.03,at,null,null)
   var flock:=land.flock
   check(flock.members.size()==3 and flock.members[2].genes==young and young.rig==Tide.RIGS[i],"Same juvenile at both ends")
   h.echoes.moves.step(1.);h.kit.select_slot(1);h.kit.tick(.4);h.kit.current_bearing("")
   check(h.kit.current_mark.is_finite(),"Scanner bearing")
   if site==1:
    var target:Vector3=flock.members[0].get_meta("aim").global_position
    w.camera.global_position=target+Vector3(.23,.54,1.4)
    w.camera.look_at(target)
    w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset
    var key:String=h.kit.scan_target()
    check(key==young.key,"Real scanner "+young.key)
    if key==young.key:h.kit.record(key)
   if i==0:exchange(land,m.snapshot(),at)
   if flow.fate==Tide.CAUGHT:
    check(land.prey and land.prey.genes==young and not flock.members[2].visible,"One captive, correct family")
    check(h.kit.current_warning and h.kit.current_action=="field_swap","Rescue prompt")
    var nest:Ranges.Colony=land.built[flow.first]
    var target:=nest.to_global(nest.hubs[1])
    var axis:=nest.basis*(nest.lanes[1][1]-nest.lanes[1][0]).normalized()
    var side:=land.global_basis*axis.cross(Vector3.UP).normalized()
    w.global_position=target-side*2.5-Vector3.UP*.95
    w.camera.global_position=target-side*2.5
    w.camera.look_at(target)
    h.kit.swap();w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset
    h.kit.tick(.02)
    check(h.kit.current_action=="tool_primary" and h.kit.current_ahead,"Switch to Pulse and aim at the web")
    h.kit.fire_pulse()
    check(flow.fate==Tide.SAVED,"Pulse reaches the trapped animal")
    if flow.fate!=Tide.SAVED:
     print("SHOT ",site," ",i," ",h.kit.pulses," ",h.kit.available()," ",h.echoes.moves.blocked(&"pulse"))
     continue
    land.tick(.03,at,null,null)
    check(flow.fate==Tide.SAVED and land.prey.behavior=="Escaped" and not flock.members[2].visible,"Shot frees a single juvenile")
    for j in 24:land.tick(.1,at,null,null)
    # Another nearby web may now hold a local insect. Verify identity,
    # location and release instead of assuming the whole forest is empty.
    check(flock.members[2].visible and flock.members[2].genes==young and land.escape<=0.,"Young rejoins parents")
    if land.prey:
     check(land.trapped_at!=flow.first and m.snared(land.trapped_at) and land.prey.genes.key==Ranges.FAUNA[land.biome][1],"Only an unrelated snare may remain")
    saved+=1
   m.advance((15-flow.phase())*4.)
   check(flow.roost()==flow.second,"Second stop")
   land.tick(.1,at+Vector3.UP*140.,null,null)
   check(flock.members.is_empty(),"Cull distant bodies")
   flights+=1
  h.kit.reload_pulse();h.kit.tick(1.)
  h._outside(false)
 for discovered in [false,true]:
  f.avionics.world.lumi=discovered
  var library=preload("res://scripts/seeker_index.gd").new()
  library.compile(h)
  var notes:=0
  for key in Species.ARRIVALS:
   if library.facts.has(key):
    check(("Pale Harbour" in library.facts[key].text)==discovered,"No early disclosure")
    notes+=1
  check(notes==8,"Bestiary updates without rescanning")
 check(flights==80 and saved>0,"Ten islands, eight families, rescue")
 print("LIGHTSTREAM ",flights," journeys / ",saved," rescues · ","PASS" if errors.is_empty() else str(errors).left(450))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
