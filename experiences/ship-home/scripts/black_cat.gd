# SPDX-License-Identifier: GPL-3.0-or-later
# Adapted from Naev's Black Cat. See licenses/Regional-simulation.md.
extends RefCounted
const CACHE:=31
const CALLER:=32
const STATES:=["silent","found","aboard","called","returned","left"]
const JOURNAL:={
 "found":"Something scraped the inside of the sealed freight case. The thermal scope resolves two eyes, a tail and one very impatient passenger.",
 "aboard":"A black cat has claimed the warm conduit under your seat. The collar carries a Prism Shoal return frequency.",
 "called":"A nervous pilot called from an unlit ship in Prism Shoal. The cat answered over your open microphone. Match speed alongside the ship to open the collar.",
 "returned":"The cat slipped through before the collar finished sealing. By the time you got back to the helm, the other ship had gone. Your log has one final entry: a paw print on the transmit key.",
 "left":"You left the freight case as you found it. The scratching stopped when you closed the channel."
}
const LABEL:={"found":"Life sign","aboard":"Passenger aboard","called":"Owner located","returned":"Reunited","left":"Case left in place"}

static func transition(state:String,action:String) -> String:
 match [state,action]:
  ["silent","inspect_case"]:return "found"
  ["found","take_cat"]:return "aboard"
  ["found","leave_cat"]:return "left"
  ["aboard","answer_caller"]:return "called"
  ["called","return_cat"]:return "returned"
 return state
