# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const L=preload("../game_language.gd")
const Recorder=preload("recorder.gd")
const R=Recorder.Sight.Course.Regions
const KEY:="return-flight/meridian"
const COPY:={
 "name":"The clock with two second hands",
 "access":"Compare the clocks",
 "off":"The little brass chain runs right under the bridge. The drive at either end should wind the clock.",
 "plain":"The red hand keeps perfect time. The turquoise one is as still as a pin. Just under the dial, I can see two rings of light.",
 "glass":"The two rings straddle the route of the Reed. Someone’s pencilled a bet on the glass. “She’ll move once the ferry’s gone. Any takers?”",
 "first":"While it passes",
 "last":"After it passes",
 "start":"The brass stylus drops onto the paper. It’ll trace the crossing and another five seconds without the ferry. You can leave it here.",
 "running":"The stylus is down. The Reed will reach the first band in about %d s.",
 "live":"The turquoise hand is moving. The ferry’s still between the bands.",
 "clear":"The stern has cleared the second band. Let the red hand count five more seconds.",
 "wait":"Wait for the Reed",
 "leave":"Leave the recorder",
 "returning":"The last trace breaks off. There’s enough paper for another run.",
 "retry":"Try another run",
 "error":"The trace didn’t take. The original strip is still in the case.",
 "hit":"Just as I thought. The turquoise hand started the instant the Reed reached the light.",
 "miss":"I’d have lost that bet. By the time the ferry passed the second band, the turquoise hand had already stopped.",
 "measure":"The hands ran together for %s s. For the next five seconds the red one went on alone.",
 "compare":"Match the traces",
 "reel":"At the window, the punch clicked %d ms early. Now I know how long the room stays in touch. How did the sound get there first?",
 "question":"Maybe Ors would know that window. He’s working on %s now, out of %s.",
 "title":"The missing stop",
 "reason":"If Ors really saw a waiting room from that window, its clock may still keep time with a passing ferry.",
 "find":"Look for the twin second hands at Meridian Engine",
 "lead":"Take the side ring on the bridge, then the Sun stairs at the first axis. In the orrery, follow the brass chain across the bridge.",
 "place":"Meridian Engine · Sun stairs",
 "active":"The recorder is watching the route",
 "trace":"The trace is ready at Meridian Engine",
 "story":"The turquoise hand kept pace for %s s, exactly as long as the ferry took to cross the two bands. Then the red hand ran on alone for five seconds.",
 "armed":"The clock is running on its own spring now. Come back when you like.",
 "read":"Read the strip",
 "look":"Show me the hands",
 "badge":"Sun clock",
 "seconds":"%d.%03d"
}

static func t(key:String)->String:
 return L.t(COPY[key],"meridian-watch")

static func port()->int:
 return R.relic_start+Recorder.Sight.INDEX

static func duration(note:Dictionary)->String:
 var v:=Recorder.length_ms(note)
 return t("seconds")%[floori(v*.001),v%1000]

static func find_ors(w)->String:
 var lines=Recorder.Line
 var duty:=preload("../linden_people/words.gd").duty(w)
 return t("question")%[lines.NAMES[duty],R.CONTACTS[lines.ROUTES[duty][0]].name]

static func entry(h,past:bool)->Dictionary:
 var book=h.flight.avionics.world.record
 var strip:Dictionary=book.escapement
 if book.watch_reel.is_empty() and strip.is_empty():return {}
 var done:=Recorder.complete(strip)
 if past!=done:return {}
 var state:="story" if done else ("active" if Recorder.running(strip) else "find")
 var step:=t("read" if done else state)
 var text:=t("story")%duration(strip) if done else t("reason")
 var lead:=t("lead")
 if done:lead=find_ors(h.flight.avionics.world) if book.watch_reel.is_empty() else t("reel")%book.watch_reel.lead_ms
 return {"key":KEY,"title":t("title"),"art":"receiver","ink":"hands",
  "bazaar_stamp":true,"history":past,"goal":-1 if past else port(),"pay":0,
  "tip":step,"steps":[[step,past]],"drop":"","locked":"","contact":t("name"),
  "note":text,"lead":lead,"footer":t("place"),
  "pilot":h.profile,"session":h.store.pilot.get_instance_id(),
  "stamp":{"armed":strip.get("armed",-1),"state":state,"reel":book.watch_reel.get("at",-1)},
  "pin":h.store.tracked_job}
