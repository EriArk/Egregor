# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Follow the existing ledgers. Never accept, pay or file on the player's behalf.
const Assignment=preload("expedition_duty/text.gd")
const LESSONS={
 "desk":["Find a quest","list","Find the local mission board, inspect an offer and open the captain’s log.",3],
 "orbital":["From offer to payout","radio","Take a spacewalk assignment. Follow its markers, return to its issuer and get paid.",5],
 "charting":["Survey an island","chart","Take a chart commission, fly parallel strips and file your own report.",4],
 "biology":["Field biology","fish","Work with Dr. Neri to document a fish from Echo Orchard.",4],
 "tracks":["Wildlife observation","scan","Study a wild reedhare without chasing it. File the observation at the lab.",3],
 "team":["Research expedition","friends","Travel with the field team, gather readings, seal the case and file it.",6],
 "meal":["Cook a meal","tea","Follow a recipe at the galley. Finish plating. Serving is optional.",3]}
var coach
var ship
var receipts:Dictionary
var reports:Dictionary
var species:int
var slot:int
var filed:=false
var board:=false

func setup(owner):
 coach=owner;ship=owner.ship

func begin():
 var w=ship.flight.avionics.world
 receipts=w.orbital.receipts.duplicate(true)
 reports=w.survey.reports.duplicate()
 species=ship.store.observations.size()
 slot=int(w.expedition.get("slot",-1)) if w.expedition.get("phase")=="done" else -1
 filed=ship.store.hare_note=="filed"
 board=false

func hint(n:int,title:String,detail:String,key:=""):
 coach.step=n;coach._hint(key,title,detail)

func finish():
 coach.step=LESSONS[coach.lesson][3]-1;coach._next()

func visit_board(office:String):
 coach.step=0
 var pc=ship.computer
 if pc.visible and pc.page in [pc.BOARD,pc.RESEARCH]:
  hint(0,office,"Check the issuer and destination. Try another port if this office has no work.");return
 if ship.dock.visible or pc.visible:
  hint(0,"Open Mission board","Choose local services, then Mission board. Look for "+office+".");return
 if ship.outside:
  hint(0,"Find a port counter","Use Local services and open the Mission board. Bring your ship for flight work.");return
 if ship.flight.mode!=ship.flight.Mode.BERTH:
  hint(0,"Land at a port","Fly to a station. The mission board lists jobs funded by that port.");return
 if ship.walker.seated:hint(0,"Open port services","Open the Mission board to see local offers.",coach._stations())
 else:coach._visit("pilot","Cockpit","Open port services from your seat.")

func update():
 var a=ship.flight.avionics
 var w=a.world
 var pc=ship.computer
 match coach.lesson:
  "desk":
   if pc.visible and pc.page==pc.BOARD and pc.items.size()>0:board=true
   if not board:visit_board("Operations or Research")
   elif pc.visible and pc.page==pc.LOGBOOK:finish()
   elif pc.visible and pc.page==pc.BOARD:hint(1,"Review a job","Check the goal, route and fee. No purchase or acceptance required. Exit to your ship.",coach._back())
   elif pc.visible:hint(2,"Open Captain’s log","Look under Reports. Accepted jobs and payment receipts are kept here.")
   elif ship.outside:hint(2,"Board your ship","Use the boarding lift, then open the ship computer.")
   elif ship.walker.seated:coach._stand_hint()
   else:coach._visit("computer","Ship computer","Read Captain’s log under Reports.")
  "orbital":orbital(w.orbital,a)
  "charting":charting(w.survey,a)
  "biology","tracks":biology()
  "team":expedition(w)
  "meal":
   var g=ship.galley
   if g.visible:
    if g.step==g.Step.RESULT:finish()
    elif g.step==g.Step.MENU:hint(0,"Choose a recipe","Check ingredients. Practice earns no portions. Leave Rations to start cooking.")
    else:coach.step=1;coach.hide() # The galley shows its own per-stage controls.
   elif ship.outside:hint(0,"Find a kitchen","Use the station canteen or return to your ship and select Kitchen.")
   elif ship.walker.seated:coach._stand_hint()
   else:coach._visit("galley","Kitchen","Choose a dish. You can stop at the result without serving.")

func orbital(book,a):
 if book.receipts!=receipts:finish();return
 if book.job.is_empty():
  if ship.computer.visible and ship.computer.page in [ship.computer.BOARD,ship.computer.SIGNALS]:
   hint(0,"Accept","Review the job and equipment first. Use Journal to track it or set a course.")
  else:visit_board("Operations or Research")
  return
 var job:Dictionary=book.job
 if book.ready():
  var issuer:String=a.CATALOG[job.port].name
  if ship.eva.active and ship.eva.field and ship.eva.field.room!="":hint(3,"Leave the wreck","Follow the gold arrows through each room to the airlock. Then return to your ship.")
  elif ship.eva.active:hint(3,"Return to the hatch","Board your ship. Your next stop is "+issuer+".")
  elif ship.computer.freight_port()==job.port:hint(4,"Complete handover","Select your assignment at the issuer. The receipt confirms payment.")
  else:
   coach.step=3;coach.practice._travel(job.port)
  return
 var site:String=a.CATALOG[job.target].name
 if ship.outside:
  var room=ship.flight.station_rooms.get(ship.visit_berth())
  if room and room.automatic_trail:hint(1,"Board your ship","Follow the gold trail to the boarding lift, then fly to "+site+".")
  else:coach.practice._travel(job.target)
  return
 if ship.eva.active:
  hint(2,"%d / %d   ·   %s"%[book.collected(),job.steps.size(),site],book.TYPES[job.family][2]);return
 if a.sector!=a.CATALOG[job.target].sector or a.range_to(job.target)>=8.:
  hint(1,"Reach "+site,"Open Journal → Route to set your course. Stop within 8 m.");return
 if ship.walker.seated:coach._stand_hint()
 else:hint(2,"Suit up","Stop, leave cruise and autopilot, then use Stations → Spacewalk.",coach._stations())

func charting(s,a):
 if s.reports!=reports:finish();return
 if s.active<0:
  var at:int=ship.computer.freight_port()
  var next:=-1
  for id in s.BRIEFS:
   if not s.funded(id):continue
   if next<0 or s.BRIEFS[id][0]==at:next=id
   if s.BRIEFS[id][0]==at:break
  if next<0:
   if s.reports.size()==s.BRIEFS.size():finish()
   else:hint(0,"Find a survey office",s.Terms.t("Check back later"))
  elif s.BRIEFS[next][0]!=at:hint(0,"Find a survey office","One available commission is at "+a.CATALOG[s.BRIEFS[next][0]].name+". Open Research there.")
  else:hint(0,"Accept a chart commission","Open Research at this port. Accept a survey, then use Journal → Route.")
  return
 var issuer:int=s.BRIEFS[s.active][0]
 if s.ready():
  if ship.computer.freight_port()!=issuer:
   coach.step=2;coach.practice._travel(issuer)
  else:hint(3,"File the chart","Open Research at "+a.CATALOG[issuer].name+". Select the finished survey and submit it.")
  return
 var cells:int=s.surveyed(s.mask)
 var help:String="Fly over "+a.CATALOG[s.active].name+" at 28–85 m. Use normal thrust and powered sensors."
 if not s.hint.is_empty():help=s.hint+"   ·   Cross new cells in parallel strips. Hovering adds nothing."
 hint(1,"Coverage   %d / %d"%[cells,s.REQUIRED],help)

func biology():
 var fish:bool=coach.lesson=="biology"
 if fish and ship.store.observations.size()>species:finish();return
 if not fish and not filed and ship.store.hare_note=="filed":finish();return
 if (fish and species==ship.survey.NOTES.size()) or (not fish and filed):
  finish();return
 if ship.survey.visible or ship.fishing.phase!=ship.fishing.Phase.AWAY:coach.hide();return
 var key:String=ship.survey.FISH if fish else ship.survey.HARE
 var accepted:bool=ship.survey.accepted(key)
 var field:bool=accepted and not ship.survey.ready(key)
 var point:int=1 if field else ship.flight.Regions.BERTH_CONTACT[ship.flight.lab.SITE]
 if ship.computer.freight_port()!=point and not ship.outside:
  coach.step=1 if field else 0;coach.practice._travel(point);return
 if not ship.outside:
  if ship.walker.seated:coach._stand_hint()
  else:coach._visit("dock_lift","Disembark","Head to the field site.")
 elif ship.visit_berth()!=a_site(point):hint(0,"Return to your ship","Travel to "+ship.flight.avionics.CATALOG[point].name+" with your ship.")
 elif not accepted:hint(0,"Accept "+ship.survey.request(key).name,"Talk to Dr. Neri by the aquarium. Switch requests if needed and choose Accept.",ship.prompts.action_symbol())
 elif not field:hint(2,"Talk to Dr. Neri","Return to the lab aquarium to file the report.",ship.prompts.action_symbol())
 elif fish:hint(1,"Keep a new species","Fish from the pier. Try different casting distances. Keep a species you have not filed.")
 else:hint(1,"Observe a reedhare","Follow fresh tracks with the scanner. Slow down, keep your distance and hold a reading.")

func a_site(contact:int) -> int:
 return ship.flight.avionics.CATALOG[contact].site

func expedition(w):
 var e:Dictionary=w.expedition
 if e.is_empty() or e.slot==slot:
  hint(0,"Join the field team","Visit Lantern Biostation → Research. Choose the Reed shuttle, your ship or a buggy survey.");return
 if e.has("duty") and e.phase!="done":
  var step:int={"ready":1,"out":1,"field":3 if e.samples==e.need else 2,"packed":4,"back":4,"lab":5}[e.phase]
  hint(step,Assignment.title(e),Assignment.hint(e))
  return
 match e.phase:
  "ready":hint(1,"Meet at Pier 03","Take the Reed shuttle with both researchers. The lab covers the fare.")
  "out":hint(1,"Reach Echo Orchard","Travel with the researchers and disembark. Camp is inland of Pier 03.")
  "field":
   if e.samples==e.need:hint(3,"Seal the case","Use the camp desk once both readings have registered.")
   elif e.has("rover") and e.rover.cargo not in ["sampling","camped"]:hint(2,"Bring the instruments","Use the buggy to move the instruments to the survey site.")
   else:hint(2,"Scan the samplers","Hold the scanner on the marked instruments. Still needed · "+w.Trip.brief(int(e.need)&~int(e.samples)))
  "packed":hint(4,"Bring the team home","Board Reed at Pier 03." if e.carrier=="reed" else "At camp, take the team and case aboard your ship.")
  "back":hint(4,"Return to the lab","Reach Lantern Biostation and disembark with the team.")
  "lab":hint(5,"File the case","At the lab, file the readings. The grant is paid on submission.")
  "done":finish()
