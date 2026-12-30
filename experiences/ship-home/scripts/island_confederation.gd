# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Goods stay fungible across the civilian freight network. A district supplies
## a particular product in that class and uses a particular import to run a shift.
const DISTRICTS:={
 "fishery":{"title":"Fishing fleet","product":"Chilled catch","output":0,"units":4,"period":60,"reserve":12,"people":155,"color":"3097ae","facility":"farm"},
 "nursery":{"title":"Plant growers","product":"Fruit & herbs","output":0,"units":3,"period":30,"reserve":10,"people":130,"color":"61a465","facility":"farm"},
 "range":{"title":"Pastures","product":"Milk & wool","output":0,"units":5,"period":90,"reserve":12,"people":95,"color":"cf9951","facility":"farm"},
 "lodge":{"title":"Hunting lodge","product":"Game provisions","output":0,"units":3,"period":60,"reserve":10,"people":68,"color":"af7149","facility":"farm"},
 "mine":{"title":"Mining guild","product":"Refined metals","output":1,"units":5,"period":60,"reserve":14,"people":170,"color":"d57d52","facility":"refinery"},
 "council":{"title":"Civil registry","product":"Survey archives","output":2,"units":3,"period":60,"reserve":12,"people":225,"color":"6967b0","facility":"station"},
 "homes":{"title":"Residential district","product":"Bakery provisions","output":0,"units":2,"period":60,"reserve":16,"people":380,"color":"e28a84","facility":"farm"},
 "exchange":{"title":"Trade harbor","product":"Merchant parts","output":1,"units":4,"period":60,"reserve":16,"people":280,"color":"288d88","facility":"factory"},
 "research":{"title":"Field research","product":"Field samples","output":2,"units":4,"period":90,"reserve":12,"people":89,"color":"587cb6","facility":"station"}
}
# The founding islands keep their livelihoods when new clusters are appended.
const FOUNDERS:={1:"nursery",8:"research",9:"lodge",10:"exchange",12:"nursery",13:"range",14:"homes",18:"fishery",19:"council",20:"mine"}
const BY_FORM:={"delta":"fishery","ridge":"nursery","summit":"nursery","rift":"council","caldera":"mine","mesa":"mine","crown":"lodge"}
const IMPORTS:=["Food","Machine parts","Lab supplies"]

static func choose(key:String,form:String,good:int) -> String:
 var suited:String=BY_FORM.get(form,"")
 if suited!="" and DISTRICTS[suited].output==good:return suited
 var choices:=DISTRICTS.keys().filter(func(id):return DISTRICTS[id].output==good)
 choices.sort()
 return choices[("district/"+key).sha256_text().left(7).hex_to_int()%choices.size()]

static func catalog(regions:Script,ports:Dictionary) -> Dictionary:
 var result:={}
 for site:int in ports:
  var c:Dictionary=regions.CONTACTS[site]
  if c.kind!="island":continue
  var role:String=FOUNDERS.get(site,c.get("district",""))
  var goods:Array=ports[site]
  if role=="":role=choose(c.name,regions.ISLANDS[site][2],goods[0])
  var info:Dictionary=DISTRICTS[role].duplicate()
  assert(info.output==goods[0] and goods[0]!=goods[1])
  var main:bool=regions.AUTHORED_ISLANDS.has(site) or c.get("centre",false)
  if not main:
   # An outpost supplies its sector on a smaller budget than a regional centre.
   info.people=12+("population/"+c.name).sha256_text().left(6).hex_to_int()%29
   info.units=2
   info.reserve=6
  info.merge({"main":main,"tier":"Main island" if main else "Outpost","id":role,"need":goods[1],"imports":IMPORTS[goods[1]]})
  result[site]=info
 return result

static func shift_cost(info:Dictionary) -> int:
 return 2 if info.people>=200 or info.units>=4 else 1

# Absolute clock, no new timers in saved games. A missing shipment leaves only
# subsistence output. Population still consumes supplies when the warehouse fills.
static func shift(info:Dictionary,stock:Array,now:int,held:int,capacity:int) -> void:
 if now%int(info.period)!=0:return
 var available:int=stock[info.need]-held
 var cost:=shift_cost(info)
 # A skeleton shift can work without a kit. Keep incomplete sets on
 # their original shelf until the missing piece arrives.
 var used:=cost if available>=cost else 0
 stock[info.need]-=used
 var produced:int=info.units if used==cost else 1
 stock[info.output]=mini(capacity,stock[info.output]+produced)
