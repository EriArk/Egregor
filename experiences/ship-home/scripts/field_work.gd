# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A workbench, not a second copy of the Seeker library. Never write to the
## profile or plot a course while building cards (also used by the counters).
const Book=preload("field_catalogue.gd")
const GROUPS=["Requests","Samples","Sites"]

static func scan_port(ship,key:String)->int:
 var site:int=ship.store.BERTH_KEYS.find(ship.store.scan_ports.get(key,""))
 var ports:Array=ship.flight.Regions.BERTH_CONTACT
 if site<0 or site>=ports.size():return -1
 var contact:int=ports[site]
 var nav=ship.flight.avionics
 if contact<0 or contact>=nav.CATALOG.size():return -1
 if nav.CATALOG[contact].sector!=ship.store.field_scans.get(key,-1):return -1
 return contact if nav.contact_present(contact) else -1

static func requests(ship)->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 var store=ship.store
 if store.observations.size()<ship.survey.NOTES.size():
  var caught:Dictionary={}
  for fish in ship._owned_fish():
   if fish.site==1:caught[fish.species]=true
  var progress:Dictionary={}
  for key:String in ship.survey.NOTES:
   progress[ship.Catch.SPECIES[key][0]]="Filed" if store.observations.has(key) else ("On board" if caught.has(key) else "To catch")
  var instruction:String=ship.survey.brief()
  if store.survey_started and not ship.survey.candidate().is_empty():
   instruction="Show your catch to Dr. Neri by the aquarium on Lantern Biostation."
  rows.append({"id":"survey","name":"Orchard fish","group":"Requests","progress":progress,
   "measure":"Dr. Neri   ·   %d / %d filed"%[store.observations.size(),progress.size()],
   "body":instruction,"pin":ship.flight.Regions.BERTH_CONTACT[ship.survey.next_site()]})
 if store.hare_note!="filed":
  var seen:bool=store.hare_note=="seen"
  var target:int=ship.flight.lab.SITE if seen else ship.hare.SITE
  rows.append({"id":"hare-note","name":"Reedhare","symbol":"life","group":"Requests",
   "measure":"Dr. Neri   ·   "+("Ready to file" if seen else "Sighting requested"),
   "body":"Give your sighting to Dr. Neri by the aquarium on Lantern Biostation." if seen else "Scan the paired tracks on Echo Orchard. Follow the bearing and scan the reedhare.",
   "pin":ship.flight.Regions.BERTH_CONTACT[target]})
 return rows

static func collect(ship)->Array[Dictionary]:
 var rows:=requests(ship)
 var store=ship.store
 var nav=ship.flight.avionics
 for fish:Dictionary in ship.facilities.results("field-atlas"):
  var key:String=fish.species
  rows.append({"id":key,"name":ship.Catch.SPECIES[key][0],"group":"Samples","site":int(fish.site),
   "pin":ship.flight.Regions.BERTH_CONTACT[int(fish.site)],
   "measure":"%d cm   ·   %s"%[ship.Catch.length_cm(fish),ship.Catch.WATERS[int(fish.site)]],
   "body":"Compare the small, closely spaced scales under the lens." if key=="loach" else "Look for growth rings on the wide, translucent scales."})
 # A destination exists only with a matching saved berth or a filed chart.
 # Keep legacy region-only discoveries readable in the library.
 var sites:Dictionary={}
 var materials:Dictionary={}
 for key:String in store.field_scans:
  var port:=scan_port(ship,key)
  if Book.product(key)!="":materials[key]=port
  if port<0:continue
  var entry:=Book.entry(key)
  if entry.is_empty():continue
  if not sites.has(port):sites[port]={}
  sites[port][key]=entry[1]
 for stock:Dictionary in [store.botany,store.ore]:
  for key:String in stock:
   if not materials.has(key) and not stock[key].days.is_empty() and Book.product(key)!="":materials[key]=-1
 # Mirror the personal inventory boundary without moving stock or persisting
 # an account count in the local save. Ignore a previous pilot's cache.
 var account:Dictionary={}
 if ship.sample_player()!="":
  for item in ship.avatar_client.inventory.get("stock",[]):
   if item.kind not in ["botanical","ore"] or item.units<=0 or Book.product(item.sku)=="":continue
   if not materials.has(item.sku):materials[item.sku]=-1
   account[item.sku]=int(item.units)
 for key:String in materials:
  var pin:int=materials[key]
  var plant:=key in Book.Garden.PLANTS
  var stock:Dictionary=store.botany if plant else store.ore
  var stored:=mini(account.get(key,0),store.locker.count("botanical" if plant else "ore",key))
  var aboard:int=stored+(stock[key].days.size() if stock.has(key) else 0)
  var pocket:int=account.get(key,0)-stored
  var source:="No site recorded"
  if pin>=0:source=nav.CATALOG[pin].name
  elif store.field_scans.has(key):source=ship.flight.Regions.NAMES[int(store.field_scans[key])]
  var use:="Use the dye in the fitting room." if plant else "Load the cartridge into the fabricator."
  var sample:={"id":"scan-"+key,"name":Book.entry(key)[1],"group":"Samples","aboard":aboard,"pocket":pocket,
   "measure":source,"symbol":"paint" if plant else "ore",
   "body":use if aboard+pocket>0 else Book.technique(key)}
  if pin>=0:sample.pin=pin
  rows.append(sample)
 var survey=nav.world.survey
 for key:String in survey.reports:
  var port:=int(key)
  if survey.BRIEFS.has(port) and nav.contact_present(port) and not sites.has(port):sites[port]={}
 for port:int in sites:
  var finds:Dictionary=sites[port]
  var chart:bool=survey.reports.has(str(port))
  var keys:Array=finds.keys()
  if finds.has(store.last_scan):
   keys.erase(store.last_scan);keys.push_front(store.last_scan)
  var names:=keys.map(func(k):return finds[k])
  var detail:="  ·  ".join(names.slice(0,3))
  if names.size()>3:detail+="  +%d"%(names.size()-3)
  var site:Dictionary=nav.CATALOG[port]
  rows.append({"id":"site-"+str(port),"name":site.name,"group":"Sites","pin":port,"symbol":"chart" if chart else "island",
   "measure":ship.flight.Regions.NAMES[site.sector]+("   ·   Chart filed" if chart else "   ·   Scan site"),
   "body":detail if detail!="" else "Return to the island you surveyed.","finds":keys})
 return rows

static func entry(pc):
 var rows:=collect(pc.ship)
 var counts:Dictionary={}
 for group in GROUPS:counts[group]=0
 for row in rows:counts[row.group]+=1
 pc.add_entry("Field work","1 open request" if counts.Requests==1 else "%d open requests"%counts.Requests,"Follow a request or revisit a site. Read full entries in Start → Encyclopedia → Library.","field-atlas")
 pc.items.back().counts=counts

static func populate(pc):
 var ship=pc.ship
 pc.items.assign(collect(ship))
 if pc.portable:
  pc.add_expedition(ship.flight.avionics.world);pc.add_ship_recall()
  for row in pc.items:
   if row.id=="recall":row.group="Overview"
   elif not row.has("group"):row.group="Requests"
 if pc.items.is_empty():
  pc.add_entry("Find a sample","Scanner","Scan a plant or ore vein to see what it produces.","scan-tip")
  pc.items.back().group="Samples"
 pc.atlas_groups.clear()
 for group in GROUPS:
  if pc.items.any(func(row):return row.group==group):pc.atlas_groups.append(group)
 if pc.atlas_groups.size()>1 or pc.items[0].id=="recall":pc.atlas_groups.push_front("Overview")
 var latest:String=ship.store.last_scan
 var fresh:bool=latest!="" and latest!=pc.last_opened_scan
 if fresh or pc.atlas_group not in pc.atlas_groups:pc.atlas_group=pc.atlas_groups[0]
 if pc.atlas_group!="Overview":pc.items.assign(pc.items.filter(func(row):return row.group==pc.atlas_group))
 if fresh:
  var seek:="hare-note" if latest=="reedhare" else (latest if ship.store.observations.has(latest) else "scan-"+latest)
  var idx:int=pc.items.find_custom(func(row):return row.id==seek)
  if idx<0:idx=pc.items.find_custom(func(row):return latest in row.get("finds",[]))
  if idx>=0:pc.index=idx
  pc.last_opened_scan=latest
 var nav=ship.flight.avionics
 var port:int=ship.passage_site()
 pc.latest_label.text=nav.CATALOG[port].name if port>=0 else nav.SECTORS[nav.sector]
 pc.atlas_count.text="1 card" if pc.items.size()==1 else "%d cards"%pc.items.size()
