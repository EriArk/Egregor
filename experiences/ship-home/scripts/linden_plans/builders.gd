# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Copy for the right-hand construction card only. The speaker describes
## the need, never who reserved the job or earned the contribution.
const Desk=preload("../transit_desk.gd")
const L=preload("../game_language.gd")
const SURVEY:="%s → %s in the captain’s own ship. Survey report on arrival."
const CARDS:={
 "outward":[
  "Reed pilot · “I take the growers to the biostation. Who’ll chart the leg to Iris?”",
  SURVEY],
 "inward":[
  "Iris dispatcher · “How long is the flight back? I’m trying to time the transfer to Reed.”",
  SURVEY],
 "steel":[
  "Welder · “I’m anchoring the ramp. A whole shift comes down it at once.”",
  "%s · Delivery of 1 Steel cartridge for the ramp supports."],
 "fittings":[
  "Fitter · “One hiss from a joint and I have to take it all apart again.”",
  "%s · Delivery of 1 Aluminium cartridge for the pressure fittings."],
 "catch":[
  "Biologist · “I want to know what bites here before Linden opens.”",
  "%s · Report on 1 fish caught after reserving the job. The angler keeps the fish."],
 "galley":[
  "Cook · “The ramp crew eat last. I’ll wrap the bowl in a towel to keep it warm.”",
  "%s · Delivery of 1 portion of Garlic fried rice from inventory."],
 "gangway":[
  "Inspector · “I can step over a raised edge. What about a cart full of saplings?”",
  "%s · Allow 90 seconds from reservation for the crew to fit the ramp, then sign off."],
 "trial":[
  "Test pilot · “On paper the hatch lines up with the ramp. How about after a flight?”",
  "%s → %s · Test flight in the captain’s own ship. Flight report on arrival."]}

static func t(words:String)->String:
 return L.t(words,"linden-builders")

# Keep the raw job and quote intact for activation and stale-row protection.
static func action(raw:String)->String:
 if raw.begins_with("Track "):return L.t("Track %s","insets-paper")%raw.trim_prefix("Track ")
 if raw.begins_with("Inspection · "):return t("Inspection · %s")%raw.trim_prefix("Inspection · ")
 return t(raw)

static func details(key:String,contacts:Array,done:Dictionary)->String:
 var job:Array=Desk.JOBS[key]
 var ports:=[contacts[job[2]].name]
 if job[3]!=job[2]:ports.append(contacts[job[3]].name)
 var card:Array=CARDS[key]
 var lines:=[t(card[0]),t(card[1])%ports]
 var pending:=PackedStringArray()
 for need in Desk.NEEDS.get(key,[]):
  if not done.has(need):pending.append(t(Desk.JOBS[need][0]))
 if not pending.is_empty():lines.append(t("Requires · %s")%", ".join(pending))
 return "\n".join(lines)
