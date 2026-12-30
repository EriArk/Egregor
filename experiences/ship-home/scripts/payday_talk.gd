# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A conversation at the receiving desk, hosted by the same three-action
## panel and input handler as Dr. Neri. The original board owns acceptance.
const Through=preload("orchard_passage.gd")
var host
var bench
var site:=-1
var page:=""
var ship:
 get:return host.home
var logbook:
 get:return ship.training.trip.payday

func t(value:String)->String:
 return logbook.t(value)

func open(panel,room):
 host=panel
 var clerk:Node3D=logbook.worker(room)
 if not clerk or not logbook.owner_here():return
 site=ship.passage_site()
 bench=room.workbench
 bench.greet()
 host.done=false;host.slide=-1;host.back.text=t("Back")
 ship.walker.walking=false;ship.walker.velocity=Vector3.ZERO
 ship.walker.acknowledge(clerk.global_position+Vector3.UP)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;host.show()
 # A past receipt must not hide the controls for a new shipment.
 var held:Dictionary=ship.computer.freight.manifest()
 show_page("thanks" if held.is_empty() and logbook.shipment_here(site) else "hello")
 host.converse()

func end():
 if is_instance_valid(bench):bench.farewell()
 page="";site=-1;bench=null
 host.other.text=t("Other request")

func current()->bool:
 if not is_instance_valid(bench) or not logbook.owner_here() or site!=ship.passage_site():
  host.close();return false
 return true

# Ask the same guide the board uses, without opening it or reserving a lot.
func offer()->Dictionary:
 var pc=ship.computer
 if logbook.facts.has("delivery") or pc.freight_port()!=site or not pc.freight.starting():return {}
 if pc.use_shared_freight():
  if pc.captain_freight.writing or ship.instruments.radio.pending!="":return {}
  return pc.freight.shared_offer()
 var lots:Array=[]
 for job:Dictionary in ship.flight.avionics.world.jobs.values():
  if job.source==site and job.phase=="open":lots.append(pc.freight.local(job))
 return pc.freight.recommend(lots)

func field_note()->String:
 if logbook.facts.has("study"):
  var row:Dictionary=logbook.facts.study
  return t("Your call sign’s on Dr. Neri’s desk by the aquarium. The card reads — %s · %s · %s")%[logbook.study_label(row),logbook.study_name(row),row.call]
 if ship.survey.complete(ship.survey.HARE):return t("You know the reedhare in the bestiary? Dr. Neri put your sighting on that page.")
 return t("Know who’d be glad to see you with a scanner? Dr. Neri. She studies Echo Orchard. You’ll find her by the aquarium at Lantern Biostation.")

func show_page(id:String):
 page=id
 var history:String=logbook.facts.get("visits",{}).get(str(site),"")
 var name:String=logbook.name_for(site)
 host.heading.text=name+"   ·   "+t("First pay")
 host.other.show()
 host.primary.text=t("See jobs");host.other.text=t("Why?")
 var held:Dictionary=ship.computer.freight.manifest()
 match page:
  "hello":
   if not held.is_empty():
    host.body.text=logbook.cargo_label(held)+"  ·  "+logbook.route_note(held)
    host.primary.text=t("Check shipment")
   elif logbook.referral_here(site):
    # Iva can point a researcher to the same pier without signing for cargo.
    host.other.text=t("At the pier")
    host.body.text=field_note()
   else:
    var lot:=offer()
    if not lot.is_empty():host.body.text=logbook.forecast(lot,true)
    elif history=="later":host.body.text=t("Back for a look? I’ll show you what the next shift needs. No need to commit.")
    elif logbook.facts.has("delivery"):
     var aside:=preload("quay_crew/bench.gd").line(ship,site)
     host.body.text=aside if not aside.is_empty() else t("Good to see you. How’s your tank? I’d check before saying yes to a load.")
    else:host.body.text=field_note()
  "why":
   host.body.text=t("The port pays when you hand over the cargo. Feel like flying light? Dr. Neri could use a scan from any island. Echo Orchard, for one.")
   host.other.text=t("Not now")
  "thanks":
   var row:Dictionary=logbook.facts.delivery
   var opening:=t("Good to see you, %s. I remember that load — %s.") if history=="thanks" else t("Thanks, %s. I’ve signed for the lot — %s.")
   host.body.text=opening%[row.call,logbook.cargo_label(row)]+"  ·  "+logbook.received_note(site)
   host.primary.text=t("At the pier");host.other.text=t("Fieldwork")
  "pier":
   var journey:Dictionary=Through.journey(ship.flight.avionics.world)
   var note:="Sella’s by the pier on Echo Orchard. Ask her how far she’s taking those two apple trees."
   if journey.has("met"):note="Oh, you’ve met Sella! The trip with those two apple trees is in your journal."
   if journey.has("arrived"):note="Nila planted both apple trees by the canal on Glass Atoll. Have you seen them?"
   host.body.text=t(note)
   var fresh:=Through.can_refer(ship)
   host.primary.text=Through.t(ship,"To the pier") if fresh else t("See you")
   if fresh and ship.training.voyage and ship.store.tracked_job=="":
    host.body.text=Through.t(ship,"Sella needs a ride for two apple trees. Follow this lead to pause the guide. Resume in Journal.")
   host.other.text=t("Fieldwork")
  "field":
   host.body.text=field_note()
   host.primary.text=t("See you");host.other.text=t("At the pier")
  "later":
   host.body.text=t("Fair enough. You know where to find me. Right here by the stock panel.")
   host.primary.text=t("See you");host.other.hide()

func visit(answer:String)->bool:
 if logbook.visit(site,answer):return true
 host.body.text=t("Could not save. Try again.")
 return false

func secondary():
 if not current():return
 match page:
  "hello":
   var referral:bool=logbook.referral_here(site) and ship.computer.freight.manifest().is_empty()
   show_page("pier" if referral else "why")
  "why":
   if visit("later"):show_page("later")
  "thanks","pier":
   if not logbook.shipment_here(site) or visit("thanks"):show_page("field")
  "field":show_page("pier")

func primary():
 if not current():return
 match page:
  "thanks":
   if visit("thanks"):show_page("pier")
  "pier":
   if not Through.can_refer(ship):
    host.close();return
   if not logbook.referral_here(site) or not Through.refer(ship):
    host.body.text=t("Could not save. Try again.");return
   if ship.training.voyage and ship.store.tracked_job==Through.CASE:
    ship.training.trip.checkpoint()
    ship.training.stop()
    ship.notify(Through.t(ship,"Guide paused. Resume in Journal."))
   host.close()
  "hello","why":
   if not visit("met"):return
   var pc=ship.computer
   var held:Dictionary=pc.freight.manifest()
   host.close()
   ship.walker.walking=false
   if not held.is_empty() and pc.freight.destination(held)==ship.passage_site():pc.open_warehouse(true)
   else:pc.open_terminal();pc.open_service("jobs")
  _:host.close()
