# SPDX-License-Identifier: GPL-3.0-or-later
extends "dock.gd"
const Director=preload("res://scripts/region_director.gd")
const Calls=Director.Calls
const Capture=preload("receiver_capture.gd")

func run() -> void:
 var families:={}
 for region in R.NAMES.size():
  for cycle in 4:
   var event:=Calls.broadcast(region,cycle,Director.FLEET)
   check(not event.is_empty(),"No transmitter in region "+str(region))
   if event.is_empty():continue
   families[event.plan.family]=true
   check(event==Calls.broadcast(region,cycle,Director.FLEET),"Reproducible incident")
   for point in [event.source,event.plan.target,event.plan.port]:
    check(R.CONTACTS[point].sector==region,"Local transmission and destination")
 check(families.size()==4,"Every type of call")
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://relay-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;f=h.flight;a=f.avionics;e=h.eva
 await frames(4)
 var pc=h.computer
 var event:=Calls.broadcast(0,0,Director.FLEET)
 var job:Dictionary=event.plan
 position_ship(job.target,Vector3.UP*85)
 var world=a.world
 var book=world.orbital
 world.advance(13,0)
 a.enabled[2]=false
 check(world.calls.carrier(a).is_empty(),"Sensors required")
 a.enabled[2]=true
 f.location+=Vector3.UP*60000
 world.advance(1,0)
 check(world.calls.carrier(a).is_empty(),"No remote interception")
 f.location=a.position_of(job.target)+Vector3.UP*85
 a.reply_time=0;a.update_traffic(1)
 check(world.calls.inbox(world).is_empty() and not world.calls.carrier(a).is_empty(),"Flight reveals a carrier without intercepting a job")
 var stale:=Calls.Filters.new()
 stale.begin({"key":"stale","tone":"power"},a.sector)
 stale.mode=stale.target_mode;stale.adjust(-stale.error())
 stale.receive(stale.duration)
 check(stale.complete() and not world.calls.decode(a,stale) and world.calls.heard.is_empty(),"A completed transfer for another signal does not count")
 pc.open(pc.SIGNALS,0)
 var tuner=pc.receiver.tuner
 var channel:int=tuner.band.channels.find_custom(func(ch):return ch.kind=="request")
 check(tuner.visible and channel>=0,"Scanner finds local carrier")
 if channel<0:quit(1);return
 Capture.centre(tuner,tuner.band.channels[channel])
 check(tuner.decoding==job.id and world.calls.heard.is_empty(),"Centring alone does not decode")
 var filters=tuner.filters
 filters.mode=filters.target_mode;filters.adjust(-filters.error())
 check(not world.calls.decode(a,filters) and not world.calls.accept(world,job.id),"Matching filters are not a download")
 tuner.advance_decode(filters.duration-1.)
 check(not filters.complete() and not world.calls.decode(a,filters) and not world.calls.accept(world,job.id),"Even 99 percent is not a quest")
 check(world.calls.snapshot().is_empty() and not pc.receiver.reviewing() and preload("res://scripts/journal_entries.gd").later(h).is_empty(),"No partial calls in the save, scanner or journal")
 h.store.writable=false;tuner.advance_decode(1.1);h.store.writable=true
 check(filters.retry and pc.action.text=="Retry save","Completed signal buffered for explicit retry")
 check(world.calls.heard.is_empty() and pc.receiver.scanning(),"Failed capture can be retried")
 tuner.advance_decode(6.)
 check(world.calls.heard.is_empty(),"Retry only on request")
 pc.activate()
 check(tuner.showing_complete and not pc.action.visible and not pc.receiver.reviewing(),"Show 100 percent first after retry")
 tuner._process(1.)
 check(world.calls.inbox(world).size()==1 and book.job.is_empty(),"Lock receives one offer without booking")
 check(world.calls.carrier(a).is_empty(),"No repeat offer")
 pc.close()
 var state:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(Director.valid_save(state),"Interception survives JSON")
 var wrong:=state.duplicate(true);wrong.heard["0"]=57
 check(not Director.valid_save(wrong),"No future transmission")
 world.restore(state)
 pc.open(0);pc.select_page(pc.SIGNALS)
 check(find_row(pc,"orbit-job")>=0,"Visible in Signals")
 await frames(4);await shot("signal")
 var before:int=world.ports[str(job.port)].credits
 h.store.writable=false;pc.activate();h.store.writable=true
 check(pc.page==pc.SIGNALS and pc.action.visible,"Failed remote booking keeps retry available")
 check(book.job.is_empty() and world.calls.inbox(world).size()==1 and world.ports[str(job.port)].credits==before,"Failed save restores call and money")
 pc.activate()
 check(pc.page==pc.SIGNALS and pc.receiver.scanning() and book.job.get("id")==job.id and a.target==job.target,"Remote reservation and plot")
 await frames(3);await shot("accepted")
 check(not world.calls.accept(world,job.id) and world.ports[str(job.port)].credits==before-job.fee,"Escrow once")
 pc.close()
 world.advance(Calls.WINDOW,0)
 check(book.job.get("id")==job.id,"Accepted jobs outlast a signal")
 check(Director.valid_save(world.snapshot()),"Balanced escrow")
 for i in job.steps.size():check(book.prove(world,job.id,job.target,i),"Field proof")
 check(book.land(world,job.port)!="" and book.land(world,job.port)=="","Paid once")
 check(Director.valid_save(world.snapshot()) and world.captain_credits==job.fee,"Valid payout")
 world.restore(state)
 world.advance(Calls.WINDOW-world.now,0)
 check(world.calls.inbox(world).size()==1 and world.calls.carrier(a).is_empty(),"Carrier expires but its saved message remains")
 check(not world.news.any(func(n):return Calls.CALLS[job.family][1] in n.text),"No contradictory auto-resolution")
 world.advance(Calls.PERIOD-world.now,0)
 f.location=a.position_of(3)+Vector3.UP*30
 a.select(3);a.hail()
 check(world.calls.inbox(world).size()==1 and a.received_from==3,"Hailing gives the route, not a new quest")
 var relay:Dictionary=world.calls.carrier(a)
 check(not relay.is_empty() and Capture.receive(a,relay.key),"Tune in through a passing freighter")
 var old:Dictionary=world.snapshot()
 check(world.calls.inbox(world).size()==2 and Director.valid_save(old),"Two saved calls in one region")
 pc.open_receiver()
 var radio=pc.receiver.tuner
 check(radio.memory.visible and radio.saved_count==2,"Two calls on a single receiver key")
 radio.memory.pressed.emit()
 check(pc.receiver.reviewing() and pc.items[pc.index].id_check==relay.key,"Newest first")
 pc.receiver.ticket.turners[1].pressed.emit()
 check(pc.receiver.reviewing() and pc.items[pc.index].id_check==job.id,"Older message available on receiver")
 pc.close()
 var later_job:Dictionary
 for cycle in range(4,100,4):
  var newer:=Calls.broadcast(0,cycle,world.FLEET)
  if newer.plan.port!=job.port:continue
  later_job=newer.plan
  world.advance(cycle*Calls.PERIOD-world.now,0)
  break
 f.location=a.position_of(later_job.target)+Vector3.UP*45
 check(Capture.receive(a,later_job.id) and world.calls.accept(world,later_job.id),"Accept newer call first")
 for i in later_job.steps.size():check(book.prove(world,later_job.id,later_job.target,i),"Newer proofs")
 check(book.land(world,later_job.port)!="" and not book.paid(job),"Newer payout cannot mark an older incident paid")
 var fresh:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(Director.valid_save(fresh),"Pending calls survive later payouts")
 var legacy:=fresh.duplicate(true)
 var receipt_key:String=book.receipt_key(later_job)
 var old_key:String="signal/%d/%s"%[later_job.port,later_job.family]
 legacy.orbital.receipts[old_key]=legacy.orbital.receipts[receipt_key]
 check(not Director.valid_save(legacy),"No duplicate legacy and current receipt")
 legacy.orbital.receipts.erase(receipt_key)
 check(Director.valid_save(legacy),"Read previous receipt format")
 world.restore(legacy)
 check(book.paid(later_job) and world.calls.accept(world,job.id) and not world.calls.accept(world,job.id),"Older call still available exactly once")
 check(Director.valid_save(world.snapshot()),"Out of order escrow validates")
 if errors.is_empty():print("PASS: regional calls, interception, expiry, log, ship relay, escrow and payment")
 h.queue_free();await frames(5);quit(0 if errors.is_empty() else 1)
