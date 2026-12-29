# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short orientation goals linked from the encyclopaedia. Completion is the
## explicit inspection/action, never a purchase, deposit, vote or invitation.
const Language=preload("game_language.gd")
const GOALS={
 "sounding":["Inspect a wild region","globe","In the atlas, open Region signals for a region outside the jump network. Inspect shape is optional."],
 "drive":["Read drive checklist","modules","Sit at the helm. On the right panel, open SYSTEMS → Drive checklist."],
 "cruise":["Try cruise","cruise","In open space, plot a local course and engage Cruise. The exercise ends on engagement."],
 "contacts":["Inspect contacts","listen","At the helm open Contacts and select a nearby object."],
 "rift":["Enter an echo rift","wand","Approach a rift on an island and interact to begin. This starts a live encounter."],
 "crown":["Visit Crown Isle","island","Land on Crown Isle in Lantern Reach and use the boarding lift."],
 "post":["Take a side console","friends","Join another pilot’s crew and take a free Navigation or Engineering seat."],
 "rings":["Find Wanage","cup","In the standalone Bazaar approach the ring stand and open the activity."],
 "golf":["Find Festival Cup","cup","In the standalone Bazaar open one of the Festival Cup modes."],
 "shelf":["Find a specimen shelf","ore","Approach the cabin specimen shelf until its interaction prompt appears."],
 "trophy":["Find the trophy case","cup","Walk up to the trophy case or open Stations and choose Trophies in Ship stations."],
 "wildlife":["Observe wild fauna","focus","On an island focus the scanner on a wild animal."],
 "kit":["Select a field tool","bag","On an island, use the belt or the gear wheel to equip the scanner."],
 "controls":["Inspect bindings","controller","Open Pause → Controls and check the actions for your device."],
 "photo":["Compose a photo","camera","Open Photo mode from Pause. No capture is required."],
 "record":["Find the log","list","Choose Reports → Captain’s log on the computer."],
 "places":["Find Places","chart","At the helm, open the atlas. Switch from Map to Places."],
 "waypoint":["Draft a waypoint","pin","Choose Explore cluster in the atlas. Select empty space to start a waypoint."],
 "auto":["Engage autopilot","auto","After takeoff, select a destination in the atlas and choose Fly on autopilot. Leave room to brake."],
 "signals":["Inspect Signals","radio","Open Stations and choose Signals in Ship stations. Or use the receiver on the right of the desk behind the pilot."],
 "lounge":["Find a charter","friends","At a station open services → Passenger lounge. Inspect departures."],
 "transit":["Open a timetable","ticket","Go to a served pier and inspect Public transit before buying a ticket."],
 "journal":["Open the journal","list","Open Start → Journal to find accepted missions and their objectives."],
 "fold":["Enter a fold","globe","Find a folded ruin and use its entrance bridge. Note the route back."],
 "tank":["Inspect aquarium","fish","Open Stations. In Ship stations, choose Aquarium. The tank can be empty."],
 "garden":["Harvest flowers","paint","Visit a flower patch at Echo Orchard, Table Isle or Cinder Garden. Pick both open flowers."],
 "rations":["Inspect rations","tea","Choose Rations on the gear wheel or switch to food in Kitchen."],
 "hold":["Read the manifest","cargo","Open Stations. In Ship stations, choose Cargo and check the filters."],
 "wear":["Open wardrobe","wardrobe","Open Stations. In Ship stations, choose Wardrobe to see sets and individual pieces."],
 "colour":["Preview colours","paint","Open Wardrobe → Garment colours. Previewing is free. Applying dye uses one cartridge."],
 "decorate":["Enter decoration mode","modules","Open Stations. In Ship stations, choose Decorate. Check the preview before placing anything."],
 "fuel":["Check the fuel system","fuel","Open Stations. In Ship stations, choose Fuel system. Check the tank level and service status."],
 "salvage":["Locate salvage","ore","In Cargo, select Space salvage. If the filter is missing, bring salvage back from a spacewalk."],
 "ledger":["Check local credits","market","Open Local information at a port and check its economy."],
 "news":["Read port demand","work","Choose Local information in port services and inspect the district."],
 "business":["Visit a workroom","work","Choose Business → Open business desk on the ship computer or visit a workroom on the wharf."],
 "fleet":["Compare hulls","ship","Bring your ship to a yard and open Shipyard in services."],
 "upgrade":["Inspect upgrades","modules","Choose Systems → Outfitting at the ship computer. Review the kit before ordering."],
 "tailor":["Browse clothes","wardrobe","Open Clothing shop from Local services at a settlement."],
 "linden":["Inspect Linden","ticket","Choose Linden interchange at a participating port on the line."],
 "people":["Find a person","search","Open Pause → Field link → Find. No request is sent."],
 "voice":["Inspect voice devices","mic","Open Pause → Field link → Audio to see your microphone and speakers."],
 "party":["Find party invitations","friends","Open Field link → Invites and select Party. No invitation is sent."],
 "crew":["Find crew invitations","ship","Open Field link → Invites and select Crew. No invitation is sent."],
 "bazaar":["Visit Bazaar Island","market","Fly to Bazaar Island in Lantern Reach. Land and disembark."],
 "festival":["Find a festival game","cup","Interact with a festival activity at the Bazaar. Check the rules before entering."],
 "clan":["Find Clan Bazaar","station","Open the ship computer and select Clan. Do not depart yet."]}
var coach
var ship
func setup(owner):
 coach=owner;ship=owner.ship

func achieved(id:String) -> bool:
 var pc=ship.computer
 var link=ship.comms
 var helm=ship.instruments
 var menu=ship.menu
 var page:int=pc.page if pc.visible and not pc.engineering.visible else -1
 match id:
  "sounding":return helm.page=="Chart" and is_instance_valid(helm.chart.sounding)
  "drive":return helm.page=="Drive"
  "cruise":return ship.flight.avionics.cruise
  "contacts":return helm.page=="Contact"
  "rift":return ship.outside and ship.echoes.started and ship.echoes.gate!=null
  "crown":return ship.outside and ship.echoes.on_crown()
  "post":return ship.crew.seat in [1,2]
  "shelf","trophy":return ship._on_deck() and ship._station()==("trophies" if id=="trophy" else "cabin")
  "wildlife":return ship.outside and ship.kit.slot==1 and ship.kit.animal_focus!=null
  "kit":return ship.outside and ship.kit.slot==1 and ship.kit.available()
  "controls":return menu.visible and (menu.page=="controls" or (menu.page=="desktop" and is_instance_valid(menu.desktop_settings) and menu.desktop_settings.guide_only))
  "photo":return menu.visible and menu.page=="photo"
  "record":return page==pc.LOGBOOK
  "places":return helm.page=="Chart" and helm.chart.places
  "waypoint":return helm.page=="Local" and helm.chart.editing
  "auto":return ship.flight.autopilot.active()
  "signals":return page==pc.SIGNALS
  "lounge":return page==pc.LOUNGE
  "transit":return page==pc.PASSAGE
  "journal":return ship.paused and menu.page=="journal"
  "fold":return is_instance_valid(ship.fold_space)
  "tank":return ship.fishing.phase==ship.fishing.Phase.AQUARIUM
  "garden":return false # Confirmed only by a successful harvest in keep_sample.
  "rations":return ship.galley.visible and ship.galley.rations
  "hold":return page==1
  "wear":return ship.fitting.active and not ship.fitting.returning
  "colour":return ship.dye.visible
  "decorate":return ship.editing
  "fuel":return pc.visible and pc.engineering.visible and pc.engineering.station=="fuel-loop"
  "salvage":return page==1 and pc.cargo_filter=="Space salvage"
  "ledger","news":return page==pc.LOCAL
  "business":return page==pc.COMPANY
  "fleet":return page==pc.FLEET
  "upgrade":return page==2
  "tailor":return page==pc.TAILOR
  "linden":return page==pc.WORKS
  "people":return link.visible and link.people.visible
  "voice":return link.visible and link.audio_panel.visible
  "party","crew":return link.visible and link.invitations.visible and link.invitations.section==int(id=="crew")
  "bazaar":return ship.outside and ship.passage_site()==ship.flight.Regions.BAZAAR_CONTACT
  "festival","rings","golf":
   if not ship.flight.market or not ship.flight.market.modal:return false
   var festival=ship.flight.market.desk.festival
   return festival.visible and (id=="festival" or festival.mode.begins_with(id))
  "clan":return page==pc.CLAN and not ship.crew.bridge.guest
 return false

func update():
 var id:String=coach.lesson
 if id not in GOALS or ship.profile!=coach.pilot:return
 if achieved(id):
  coach._next();return
 if ship.paused:return
 var stations={"record":"computer","signals":"radio-scanner","tank":"tank","hold":"cargo","wear":"wardrobe","colour":"wardrobe","decorate":"decorate","fuel":"fuel-loop","salvage":"cargo","business":"computer","upgrade":"computer","clan":"computer"}
 if id in stations and not ship.outside and not ship.computer.visible and not ship.fitting.active:
  if ship.walker.seated:coach._stand_hint();return
  var why:=Language.t(GOALS[id][2],"insets-paper")
  if id=="signals":
   coach._visit("radio-scanner","Signals",why);return
  if ship.quick.visible:
   for option in ship.quick.DESTINATIONS:
    if option[0]==stations[id]:coach._visit(option[0],ship.quick._text(option[1]),why);return
 coach._hint(coach._pause_key() if id in ["journal","controls","photo","people","voice","party","crew"] else "",GOALS[id][0],GOALS[id][2])
