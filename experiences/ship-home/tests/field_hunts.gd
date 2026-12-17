# SPDX-License-Identifier: GPL-3.0-or-later
extends "territories.gd"
const Tracks=preload("res://scripts/field_tracks.gd")
const Work=Shore.Work
var species:={}
var tracks:=0
var outcomes:={}
var strikes:=0
var raids:=0

func run()->void:
 await prepare_islands()
 claims()
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site);h.store.berth=site;h._outside(true)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  var wild:Wild=h.wildlife
  wild.tick(h,.016,null)
  wild.ranges.plan.work(2000000)
  wild.tick(h,.016,null)
  survey(wild.ranges)
  h._outside(false)
 check(outcomes.has("herd") and outcomes.has("fed") and outcomes.has("miss") and raids>0,"Patrol outcomes include raids, alternative food and escape")
 check(visited==10 and species.size()==7 and tracks==10,"One hunter per biome and readable trails")
 print("FIELD HUNTS ",visited," islands / ",species.size()," species / ",tracks," trails / ",strikes," ambushes / ",raids," raids / ",outcomes," / max ",payload," bytes · ","PASS" if errors.is_empty() else str(errors).left(350))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func claims()->void:
 var work:=Work.new()
 var rows:={"A":{"w":[1,Work.GAME,0]},"B":{"w":[1,Work.GAME,0]}}
 check(work.assign(1,rows,0)==[["A",1,Work.GAME,0]],"One shot claims a herd")
 rows.A.w[2]=-1
 var done:=work.assign(1,rows,100)
 check(Work.valid_result(JSON.parse_string(JSON.stringify(done))) and done==[["A",1,Work.GAME,-1]],"Closed hunt is attributed to the winner")
 check(work.assign(1,rows,900)==done,"Second shooter receives no grant")
 check(not Work.allowed(0,Work.GAME) and not Work.valid([9,Work.GAME,1]),"No station hunts or peer-provided yields")

func survey(land:Ranges)->void:
 var m:=land.model
 var hunt:=m.hunt
 # Exercise every hunter on shift. Day/night gating is tested in field_cycles.
 var c:=land.climate
 var hour:=1. if land.rhythm.hunter in land.rhythm.NOCTURNAL else 10.
 f.avionics.orbit_time=fposmod(hour-c.phase,24.)*c.period/24.
 visited+=1
 var start:=m.snapshot()
 var at:=land.to_global(m.along(m.travelled)+Vector3.UP*8.)
 for j in 6:land.tick(.04,at,null,null)
 check(land.herd.size()==4 and land.herd[1].get_meta("adult") and not land.herd[2].get_meta("adult"),"Forager and calf")
 if visited==1:
  provisions(land)
  check(m.accept(start),"Restore herd for guest")
  for i in 5:land.tick(.02,at,null,null)
  shared_hunt(land)
 check(m.accept(start),"Restore the initial island")
 var connected:=false
 for i in m.component(m.source):
  if m.cells[i].kind==T.DEN and m.families.sites.has(i):connected=true
 check(connected,"Reachable den on "+m.key)
 m.advance(4.)
 check(hunt.den>=0 and hunt.target in m.links[hunt.den],"Surveyed territory")
 if hunt.den<0:return
 var initial:=hunt.path[0]
 for i in 50:
  var p:=hunt.along(hunt.distance_at(hunt.time(m)))
  land.tick(.24,land.to_global(p+Vector3.UP*8.),null,null)
 var actor=land.tracks.hunter
 check(actor and actor.visible and actor.position.distance_to(initial)>1. and actor.behavior=="Stalking","Hunter leaves its own den")
 if actor:species[actor.genes.key]=true
 var marks:Array=land.tracks.lines[1]
 var trail:Array=land.tracks.lines[0]
 if marks or trail:tracks+=1
 for line in [marks,trail]:
  check(line.size()<=Tracks.MAX_SIGNS,"Bounded track cache")
  for sign in line:
   check(sign.mark.key in Tracks.SIGNS and sign.position.is_finite() and sign.basis.y.y>.7,"Grounded scannable mark")
 if visited==1:
  var sign=marks.back()
  point_at(sign.mark.global_position,Vector3(.15,1.68,1.1))
  h.kit.select_slot(1);point_at(sign.mark.global_position,Vector3(.15,1.68,1.1))
  check(h.kit.scan_target()=="hunter-trail","Aim at actual paw prints")
  h.kit.held=true;h.kit.tick(.26);h.kit.tick(.31)
  check(h.kit.known("hunter-trail") and h.kit.readout.text.contains("Duskbrush"),"Read species and bearing")
 m.advance(10.)
 var wait:=hunt.along(hunt.distance_at(hunt.time(m)))
 var eye:=land.to_global(wait+Vector3.UP*7.)
 land.tick(.1,eye,null,null)
 check(land.tracks.hunter.behavior=="Ambushing","Wait in cover")
 if visited==1:exchange(land,m.snapshot(),eye)
 m.advance(8.5)
 land.tick(.1,eye,null,null)
 check(land.tracks.hunter.behavior=="Pouncing","Final strike")
 m.advance(12.)
 land.tick(.1,eye,null,null)
 check(land.tracks.hunter.behavior=="Returning","Walk back home")
 land.tick(.55,eye+Vector3.UP*130.,null,null)
 check(not land.tracks.hunter and not land.tracks.nearest,"No distant hunter or sign marker")
 # Sample multiple seasons without requiring a player near the encounter.
 for i in 18:
  m.advance(64.-hunt.time(m)+35.)
  var count:=hunt.size()
  if hunt.raid:raids+=1
  var snap:=m.snapshot()
  check(m.accept(snap) and snap==m.snapshot(),"Mid-strike persistence")
  payload=maxi(snap.length(),payload)
  m.advance(1.)
  var key:="herd" if hunt.size()<count else "fed" if hunt.fed else "miss"
  outcomes[key]=outcomes.get(key,0)+1
  strikes+=1

func point_at(target:Vector3,offset:Vector3)->void:
 w.global_position=target+offset-Vector3.UP*.95
 w.camera.global_position=target+offset
 w.camera.look_at(target)
 w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset

func provisions(land:Ranges)->void:
 var m:=land.model
 var world=f.avionics.world
 var life=world.life
 var before:int=life.town(land.contact).herd
 var kit=h.kit
 var pos:Vector3=land.herd[1].get_meta("aim").global_position
 kit.select_slot(3)
 point_at(pos,Vector3(.24,.85,2.8))
 check(kit.hunt.focus(h)==1 and kit.hunt.reason(h,1).contains("Scan"),"Find mature forager")
 kit.select_slot(1)
 point_at(pos,Vector3(.24,.85,2.8))
 kit.held=true;kit.tick(.9);kit.tick(.9)
 check(kit.known(land.herd[1].genes.key),"Scan individual")
 kit.swap();point_at(pos,Vector3(.24,.85,2.8))
 kit.hunt.cue(h)
 check(kit.hunt.action=="field_aim" and kit.hunt.reason(h,0).contains("protected") and kit.hunt.reason(h,2).contains("protected"),"Pulse safety")
 check(not kit.hunt.shoot(h).is_finite(),"No hip fire")
 w.field_aiming=true;kit.hunt.cue(h)
 check(kit.hunt.action=="tool_primary","Deliberate trigger prompt")
 life.pantry.game=life.CAP
 check(not kit.hunt.shoot(h).is_finite() and m.hunt.size()==4,"Full pantry spares herd")
 life.pantry.game=0
 var directory:String=h.store.directory
 h.store.directory="user://blocked-save"
 var blocker:=FileAccess.open(h.store.directory,FileAccess.WRITE)
 blocker.close()
 kit.hunt.shoot(h)
 h.store.directory=directory
 check(life.pantry.game==0 and m.hunt.size()==4 and life.town(land.contact).herd==before,"Save failure rolls back the entire catch")
 h.echoes.moves.step(1.)
 kit.fire_pulse()
 kit.hunt.collect(h)
 check(life.pantry.game==1 and m.hunt.size()==3 and life.town(land.contact).herd==before-1,"One Pulse shot supplies one portion and reduces both populations")
 land.tick(.05,land.to_global(m.points[m.source]),null,null)
 check(land.herd.size()==3 and not land.herd[1].get_meta("adult"),"Calf is never promoted to prey")
 if life.pantry.game!=1:return
 var g=h.galley
 g.open(false);g.selected=g.BOOK.data.recipes.size()+g.Life.MENU.find_custom(func(x):return x[0]=="game")
 check(g.stocked() and g.recipe.name=="Wild steak","Ship recipe uses field game")
 g.step=g.Step.RESULT;g.cook_player=h.profile
 check(g.use_local(false) and not g.use_local(false) and life.pantry.game==0,"Only one steak")
 check(world.get_script().valid_save(JSON.parse_string(JSON.stringify(world.snapshot()))),"Campaign snapshot with game")
 g.close()

# Drive the guest through a real local reservation, then restore the
# pre-shot model on the leader and deliver the closing edge twice.
func shared_hunt(land:Ranges)->void:
 var m:=land.model
 var at:=land.herd[1].get_meta("aim").global_position as Vector3
 var before:=m.snapshot()
 var previous=h.region_session.shore
 var guest:=LocalShore.new()
 guest.h=h;guest.work.h=h;guest.me="guest";guest.lead="owner";guest.site=1
 guest.net={"members":{"owner":true}}
 h.region_session.shore=guest
 h.kit.select_slot(3);w.field_aiming=true
 point_at(at,Vector3(.24,.85,2.8))
 var life=f.avionics.world.life
 var portions:int=life.pantry.get("game",0)
 var owner:=LocalShore.new()
 owner.h=h;owner.work.h=h;owner.me="owner";owner.lead="owner";owner.site=1
 var p:Vector3=f.to_local(w.global_position)-f.BERTHS[1]
 owner.net={"poses":{"guest":[2,1,p.x,p.y,p.z,0,0]},"members":{"guest":true}}
 check(h.kit.hunt.shoot(h).is_finite() and guest.work.kind==Work.GAME and life.pantry.get("game",0)==portions,"No guest yield until grant")
 var actors:={"guest":{"w":guest.work.input()},"other":{"w":[1,Work.GAME,0]}}
 var grant:Array=JSON.parse_string(JSON.stringify(owner.work.assign(1,actors,120)))
 guest.work.apply(grant);guest.work.apply(grant)
 check(guest.work.done and life.pantry.game==portions+1,"Double guest grant pays once")
 actors.guest.w=guest.work.input()
 var closed:Array=JSON.parse_string(JSON.stringify(owner.work.assign(1,actors,240)))
 guest.work.apply(closed)
 check(m.accept(before) and m.hunt.size()==4 and not guest.work.kind,"Guest finished, resume leader view")
 h.region_session.shore=owner
 owner.work.apply(grant);owner.work.apply(closed);owner.work.apply(closed)
 check(m.hunt.size()==3 and life.pantry.game==portions+1,"Leader mirrors once without receiving supplies")
 h.region_session.shore=previous
