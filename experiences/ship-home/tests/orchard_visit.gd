# SPDX-License-Identifier: GPL-3.0-or-later
extends "orchard_passage.gd"
## A deferred favour, a through passenger and the last walk down the canal.
## The existing Orchard Passage test covers the private seat and the courier.
const Entries=preload("res://scripts/journal_entries.gd")
const Language=preload("res://scripts/game_language.gd")

func snap(label:String) -> void:
 if shots=="" or DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 print("FRAME ",label)
 check(root.get_texture().get_image().save_jpg(shots.path_join(label+".jpg"),.96)==OK,label)

func show_passenger(reed):
 if shots=="":return
 for actor in reed.guests:
  if actor.get_meta("traveller","")!=T.PARTY+"/0":continue
  var lens:=Camera3D.new()
  reed.add_child(lens)
  var spot:Vector3=reed.to_local(actor.global_position)
  lens.position=Vector3(-.97,1.21,.41 if spot.z<0. else -.41)
  lens.look_at(reed.to_global(Vector3(spot.x-.29,.88,spot.z)))
  lens.fov=52.
  var climate=f.climates[1]
  var clock:float=f.avionics.orbit_time
  f.avionics.orbit_time=fposmod(10.-climate.phase,24.)*climate.period/24.
  f.update_air(f.to_local(lens.global_position))
  h.walker.hide();h.game_hud.hide();lens.make_current()
  await snap("04b-reed")
  f.avionics.orbit_time=clock
  h.walker.show();h.game_hud.show();h.walker.camera.make_current();lens.queue_free()
  return

func finish():
 print("ORCHARD VISIT: ","PASS" if errors==0 else str(errors))
 h.queue_free();await process_frame;quit(int(errors>0))

func refresh():
 h.job_tracker._process(1.)
 h.beacons._process(1.)

func nearby(name:String):
 var node=h.orchard.objects[name]
 var point:Vector3=node.global_position
 h.walker.global_position=point+Vector3(-.77,.07,-.64)
 h.walker.velocity=Vector3.ZERO;h.walker.reset_physics_interpolation()
 h.walker.yaw=-2.44;h.walker.pitch=-.16
 refresh()
 check(h.beacons.marker.is_finite() and h.beacons.marker.distance_to(point)<2.,"On foot beside "+name)
 check(h._station()=="orchard/"+name,"Physical guide reaches "+name+" · "+h._station())

func publish(plan:String):
 var feed=pc.captain_freight
 feed.office.receive(feed,{"player_id":feed.account_id,"project":feed.office.PROJECT,"phase":"open",
  "options":[],"active":{},"done":{},"choice":"","left":0,"winner":plan,"reason":""},"")

func run()->void:
 var display=root.get_node("GameDisplay")
 if shots!="":
  display.bindings=load("res://title/bindings.gd").new()
  Language.choose(Language.LANGS.find(OS.get_environment("VOYAGE_LANGS")))
 h=load("res://main.tscn").instantiate();root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://apple-trees-"+str(Time.get_ticks_usec());f=h.flight;pc=h.computer
 reload_profile();await process_frame
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if avatar!="":check(h.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(avatar))),"Clothed pilot")
 h.training.dismiss_intro();h.set_physics_process(false)
 # Independent clue and a replayable sound. No introduction, route or payment.
 land(19);stand("archive",Vector3.BACK*.89)
 h._interact()
 check(w.record.memories.size()==1 and w.record.memories.has("archive"),"Independent archive")
 check(pc.visible and pc.passage_story.player!=null and pc.passage_story.player.playing,"Old timetable plays the matching signal")
 await snap("01-archive")
 pc.activate();pc.close()
 check(not pc.passage_story.player.playing and not w.record.memories.has("met"),"Closing silences the archive")
 w.corridor="local";h.sync_corridor();land(1)
 stand("met",Vector3(.61,0,-.89))
 await view("met","02-sella",Vector3(.89,1.31,-1.99))
 h._interact()
 check(pc.page==pc.THROUGH and w.record.memories.has("met") and h.store.tracked_job==T.CASE,"Physical meeting pins only the real offer")
 await snap("03-request")
 if not pick("later"):await finish();return
 h.store.writable=false;pc.activate();h.store.writable=true
 check(not w.record.memories.has("later") and h.store.tracked_job==T.CASE,"Failed deferral keeps the original pin")
 if pick("later"):pc.activate()
 check(w.record.memories.has("later") and h.store.tracked_job=="" and Entries.find(h,T.CASE).is_empty(),"Explicit postponement")
 check(Entries.later(h).any(func(row):return row.key==T.CASE),"The favour remains in the journal")
 pc.close();reload_profile();land(1)
 check(Entries.resume(h,T.CASE)=="" and h.store.tracked_job==T.CASE,"Resume after returning")
 nearby("met")
 h._interact()
 if not pick("shuttle"):await finish();return
 var selected:int=pc.index
 var offer:Dictionary=pc.items[selected]
 var prior:int=w.captain_credits
 w.advance(1,0);pc.PassageDesk.live(pc,w)
 check(pc.index==selected and is_same(offer,pc.items[pc.index]),"Countdown keeps the selected ticket")
 check(not pc.action.disabled,"The first run has room")
 await snap("04-shuttle")
 offer.departure-=2
 pc.activate()
 check(pc.index==selected and not w.record.memories.has("arranged") and offer.departure>=0,"Never silently confirm a different departure")
 pc.activate()
 check(T.route(w.record.memories)=="local" and w.passengers()==0 and w.captain_credits==prior,"Ordinary seat, no fake credit or cabin passenger")
 if errors:await finish();return
 pc.close();h.orchard.sync(h)
 publish("research")
 check(w.corridor=="local" and w.valid_save(w.snapshot()),"No timetable switch between transfers")
 check(not h.orchard.objects.met.visible,"Only one Sella after booking")
 var reed=h.lines[1]
 h.walker.global_position=reed.gate_world(1)
 reed.last_second=-1;reed.tick(false)
 check(reed.guests.any(func(g):return g.get_meta("traveller","")==T.PARTY+"/0"),"The named guest actually rides Reed")
 w.advance(T.Line.DWELL+4-w.now,0)
 reed.tick(false)
 await show_passenger(reed)
 reload_profile();land(14)
 var due:=T.arrival(w.record.memories)
 w.advance(due-w.now-1,0);h.orchard.sync(h)
 check(not w.record.memories.has("arrived") and Entries.find(h,T.CASE).get("goal")==14,"Persist a real transfer in progress")
 w.advance(1,0);h.orchard.sync(h)
 check(w.record.memories.has("arrived") and h.store.save(h.rows),"Arrival receipt")
 publish("research")
 check(w.corridor=="local" and w.valid_save(w.snapshot()),"Existing workers still require their own crossing")
 w.advance(60,0)
 publish("research")
 check(w.corridor=="research" and w.valid_save(w.snapshot()),"Release the line after arrival and the last conflicting commuter")
 check(Entries.find(h,T.CASE).get("goal")==14 and h.store.tracked_job==T.CASE,"The pin survives until the canal")
 nearby("thanks")
 check(not h.orchard.fruit.visible,"No premature invitation")
 # Nila walks her real bakery route, with a short greeting at the canal.
 var town=f.atoll
 var nila=town.neighbours[0]
 var climate=f.climates[14]
 var clock:float=fposmod(9.-climate.phase,24.)*climate.period/24.
 clock+=nila.period-fposmod(clock+nila.offset,nila.period)+1.74
 town.tick(w,14,clock,climate,true)
 check(nila.visible and nila.paused_at>=0,"Nila pauses beside the planters during her shift")
 town.tick(w,14,clock+.5,climate,true)
 h.orchard.turn_to_visitor(nila,.8)
 check(h.orchard.gardener.to_local(nila.global_position).z>1.,"Mother turns to greet her daughter")
 await view("thanks","05-canal",Vector3(-.57,1.31,-2.74))
 h.walker.global_position=nila.global_position+Vector3(.52,.07,.42)
 check(h._station()=="neighbour/0","Talk to the actual baker's courier · "+h._station())
 h._interact()
 check(w.record.memories.has("thanks") and h.store.tracked_job=="","Canal conversation completes the pin")
 check(w.record.count("referral")==1 and w.record.post.get("chime",{}).is_empty(),"No duplicate credit or forced letter")
 if errors:await finish();return
 reload_profile();land(14)
 var harvest:int=w.record.memories.thanks+roundi(climate.period)
 w.advance(harvest-w.now-1,0);h.orchard.sync(h)
 check(not w.record.memories.has("invited"),"Wait a full local cycle")
 w.advance(1,0);h.store.writable=false;h.orchard.sync(h);h.store.writable=true
 check(not w.record.memories.has("invited"),"Failed save does not send mail")
 h.orchard.sync(h)
 check(w.record.memories.has("invited") and h.orchard.fruit.visible,"A quiet invitation and a basket by the planters")
 if errors:await finish();return
 town.tick(w,14,clock+7.,climate,true)
 h.orchard.turn_to_visitor(nila,.8)
 check(absf(angle_difference(h.orchard.gardener.rotation.y,h.orchard.CANAL_YAW))<.01,"Sella returns her gaze to the footpath")
 var received:int=w.record.memories.invited
 await view("thanks","06-harvest",Vector3(-2.27,1.19,-.49))
 reload_profile();land(14);w.advance(9,0);h.orchard.sync(h)
 check(w.record.memories.invited==received and h.orchard.fruit.visible and w.record.count("referral")==1,"One persistent note and one basket")
 stand("thanks",Vector3(-.69,.02,-.73));h._interact()
 check(pc.visible and pc.page==pc.THROUGH and pc.items[0].body.contains(T.t(h,"Nila").get_slice(" ",0)),"Visit the orchard again")
 await snap("07-invitation")
 await finish()
