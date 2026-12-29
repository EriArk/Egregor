# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Estimate first-day orders, not people in a scene. The same coast, houses
## and local services feed a nearby conversation and a distant survey.
const Survey=preload("../districts/survey.gd")
const League=Survey.League
const Land=preload("../island_plan.gd")
const Roles:=["baker","cartographer","botanist"]
# A trip uses the passenger wardrobe, never an occupation catalogue index.
const CLOTH:=[3,2,0]
const LOT:=[48,1,12]
const BREAD:=0
const CHART:=1
const PLANTS:=2
const FERRY:=1
const MILL:=2
const NURSERY:=4
const OBSERVATORY:=8
const MEAL:=16
const TIDAL:=32
const VISIT:=64

static func links(book,id:int)->int:
 var bits:=0
 if book.berths.linked(id)>=0:bits|=FERRY
 if book.suppers.phase(id)==book.Suppers.SHARED:bits|=MEAL
 if book.passengers.records.has(id):bits|=VISIT
 if book.yards.running(id):
  match book.Yards.family(book.Yards.profession(book,id)):
   "mill":bits|=MILL
   "conservatory":bits|=NURSERY
   "observatory":bits|=OBSERVATORY
 if book.tides.records.get(id,0)==book.Tides.NURSERY:bits|=TIDAL
 return bits

static func survey(entry:Dictionary,services:=0)->Dictionary:
 var land:Dictionary=entry.land
 var craft:String=entry.get("district",Survey.COLONIES[entry.habitat.biome])
 var lots:=Survey.plot_count(entry)
 var established:=entry.has("district")
 var scale:=clampi(roundi((land.radius-108.)/16.),0,6)
 # A serviced camp has beds in its first quarters. Established districts
 # keep the economy's population estimate rather than counting the extras.
 var heads:=16+4*scale+4*int(lots>=4)
 if established:heads=League.DISTRICTS[craft].people
 heads+=int(bool(services&VISIT))
 var plant_house:=lots>=4
 var ferry:=bool(services&FERRY)
 var nursery:=bool(services&NURSERY)
 var observatory:=bool(services&OBSERVATORY)
 var provisioner:=bool(services&MILL)
 var farm:bool=land.export==Land.WORKS.find("growhouse")
 var science:bool=land.export==Land.WORKS.find("field_lab")
 var water:bool=land.form in ["delta","rift","spurs"]
 var terraces:bool=land.form in ["crown","mesa","ridge"]
 var port:bool=craft in ["exchange","lodge","council","fishery"]
 var industry:bool=craft in ["mine","glass","loom","coolant"]
 var rough:bool=land.form in ["rift","crown","summit","caldera"]
 var lowland:bool=entry.habitat.biome in ["orchard","autumn","reed","fen"]
 # Two servings per loaf. Subtract known daily supplies once. A new
 # supply line can relieve the dining room while increasing chart work.
 var bread:=ceili(heads*.5)+8*int(industry)+12*int(bool(services&MEAL))
 # The first landing brings two crates of four loaves. A fourth house
 # has a pantry. A growhouse can replace a dozen loaves.
 var loaves:=ceili(heads*.28) if established else 8+4*int(plant_house)
 if craft in ["homes","lodge","range"]:loaves+=ceili(heads*.17)
 if farm:loaves+=12
 if ferry:loaves+=16
 if provisioner:loaves+=4
 # Count separate approaches needing a current coastal sheet.
 var routes:=1+int(water)+int(rough)+int(port)+int(science)+int(ferry)
 var easy_coast:bool=not water and (not rough or land.radius<140.)
 var sheets:=int(established)+int(observatory)+int(easy_coast)+int(science)+int(science and not water)
 # A greenhouse is useful supply for a garden but also needs skilled
 # replanting. Under conservation a seedling order serves the nursery bank.
 var beds:=2+scale+4*int(plant_house)+3*int(farm)+4*int(terraces)+5*int(bool(services&TIDAL))
 var starts:=1+3*int(lowland)+3*int(plant_house)+5*int(nursery)+2*int(farm)
 if craft=="nursery":starts+=6
 var wanted:=[bread,routes,beds]
 var available:=[loaves,sheets,starts]
 var gaps:=PackedInt32Array()
 var rank:=PackedInt32Array()
 for i in 3:
  var gap:=maxi(0,int(wanted[i])-int(available[i]))
  gaps.append(gap)
  # Urgency in units of a day. A chart covers one approach, so use
  # four different approaches as the threshold for urgent surveying.
  var daily:int=[maxi(24,ceili(heads*.35)),4,12][i]
  rank.append(roundi(100.*gap/daily))
 return {"people":heads,"lots":lots,"craft":craft,"demand":wanted,"supply":available,
  "needs":gaps,"priority":rank,"links":services,"nursery":plant_house,"fertile":lowland,
  "wheat":farm or provisioner or craft in ["range","homes"],"mill":provisioner,
  "science":science,"service":ferry,"port":port,"rock":rough,"industry":industry}

static func order(profile:Dictionary,filled:=0)->PackedInt32Array:
 var ids:=PackedInt32Array()
 for slot in 3:
  if filled&(1<<slot) or profile.needs[slot]<=0:continue
  var at:=ids.size()
  while at>0 and profile.priority[slot]>profile.priority[ids[at-1]]:at-=1
  ids.insert(at,slot)
 return ids

static func stamp(entry:Dictionary,slot:int,candidate:int)->String:
 return str(entry.key)+"/first-shift/"+str(Roles[slot])+"/"+str(candidate)

static func first(profile:Dictionary,filled:=0)->int:
 var list:=order(profile,filled)
 return list[0] if list.size() else -1
