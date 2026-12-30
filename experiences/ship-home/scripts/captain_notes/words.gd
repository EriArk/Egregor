# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display copies only. Contract IDs, receipts and action keys stay with their owners.
const L=preload("../game_language.gd")

static func t(source:String)->String:
 return L.t(source,"captain-notes")

static func cargo(source:String)->String:
 for domain in ["payday","mission","goods","dock","station"]:
  var label:=L.t(source,domain)
  if label!=source:return label
 return source

static func party(source:String)->String:
 var name:=L.t(source,"aboard-talk")
 if source in ["Station crew","Survey team","Relief crew"] or not source.ends_with(" crew"):return name
 return L.t("%s crew","aboard-talk")%L.t(L.t(source.trim_suffix(" crew"),"aboard-talk"),"payday")

static func delivery(r:Dictionary)->String:
 if r.family=="freight":return t("The pallet is off the ship. The port signed for all %d units.")%r.units
 return t("We made it on time. Everyone got off together. Passengers · %d" if r.outcome=="on time" else "We were late getting in. The whole group is ashore. Passengers · %d")%r.units

static func compartment(source:String)->String:
 if not source.contains("  /  "):return source
 return source.get_slice("  /  ",0)+"  /  "+t(source.get_slice("  /  ",1))

static func objective(label:String)->String:
 match label:
  "Escape pod":return t("Open the escape pod")
  "Flight recorder":return t("Copy the flight log")
  "Bus coupler":return t("Repair the bus coupler")
  "Auxiliary relay":return t("Repair the auxiliary relay")
 return t("Collect a sample · %s")%L.t(label,"station")

static func purpose(family:String,site:String)->String:
 match family:
  "rescue":return t("There’s an escape pod inside %s. Bring the survivors back.")%site
  "recorder":return t("The archive is missing the last flight from %s. Copy the log.")%site
  "power":return t("The exit lights are out at %s. Take a repair tool.")%site
 return t("The lab needs a sample from each marked rock at %s.")%site

static func research_steps(steps:Array)->Array:
 var labels:={
  "Keep Glassfin":"Keep a glassfin",
  "Show Glassfin to Dr. Neri":"Show Dr. Neri the glassfin",
  "Keep Copper loach":"Keep a copper loach",
  "Show Copper loach to Dr. Neri":"Show Dr. Neri the copper loach"}
 var shown:=[]
 for step in steps:shown.append([t(labels.get(step[0],step[0])),step[1]])
 return shown

static func research_result(source:String)->String:
 match source:
  "Aquarium plates unlocked":return t("Both fish stayed with you. Their plates are up at the aquarium. Look at the scales under 40× to see the growth rings.")
  "Sighting filed at Lantern Biostation":return t("Dr. Neri filed the sighting at Lantern Biostation. Your report is in the bestiary under Reedhare.")
 return source

static func mission(source:String)->String:
 return L.t(source,"mission")

static func feedback(source:String)->String:
 if source.begins_with("Drive cooling  ·  "):
  return t("Drive cooling  ·  %s s")%source.trim_prefix("Drive cooling  ·  ").trim_suffix(" s")
 if source=="Escape the tether or hold brake":return L.t(source,"helm")
 var label:=t(source)
 if label!=source:return label
 return L.t(L.t(L.t(source,"voyage"),"payday"),"insets-paper")

# The command remains Abandon. Only the text explains what this particular choice does.
static func leave_label(row:Dictionary,key:String,original:String)->String:
 if key not in ["Abandon","Abandon job?","Keep job","Assignment released"]:return original
 var reason:String=row.get("drop","")
 if reason=="replay":
  match key:
   "Abandon":return t("End replay")
   "Abandon job?":return t("End this replay?")
   "Assignment released":return t("Replay ended")
   "Keep job":return L.t("Continue","voyage")
 if reason=="cargo":
  match key:
   "Abandon":return t("Release booking")
   "Abandon job?":return t("Release the shipment?")
   "Assignment released":return t("Booking released")
 if reason in ["lark","cat","letter","biology","survey"] or (reason=="orbital" and row.plan.slot<0):
  match key:
   "Abandon":return t("Set aside")
   "Abandon job?":return t("Set this aside?")
   "Keep job":return t("Keep active")
 return original

static func reservation(shared:bool)->String:
 if shared:
  return t("No compression module. At a port, open %s and choose %s.")%[L.t("Freight exchange","services-paper"),L.t("Release reservation","services-paper")]
 return t("No compression module. To release the booking, choose %s on the freight page in your journal.")%L.t("Abandon","voyage")

static func voyage_hint(source:String)->String:
 # A checkpoint may have a higher-priority message, e.g. a pending booking.
 var shared:="No compression module. At a port, open Freight exchange and choose Release reservation."
 var local:="No compression module. To release the reservation, open the freight job in the Journal and choose Abandon."
 if source==shared or source==L.t(shared,"voyage"):return reservation(true)
 if source==local or source==L.t(local,"voyage"):return reservation(false)
 return source

static func unloading(lot:Dictionary)->String:
 match lot.get("requester",""):
  "Life sciences lab":return t("Unload at %s. The lab needs supplies for its cultures.")
  "Materials lab":return t("Unload at %s. The materials lab is testing cables.")
  "Shipyard production":return t("Unload at %s. The shipyard needs this lot for spare parts.")
  "Wayfinders’ chart office":return t("Unload at %s. The chart office needs this shipment to process survey data.")
  "Mineral assay office":return t("Unload at %s. The lab needs supplies to test the minerals.")
  "Hydrography workshop":return t("Unload at %s. The hydrographers are calibrating their instruments.")
 return t("The pallet is aboard. Unload it at %s.")
