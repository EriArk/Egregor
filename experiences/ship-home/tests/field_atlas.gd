# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var ship
var failures:Array[String]=[]
var shots:=OS.get_environment("FIELD_ATLAS_SHOTS")

func check(ok:bool,reason:String) -> void:
 if not ok:
  failures.append(reason)
  push_error(reason)

func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=down
  root.push_input(event,true)

func frames(n:int) -> void:
 for i in n:await physics_frame

func capture(name:String) -> void:
 if shots.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(shots.path_join(name+".jpg"),0.92)==OK,"Capture "+name)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://journal-"+str(Time.get_ticks_usec());ship._load_profile("reader")
 await frames(52);ship._pause(false)
 ship.training.dismiss_intro()
 var jobs=preload("res://scripts/journal_entries.gd")
 var guide=preload("res://scripts/seeker_index.gd").new()
 var lab=ship.survey
 var stock=ship.store
 var nav=ship.flight.avionics
 var original:int=nav.target
 check(not lab.set_accepted(lab.FISH,true).is_empty(),"Researcher cannot be contacted at another port")
 stock.hare_note="seen";stock.field_scans={"reedhare":0};stock.scan_ports={"reedhare":"orchard"}
 stock.survey_started=true
 check(stock.save(ship.rows),"Legacy profile with a sighting and an accepted survey")
 ship._load_profile("reader")
 check(not jobs.find(ship,lab.FISH).is_empty() and jobs.find(ship,lab.HARE).is_empty() and nav.target==original,"Existing survey but no automatic mission for an old reading")
 ship.flight.reset(ship.flight.lab.SITE);stock.berth=ship.flight.lab.SITE;ship._outside(true)
 check(jobs.release(ship,lab.FISH,"biology")=="" and not lab.accepted(lab.FISH),"Leave and reaccept")
 lab.open()
 check(lab.choice==lab.HARE and lab.primary.text=="Accept","Existing reading is an offer")
 stock.writable=false;lab.activate();stock.writable=true
 check(not stock.hare_started and stock.hare_note=="seen","Unwritable profile cannot accept or submit")
 lab.activate();lab.close()
 check(jobs.pin(ship,lab.HARE)=="" and jobs.find(ship,lab.HARE).goal==15,"Existing reading goes to the real lab")
 ship._load_profile("reader")
 check(stock.hare_started and stock.tracked_job==lab.HARE,"Saved acceptance and pin")
 ship.flight.reset(ship.flight.lab.SITE);ship._outside(true)
 stock.writable=false
 check(jobs.release(ship,lab.HARE,"biology")!="" and stock.hare_started and stock.tracked_job==lab.HARE,"Failed abandonment keeps the job and pin")
 stock.writable=true
 check(jobs.release(ship,lab.HARE,"biology")=="" and stock.hare_note=="seen" and stock.tracked_job=="","Abandon keeps the observation")
 check(jobs.later(ship).any(func(row):return row.key==lab.HARE),"Sighting available in For later")
 check(jobs.resume(ship,lab.HARE)=="" and lab.accepted(lab.HARE),"Resume an existing observation")
 check(jobs.release(ship,lab.HARE,"biology")=="","Return to Dr Neri")
 lab.open();lab.activate();stock.writable=false;lab.activate()
 check(stock.hare_note=="seen" and stock.hare_started,"Failed hand-in rolls back")
 stock.writable=true;lab.activate();lab.close()
 check(lab.complete(lab.HARE) and not lab.set_accepted(lab.HARE,true).is_empty(),"Cannot collect twice")
 lab.open();lab.activate()
 check(lab.primary.text=="Open journal","Accepted task at the researcher")
 lab.activate()
 check(ship.paused and ship.menu.journal.pages[ship.menu.journal.index].key==lab.FISH,"Open the accepted job from the researcher")
 ship._pause(false)
 check(jobs.find(ship,lab.FISH).goal==1,"Seek Orchard catch")
 var fish:Dictionary=ship.Catch.specimen(1,4)
 check(ship.keep_fish(fish)=="" and jobs.find(ship,lab.FISH).goal==15,"Submit a real catch to the biostation, contact 15")
 lab.open();lab.activate();lab.close()
 check(jobs.release(ship,lab.FISH,"biology")=="" and stock.observations.has("glassfin") and stock.fish.size()==1,"Only the mission is abandoned")
 check(lab.set_accepted(lab.FISH,true)=="" and jobs.find(ship,lab.FISH).steps[1][1],"Resume with the registered species")
 check(ship.keep_fish(ship.Catch.specimen(1,16))=="" and jobs.pin(ship,lab.FISH)=="","Second species")
 lab.open();lab.activate();lab.close()
 check(stock.tracked_job=="" and jobs.history(ship).filter(func(row):return row.key in lab.JOBS).size()==2,"One history entry per completed task")
 guide.compile(ship)
 check(guide.facts.has("loach") and guide.facts.has("glassfin") and guide.facts.has("reedhare"),"Each item stays in the bestiary")
 ship._outside(false);ship._load_profile("visitor");guide.compile(ship)
 check(not guide.facts.has("loach") and not stock.hare_started and not stock.survey_started and not guide.facts.has("reedhare"),"Separate profiles")
 print("RESEARCH JOBS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
