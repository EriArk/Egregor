# SPDX-License-Identifier: GPL-3.0-or-later
extends "voyage_route.gd"
## An isolated save, the physical receiver and the actual Journal. No dispatch.
var book
var story
var page

func select(key:String)->void:
 var i:int=page.keys.find(key)
 check(i>=0 and page.visible,"Recording action "+key+" in "+str(page.keys))
 if i>=0:book.actions[i].pressed.emit()

func open_record()->void:
 ship._pause(true);ship.menu.open_journal()
 book.section(story.tab());book.select_job(story.KEY)
 check(page.visible and book.pages[book.index].key==story.KEY,"One private recording in the right section")

func hold_receiver()->void:
 Input.action_press("interact")
 ship._start_reader(false,story.CHANNEL)
 ship._reader_input(1.1)
 Input.action_release("interact")

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://return-flight-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");ship._pause(false);ship.set_physics_process(false)
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not avatar.is_empty() and not out.is_empty():
  var descriptor:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(avatar))
  descriptor.profile=ship.profile;ship._appearance(descriptor)
 coach=ship.training;story=coach.trip.story
 book=ship.menu.journal;page=book.recording
 var pc=ship.computer
 var scanner=pc.receiver
 var a=ship.flight.avionics
 var slots=a.world.devices
 var initial_course:int=a.target
 var initial_balance:int=a.world.captain_credits
 var identity:={"key":"pilot".sha256_text(),"name":"Lynx-07"}
 coach.display.set_meta(&"boarding_call",identity)
 tick()
 ship.crew.bridge.guest=true
 check(not story.capture() and story.tab()<0,"Guest cannot adopt a ship's recording")
 ship.crew.bridge.guest=false
 for i in 38:tick()
 check(story.record.is_empty() and not paused,"Time to explore before the signal")
 for i in 16:tick()
 check(not story.record.is_empty() and story.preview>0. and not paused and coach.visible and coach.badge=="radio","A quiet, captioned fragment without a modal")
 if story.record.is_empty():
  print("No receiver memory. Safe deck ",coach.trip.safe_deck()," available ",story.available()," calm ",story._calm())
  ship.queue_free();await process_frame;quit(1);return
 check(story.record.call=="Lynx-07" and story.stamp(false)!=story.stamp(true),"Original call sign and both dates")
 check(ship.studio.radio_light.echo and coach.lesson=="" and coach.trip.progress.decision=="unset","Echo does not accept an invitation")
 await capture("fragment")
 var first:Dictionary=story.record.duplicate()
 ship._open_quick();ship._visit("radio-scanner");tick()
 check(pc.visible and scanner.scanning() and scanner.can_listen(),"Quick route opens the ordinary tuner")
 await capture("receiver")
 scanner.tuner.search.sweep(a.sector,scanner.tuner.band.channels)
 check(not scanner.can_listen(),"A sweep retains its own controls")
 scanner.tuner.search.clear()
 var event:=InputEventAction.new();event.action="pick_item";event.pressed=true
 pc._input(event)
 check(paused and page.visible and not page.player.playing and book.tab==book.ACTIVE,"Optional receiver button opens the journal")
 await capture("home")
 select("listen")
 check(page.player.playing and page.view=="play","Play through the effects bus")
 select("pause")
 check(page.player.stream_paused and page.view=="paused","Pause playback")
 select("play")
 check(not page.player.stream_paused,"Resume playback")
 select("later")
 check(not paused and not page.player.playing and pc.visible and scanner.scanning(),"Interrupted message returns to the same receiver")
 pc.close()
 identity.name="Changed";coach.display.set_meta(&"boarding_call",identity)
 coach._switch_pilot()
 check(story.tab()==book.LATER and story.record.call==first.call and story.record.received==first.received and not story.record.heard,"Later survives a rename and a restart")
 open_record()
 select("free")
 check(not paused and story.record.phase=="free" and coach.lesson=="","Free travel leaves a single saved message")
 for i in 70:tick()
 check(not ship.studio.radio_light.echo and not coach.visible,"No second reminder")
 check(ship.approach_station(story.CHANNEL),"Reach the physical receiver")
 hold_receiver()
 check(not slots.online(story.CHANNEL),"Long press removes the scanner board")
 ship.walker.is_moving=true
 ship._touch_station()
 ship.walker.is_moving=false
 check(paused and page.visible and not pc.visible and not slots.online(story.CHANNEL),"Short tap opens emergency memory without a board")
 select("listen")
 if OS.get_environment("RETURN_FLIGHT_PLAY")=="1":
  await create_timer(21.5).timeout
  check(page.view=="text" and not page.player.playing,"The whole recording ends at the transcript")
 else:
  select("text")
 check(story.record.heard and not page.player.playing,"The transcript substitutes for hearing the sound")
 await capture("text")
 select("summary")
 check(story.tab()==book.ACTIVE and book.tab==book.ACTIVE,"One action leads back to this entry")
 ship.store.writable=false;select("later")
 check(paused and story.record.phase=="active" and book.message!="","Failed write cannot discard the recording")
 ship.store.writable=true
 select("voyage");tick()
 check(not paused and coach.voyage and coach.lesson=="walk","One live guide, using First Voyage")
 hold_receiver()
 check(slots.online(story.CHANNEL),"Hold still installs the board")
 ship.walker.yaw+=.6;tick()
 var progress:Dictionary=coach.trip.progress.snapshot()
 open_record();select("hide")
 check(not coach.voyage and story.tab()==book.ACTIVE and progress==coach.trip.progress.snapshot(),"Hide guide preserves its checkpoint")
 open_record();select("voyage");tick()
 check(coach.voyage and progress==coach.trip.progress.snapshot(),"Continue from Journal")
 open_record();select("later")
 check(not paused and not coach.voyage and story.tab()==book.LATER,"Defer the unfinished voyage")
 check(a.target==initial_course and a.world.captain_credits==initial_balance and a.world.calls.inbox(a.world).is_empty(),"No route, transfer or payment side effects")
 ship._load_profile("returning");ship._pause(false);tick()
 check(story.record.is_empty() and story.tab()<0 and story.callsign()!="Changed","No identity or history crossover")
 coach.trip.progress.mark("complete","finish")
 coach._switch_pilot()
 check(story.capture(),"Old completed training can still receive the story")
 open_record();select("listen");select("text");select("summary")
 check(book.tab==book.HISTORY and not coach.voyage and coach.trip.progress.decision=="complete","Existing voyage is not reset")
 await capture("archive")
 select("replay")
 ship.menu.back()
 check(not page.player.playing and page.visible,"Back stops the replay before leaving the page")
 ship._pause(false)
 ship._load_profile("pilot");ship._pause(false);tick()
 check(story.tab()==book.LATER and story.record.call==first.call and story.record.received==first.received and story.record.heard,"Original private recording survives a profile switch")
 print("RETURN FLIGHT: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
