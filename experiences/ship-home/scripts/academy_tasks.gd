# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short orientation goals linked from the encyclopaedia. Completion is the
## explicit inspection/action, never a purchase, deposit, vote or invitation.
const Language=preload("game_language.gd")
const GOALS={
 "sounding":["Inspect a wild region","globe","Pick a region beyond the jump network in the atlas. Open Region signals. Try Inspect shape if you like."],
 "drive":["Read drive checklist","modules","Sit at the helm. On the right panel, open SYSTEMS → Drive checklist."],
 "cruise":["Try cruise","cruise","In open space, plot a course within the region. The moment you engage Cruise, you’re done."],
 "contacts":["Inspect contacts","listen","At the helm open Contacts and select a nearby object."],
 "rift":["Enter an echo rift","wand","Walk up to a rift on an island. As soon as you open it, you’re in a real fight."],
 "crown":["Visit Crown Isle","island","Land on Crown Isle in Lantern Reach and use the boarding lift."],
 "post":["Take a side console","friends","Join another pilot’s crew and take a free Navigation or Engineering seat."],
 "rings":["Find Wanage","cup","At the ring stand on Bazaar Island’s boardwalk, open Ring toss."],
 "golf":["Find Festival Cup","cup","At the Festival Cup on Bazaar Island, open either the local or the online mode."],
 "shelf":["Find a specimen shelf","ore","Look for the specimen shelf by your bunk. Step closer until the prompt appears."],
 "trophy":["Find the trophy case","cup","Walk up to the trophy case or choose Stations → Ship stations → Trophies."],
 "wildlife":["Observe wild fauna","focus","On an island focus the scanner on a wild animal."],
 "kit":["Select a field tool","bag","On an island, use the belt or the gear wheel to equip the scanner."],
 "controls":["Inspect bindings","controller","Open Start → Controls to see what each button does on your device."],
 "photo":["Compose a photo","camera","Open Photo mode from Start. No need to take a picture."],
 "record":["Find the log","list","Choose Reports → Captain’s log on the computer."],
 "places":["Find Places","chart","At the helm, open the atlas. Switch from Map to Places."],
 "waypoint":["Draft a waypoint","pin","Choose Explore cluster in the atlas. Pick a patch of empty space to draft a waypoint."],
 "auto":["Engage autopilot","auto","After takeoff, select a destination in the atlas and choose Fly on autopilot. Leave room to brake."],
 "signals":["Inspect Signals","radio","Choose Stations → Ship stations → Signals. Or use the receiver on the right side of the desk behind the pilot."],
 "lounge":["Find a charter","friends","At a station, open Passenger lounge in the services menu. See who’s waiting to fly and where they’re headed."],
 "transit":["Open a timetable","ticket","At a ferry pier, check the timetable under Public transit. No need to buy a ticket yet."],
 "journal":["Open the journal","list","Open Start → Journal to find accepted missions and their objectives."],
 "fold":["Enter a fold","globe","Cross the bridge into a folded ruin. Look back so you’ll recognise the way out."],
 "tank":["Inspect aquarium","fish","Choose Stations → Ship stations → Aquarium. An empty tank is fine."],
 "garden":["Harvest flowers","paint","Visit a flower patch at Echo Orchard, Table Isle or Cinder Garden. Pick both open flowers."],
 "rations":["Inspect rations","tea","Choose Rations on the gear wheel or switch from Cookbook to Rations in the Kitchen."],
 "hold":["Read the manifest","cargo","Choose Stations → Ship stations → Cargo. See which goods each filter shows."],
 "wear":["Open wardrobe","wardrobe","Choose Stations → Ship stations → Wardrobe. Browse whole outfits or individual pieces."],
 "colour":["Preview colours","paint","Open Wardrobe → Garment colours. Previewing is free. Applying dye uses one cartridge."],
 "decorate":["Enter decoration mode","modules","Choose Stations → Ship stations → Decorate. See how the piece fits before you set it down."],
 "fuel":["Check the fuel system","fuel","Choose Stations → Ship stations → Fuel system. How much fuel is left? Can you refuel here?"],
 "salvage":["Locate salvage","ore","In Cargo, select Space salvage. If the filter is missing, bring salvage back from a spacewalk."],
 "ledger":["Check local credits","market","Open Local information at a port. How many credits can the station spend? How many are in reserve?"],
 "news":["Read port demand","work","In port services, open Local information. What does the district ship out? What does it need brought in?"],
 "business":["Visit a workroom","work","Choose Business → Open business desk on the ship computer or visit a workroom on the wharf."],
 "fleet":["Compare hulls","ship","Dock your ship at a yard. Open Shipyard in the services menu to compare hulls."],
 "upgrade":["Inspect upgrades","modules","Choose Systems → Outfitting at the ship computer. Review the kit before ordering."],
 "tailor":["Browse clothes","wardrobe","Open Clothing shop from Local services at a settlement."],
 "linden":["Inspect Linden","ticket","Choose Linden interchange at a participating port on the line."],
 "people":["Find a person","search","Open Pause → Field link → Find. No request is sent."],
 "voice":["Inspect voice devices","mic","Open Pause → Field link → Audio to see your microphone and speakers."],
 "party":["Find party invitations","friends","Open Field link → Invites and select Party. No invitation is sent."],
 "crew":["Find crew invitations","ship","Open Field link → Invites and select Crew. No invitation is sent."],
 "bazaar":["Visit Bazaar Island","market","Fly to Bazaar Island in Lantern Reach. Land and disembark."],
 "festival":["Find a festival game","cup","Walk up to a festival stand at the Bazaar and open the game. Read the rules before you play."],
 "clan":["Find Clan Bazaar","station","Choose Clan on the ship computer. Stay here for now."]}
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
