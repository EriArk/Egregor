# SPDX-License-Identifier: GPL-3.0-or-later
# Adapted from Naev's Derelict Rescue by Edgar Simo-Serra and contributors.
# See licenses/Regional-simulation.md for the exact source and adaptation.
extends RefCounted
const POD:=30
const INFIRMARY:=15
const STATES:=["silent","answered","aboard","delivered","declined"]
const JOURNAL:={
 "silent":"",
 "answered":"“There are two of us in the capsule. The docking collar’s jammed.” The cutter Lark broke apart crossing the field. You’ll need two free seats. Get within 50 m and match speed to take the crew aboard.",
 "aboard":"Both of the Lark’s crew are aboard. The engineer is cradling her splinted arm. Land at Lantern Biostation. The clinic is expecting them.",
 "delivered":"At Lantern Biostation the engineer asked to send one message before the medics took her inside. The Lark never made port. Everyone on board did.",
 "declined":"You declined to take the crew aboard. The capsule’s coordinates and the Lark crew’s last call are in your log."
}
const LABEL:={"answered":"Survivors located","aboard":"Passengers aboard","delivered":"Crew ashore","declined":"Passage declined"}

static func transition(state:String,action:String) -> String:
 match [state,action]:
  ["silent","hail"]:return "answered"
  ["answered","board"]:return "aboard"
  ["answered","decline"]:return "declined"
  ["aboard","land"]:return "delivered"
 return state
