# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
const Entries=preload("res://scripts/journal_entries.gd")

func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://journal-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 preload("cargo_fixture.gd").fit(h)
 var ok:=JOY_BUTTON_A if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_B
 var back:=JOY_BUTTON_B if ok==JOY_BUTTON_A else JOY_BUTTON_A
 var m=h.menu;var book=m.journal;var pc=h.computer;var a=h.flight.avionics;var w=a.world
 h.flight.reset(0)
 hit(JOY_BUTTON_START)
 check(m.book.tabs.map(func(b):return b.text)==["Start","Inventory","Journal","Field link","Encyclopedia"],"Stable notebook tabs")
 hit(JOY_BUTTON_DPAD_LEFT);hit(JOY_BUTTON_DPAD_RIGHT);hit(ok)
 check(m.page=="journal" and book.pages.is_empty(),"Empty journal has no invented offers")
 hit(back)
 check(m.page=="root" and m.items[m.highlighted].text=="Journal","Return to the exact tab")
 hit(back)
 pc.open_terminal();pc.open_service("jobs")
 var offer:int=pc.items.find_custom(func(r):return r.get("plan",{}).get("family")=="power")
 if offer<0:push_error("No station offer");quit(1);return
 var job:Dictionary=pc.items[offer].plan
 var funds:int=w.ports["0"].credits
 pc.select(offer);h.store.writable=false;pc.activate();h.store.writable=true
 check(h.store.tracked_job=="" and w.orbital.job.is_empty(),"No pin for a failed booking")
 a.navigate_to(8);pc.select(offer);pc.activate()
 await shot("desk")
 check(h.store.tracked_job==job.id and a.target==8,"The first job is pinned without changing course")
 check(pc.action.text=="Open journal","Newly accepted card links to the journal")
 pc.activate();check(paused and m.page=="journal" and book.pages[book.index].key==job.id,"Direct desk entry")
 check(book.actions[0].text=="Untrack","Journal offers to hide the pin")
 hit(ok);check(h.store.tracked_job=="","Explicit untrack keeps the contract")
 hit(ok);check(h.store.tracked_job==job.id and a.target==8,"Explicit track only pins the next step")
 click(book.actions[1]);click(book.actions[0])
 check(a.target==job.target and book.mode=="","Explicit route is independent of tracking")
 hit(back);check(not paused and pc.visible and pc.page==pc.BOARD and pc.items[pc.index].id_check==job.id,"Back returns to the same desk card")
 pc.close()
 check(h.store.save(h.rows),"Save the explicitly plotted course before relaunch")
 h._load_profile("pilot");h._pause(false);w=a.world
 check(h.store.tracked_job==job.id,"Tracking survives a reload")
 var demo:=OS.get_environment("EGREGORE_NOTEBOOK_AVATAR")
 if demo!="":
  var avatar:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(demo))
  avatar.profile=h.profile
  check(h.walker.install_avatar(avatar),"Install the traveller")
 h.message_time=0;h.training.dismiss_intro()
 for i in 6:await process_frame
 check(h.job_tracker.visible and h.job_tracker.title==job.title,"Show live task outside menus")
 await shot("tracker")
 check(h.job_tracker.is_visible_in_tree(),"Directive remains visible during ordinary play")
 hit(JOY_BUTTON_START)
 await shot("notebook")
 click(m.book.tabs[2]);await process_frame
 check(book.pages.size()==1 and book.actions[0].text=="Untrack","Open the tracked entry with the mouse")
 hit(ok)
 check(h.store.tracked_job=="" and w.orbital.job.id==job.id and a.target==job.target,"Untracking never cancels a job or a course")
 hit(ok)
 a.select(1)
 hit(JOY_BUTTON_DPAD_DOWN);hit(ok)
 check(book.mode=="route" and a.target==1,"Preview has no effect on the helm")
 await shot("route")
 hit(back);check(book.mode=="" and book.selected==1,"Back keeps job and route button")
 hit(ok);hit(ok)
 check(a.target==job.target and book.mode=="","Explicit plot uses the real destination")
 click(book.actions[2]);hit(ok)
 check(book.mode=="" and w.orbital.job.id==job.id,"Double confirm defaults to Keep")
 click(book.actions[2]);await shot("abandon")
 check(book.actions[1].get_rect().end.y<540,"Double-clicking cannot hit the confirmation")
 h.store.writable=false;hit(JOY_BUTTON_DPAD_RIGHT);hit(ok)
 check(w.orbital.job.id==job.id and w.ports["0"].credits==funds-job.fee and h.store.tracked_job==job.id,"Disk failure preserves the job, tracking and escrow")
 h.store.writable=true
 click(book.actions[2]);click(book.actions[1])
 check(w.orbital.job.is_empty() and w.ports["0"].credits==funds and h.store.tracked_job=="" and book.pages.is_empty(),"Release once without pay")
 check(Entries.release(h,job.id,"orbital")!="" and w.ports["0"].credits==funds,"Stale action cannot refund twice")
 hit(JOY_BUTTON_START)
 check(w.orbital.accept(w,0,job.id) and w.orbital.prove(w,job.id,job.target,1),"Repair the second device first")
 check(Entries.pin(h,job.id)=="","Save the updated choice")
 check(w.survey.take(18,15),"Concurrent survey")
 w.survey.mask=0b001110011100011
 hit(JOY_BUTTON_START);m.open_journal()
 check(book.pages.size()==2 and book.pages[0].steps[2][1] and not book.pages[0].steps[1][1],"Checklist follows individual proofs")
 check(not book.actions[2].visible and Entries.release(h,job.id,"orbital")!="","Started work cannot be refunded")
 await shot("journal")
 hit(KEY_D,true)
 check(book.index==1 and book.pages[1].key=="chart/18","Keyboard switches jobs")
 await shot("survey")
 click(book.actions[2]);click(book.past)
 check(book.archive and book.mode=="" and w.survey.active==18,"History dismisses the confirmation without dropping work")
 hit(KEY_COMMA,true)
 check(book.tab==book.LATER and book.pages.is_empty(),"For later between history and active")
 hit(KEY_COMMA,true)
 check(not book.archive and book.pages[book.index].key=="chart/18","Switching back restores the untracked page")
 click(book.actions[2]);click(book.actions[1])
 check(w.survey.active<0 and h.store.tracked_job==job.id,"Dropping another job preserves tracker")
 click(book.later)
 check(book.pages.size()==1 and book.pages[0].key=="chart/18","Keep chart for later")
 click(book.actions[0])
 check(w.survey.active==18 and w.survey.mask==0b001110011100011 and h.store.tracked_job==job.id,"Resume same readings")
 check(Entries.release(h,"chart/18","survey")=="","Site remains available")
 hit(JOY_BUTTON_START)
 check(w.orbital.prove(w,job.id,job.target,0) and Entries.find(h,job.id).goal==0,"Final proof points to the issuer")
 var credits:int=w.captain_credits
 check(w.orbital.land(w,0)!="" and w.captain_credits==credits+job.fee,"Delivery pays once")
 hit(JOY_BUTTON_START);m.open_journal();hit(KEY_PERIOD,true);hit(KEY_PERIOD,true)
 check(book.archive and book.pages[0].pay==job.fee and not book.actions[0].visible,"History is read-only")
 await shot("history")
 hit(ok);hit(back);hit(back)
 check(w.captain_credits==credits+job.fee,"History never repeats payment")
 var key:String=w.jobs.keys()[0];var cargo:Dictionary=w.jobs[key]
 var lot:String=w.Board.freight_id(cargo)
 check(w.reserve_freight(key,cargo.dest,lot),"Reserve an actual consignment")
 check(Entries.release(h,"cargo/"+lot,"cargo")=="" and w.cargo_contract()=="","Free a reservation before pickup")
 check(w.load_freight(key,cargo.source) and Entries.release(h,"cargo/"+lot,"cargo")!="" and w.manifest()==key,"Loaded pallet remains on board")
 h._load_profile("other");h._pause(false)
 preload("cargo_fixture.gd").fit(h)
 check(h.store.tracked_job=="" and Entries.history(h).is_empty(),"No pilot data crossover")
 w=a.world
 check(w.Trip.start(w,"pilot"),"Start a funded field case")
 check(Entries.active(h).any(func(r):return r.key.begins_with("case/") and r.goal==1 and r.pay==w.Trip.PILOT_FEE),"Expedition follows the actual team")
 h.store.survey_started=true
 w.rescue_story="answered";w.cat_story="found";w.record.memories["met"]=0
 var routes:=Entries.active(h).map(func(r):return r.goal)
 check(w.Rescue.POD in routes and w.Cat.CACHE in routes and routes.count(1)>=3,"Distress, animal, crossing and fish survey use their own goals")
 w.rescue_story="delivered";w.cat_story="returned"
 check(Entries.history(h).size()==2,"Encounter outcomes enter history")
 h._load_profile("radio");h._pause(false);h.training.dismiss_intro()
 h.flight.reset(0);w=a.world
 var key_id:String=w.calls.carrier(a).key
 check(preload("receiver_capture.gd").receive(a,key_id) and h.store.save(h.rows),"Save a decoded call")
 h._load_profile("radio");h._pause(false);w=a.world
 w.advance(301,0)
 hit(JOY_BUTTON_START);m.open_journal();hit(KEY_PERIOD,true)
 check(book.tab==book.LATER and book.pages.size()==1 and book.pages[0].key==key_id,"Show stored signal after restart and window end")
 check(book.actions[0].text=="Accept" and not book.actions[1].visible and book.pages[0].drop=="","No track or route before accepting")
 await shot("later")
 var target:int=a.target
 h.store.writable=false;hit(ok);h.store.writable=true
 check(w.orbital.job.is_empty() and book.tab==book.LATER and w.calls.inbox(w).size()==1,"Failed save leaves both lists intact")
 click(book.actions[0])
 check(book.tab==book.ACTIVE and w.orbital.job.get("id")==key_id and w.calls.inbox(w).is_empty(),"Accept from notebook clears receiver")
 check(h.store.tracked_job==key_id and a.target==target and book.actions[0].text=="Untrack","The accepted signal is pinned, no route change")
 hit(ok);check(h.store.tracked_job=="","Hide the accepted signal")
 hit(ok);check(h.store.tracked_job==key_id,"Track from active assignment")
 hit(JOY_BUTTON_START);pc.open_receiver()
 check(not pc.receiver.tuner.memory.visible,"No stale saved button after acceptance")
 check(Entries.release(h,key_id,"orbital")=="" and w.calls.inbox(w).size()==1,"Released call back on the scanner")
 h._load_profile("radio");h._pause(false);w=a.world
 check(Entries.later(h).size()==1 and Entries.later(h)[0].key==key_id,"Returned signal survives restart")
 h.free()
 print("JOB JOURNAL: ", "PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
