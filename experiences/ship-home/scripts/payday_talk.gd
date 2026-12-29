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

func field_note()->String:
 if ship.survey.complete(ship.survey.HARE):return "Dr. Neri has filed the reedhare sighting. You can look it up in the bestiary."
 if logbook.facts.has("study"):return "Dr. Neri has your reading on the collection desk. Ask about the tracks in the reeds."
 return "Dr. Neri studies Echo Orchard. Ask by the aquarium at Lantern Biostation. You can help with just a scanner."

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
   var note:="I run this counter. When we wait for a part, the whole shift waits. Want to see whose shelves are running low?"
   if history=="later":note="Welcome back. See what the next shift needs before you take anything on."
   elif history!="":note="Good to see you again. Check the fuel before you promise a delivery."
   if not held.is_empty():
    note="You already have a shipment. Let’s check the seal and finish it first."
    host.primary.text=t("Check shipment")
   elif logbook.referral_here(site):
    # Iva can point a researcher to the same pier without signing for cargo.
    host.other.text=t("At the pier")
    note=field_note()
   host.body.text=t(note)
  "why":
   host.body.text=t("The dock pays for the flight. The crew can only start when all the parts are here. No cargo module? Dr. Neri also needs field readings.")
   host.other.text=t("Not now")
  "thanks":
   var row:Dictionary=logbook.facts.delivery
   var opening:=t("Good to see you again, %s.") if history=="thanks" else t("Thanks, %s! I signed for your shipment.")
   host.body.text=opening%row.call+" "+logbook.received_note(site)
   host.primary.text=t("At the pier");host.other.text=t("Fieldwork")
  "pier":
   var journey:Dictionary=Through.journey(ship.flight.avionics.world)
   var note:="Sella is by the pier on Echo Orchard. She has two apple trees and a long way to go. Ask her about them."
   if journey.has("met"):note="You know Sella. Her journey and the two apple trees are in your journal."
   if journey.has("arrived"):note="Nila planted both apple trees by the canal on Glass Atoll. Have you seen them?"
   host.body.text=t(note)
   var fresh:=Through.can_refer(ship)
   host.primary.text=Through.t(ship,"To the pier") if fresh else t("See you")
   if fresh and ship.training.voyage and ship.store.tracked_job=="":
    host.body.text=Through.t(ship,"Sella needs a ride for two apple trees. Follow this lead to pause the guide. Resume in Journal.")
   host.other.text=t("Fieldwork")
  "field":
   host.body.text=t(field_note())
   host.primary.text=t("See you");host.other.text=t("At the pier")
  "later":
   host.body.text=t("No rush. I’ll be here by the stock panel. Come back when you’re ready.")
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
