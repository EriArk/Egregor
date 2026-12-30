# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One read-only projection per library visit. Neither a search nor a
## model preview can complete an observation, expose a contact or grant loot.
const Field=preload("field_catalogue.gd")
const Academy=preload("academy_index.gd")
const Relays=preload("beacon_lore.gd")
const Post=preload("personal_post.gd")
const R=preload("egregore_regions.gd")
const VOLUMES=["Bestiary","Herbarium","Minerals","Field signs","Atlas","Peoples","Technology","Guides"]
const ICONS=["life","paint","ore","search","chart","friends","modules","manual"]
const COLOURS=["ffc48a","91e2a4","8dcffc","edacbe","72e4d9","ffcf79","b9b1fe","ffdeac"]
const HINTS=[
 "Scan a creature, catch a fish or file a sighting.",
 "Scan a plant or collect an open bloom.",
 "Scan a rocky outcrop or bring back a mineral sample.",
 "See tracks or a nest? Take a closer look with the scanner.",
 "Land at a new port or file a survey chart.",
 "Visit the settlements and read the letters people send you from port.",
 "Inspect field equipment and scan unfamiliar devices.",
 "Read illustrated articles or try a practical lesson."]
const CATEGORIES={"Wildlife":0,"Flora":1,"Minerals":2,"Field signs":3,"Places":4,"Technology":6}
const ALIASES=["животные бестиарий рыба","гербарий растения цветы","минералы руда","следы гнездо","атлас острова","народы жители","технологии приборы","справка обучение"]
var shelves:Array=[]
var articles:Dictionary={}
var chapters:Dictionary={}
var facts:Dictionary={}

func add(volume:int,id:String,title:String,source:String,body:String,icon:="",lesson:="")->Dictionary:
 var entry:={"id":id,"title":title,"source":source,"text":body,"volume":volume,
  "icon":icon if icon!="" else ICONS[volume],"lesson":lesson}
 shelves[volume].append(entry)
 facts[id]=entry
 return entry

# Resolve a saved bearing again on activation. A region alone never identifies
# an island. Charts and visited sites already carry their own contact id.
static func destination(ship,row:Dictionary)->int:
 var a=ship.flight.avionics
 var id:int=row.get("site",-1)
 if row.has("specimen"):
  var store=ship.store
  var name_key:String=row.specimen
  var berth:int=store.BERTH_KEYS.find(store.scan_ports.get(name_key,""))
  var observation:bool=store.observations.has(name_key)
  if observation:berth=int(store.observations[name_key].site)
  if berth<0 or berth>=R.BERTH_CONTACT.size():return -1
  id=R.BERTH_CONTACT[berth]
  if id<0 or id>=R.CONTACTS.size():return -1
  if not observation and R.CONTACTS[id].sector!=store.field_scans.get(name_key,-1):return -1
 return id if id>=0 and id<a.CATALOG.size() and a.contact_present(id) else -1

# Field.entry already returns the translated card. Read the English title
# from the same sources without switching the language or scanning other cards.
static func original_field_title(key:String)->String:
 if Field.ENTRIES.has(key):return Field.ENTRIES[key][1]
 if Field.Species.KINDS.has(key) or key in Field.Mine.ORES:return key.capitalize()
 if Field.Fish.SPECIES.has(key):return Field.Fish.SPECIES[key][0]
 var plant:=Field.Garden.PLANTS.find(key)
 if plant>=0:return Field.Garden.NAMES[plant]
 if key.begins_with("dig-") and R.clusters.entries.has(key):return R.clusters.entries[key][1]
 if key.begins_with("instrument-"):
  for marker:Dictionary in R.frontier.markers.values():
   if marker.key==key:return marker.entry[1]
 return ""

func compile(ship):
 shelves=[];facts={};articles={};chapters={}
 for title in VOLUMES:shelves.append([])
 var store=ship.store
 var world=ship.flight.avionics.world
 var memory:Dictionary=store.discoveries()
 var keys:Array=store.field_scans.keys()
 for key in store.observations:
  if key not in keys:keys.append(key)
 if store.hare_note!="" and "reedhare" not in keys:keys.append("reedhare")
 for k:String in memory:
  if k.begins_with("sample/") and k.substr(7) not in keys:keys.append(k.substr(7))
 if store.last_scan in keys:
  keys.erase(store.last_scan);keys.push_front(store.last_scan)
 for key:String in keys:
  var row:Array=Field.entry(key)
  if row.is_empty():continue
  var note:String=row[2]
  if key in Field.Species.ARRIVALS:note=Field.Species.report(key,world.lumi)
  var where:="Collected sample"
  if key in store.field_scans:
   var sector:=int(store.field_scans[key])
   where="Scan   /   "+str(R.NAMES[sector])
   var berth:int=store.BERTH_KEYS.find(store.scan_ports.get(key,""))
   if berth>=0 and berth<R.BERTH_CONTACT.size():
    var site:Dictionary=R.CONTACTS[R.BERTH_CONTACT[berth]]
    if site.sector==sector:where="Scan   /   "+str(site.name)
  elif key=="reedhare":where="Report filed" if store.hare_note=="filed" else "Observed"
  if key in store.observations:
   var fish:Dictionary=store.observations[key]
   where="%d cm   /   %s"%[ship.Catch.length_cm(fish),ship.Catch.WATERS[int(fish.site)]]
  if Field.product(key)!="":note+=" "+Field.technique(key)+" "+Field.use_note(key)
  var item:=add(CATEGORIES.get(row[0],3),key,row[1],where,note)
  item.specimen=key
  item.alias=original_field_title(key)
 for k:String in memory:
  if not k.begins_with("port/"):continue
  var berth:int=store.BERTH_KEYS.find(k.substr(5))
  if berth<0 or berth>=R.BERTH_CONTACT.size():continue
  var id:int=R.BERTH_CONTACT[berth]
  var port:Dictionary=R.CONTACTS[id]
  var region:String=R.NAMES[port.sector]
  var details:String=port.get("role","Landing site")
  if id in world.districts:
   var d:Dictionary=world.districts[id]
   details="%s   /   %s\n%d residents. The settlement produces %s and needs %s."%[d.tier,d.title,d.people,str(d.product).to_lower(),str(d.imports).to_lower()]
   add(5,"community/"+str(id),d.title,port.name,details,"friends")
  elif id in world.PORTS:
   var goods:Array=world.PORTS[id]
   details+="\nThe port supplies %s and takes deliveries of %s."%[world.GOODS[goods[0]],world.GOODS[goods[1]]]
  var page:=add(4,k,port.name,region+"   /   Visited",details,"island" if port.kind=="island" else "station")
  page.site=id
  page.region=region
  page.kind=port.kind
  # Keep the English entry searchable. Only the Atlas needs the separate facts.
  if id in world.districts:
   page.district=world.districts[id].duplicate()
  elif id in world.PORTS and not port.has("role"):
   var trade:Array=world.PORTS[id]
   page.exchange=[world.GOODS[trade[0]].capitalize(),world.GOODS[trade[1]].capitalize()]
 for key in world.survey.reports:
  var id:=int(key)
  var brief:Array=world.survey.BRIEFS[id]
  add(4,"chart/"+str(id),brief[1],R.CONTACTS[id].name+"   /   Filed survey",brief[3],"chart").site=id
 for s in Relays.FILES:
  var stage:=int(world.beacons.get(s.key,0))
  if stage<=0:continue
  var line:String=s.clues[stage-1] if stage<3 else (s.find if stage==3 else s.ends[stage-4])
  add(4,"relay/"+s.key,s.title,R.NAMES[s.sector]+"   /   Beacon",s.log+"\n"+line,"radio")
 for key in world.record.post:
  if ship.crew.bridge.guest or not Post.ready(world.record,key):continue
  var tale:=Post.reading(world.record.post,key)
  var state:Dictionary=world.record.post[key]
  var body:String=tale[3]
  if state.get("step",0)==4:body+="\n"+str(tale[6+int(state.path)][5])
  add(5,"letter/"+key,tale[1],Post.place(tale[2])+"   /   "+tale[0],body,"chat").subject=tale[0]
 if world.lumi:
  add(5,"people/lumi","Lumi",R.Optical.TITLE,"The pilots of %s answer with patterns of light. Their currents carry small creatures far beyond the harbour."%", ".join(R.Optical.VESSELS),"listen")
 for section:String in Academy.BOOK:
  var group:Array=[]
  for article:Array in Academy.BOOK[section]:
   var item:=add(7,"guide/"+article[0],article[1],section,"\n".join(article.slice(5)),article[2],article[3])
   item.related=article[4];item.alias=Academy.ALIASES.get(article[0],"")
   articles[article[0]]=item;group.append(item)
  chapters[section]=group
 for i in range(1,ship.kit.ITEMS.size()):
  var guide:Dictionary=articles[["","scanner","fish","hunt","kit","magic"][i]]
  var item:=add(6,"tool/"+str(i),ship.kit.NAMES[i],"Field kit",guide.text,guide.icon,guide.lesson)
  item.tool=i
  if i==3:item.text="Aim the Pulse at a target and press fire. Each shot uses a cell. Reload away from interactive objects.\n"+guide.text.get_slice("\n",0)
  if i==4:item.text="Aim the Prism along your line of sight and fire at a nearby target. Use the tool wheel to return to Hands for interactions."

# A compound species name may be printed with a hyphen or typed as two
# words. Keep the normal query for guides, sources and descriptions.
static func _field_name(value:String)->String:
 return value.to_lower().replace("‑"," ").replace("-"," ")

func find_entries(query:String,local_title:=Callable(),local_details:=Callable())->Array:
 var exact:=[]
 var matches:=[]
 var secondary:=[]
 var q:=query.to_lower().strip_edges()
 if q=="":return []
 var field_query:=_field_name(q)
 var has_words:=not field_query.strip_edges().is_empty()
 for shelf:Array in shelves:
  for row in shelf:
   var named:bool
   if has_words and row.has("specimen"):
    var printed:=_field_name(row.title)
    var original:=_field_name(row.get("alias",""))
    # A ribbon ray precedes its nursery. Keep shelf order within each
    # group and return the single bookmarked row even if both names match.
    if printed==field_query or original==field_query:
     exact.append(row)
     continue
    named=printed.contains(field_query) or original.contains(field_query)
   else:named=(row.title+" "+row.get("alias","")).to_lower().contains(q)
   if named or (local_title.is_valid() and local_title.call(row).to_lower().contains(q)):
    matches.append(row)
   elif (VOLUMES[row.volume]+" "+ALIASES[row.volume]+" "+row.source+" "+row.text).to_lower().contains(q) or (local_details.is_valid() and local_details.call(row,q)):
    secondary.append(row)
 return exact+matches+secondary
