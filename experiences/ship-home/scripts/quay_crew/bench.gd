# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the free greeting at the receiving desk. The receipt and requests
## stay with the clerk. Never infer consumption from an arrival alone.
const L=preload("../game_language.gd")
const TRADE:={
 "shipyard":{
  "work":"The yard’s making spares. I put the number on the end of the box. Guess which end faces out?",
  "stock":"I’ve measured twice. There’s no way we can shelve another whole batch of spares.",
  "used":"We’re using your samples for spares. I like to know who’s handled a part before it’s even a part.",
  "short":"We’re short of samples for the spares. I’ve got the boxes ready. Bit light, aren’t they?"},
 "life_sciences":{
  "work":"We’ve got cultures growing. I label the dish underneath. Lids have a way of changing places.",
  "stock":"I’m out of room for the next batch of cultures. Stacking them up to my chin is where I draw the line.",
  "used":"We’ve put your components to work on the cultures. I’d shake your hand, but I’ve just scrubbed mine.",
  "short":"I’m short of components for the next cultures. Plenty of time to get my handwriting small again."},
 "cartography":{
  "work":"I’m matching up the survey sheets. See why I want a bit of the same coast on both? That’s where they join.",
  "stock":"No room for the next set of surveys. I’ll fold a map, but try asking me to fold a headland.",
  "used":"We’re using your components on the surveys. You’ve had a hand in the chart without picking up a pencil.",
  "short":"We’re short of components for processing the surveys. Until then I’ve got a pencil. Both ends work."},
 "mineral_assay":{
  "work":"We’re grading this lot. Want to see a mineral’s true colour? Turn the glittery side away from the light.",
  "stock":"No room for another lot of graded samples. Even the tiny ones need a slot each. Especially those.",
  "used":"We’ve started testing your consignment. Now I get to see what’s under that shine.",
  "short":"We need more components for the next assay. One piece won’t tell me about a whole lot."},
 "hydrography":{
  "work":"We’re calibrating the instruments. My favourite reading? Zero. You’d be surprised how far off it can be.",
  "stock":"Another batch of sensors won’t fit. Pack them any tighter and we’ll have to calibrate them again.",
  "used":"We’re calibrating against your samples. When a gauge disagrees with a sample, I know which one I trust.",
  "short":"I need more samples to calibrate the instruments. Two readings from one sample still make one sample."},
 "rigging":{
  "work":"We’ve got a stay on the test rig. I can tell when it takes the strain. That’s when it starts to sing.",
  "stock":"No room for the next batch of test pieces. Coiling them tighter would rather spoil the test.",
  "used":"Your components went into this cable test. I’ll bet you’d like to know how much pull they can take too.",
  "short":"We’re short of parts for the cable test. A fine rig like that and nothing to pull on. Such a waste."}
}

static func line(ship,site:int)->String:
 var w=ship.flight.avionics.world
 var port:Dictionary=w.ports.get(str(site),{})
 if port.is_empty() or port.has("melt"):return ""
 var contact:Dictionary=w.R.CONTACTS[site]
 var trade:String="shipyard" if w.is_yard(site) else contact.get("industry","")
 if not TRADE.has(trade):return ""
 var recipe:Dictionary=w.port_service(site)
 var voice:Dictionary=TRADE[trade]
 var words:=""
 if not ship.computer.use_shared_freight():
  words=_own_supplies(w,site,port,recipe,voice)
 if words.is_empty():
  words=_shift(w,site,port,recipe,voice,contact.site)
 return L.t(words,"quay-shift") if ship.desktop_input else words

static func _own_supplies(w,site:int,port:Dictionary,recipe:Dictionary,voice:Dictionary)->String:
 var waiting:=false
 for lot:Dictionary in w.supply.lots.values():
  if lot.dest!=site or lot.carrier!=w.CAPTAIN or not recipe.inputs.has(int(lot.good)):continue
  if lot.left>0 and lot.ahead>0 and w.now-lot.at<recipe.cycle:waiting=true
  if port.batch_due<=w.now or lot.runs.is_empty():continue
  var run:Dictionary=lot.runs.back()
  if run.done==-1 and run.used>0:
   if lot.good==0:return "The provisions you brought are feeding this shift. Hang on, I want to thank you with my mouth empty."
   return voice.used
 if waiting:return "We’ve still got some of your delivery in stores. We use the older stock first. Saves digging it out later."
 return ""

static func _shift(w,site:int,port:Dictionary,recipe:Dictionary,voice:Dictionary,berth:int)->String:
 if port.batch_due>w.now:
  match berth:
   2:return "We’re making spares. I read the numbers back digit by digit. One upside-down six and you get the wrong part."
   4:return "We’re making spares. I like a part I can fit one-handed. My other hand’s holding up the engine cover."
  return voice.work
 if not w.Yard.has_space(port.stock,w.MAX_STOCK,recipe):return voice.stock
 for good:int in recipe.inputs:
  if port.stock[good]<recipe.inputs[good]:
   if good==0:return "Can’t start the next batch yet. The one thing every shift gets through, no matter what we make? Provisions."
   return voice.short
 for good:int in recipe.inputs:
  if port.stock[good]-w.reserved_exports(site,good)<recipe.inputs[good]:
   return "Some of that stock is set aside. We’d have enough for a batch if I could count it twice."
 return ""
