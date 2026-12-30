# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## At the rail after handover. The village still gets the original outcome.
const L=preload("../game_language.gd")
const AT_RAIL:={
 "Botanist":[
  "Come round this side. I keep the seed trays in the shade. The seedlings get the good spot on the pier.",
  "Still waiting for the next shipment. Plenty of time to watch a root grow. I mean it. Look at the tip."],
 "Fitter":[
  "You know what I miss about that knock we fixed? I could tell the pump was running from halfway down the pier.",
  "While we wait for the next load, try finding the pump’s beat with your feet. Easier without boots."],
 "Cartographer":[
  "I draw the buoys a little too big on purpose. Try finding a pinprick on a chart when the deck rolls.",
  "While we wait, try drawing a straight line on a rolling deck. See why I like drawing rivers?"],
 "Baker":[
  "We can bake for the whole quay at once now. But the heel I want is always on that one loaf.",
  "We’re waiting for the next shipment. If you can wait for bread to cool, you can wait for anything."],
 "Courier":[
  "Last stop goes in the sack first. Get that wrong and you’re in up to your elbow at every door.",
  "Next shipment’s still a little way off. I like an empty sack. You can fold it up and sit on it."],
 "Astronomer":[
  "The mirror’s steady now. I still hold my breath whenever I look through the eyepiece, just in case.",
  "While we wait for the next shipment, I’m drawing a double star on my thumbnail. Room for two, just."]
}

static func line(role:String,waiting:bool,original:String)->String:
 if not AT_RAIL.has(role):return original
 return L.t(AT_RAIL[role][int(waiting)],"quay-shift")
