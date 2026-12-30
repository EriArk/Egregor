# SPDX-License-Identifier: GPL-3.0-or-later
# Adapted from Naev's Black Cat. See licenses/Regional-simulation.md.
extends RefCounted
const CACHE:=31
const CALLER:=32
const STATES:=["silent","found","aboard","called","returned","left"]
const JOURNAL:={
 "found":"Something scratches at the lid of the sealed freight case. On the thermal scope, two eyes look straight back at you. A tail lashes past them.",
 "aboard":"The black cat tried your seat first. The warm pipe underneath won. There’s a frequency on her collar for a ship in Prism Shoal.",
 "called":"A shaky voice from the dark ship in Prism Shoal asked if you’d seen a black cat. Your mic was open. She took the call. Pull alongside and match speed for the transfer.",
 "returned":"The docking seal hadn’t quite closed when she slipped through. By the time you got back to the helm, the other ship was gone. She’d left a paw print on the transmit key.",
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
