# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
const Jobs=preload("res://scripts/journal_entries.gd")

func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://job-course-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false)
 var f=h.flight
 var a=f.avionics
 var ap=f.autopilot
 var pins=h.job_tracker.pins
 f.mode=f.Mode.FLYING;f.location=Vector3(0,70,165);f.sync_view()
 a.fuel=2.
 h.store.survey_started=true
 check(a.world.survey.take(19,16) and Jobs.pin(h,"fish/neri")=="","Keep a separate pinned job")
 check(Jobs.plot(h,Jobs.find(h,"chart/19"))=="" and not ap.resume(f),"Plot an unaffordable survey from the journal")
 check(ap.survey_entry and a.route==1 and h.store.save(h.rows),"Remember the free-space entry and its job")
 h._load_profile("pilot");h._pause(false)
 check(ap.survey_entry and pins.course_job=="chart/19","Restore the survey route")
 var old:Dictionary=h.store.systems.duplicate(true)
 # Make the write fail after the navigation snapshot and pin have been staged.
 var blocked:String=h.store.path()+".tmp"
 check(DirAccess.make_dir_absolute(blocked)==OK,"Block the temporary save")
 check(Jobs.release(h,"chart/19","survey")!="","A failed cancellation is reported")
 check(DirAccess.remove_absolute(blocked)==OK,"Remove the block")
 check(h.store.systems==old and a.world.survey.active==19 and a.route==1 and ap.survey_entry and pins.course_job=="chart/19","Save failure leaves job, fix, course and checkpoint intact")
 check(Jobs.release(h,"chart/19","survey")=="" and h.store.tracked_job=="fish/neri","Release only the unpinned survey")
 check(a.route<0 and a.arrival_target<0 and ap.mark_sector<0 and a.target==0 and f.destination==0 and a.fuel==2.,"Nearest station immediately usable")
 old.navigation.erase("assignment")
 h.store.systems=old;h.Voyage.restore(f,old,false)
 check(ap.survey_entry and a.world.survey.active<0,"Reproduce a pre-fix checkpoint with a cancelled survey")
 h.job_tracker.bind_profile()
 check(a.route<0 and ap.mark_sector<0 and a.target==0,"Recover an orphaned survey on profile load")
 h._load_profile("pilot");h._pause(false)
 check(a.route<0 and ap.mark_sector<0 and a.target==0 and not ap.active(),"Restart cannot resurrect the fix")
 a.world.cat_story="found"
 check(Jobs.plot(h,Jobs.find(h,"call/cat"))=="" and a.arrival_target==a.Cat.CACHE and h.store.save(h.rows),"Save a remote named contact")
 h._load_profile("pilot");h._pause(false)
 check(pins.course_job=="call/cat" and a.route>=0,"Restore the owner independently of the pinned assignment")
 check(Jobs.release(h,"call/cat","cat")=="" and a.route<0 and a.arrival_target<0 and a.target==0,"Remove the remote course on refusal")
 check(Jobs.plot(h,Jobs.find(h,"fish/neri"))=="" and a.target==1,"Plot the fishing job")
 check(Jobs.pin(h,"")=="" and pins.course_job=="fish/neri","Hiding a pin keeps an explicit course")
 check(a.focus_contact(1) and pins.course_job=="","Manually selecting even the same island takes ownership")
 check(h.store.save(h.rows) and not h.store.systems.navigation.has("assignment"),"Manual route carries no job into the checkpoint")
 h._load_profile("pilot");h._pause(false)
 check(Jobs.release(h,"fish/neri","biology")=="" and a.target==1,"Keep the pilot's selection on cancellation")
 check(Jobs.resume(h,"chart/19")=="" and Jobs.plot(h,Jobs.find(h,"chart/19"))=="","Resume a deferred survey")
 var manual:=Vector3(0,400,820)
 check(ap.set_mark(f,0,manual) and Jobs.release(h,"chart/19","survey")=="","Divert to free coordinates before cancelling")
 check(ap.mark_sector==0 and ap.mark==manual and not ap.survey_entry,"A hand-picked waypoint survives")
 check(Jobs.resume(h,"chart/19")=="" and Jobs.plot(h,Jobs.find(h,"chart/19"))=="","Plot for a third time")
 a.fuel=90.
 check(ap.resume(f),"Engage the owned course")
 a.transit=a.SHIFT_TIME;a.fuel-=a.JUMP_COST
 var paid:float=a.fuel
 check(Jobs.release(h,"chart/19","survey")=="" and a.route==1 and a.transit>0 and a.arrival_target<0 and not ap.active(),"Do not interrupt a paid jump or take another")
 h._load_profile("pilot");h._pause(false)
 check(a.sector==1 and a.fuel==paid and a.route<0 and ap.mark_sector<0 and not ap.active(),"Arrive at the already paid region with no further orders")
 check(Jobs.resume(h,"chart/19")=="" and a.world.survey.active==19,"Resume at the destination region")
 a.world.survey.mask=(1<<20)-1
 check(Jobs.plot(h,Jobs.find(h,"chart/19"))=="" and a.target==16 and h.store.save(h.rows),"Plot the hand-in contact")
 check(a.world.survey.file(16) and h.store.save(h.rows) and pins.course_job=="" and a.target!=16,"Completion releases the hand-in course too")
 h.free()
 print("JOB COURSE: ","PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
