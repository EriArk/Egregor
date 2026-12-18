# SPDX-License-Identifier: GPL-3.0-or-later
extends "drift_orders.gd"
const Journal=preload("res://scripts/journal_entries.gd")

func play_call() -> void:
 var pc=h.computer
 var world=a.world
 var calls=world.calls
 var book=world.orbital
 var tick:=int(world.now/calls.PERIOD)
 var incident:Dictionary=calls.broadcast(0,tick,world.FLEET)
 var job:Dictionary=incident.plan
 var title:String=job.title
 var start:int=world.captain_credits
 var ordinary:=Orders.plan(job.port,int(world.now/Orders.SHIFT),job.family)
 check(ordinary.id!=job.id and job.title!=ordinary.title,"Separate signal "+title)
 check(not book.accept(world,job.port,job.id) and not calls.accept(world,job.id),"No desk or blind acceptance")
 position_ship(job.target)
 pc.open(pc.SIGNALS,0)
 var tuner=pc.receiver.tuner
 var peak:Dictionary=tuner.signal_peak()
 check(peak.get("key")==job.id,"Local incident on dial")
 if peak.is_empty():return
 preload("receiver_capture.gd").centre(tuner,peak)
 check(tuner.decoding==job.id and not pc.action.visible,"Filter stage after tuning")
 var filters=tuner.filters
 filters.mode=filters.target_mode;filters.adjust(-filters.error())
 tuner.advance_decode(.85)
 check(tuner.elapsed>0 and calls.heard.is_empty(),"Partial reception")
 pc.leave_page()
 check(not pc.visible and calls.download==filters,"Walking away leaves the receiver tuned")
 tuner._process(3.)
 check(filters.elapsed>3. and calls.heard.is_empty(),"Receive in background without revealing a quest")
 pc.open_receiver()
 check(tuner.filters==filters and tuner.linked(),"Return to the same link")
 tuner.advance_decode(filters.duration*1.6)
 check(tuner.showing_complete and not pc.receiver.ticket.visible and not pc.action.visible,"Download completed before offer")
 tuner._process(1.)
 check(pc.receiver.ticket.visible and not tuner.visible and book.job.is_empty(),"One offer after tuning")
 if not pc.receiver.reviewing():return
 await shot("call-"+job.family)
 tap(JOY_BUTTON_A)
 check(pc.receiver.scanning() and calls.inbox(world).size()==1,"Back keeps the offer")
 tap(JOY_BUTTON_LEFT_SHOULDER)
 h.store.writable=false;tap(JOY_BUTTON_X);h.store.writable=true
 world.restore(roundtrip(world))
 check(pc.receiver.scanning() and calls.inbox(world).size()==1 and calls.carrier(a).is_empty(),"Later survives reload without another write")
 check(book.job.is_empty() and world.captain_credits==start,"No reservation for saved call")
 pc.refresh();pc.select(0)
 var target:int=a.target
 tap(JOY_BUTTON_B)
 check(pc.page==pc.LOGBOOK and book.job==job and a.target==target,"Explicit acceptance without plotting")
 check(pc.action.position==Vector2(879,608) and not pc.receiver.ticket.visible,"Restore console controls")
 if book.job.is_empty():return
 pc.close()
 var row:=Journal.find(h,job.id)
 check(row.steps.size()==job.steps.size()+2 and row.title==title,"Journal with real objectives")
 check(Journal.plot(h,row)=="" and a.target==job.target,"Explicit tracking")
 var corrupt:=roundtrip(world)
 corrupt.orbital.active.done=2
 check(not Director.valid_save(corrupt) and not book.prove(world,job.id,job.target,1),"No skipping clues")
 await frames(4);await suit_up()
 if e.phase!=e.Phase.SPACE:return
 var detail=e.field.detail
 for i in job.steps.size():
  var site:Dictionary=detail.targets[i]
  var data:Dictionary=job.steps[i]
  check(detail.fixtures[i].visible and (i+1==job.steps.size() or not detail.fixtures[i+1].visible),"Reveal one objective")
  if data.has("cell"):
   var centre=G.ENTRY+Vector3(data.cell)*G.STEP
   pose(centre+Vector3.FORWARD*1.6,site.at)
  else:pose(site.at-site.at.normalized()*(site.radius+1.86),site.at)
  await frames(4)
  check(e.task.get("step")==i and e.cue_label()==site.cue,"Reach "+data.label)
  if job.family=="power":
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(137);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
  else:tap(JOY_BUTTON_X)
  await frames(4)
  check(not book.pending(i) and not book.prove(world,job.id,job.target,i),"Proof once "+data.label)
  if i==0:
   check(world.passengers()==0,"A hatch cannot embark a passenger")
   world.restore(roundtrip(world))
   check(book.job==job and book.actionable(1),"Restore the next trace")
 check(book.ready() and world.passengers()==job.seats,"Complete "+title)
 e.finish();await frames(3)
 f.reset(R.CONTACTS[job.port].site);h.store.berth=f.berth;h.receive_arrivals();h.receive_arrivals()
 check(world.captain_credits==start+job.fee and book.paid(job) and not book.paid(ordinary),"Separate receipt "+title)
 check(Journal.history(h).any(func(p):return p.key==job.id),"Archived "+title)
 check(world.record.recent.any(func(item):return item.get("case")==job.id and item.outcome==job.outcome),"Recorded outcome "+title)
 world.restore(roundtrip(world))
 check(book.offers(world,job.port).any(func(item):return item.id==ordinary.id),"Ordinary work still available")
 print("Signal resolved: ",title)

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://signal-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;f=h.flight;a=f.avionics;e=h.eva
 await frames(6);h.training.dismiss_intro()
 for i in 4:
  var start:int=a.world.now
  await play_call()
  if not errors.is_empty():break
  a.world.advance(Orders.Signals.PERIOD-start%Orders.Signals.PERIOD-(a.world.now-start),0)
 if errors.is_empty():print("PASS: four signal-only journeys, explicit decisions, field proof and journal")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
