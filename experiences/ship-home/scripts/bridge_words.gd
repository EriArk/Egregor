# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display copy only. Select the catalogue by the original English label so
## shared terms such as Cargo and Supplied keep their meaning on the bridge.
const L=preload("game_language.gd")

static func font()->Font:
 return L.font_for(L.current())

static func t(english_source:String)->String:
 match english_source:
  "Ship computer","Close","Back","Select","Category","Passenger cabin","Cargo hold":return L.t(english_source,"devices")
  "Surface buggy","Take one to inventory","Transfer module","Return via Atlas before deploying":return L.t(english_source,"devices")
  "Crew at fighter control","Fighter already deployed","Return to your ship":return L.t(english_source,"devices")
  "Exit cruise or autopilot for local flight","Switch on communications in Engineering":return L.t(english_source,"devices")
  "Recovering hull in cradle","Charging in cradle · 10% required":return L.t(english_source,"devices")
  "Systems","Cargo","Market","Clan","Business","Reports","Island","Orbital station","Clan Bazaar":return L.t(english_source,"stalls-paper")
  "Private space","Balance unavailable","%d Sparks":return L.t(english_source,"stalls-paper")
  "Components","Thrusters","Shields","Sensors","Comms","Shift drive","Emitter bank","Hull":return L.t(english_source,"helm")
  "Shield","Fuel","Autopilot","OFFLINE":return L.t(english_source,"helm")
  "Survey","Aerial survey":return L.t(english_source,"mission")
  "Pages","Services","Outfitting","Captain’s log","Open log","Call hauler","Sell scrap":return L.t(english_source,"services-paper")
  "Use parts":return L.t(english_source,"services-paper")
  "Previous page","Next page","Auto","Engines":return L.t(english_source,"pointer-options")
  "Deck equipment":return L.t(english_source,"lesson-card")
  "Manual":return L.t(english_source,"landing")
  "Regional dispatch","Refresh dispatch":return L.t(english_source,"quilt-signs")
  "Shared regional traffic","Track pickup","Track destination":return L.t(english_source,"port-freight")
  "Load freight","Unload freight","Reserved":return L.t(english_source,"payday")
  "Wholesale fuel","Supplied","Awaiting supply":return L.t(english_source,"depot-stock")
  "Captain’s wallet":return L.t(english_source,"account-readout")
  "Atlas office","Field notes":return L.t(english_source,"atlas-office")
  "The rings of the Meridian","Regional time","Pier %s  ·  %s","Between the rings","Rings in %s":return L.t(english_source,"meridian-schedule")
  "Contact marked.":return L.t(english_source,"conversation")
  "Contact unavailable · Check sensors and range.":return L.t(english_source,"contact-signs")
 return L.t(english_source,"bridge-words")
