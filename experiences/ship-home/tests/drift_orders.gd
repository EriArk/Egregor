# SPDX-License-Identifier: GPL-3.0-or-later
extends "drift.gd"
const Director=preload("res://scripts/region_director.gd")
const Orders=preload("res://scripts/drift_orders.gd")

func roundtrip(world) -> Dictionary:
 var data:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(Director.valid_save(data),"Serializable money supply, roster and field evidence")
 return data

func watches() -> void:
 var world=Director.new()
 var old:Dictionary=world.snapshot();old.erase("orbital")
 check(Director.valid_save(old),"Older campaign without orbital work")
 var ledger=world.orbital
 check(ledger.offers(world,1).is_empty(),"No invented island office")
 for port in world.PORTS:
  if not Orders.station(port):continue
  for slot in 8:
   for family in Orders.TYPES:
    var plan:=Orders.plan(port,slot,family)
    check(not plan.is_empty() and plan==Orders.plan(port,slot,family),"Stable station dispatch")
    check(R.CONTACTS[plan.target].sector==R.CONTACTS[port].sector,"Local route")
    var positions:=[]
    for step in plan.steps:
     check(step.point.length()<105. and not positions.has(step.point),"Distinct targets in tether range")
     positions.append(step.point)
 var rescue:=Orders.plan(0,0,"rescue")
 check(world.embark_party("full","Tour",world.Deck.SEATS),"Fill the current passenger cabin")
 check(not ledger.accept(world,0,rescue.id),"No room for survivors")
 world.disembark_party("full")
 check(not ledger.accept(world,15,rescue.id) and ledger.accept(world,0,rescue.id),"Only the issuer can reserve credits")
 check(not ledger.prove(world,rescue.id,rescue.target+1,0),"Wrong ship rejected")
 var bad:=roundtrip(world)
 bad.orbital.active.done=1
 check(not Director.valid_save(bad),"No rescue without actual people")
 bad=roundtrip(world);bad.orbital.active.slot=9
 check(not Director.valid_save(bad),"No future contract")
 check(ledger.release(world,rescue.id) and not ledger.release(world,rescue.id),"Single refund")
 check(world.ports["0"].credits==world.STATION_FLOAT,"All credits returned")
 world.advance(Orders.SHIFT+1,0)
 check(not ledger.accept(world,0,rescue.id),"Expired offer")
 var offer:=Orders.plan(0,1,"power")
 check(ledger.accept(world,0,offer.id),"New duty watch")
 world.advance(Orders.SHIFT,0)
 var saved:=roundtrip(world)
 world.restore(saved)
 check(world.orbital.job.id==offer.id,"Active assignment survives shift")

func open_dispatch(pc) -> void:
 pc.open_terminal();await frames(3)
 check(pc.portal.visible and pc.portal.keys.has("jobs"),"Docked terminal shows board")
 tap(JOY_BUTTON_B);await frames(4)
 check(pc.page==pc.BOARD,"Controller can reach board")

func play(family:String) -> void:
 var pc=h.computer
 f.reset(0);h.store.berth=0
 await open_dispatch(pc)
 var index:int=pc.items.find_custom(func(item):return item.get("plan",{}).get("family")==family)
 check(index>=0,"Offered "+family)
 if index<0:return
 pc.select(index);await frames(3);await shot("board-"+family)
 var world=a.world;var book=world.orbital
 var start:int=world.captain_credits
 if family=="rescue":
  h.store.writable=false;pc.activate();h.store.writable=true
  check(book.job.is_empty(),"Rejected save rolls back booking")
  pc.select(index)
 var previous:int=a.target
 tap(JOY_BUTTON_B);await frames(3)
 var job:Dictionary=book.job
 check(job.get("family")==family and a.target==previous and h.store.tracked_job==job.id,"Accept without routing "+family)
 if job.is_empty():return
 var journal=preload("res://scripts/journal_entries.gd")
 check(journal.plot(h,journal.find(h,job.id))=="" and a.target==job.target,"Plot from the journal")
 check(h.store.save(h.rows),"Save the explicit route")
 pc.close()
 if family=="rescue":
  h._load_profile(h.profile);h._pause(false);await frames(3)
  world=a.world;book=world.orbital
  check(book.job==job and a.target==job.target,"Reservation and chart destination restored")
  var port=f.station_rooms[0]
  port.guide_departure(Vector3(-13,0,26),job.id)
  check(port.concourse.destination=="berth" and port.concourse.guide.visible,"Trail starts inside the station")
  port.concourse.track("departures")
  port.guide_departure(Vector3(-13,0,26),job.id)
  check(port.concourse.destination=="departures","Respect a manual reroute")
  port.clear_departure();port.concourse.track("")
 roundtrip(world)
 if family=="rescue":
  # Keep the rescue route reproducible. interdiction.gd covers pirate encounters.
  a.raid.rng.seed=1
  w.sit();f.interact()
  for i in 20:f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(f.autopilot.resume(f),"Resume the plotted course on launch")
  for i in 4500:
   if not f.autopilot.active():break
   f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(a.range_to(job.target)<1.1 and h._leave_pilot(),"Fly out from actual station · "+a.reply)
  await preload("helm_wait.gd").settle(h.walker)
 else:position_ship(job.target)
 await frames(4)
 await suit_up()
 if e.phase!=e.Phase.SPACE:check(false,"Launch");return
 var detail=e.field.detail
 check(detail.contact==job.target and detail.targets.size()==job.steps.size(),"Matching fixtures")
 for i in job.steps.size():
  var site:Dictionary=detail.targets[i]
  var data:Dictionary=job.steps[i]
  if data.has("cell"):
   var cell:Vector3i=data.cell
   pose(G.ENTRY+Vector3.BACK*.5,G.ENTRY+Vector3.FORWARD*10.)
   check(detail.guide.is_finite() and detail.guide!=site.at,"Route uses passages")
   if family=="rescue":await frames(3);await shot("guide")
   var centre:=G.ENTRY+Vector3(cell)*G.STEP
   pose(centre+Vector3.FORWARD*1.6,site.at)
  else:
   pose(site.at-site.at.normalized()*(site.radius+1.86),site.at)
  await frames(5)
  check(e.task.get("step")==i,"Can reach "+family+" "+str(i))
  var cue=h.prompts
  check(cue.focus_id==e.cue_id() and cue.focus_id.begins_with("eva/job/"),"Offer current "+family+" objective")
  check(cue.hold_required==(family=="power"),"Only power requires holding the repair tool")
  check(cue.mark.text==cue.glyph("tool_primary" if family=="power" else "field_interact"),"Task binding "+family)
  if family=="power":
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(58);await shot("service")
   trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
   check(book.pending(i) and e.progress==0.,"Interrupted tool hold leaves module offline")
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(128);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
  else:
   await shot(family)
   if i==0:
    h.store.writable=false;tap(JOY_BUTTON_X);await frames(2);h.store.writable=true
    check(book.pending(i) and world.passengers()==0,"No phantom pickup")
   tap(JOY_BUTTON_X)
  await frames(4)
  check(not book.pending(i) and not book.prove(world,job.id,job.target,i),"Proof cannot replay")
  var saved:=roundtrip(world)
  if i==0 and job.steps.size()>1:
   world.restore(saved)
   check(not book.pending(i) and book.pending(1),"Partial progress resumes")
 if family=="power":
  check(detail.lighting!=null and book.powered(job.target,world.now),"Return lights activated")
  pose(G.ENTRY+Vector3.FORWARD*18.,G.ENTRY+Vector3.BACK*8.)
  await frames(4);await shot("exit")
 check(book.ready() and a.target==0,"Return course")
 if family=="rescue":
  var cell:Vector3i=job.steps[0].cell
  var rooms:Dictionary=e.field.zone.plan.route
  for hop in rooms.size()+1:
   pose(G.ENTRY+Vector3(cell)*G.STEP,G.ENTRY+Vector3.BACK*8.)
   var way:Dictionary=e.hud.return_beacon()
   check(way.get("direction","").strip_edges() in ["Exit","Up","Down"],"Gold return guide from every rescue room")
   if cell==Vector3i.ZERO:break
   check(way.at.is_equal_approx(f.to_global(e.field.centre+G.ENTRY+Vector3(rooms[cell])*G.STEP)),"Next adjacent doorway")
   cell=rooms[cell]
  pose(G.ENTRY+Vector3.BACK*9.,G.ENTRY)
  check(e.hud.return_beacon().get("at")==e.HATCH,"Ship replaces exit after leaving wreck")
 check(world.passengers()==job.seats and h.passengers.guests.size()==job.seats,"Actual cabin guests")
 check(world.captain_credits==start and not book.release(world,job.id),"No advance payout")
 e.finish();await frames(3)
 if family in ["recorder","assay"]:
  pc.open(1,0);await frames(3)
  check(pc.items.any(func(row):return row.id=="orbit-case"),"Sealed manifest visible")
  pc.close()
 if family=="rescue":
  w.sit()
  check(f.autopilot.resume(f),"Autopilot accepts automatic return course")
  for i in 4500:
   if not f.autopilot.active():break
   f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  f.interact();f.interact()
  check(f.mode==f.Mode.LANDING,"Request clearance and dock")
  for i in 110:
   if f.mode==f.Mode.BERTH:break
   h._physics_process(.1)
  check(f.mode==f.Mode.BERTH and f.berth==0 and world.captain_credits==start+job.fee and world.passengers()==0,"Automatic rescue handover on actual landing")
  h._leave_pilot()
  await preload("helm_wait.gd").settle(h.walker)
 else:
  f.reset(6);h.store.berth=6;h.receive_arrivals()
  check(book.ready() and world.captain_credits==start,"No payout at wrong port")
  f.reset(0);h.store.berth=0
  h.store.writable=false;h.receive_arrivals();h.store.writable=true
  check(book.ready() and world.captain_credits==start and world.passengers()==job.seats,"Failed settlement rolls back")
 h.receive_arrivals();h.receive_arrivals()
 check(world.passengers()==0 and book.job.is_empty() and not book.accept(world,0,job.id),"Unloaded once")
 check(world.captain_credits==start+job.fee,"Single payment "+family)
 if family=="power":check(book.powered(job.target,world.now) and not book.powered(job.target,world.now+Orders.SHIFT),"Power persists for one charge")
 roundtrip(world)

func run() -> void:
 watches()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://order-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;f=h.flight;a=f.avionics;e=h.eva
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(6)
 # The descriptor can select a different pilot and reload their equipment.
 preload("cargo_fixture.gd").fit(h)
 check(a.world.devices.online(),"Compression matrix fitted for the active pilot")
 for family in Orders.TYPES:await play(family)
 var credits:int=a.world.captain_credits
 var captain:String=h.profile
 h._load_profile("separate-qa");h._pause(false);await frames(3)
 check(a.world.orbital.receipts.is_empty() and a.world.captain_credits==0,"No cross-profile claims")
 h._load_profile(captain);h._pause(false);await frames(4)
 check(a.world.orbital.receipts.size()==4 and a.world.captain_credits==credits,"Receipts persist")
 for family in Orders.TYPES:check(a.world.record.count(family)==1,"One confirmed result per family · "+family)
 await open_dispatch(h.computer);await shot("paid");h.computer.close()
 if errors.is_empty():print("PASS: four generated orbital contracts, repairs, passengers, escrow and receipts")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
