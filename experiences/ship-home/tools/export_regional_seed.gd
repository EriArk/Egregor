# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Export the actual flight catalogue, including procedural frontier berths.
## The native simulation seeds a fresh universe once and owns its evolution.
const Regions := preload("res://scripts/egregore_regions.gd")
const Director := preload("res://scripts/region_director.gd")
const COMMODITIES := ["food", "components", "medical"]
const INDUSTRIES := {"life_sciences":"factory", "cartography":"station", "mineral_assay":"mining_rig", "hydrography":"refinery"}

func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 1 or not args[0].is_absolute_path():
  printerr("Supply a new, absolute output directory after --")
  quit(1)
  return
 var output := args[0]
 if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output.path_join("worlds")) != OK:
  printerr("Cannot create a fresh seed at ", output)
  quit(1)
  return
 var lines := {}
 var anchors := {}
 for id:int in Regions.PORT_CONTACT:
  var c:Dictionary=Regions.CONTACTS[id]
  var p:Vector3=c.p+Director.MOORING
  anchors["port-%d"%id]={"sector":Regions.NAMES[c.sector],"point":[p.x,p.y,p.z]}
  var recipe := Director.port_service(id)
  if not recipe.is_empty():
   var inputs := {}
   for good:int in recipe.inputs:inputs[COMMODITIES[good]]=recipe.inputs[good]
   var legacy:String=COMMODITIES[Director.PORTS[id][0]]
   if c.get("industry","")=="mineral_assay":legacy="ore"
   lines["port-%d"%id]={"title":recipe.title,"product":recipe.product,"inputs":inputs,"output":COMMODITIES[recipe.good],
    "quantity":recipe["yield"],"cycle":recipe.cycle,"capacity":Director.MAX_STOCK,"legacy_export":legacy}
 if not write_json(output.path_join("production-lines.json"),lines):quit(1);return
 if not write_json(output.path_join("flight-ports.json"),anchors):quit(1);return
 var factions := []
 for sector in Regions.NAMES.size():
  var faction := "region-%d" % sector
  factions.append({"id":faction,"name":Regions.NAMES[sector],"type":"cooperative","home_system":Regions.NAMES[sector],"treasury":30000})
  if not write_json(output.path_join("worlds/%s.json" % faction), region(sector, faction)):
   quit(1)
   return
 quit(0 if write_json(output.path_join("factions.json"), factions) else 1)

func write_json(path:String, value:Variant) -> bool:
 var file := FileAccess.open(path, FileAccess.WRITE)
 if file == null:
  printerr("Cannot open ", path)
  return false
 return file.store_string(JSON.stringify(value, " ", false))

func region(sector:int, faction:String) -> Dictionary:
 var centre:Vector3 = Regions.CENTRES[sector]
 var world := {"system":{"id":Regions.NAMES[sector],"name":Regions.NAMES[sector],"universe_offset":[centre.x,centre.z]},
  "bodies":[],"facilities":[],"markets":[],"populations":[],"ships":[],"travel_routes":[]}
 var sites:Array[int] = []
 for site:int in Regions.PORT_CONTACT:
  var contact:Dictionary = Regions.CONTACTS[site]
  if contact.sector != sector:continue
  var port := "port-%d" % site
  var body := "body-%d" % site
  var goods:Array = Director.PORTS[site]
  var kind:String = INDUSTRIES.get(contact.get("industry",""), ["farm","factory","mining_rig"][goods[0]])
  var district:Dictionary=Director.districts.get(site,{})
  if not district.is_empty():kind=district.facility
  if contact.get("shipyard",false):kind = "shipyard"
  var pos:Vector3 = contact.p
  world.bodies.append({"id":body,"name":contact.name,"type":contact.kind,"orbit_radius":pos.length()/10000.0,
   "current_angle":rad_to_deg(atan2(pos.z,pos.x)),"resources":{"ore":0.7} if kind=="mining_rig" else {}})
  world.facilities.append({"name":contact.name,"location":port,"body":body,"type":kind,"faction_id":faction,
   "services":["market","refuel","repair"],"reserves":{"food":60,"fuel":120,"tools":30}})
  var export_good:String = "ore" if kind=="mining_rig" else COMMODITIES[goods[0]]
  var needed:String = COMMODITIES[goods[1]]
  var supply := {"fuel":120,"water":90}
  supply[export_good] = 180
  var demand := {"water":1}
  var recipe := Director.port_service(site)
  if recipe.is_empty():demand[needed] = ceili(district.get("reserve",12)/3.0)
  else:
   for input:int in recipe.inputs:demand[COMMODITIES[input]] = 2*int(recipe.inputs[input])
  var production := {export_good:3}
  if not district.is_empty():production[export_good]=maxi(1,roundi(60.0*district.units/district.period))
  var consumption := demand.duplicate()
  if not recipe.is_empty():
   if export_good!="ore":production.clear()
   for input:int in recipe.inputs:consumption.erase(COMMODITIES[input])
   if export_good==COMMODITIES[recipe.good]:supply[export_good]=int(recipe["yield"])
  world.markets.append({"facility_id":port,"prices":{},
   "supply":supply,"demand":demand,"production":production,"consumption":consumption})
  world.populations.append({"label":"%s residents" % contact.name,"facility_id":port,"faction_id":faction,
   "population_count":district.get("people",120),"total_wealth":16000,"food_satisfaction":45,"consumption":{"food":2}})
  for other:int in sites:
   var distance:float = pos.distance_to(Regions.CONTACTS[other].p)
   world.travel_routes.append({"from":port,"to":"port-%d" % other,"distance":maxi(1,ceili(distance/Regions.CRUISE_SPEED))})
  sites.append(site)
 for id:int in Director.FLEET:
  var vessel:Array = Director.FLEET[id]
  if vessel[0] in sites:
   world.ships.append({"name":Regions.CONTACTS[id].name,"location":"port-%d" % vessel[0],
    "class":"hauler" if Regions.CONTACTS[id].get("role")=="Freighter" else "courier","faction_id":faction,"credits":10000})
 # A port may have several jump lanes. The donor requires a distinct paired gate for each lane.
 var hub:int = Regions.GATE_CONTACT[sector]
 for other in Regions.NAMES.size():
  if not Regions.linked(sector,other):continue
  var gate := "gate-%d-%d" % [sector,other]
  var reverse := "gate-%d-%d" % [other,sector]
  world.facilities.append({"name":gate,"location":gate,"body":"body-%d" % hub,"type":"gate",
   "faction_id":faction,"services":["gate"],"gate_paired_id":"facility-%s-%s" % [reverse,reverse]})
  world.travel_routes.append({"from":"port-%d" % hub,"to":gate,"distance":1})
 return world
