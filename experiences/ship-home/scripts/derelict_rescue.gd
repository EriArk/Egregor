# SPDX-License-Identifier: GPL-3.0-or-later
# Adapted from Naev's Derelict Rescue by Edgar Simo-Serra and contributors.
# See licenses/Regional-simulation.md for the exact source and adaptation.
extends RefCounted
const POD:=30
const INFIRMARY:=15
const STATES:=["silent","answered","aboard","delivered","declined"]
const JOURNAL:={
 "silent":"",
 "answered":"The cutter Lark broke apart crossing the field. Its crew reached the capsule, but the collar jammed. Match speed within 50 m and transfer the survivors.",
 "aboard":"The Lark's crew is safe aboard. One engineer has a splinted arm. Land at Lantern Biostation so the clinic can take over.",
 "delivered":"At Lantern Biostation the engineer asked to send one message before the medics took her inside. The Lark never made port. Everyone on board did.",
 "declined":"You logged the Lark crew's coordinates and declined passage. Their last transmission is on file."
}
const LABEL:={"answered":"Survivors located","aboard":"Passengers aboard","delivered":"Crew ashore","declined":"Passage declined"}

static func transition(state:String,action:String) -> String:
 match [state,action]:
  ["silent","hail"]:return "answered"
  ["answered","board"]:return "aboard"
  ["answered","decline"]:return "declined"
  ["aboard","land"]:return "delivered"
 return state
