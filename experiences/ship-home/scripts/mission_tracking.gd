# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A pin is a preference, not a route, a contract or a receipt. Rebuild the
## baseline on load so that a deliberately hidden job stays hidden.
const Entries=preload("journal_entries.gd")
var ship
var pilot:=""
var known:Dictionary={}
var proposed:Dictionary={}
var waiting:=""
# Only an explicit Journal route belongs to a job. Tracking, hiding a pin
# or selecting a different entry never transfers the helm.
var course_job:=""
var course_target:=-1 # -1 is the survey's free-space fix.
var cancel_to:=-1
var settled:=""

func setup(home)->void:
 ship=home
 ship.flight.avionics.manual_course.connect(release_course)
 ship.store.choose_pin=choose
 ship.store.saved.connect(committed)
 var feed=ship.computer.captain_freight
 feed.confirmed.connect(confirmed)
 feed.changed.connect(manifest)

func owner_here()->bool:
 return pilot!="" and pilot==ship.profile and pilot==ship.store.owner and not ship.crew.bridge.guest and not ship.flight.remote_helm

func bind_profile()->void:
 pilot=ship.profile;waiting=""
 known=local_jobs() if owner_here() else {}
 proposed=known
 release_course()
 if not owner_here():return
 var nav:Variant=ship.store.systems.get("navigation")
 if not nav is Dictionary or nav.get("version")!=1:return
 # Only a survey entry is unambiguous in a pre-ownership save. A contact
 # alone might be a manual diversion to the same station.
 var a=ship.flight.avionics
 var survey=a.world.survey
 if ship.flight.autopilot.survey_entry:
  if survey.active>=0:claim_course("chart/"+str(survey.active),-1)
  else:
   # Old saves could retain a survey fix even after the job was abandoned.
   stage_return(nav)
   clear_guidance()
 elif nav.get("assignment") is String and a.world.whole(nav.get("target"),0,a.CATALOG.size()-1):
  claim_course(nav.assignment,int(nav.target))

func claim_course(key:String,goal:int)->void:
 course_job=key;course_target=goal;cancel_to=-1;settled=""

func release_course()->void:
 claim_course("",-1)

func course_active()->bool:
 # A missing network manifest during a refresh is not a cancellation.
 # A field lead is voluntary. Preserve an explicitly plotted route without
 # adding it to local_jobs(), which would automatically pin it on acceptance.
 if course_job in [Entries.Cutter.KEY,Entries.Cutter.Refit.KEY,Entries.Wharf.KEY]:
  return course_target>=0 and Entries.find(ship,course_job).get("goal",-1)==course_target
 if course_job in [Entries.Search.KEY,Entries.Dinner.KEY]:return not Entries.find(ship,course_job).is_empty()
 if course_job.begins_with("carrier/"):return settled!=course_job
 if course_job.begins_with("linden/"):
  var feed=ship.computer.captain_freight
  return feed.profile!=pilot or not feed.office.enabled or feed.office.state.is_empty() or course_job=="linden/"+feed.office.mine()
 return proposed.has(course_job)

func stage_course()->void:
 cancel_to=-1
 var f=ship.flight
 if ship.computer.saving_target>=0 or (course_job=="" and not f.autopilot.survey_entry):return
 if f.mode==f.Mode.LANDING or f.expedition.away():return
 var nav:Dictionary=ship.store.systems.navigation
 # A survey fix can also arrive from another device without a journal key.
 if f.autopilot.survey_entry and f.avionics.world.survey.active<0:
  stage_return(nav)
  return
 if course_job=="":return
 if course_target<0:
  if not nav.get("fix",{}).get("survey",false):return
 elif nav.has("fix") or nav.target!=course_target:return
 if course_active():
  nav.assignment=course_job
  return
 stage_return(nav)

func stage_return(nav:Dictionary)->void:
 # Stage the same safe local contact for disk and for the live helm. A paid
 # jump finishes in its arrival region, without another jump or a refund.
 var f=ship.flight
 var a=f.avionics
 if a.transit>0:cancel_to=a.Regions.GATE_CONTACT[a.route]
 else:
  # A job can be dropped right above an island. Keep the physical
  # pad within reach instead of directing the pilot away for fuel.
  cancel_to=f.pad_below()
  if cancel_to<0:cancel_to=f.autopilot.nearest_service(f)
  if cancel_to<0:cancel_to=a.Regions.GATE_CONTACT[a.sector]
 nav.erase("fix")
 nav.erase("assignment")
 nav.target=cancel_to
 nav.pilot=false

func clear_guidance()->void:
 if cancel_to>=0:
  var f=ship.flight
  var a=f.avionics
  f.autopilot.forget(f)
  a.charge=0
  a.arrival_target=-1
  if a.transit<=0:
   a.route=-1
   a.select(cancel_to)
 release_course()

func local_jobs()->Dictionary:
 var jobs:={}
 for row:Dictionary in Entries.active(ship,false):
  var key:String=row.key
  # Network manifests disappear during refresh and are never a new acceptance.
  if not key.begins_with("carrier/") and not key.begins_with("linden/"):jobs[key]=true
 ship.store.frontier.active_keys(ship,jobs)
 return jobs

func finished(key:String)->bool:
 if key==Entries.Wharf.KEY:return Entries.Wharf.finished(ship.flight.avionics.world)
 if key==Entries.Cutter.KEY:return Entries.Cutter.archive(ship.flight.avionics.world)
 if key==Entries.Cutter.Refit.KEY:return ship.flight.avionics.world.siskin.released()
 if key==Entries.Dinner.KEY:return Entries.Dinner.snapshot(ship).get("stage")=="kept"
 if key.begins_with("frontier/"):return not ship.store.frontier.lookup(ship,key,true).is_empty()
 if key.begins_with("carrier/") or key.begins_with("linden/"):return false
 var world=ship.flight.avionics.world
 if key.begins_with("case/"):
  return world.expedition.get("phase")=="done" and key=="case/"+str(world.expedition.slot)
 if key.begins_with("party/") or key.begins_with("cargo/"):
  var id:=key.substr(key.find("/")+1)
  return world.deliveries.any(func(item):return item.id==id)
 return Entries.history(ship).any(func(row):return row.key==key)

func choose(current:String)->String:
 if not owner_here():return current
 proposed=local_jobs()
 stage_course()
 # A completed pin can survive a landing until the next durable write.
 # Keep a live choice, but do not lose a new job in that same write.
 if current!="" and (proposed.has(current) or not finished(current)):return current
 for key:String in proposed:
  if not known.has(key):return key
 return ""

func committed()->void:
 if not owner_here():return
 if cancel_to>=0 or (course_job!="" and ship.store.systems.navigation.get("assignment")!=course_job):clear_guidance()
 known=proposed
 ship.job_tracker.cooldown=0.

func confirmed(profile:String,id:String,stage:int)->void:
 if profile!=pilot or not owner_here():return
 var feed=ship.computer.captain_freight
 if feed.profile!=pilot or feed.submitted_lot!=id:return
 var lot:Dictionary=ship.computer.freight.network(feed.active)
 if stage in [1,2]:
  # Loading a reservation must not undo a manual Untrack.
  if stage==1 or lot.is_empty():waiting=id
  return
 if stage not in [0,3] or lot.get("id")!=id:return
 waiting=""
 var key:String=Entries.freight(ship,lot).key
 if course_job==key:settled=key
 if ship.store.tracked_job==key:Entries.pin(ship,"")
 elif course_job==key:ship.store.save(ship.rows)

func manifest()->void:
 var feed=ship.computer.captain_freight
 if waiting=="" or not owner_here() or feed.profile!=pilot or not feed.ready_manifest:return
 var lot:Dictionary=ship.computer.freight.manifest()
 if lot.get("id")!=waiting or not lot.get("shared",false) or lot.get("stage") not in [1,2]:return
 if ship.store.tracked_job!="" or Entries.pin(ship,Entries.freight(ship,lot).key)=="":waiting=""
