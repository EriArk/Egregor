# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## At the station desk, never on the ship's radio.
const R=preload("../egregore_regions.gd")
const L=preload("../game_language.gd")
const VOICES:={
 R.ENVOY:{
  "pickup":"Vesper Envoy’s off to collect a load. I wave even when they can’t possibly see me.",
  "loaded":"Vesper Envoy’s got the cargo now. My turn to practise saying “Right this way” without pointing both ways.",
  "queue":"Vesper Envoy’s waiting its turn. Even an envoy has to queue, thank goodness.",
  "loading":"They’re loading Vesper Envoy. I do love a send-off where nobody cries.",
  "unloading":"They’re unloading Vesper Envoy. This is where I usually ask a crate how its trip was.",
  "distress":"Excuse me. Vesper Envoy’s drive has cut out. I want to hear the very first word back."},
 R.PATHFINDER:{
  "pickup":"Threadrunner’s off to collect a load. I draw dashes for the trip to pick it up, a solid line once it’s aboard.",
  "loaded":"Threadrunner’s carrying freight. I draw a little box on the route. Saves me writing out what’s in it.",
  "queue":"Threadrunner’s in the queue. I’ll wear a hole in the chart if I put another dot there.",
  "loading":"Threadrunner’s loading. I like this bit. The ship stays put long enough for me to draw it.",
  "unloading":"They’re unloading Threadrunner. I can put the little tick at the end of the line any minute now.",
  "distress":"Threadrunner’s drive is out. See that dot? I’m keeping my finger on it till they move."},
 R.HAULER:{
  "pickup":"Marigold’s off to collect a load. Funny how much fuel it takes to haul an empty hold.",
  "loaded":"Marigold’s got the freight. I can do the sums now. I won’t ink them in till it’s off the ship.",
  "queue":"Marigold’s in the queue. I can price a hold full of ore. What’s a minute in that queue worth?",
  "loading":"They’re loading Marigold. You know what I weigh first? The empty crate. People forget to count the wood.",
  "unloading":"They’re unloading Marigold. The last bit of freight weighs the most. Everybody wants to go home.",
  "distress":"Marigold’s drive cut out. Hang the freight. I just want to hear those engines again.",
  "strike":"Ash Jackal got Marigold’s drive. Still flying. Come on, old girl. Just a bit further."}
}

static func line(a,contact:int,visit:int)->String:
 # Leave both personal stories and room for the whole cycle of port tales.
 if visit<2 or (visit-2)%3!=0 or not VOICES.has(contact):return ""
 if a.sky and a.sky.has(contact):return ""
 var w=a.world
 var vessel:Dictionary=w.ships.get(str(contact),{})
 var job:Dictionary=w.jobs.get(vessel.get("job",""),{})
 if job.get("owner")!=contact or job.get("phase") not in ["claimed","aboard"]:return ""
 if job.has("manifest") or job.has("lines") or job.has("facility"):return ""
 var aboard:bool=job.phase=="aboard"
 var moment:=""
 match vessel.phase:
  "flight":
   moment="loaded" if aboard else "pickup"
   if aboard and vessel.raided:moment="strike"
  "distress":moment="distress"
  "queue","service":
   if vessel.site!=(job.dest if aboard else job.source):return ""
   moment="queue" if vessel.phase=="queue" else ("unloading" if aboard else "loading")
  _:return ""
 return L.t(VOICES[contact].get(moment,""),"quay-shift")
