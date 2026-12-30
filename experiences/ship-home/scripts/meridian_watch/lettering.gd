# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const L=preload("../game_language.gd")
const COPY:={
 "subject":"That blank line",
 "match":"Compare with photo",
 "archive":"Timetable copy",
 "options":"Who should we tell?",
 "photo":"Look between 9:15 and 11:15 in Tisa’s photo. There’s a plank over one departure. Suppose it said when to look at the clock instead of when to board?",
 "borrow":"See the plank in the archive photo I sent? It covers a departure between 9:15 and 11:15. Suppose that line told you when to look at the clock?",
 "cross":"On the tape you hear the click at the window %d ms before I squeeze the punch. On your strip, both hands run together for %s s.",
 "mailbox":"Ors’s letter and a copy of the timetable are in the ship’s mail under Port stories. No need to go ashore.",
 "who":"Ask about a lost item",
 "carry":"I’ve got the glasses case. I’ll hand it to the crew of the Iris on the run from Meridian Rift to Glass Atoll.",
 "need":"Get to the Iris at Meridian Rift",
 "ask":"Ask Ors on the %s about the glasses case",
 "saved":"Reply sent to Ors.",
 "error":"Couldn’t save the letter. Your reply is still selected — try again.",
 "public_wait":"It’s settled. Tisa will pick a crossing on the Reed with a window seat to spare.",
 "science_wait":"The institute will take a second reading when the Reed passes on its regular run.",
 "private_wait":"Drop by the ferry, Captain. We’ll have a rummage in my lost property drawer. — Ors",
 "iris_wait":"The glasses case is aboard the Iris, bound for Glass Atoll.",
 "arrival":"Arrived at %s — Iris",
 "proof":"Reed · Two readings",
 "pending":"The notice hasn’t gone out yet. Other captains will see it when you reconnect."
}

static func t(key:String)->String:
 return L.t(COPY[key],"meridian-links")
