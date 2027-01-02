# SPDX-License-Identifier: GPL-3.0-or-later
class_name ShipLayoutStore
extends RefCounted
signal saving
signal saved
const Relics=preload("res://scripts/relic_catalog.gd")
const AtlasArchive=preload("atlas_archive.gd")
const LaunchFund=preload("fares/launch_fund.gd")
const Strategic=preload("strategic_line/ledger.gd")
enum Origin { NONE, NEW, REGIONAL, MATCHED }
var _origin:=Origin.NONE
var _launch_log:Dictionary={}
var _before_fund_path:=""
const PricesArchive=preload("haul/safety_copy.gd")
var _before_prices:=PricesArchive.new()
var frontier:=preload("frontier_log.gd").new()
var relics:Dictionary={}
static var BERTH_KEYS:Array=["station","orchard","prism","table","cinder-port","cinder-garden","lantern-biolab","wayfarer-house","cinder-exchange","reedwater-delta","meridian-rift","kiln-caldera","crown-isle","twin-spurs","ember-isle","glass-atoll"]+preload("res://scripts/egregore_regions.gd").frontier.keys_list+Relics.keys()+preload("res://scripts/egregore_regions.gd").clusters.keys_list+preload("res://scripts/egregore_regions.gd").nearshore.keys_list
const MAX_ITEMS=48
# Different deck coordinates: preserve all earlier preview layouts in homes/.
const Pilot = preload("nearshore/profile.gd")
var pilot: Pilot
var directory="user://homes/"+Pilot.EPOCH
var owner="guest"
var error=""
var writable=true
var berth:=0
var shore_berth:=-1
var recall:Dictionary={}
var region_state:Dictionary={}
const Director:=preload("res://scripts/region_director.gd")
# 192 KiB for the existing home, 256 KiB offline delivery journal, 48 KiB
# registry, 16 KiB yard, inventory plus room for the additional sector.
const MAX_HOME_BYTES:=655360
const Fleet=preload("fleet.gd")
var model:=Fleet.HOME
var parked:Dictionary={}
var systems:Dictionary={}
var suit:Dictionary={}
var eva_kit:="Dawn"
var last_meal:=""
var splitter_trial_used:=false
var companion:Dictionary={}
var tracked_job:=""
var choose_pin:Callable
var survey_started:=false
var hare_started:=false
var deferred_research:Array=[]
var observations:Dictionary={}
var fish:Array=[]
var meadows:Dictionary={}
var territories:Dictionary={}
var hunts:Dictionary={}
var last_scan:=""
var field_scans:Dictionary={}
# A library fact survives use of the last sample. These keys convey no items,
# survey credit or routes. The scanner remains the authority for field scans.
var field_memory:Dictionary={}
static var SAMPLE_KEYS:Array=preload("botanical_garden.gd").PLANTS+preload("ore_outcrop.gd").ORES+preload("shore_catch.gd").SPECIES.keys()

func discoveries()->Dictionary:
 var result:=field_memory.duplicate()
 for i in [berth,shore_berth]:
  if i>=0 and i<BERTH_KEYS.size():result["port/"+str(BERTH_KEYS[i])]=true
 for key in botany.keys()+ore.keys():
  var data:Dictionary=botany.get(key,ore.get(key,{}))
  if not data.get("days",[]).is_empty() or int(data.get("last",-1))>=0:result["sample/"+str(key)]=true
 for specimen in fish:result["sample/"+str(specimen.species)]=true
 return result

var scan_ports:Dictionary={}
var hare_note:=""
var botany:Dictionary={}
var personal_modules:={}
var drift:=preload("drift_hold.gd").new()
var ore:Dictionary={}
const Locker=preload("cargo_locker.gd")
var locker:=Locker.new()
var bloom_pack:=[0,0,0]
var shelf_id:=""
var inventory_specimens:Dictionary={}
var trophy_key:=""

func path() -> String:
 var key:String=owner
 if pilot:key=JSON.stringify([owner,pilot.actor])
 return directory+"/"+key.sha256_text()+".json"

func picture_path(key:String) -> String:
 return directory.path_join(owner.sha256_text()+"-pictures").path_join(key+".png")

static func finite_number(v:Variant) -> bool:
 return (v is int or v is float) and is_finite(float(v))

static func surface_normal(row:Dictionary) -> Vector3:
 var n:Array=row.get("normal",[0,1,0])
 return Vector3(n[0],n[1],n[2]).normalized()

static func valid_position(point:Vector3) -> bool:
 return point.is_finite() and absf(point.x)<=9 and absf(point.y)<=16 and point.z>=-10 and point.z<=14

static func valid(rows: Variant) -> bool:
 if not rows is Array or rows.size()>MAX_ITEMS:return false
 for r in rows:
  if not r is Dictionary or not r.get("item","") in ShipInterior.ITEMS:return false
  if not r.get("x") is float and not r.get("x") is int:return false
  if not r.get("z") is float and not r.get("z") is int:return false
  if not r.get("angle") is float and not r.get("angle") is int:return false
  if not is_finite(r.x) or not is_finite(r.z) or not is_finite(r.angle):return false
  if not finite_number(r.get("y",0)) or not valid_position(Vector3(r.x,r.get("y",0),r.z)):return false
  if r.has("normal"):
   var n:Variant=r.normal
   if not n is Array or n.size()!=3 or not n.all(finite_number):return false
   if absf(Vector3(n[0],n[1],n[2]).length_squared()-1)>0.002:return false
  if r.item in ["picture-frame","poster"] and not preload("res://scripts/picture_library.gd").valid_key(r.get("picture")):return false
  if abs(r.angle)>TAU*2:return false
 return true

func valid_assignment(fleet:Dictionary) -> bool:
 var company:Dictionary=region_state.get("company",{})
 var flight:Dictionary=company.get("agreement",company.get("flight",{}))
 if flight.is_empty():return true
 var bay:int=BERTH_KEYS.find(fleet.get(flight.hull,{}).get("berth",""))
 return bay>=0 and Director.R.BERTH_CONTACT[bay]==flight.yard

func valid_fleet(book:Variant) -> bool:
 if not book is Dictionary or book.get("model") not in Fleet.MODELS or not book.get("parked") is Dictionary:return false
 if book.parked.has(book.model) or (book.model!=Fleet.HOME and not book.parked.has(Fleet.HOME)):return false
 var check_hold:=Fleet.Hold.new()
 for id in book.parked:
  var row:Variant=book.parked[id]
  if id not in Fleet.MODELS or not row is Dictionary or not valid(row.get("items")):return false
  var bay:=BERTH_KEYS.find(row.get("berth"))
  if bay<0 or not Director.is_yard(Director.R.BERTH_CONTACT[bay]):return false
  if not check_hold.restore({"stock":row.get("stock")}) or not Locker.valid_hold(row.get("locker",{})):return false
  var state:Variant=row.get("flight")
  if not state is Dictionary or (not state.is_empty() and not valid_systems(state)):return false
 return true

static func valid_systems(state:Dictionary) -> bool:
 if state.has("device_slots") and not Director.DeviceSlots.valid(state.device_slots):return false
 var buses:Variant=state.get("pips")
 var modules:Variant=state.get("modules")
 if not buses is Array or buses.size()!=3 or not buses.all(func(v):return Director.whole(v,0,4)) or buses[0]+buses[1]+buses[2]!=6:return false
 if not modules is Array or modules.size()!=6 or not modules.all(func(v):return v is bool):return false
 return finite_number(state.get("fuel"))

# A pilot switch always replaces both the region and its log. A bad home
# stays read-only. A fresh balance may only come from a confirmed absence
# or a validated layout predating cooperative accounts.
func bind_launches(world)->bool:
 if not writable or _origin==Origin.NONE or owner.is_empty() or world==null:return false
 if frontier.launches!=null:return world.get_meta(LaunchFund.BINDING,null)==frontier.launches
 var fund:=LaunchFund.new()
 var ok:=false
 match _origin:
  Origin.NEW:ok=fund.start(owner,frontier,world)
  Origin.REGIONAL:ok=fund.inherit_v10(owner,frontier,world)
  Origin.MATCHED:ok=fund.restore(owner,frontier,world,region_state.launch_fund,_launch_log)
 if not ok:
  writable=false;error="Outpost record could not be read. Your save has been kept."
  return false
 _origin=Origin.MATCHED
 _launch_log={}
 return true

func bind_pilot(world,transport=null)->bool:
 if not pilot or not writable:return false
 var fresh:=_origin==Origin.NEW
 if not bind_launches(world) or not pilot.bind(world,fresh,transport):
  writable=false;error="The pilot record does not match this port. Your save has been kept."
  return false
 return true

func load_home(profile: String,verified: String="") -> Array:
 if pilot:pilot.close()
 pilot=null
 _origin=Origin.NONE;_launch_log={};_before_fund_path=""
 _before_prices=PricesArchive.new()
 frontier.read({})
 splitter_trial_used=false
 companion={}
 tracked_job="";deferred_research=[];locker.held.clear()
 model=Fleet.HOME;parked={};meadows={};territories={};field_memory={}
 drift.reset();personal_modules={}
 inventory_specimens={};shore_berth=-1;recall={};bloom_pack=[0,0,0]
 shelf_id="";trophy_key="";suit={};eva_kit="Dawn";last_meal=""
 owner=profile if not profile.is_empty() else "guest";error="";writable=true;berth=0;survey_started=false;hare_started=false;observations={};systems={};region_state={};fish=[];botany={};ore={};hunts={};hare_note="";field_scans={};scan_ports={};relics={};last_scan=""
 if not verified.is_empty():
  pilot=Pilot.new()
  if not pilot.open(owner,verified):
   error="The pilot could not be verified.";writable=false;return []
 if not FileAccess.file_exists(path()):
  _origin=Origin.NEW
  if pilot:berth=Pilot.Channel.BERTH
  # Existing captains keep a fitted board even if an old save has no flight.
  personal_modules[Director.DeviceSlots.MATRIX]=1
  systems={"device_slots":Director.DeviceSlots.equipment({Director.DeviceSlots.CARGO:""}),"fuel":100.0,"pips":[2,2,2],"modules":[true,true,true,true,true,true]}
  return defaults()
 var f=FileAccess.open(path(),FileAccess.READ)
 if f==null or f.get_length()>MAX_HOME_BYTES:
  error="Could not read this home's layout. Your saved file has been kept.";writable=false;return []
 var parser=JSON.new()
 var parsed=parser.parse(f.get_as_text())
 var value=parser.data if parsed==OK else null
 if not value is Dictionary or value.get("schema")!=1 or value.get("owner")!=owner or not valid(value.get("items")):
  error="This layout could not be loaded. Your saved file has been kept.";writable=false;return []
 if not Director.whole(value.get("economyRevision",0),0,PricesArchive.REVISION):
  error="The pilot record could not be read. Your save has been kept.";writable=false;return []
 if pilot:
  var record:=Pilot.new()
  if value.get("layoutRevision")!=5 or not value.get("pilot") is Dictionary or not record.open(owner,verified,value.pilot):
   error="The pilot record could not be read. Your save has been kept.";writable=false;return []
  pilot=record
 elif value.has("pilot") or value.get("layoutRevision")==5:
  error="Sign in as the owner of this pilot record.";writable=false;return []
 var raw:Variant=AtlasArchive.unpack(value.get("frontier",{}))
 if not frontier.read(raw):
  error="Outpost record could not be read. Your save has been kept.";writable=false;return value.items
 if not Director.DeviceSlots.valid_bag(value.get("personal_modules",{})):
  error="Module inventory could not be read. Your save has been kept.";writable=false;return value.items
 for sku in value.get("personal_modules",{}):personal_modules[sku]=int(value.personal_modules[sku])
 if not Locker.valid_hold(value.get("locker",{})):
  error="Fleet records could not be read. Your saved ships have been kept.";writable=false;return value.items
 locker.restore(value.get("locker",{}))
 splitter_trial_used=value.get("splitter_trial_used",false)!=false
 companion=preload("companion_memory.gd").read(value.get("companion"))
 var pin:Variant=value.get("tracked_job","")
 if pin is String and pin.length()<=192:tracked_job=pin
 var saved_pack:Variant=value.get("bloom_pack",[0,0,0])
 if saved_pack is Array and saved_pack.size()==3 and saved_pack.all(func(n):return finite_number(n) and n>=0 and n<=999999 and n==int(n)):
  for i in 3:bloom_pack[i]=int(saved_pack[i])
 if value.has("region_state"):
  var expanded:=Director.upgrade_save(value.region_state)
  if not Director.valid_save(expanded):
   error="Regional traffic could not be loaded. Your save has been kept.";writable=false;return value.items
  region_state=expanded
 var paired:bool=value.get("layoutRevision",3)==4 or value.get("layoutRevision",3)==5
 if pilot and (not region_state.has("keel_book") or not region_state.has("launch_fund")):
  error="The shipyard order could not be read. Your save has been kept.";writable=false;return value.items
 if paired!=raw.has("launches") or paired!=region_state.has("launch_fund"):
  error="Outpost record could not be read. Your save has been kept.";writable=false;return value.items
 if paired:
  if not LaunchFund.valid_region(owner,frontier,region_state,raw.launches):
   error="Outpost record could not be read. Your save has been kept.";writable=false;return value.items
  _launch_log=raw.launches
  _origin=Origin.MATCHED
 else:
  _origin=Origin.REGIONAL
  _before_fund_path=path()
 if not frontier.shifts.valid_at(region_state.get("now",0)) or not frontier.berths.terminal.valid_for(pilot,region_state.get("now",0)):
  error="Outpost record could not be read. Your save has been kept.";writable=false;return value.items
 var survey:Variant=value.get("observations",{})
 if not survey is Dictionary or not value.get("survey_started",false) is bool or not value.get("hare_started",false) is bool:
  error="Could not read the research records.";writable=false;return value.items
 for species in survey:
  var specimen:Variant=survey[species]
  if not preload("res://scripts/shore_catch.gd").valid_stock([specimen]) or specimen.species!=species or specimen.site!=1:
   error="Could not read the research records.";writable=false;return value.items
 observations=survey;survey_started=value.get("survey_started",false)
 var pending:Variant=value.get("deferred_research",[])
 if pending is Array:
  for key in ["fish/neri","hare/neri"]:
   if key in pending:deferred_research.append(key)
 var saved_fish:Variant=value.get("fish",[])
 if not preload("res://scripts/shore_catch.gd").valid_stock(saved_fish):
  error="Could not read the livewell. Your save has been kept.";writable=false;return value.items
 var saved_botany:Variant=value.get("botany",{})
 if not preload("res://scripts/botanical_garden.gd").valid_samples(saved_botany):
  error="Could not read the botanical samples. Your save has been kept.";writable=false;return value.items
 if not drift.restore(value.get("drift",{})):
  error="Could not read orbital cargo. Your save has been kept.";writable=false;return value.items
 if not frontier.freight.valid_region(region_state,drift.deadlines,owner) or not Strategic.linked(region_state,frontier,pilot.actor if pilot else "") or not Director.TradeOffice.linked(region_state,pilot.actor if pilot else ""):
  error="The pier freight ledger does not match the district. Your save has been kept.";writable=false;return value.items
 var saved_ore:Variant=value.get("ore",{})
 if not preload("res://scripts/botanical_garden.gd").valid_samples(saved_ore,preload("res://scripts/ore_outcrop.gd").ORES):
  error="Could not read the ore cargo. Your save has been kept.";writable=false;return value.items
 var saved_hunts:Variant=value.get("hunts",{})
 if not preload("res://scripts/botanical_garden.gd").valid_samples(saved_hunts,["reedhare"]) or value.get("hare_note","") not in ["","seen","filed"]:
  error="Could not read the hunting journal.";writable=false;return value.items
 var scans:Variant=value.get("field_scans",{})
 if not scans is Dictionary or not scans.keys().all(func(k):return k is String and not preload("res://scripts/field_catalogue.gd").entry(k).is_empty() and finite_number(scans[k]) and scans[k]==int(scans[k]) and scans[k]>=0 and scans[k]<preload("res://scripts/egregore_regions.gd").NAMES.size()):
  error="Could not read the scanner log.";writable=false;return value.items
 var latest:Variant=value.get("last_scan","")
 if latest is String and (scans.has(latest) or latest=="reedhare"):last_scan=latest
 var machines:Variant=value.get("relics",{})
 if not Relics.valid(machines):
  error="Could not read the relic circuits.";writable=false;return value.items
 relics=machines
 field_scans=scans
 # Old logs only know a region. Discard stale optional pins independently.
 var pins:Variant=value.get("scan_ports",{})
 if pins is Dictionary:
  for key in pins:
   if scans.has(key) and pins[key] is String and pins[key] in BERTH_KEYS:scan_ports[key]=pins[key]
 territories=preload("field_fauna.gd").valid_ranges(value.get("territories",{}))
 meadows=preload("field_fauna.gd").validated(value.get("meadows",{}))
 hunts=saved_hunts;hare_note=value.get("hare_note","")
 hare_started=value.get("hare_started",false) and hare_note!="filed"
 ore=saved_ore
 botany=saved_botany
 var selected:Variant=value.get("shelf","")
 if selected is String and (owns_sample(selected) or selected.get_slice("/",1).length()==36):shelf_id=selected
 var pinned:Variant=value.get("trophy","")
 if pinned is String and pinned.length()<=129:trophy_key=pinned
 if value.get("last_meal") is String:last_meal=value.last_meal
 if value.get("suit") is Dictionary:suit=value.suit
 if value.get("eva_kit") is String:eva_kit=value.eva_kit
 fish=saved_fish
 berth=maxi(0,BERTH_KEYS.find(value.get("berth","station")))
 var ticket:Dictionary=region_state.get("passage",{})
 if ticket.get("phase","booked")!="booked" and Director.R.BERTH_CONTACT[berth]!=int(region_state.get("expedition",{}).get("anchor",ticket.home)):
  error="The parked ship does not match the saved passage. Your save has been kept.";writable=false;region_state={};return value.items
 var shore:Variant=value.get("shore_berth",-1)
 var order:Variant=value.get("recall",{})
 var clock:int=region_state.get("now",0)
 if not Director.whole(shore,-1,BERTH_KEYS.size()-1) or not order is Dictionary:
  error="Could not read the captain’s landing place.";writable=false;return value.items
 if not order.is_empty():
  if not Director.whole(order.get("start"),0,clock) or not Director.whole(order.get("due"),int(order.start)+1,int(order.start)+3600) or shore<0 or shore==berth:
   error="Could not read the ship recall.";writable=false;return value.items
  recall={"start":int(order.start),"due":int(order.due)}
 if shore>=0 and not ticket.is_empty():
  var route:=Director.Line.itinerary(ticket)
  if ticket.phase not in ["visiting","transfer"] or Director.R.BERTH_CONTACT[int(shore)]!=route[Director.Line.progress(ticket)]:
   error="The captain’s landing place does not match the ticket.";writable=false;return value.items
 shore_berth=int(shore)
 if value.get("field_memory") is Array:
  for key in value.field_memory:
   if key is String and ((key.begins_with("port/") and key.trim_prefix("port/") in BERTH_KEYS) or (key.begins_with("sample/") and key.trim_prefix("sample/") in SAMPLE_KEYS)):
    field_memory[key]=true
 field_memory=discoveries()
 var state:Variant=value.get("flight",{})
 if state is Dictionary and state.has("device_slots") and not valid_systems(state):
  error="Device slots could not be read. Your save has been kept.";writable=false;return value.items
 if state is Dictionary and valid_systems(state):systems=state
 if value.has("fleet"):
  if not valid_fleet(value.fleet) or (not state is Dictionary) or (not state.is_empty() and systems.is_empty()):
   error="Fleet records could not be read. Your saved ships have been kept.";writable=false;return value.items
  model=value.fleet.model;parked=value.fleet.parked
 if not Director.Finance.linked(region_state.get("finance",{}),owner,model,parked,BERTH_KEYS):
  error="Fleet records could not be read. Your saved ships have been kept.";writable=false;return value.items
 if not valid_assignment(parked):
  error="The dispatched ship is missing from the fleet. Your save has been kept.";writable=false;return value.items
 if paired and value.get("economyRevision",0)==0 and not _before_prices.remember(path(),f):
  error="Could not read this home's layout. Your saved file has been kept.";writable=false;return value.items
 # Homes are saved on exit even if the owner never moved a thing.
 if int(value.get("layoutRevision",0))<3:
  if _original_furnishings(value.items,previous_defaults()) or (not value.has("layoutRevision") and _original_furnishings(value.items,ORIGINAL_FURNISHINGS)):return defaults()
 return value.items

# The launcher rolls back binaries only. The old layout, traffic, contracts
# and exploration journal must travel as one file. Never install this copy
# over a newer captain automatically.
func recovery_path()->String:
 return path()+".pre-80"

func _preserve_home()->bool:
 if _before_fund_path.is_empty():return true
 if _before_fund_path!=path():return false
 var backup:=recovery_path()
 var exists:=FileAccess.file_exists(backup)
 var source:=FileAccess.open(backup if exists else path(),FileAccess.READ)
 if not source or source.get_length()<=0 or source.get_length()>MAX_HOME_BYTES:return false
 var size:=source.get_length()
 var bytes:=source.get_buffer(size)
 source.close()
 if bytes.size()!=size:return false
 var home:Variant=JSON.parse_string(bytes.get_string_from_utf8())
 if not home is Dictionary or home.get("owner")!=owner or home.get("schema")!=1 or not Director.whole(home.get("layoutRevision",0),0,3):return false
 if not home.get("region_state",{}) is Dictionary or not Director.whole(home.get("region_state",{}).get("schema",0),0,10):return false
 if exists:return true
 var temp:=backup+".tmp"
 var file:=FileAccess.open(temp,FileAccess.WRITE)
 if not file:return false
 file.store_buffer(bytes);file.flush()
 var result:=file.get_error()
 file.close()
 if result!=OK or FileAccess.get_file_as_bytes(temp)!=bytes:return false
 return DirAccess.rename_absolute(temp,backup)==OK

func save(rows: Array,change:Dictionary={}) -> bool:
 if not writable:return false
 if not valid(rows):error="Could not save this furniture arrangement.";return false
 if DirAccess.make_dir_recursive_absolute(directory)!=OK:error="Could not create the home save folder.";return false
 saving.emit()
 if not frontier.freight.valid_region(region_state,drift.deadlines,owner) or not Strategic.linked(region_state,frontier,pilot.actor if pilot else "") or not Director.TradeOffice.linked(region_state,pilot.actor if pilot else ""):
  error="The pier freight ledger does not match the district. Your save has been kept.";return false
 if not frontier.shifts.valid_at(region_state.get("now",0)) or not frontier.berths.terminal.valid_for(pilot,region_state.get("now",0)):
  error="Outpost record could not be read. Your save has been kept.";return false
 if not Director.Finance.linked(region_state.get("finance",{}),owner,change.get("model",model),change.get("parked",parked),BERTH_KEYS):
  error="Fleet records could not be read. Your saved ships have been kept.";return false
 if not valid_assignment(change.get("parked",parked)):
  error="A dispatched ship must keep its home berth.";return false
 if not change.is_empty() and (region_state.get("company",{}).get("order",{}).get("stage")=="aboard" or region_state.get("workshop",{}).get("order",{}).get("stage")=="aboard"):
  error="Unload the company cold locker before changing ships.";return false
 var payload:Dictionary={"suit":suit,"eva_kit":eva_kit,"last_meal":last_meal,"schema":1,"layoutRevision":3,"owner":owner,"items":rows,"berth":BERTH_KEYS[berth],"flight":systems,"survey_started":survey_started,"observations":observations,"fish":fish,"botany":botany,"ore":ore,"hunts":hunts,"hare_note":hare_note,"relics":relics,"field_scans":field_scans,"scan_ports":scan_ports,"last_scan":last_scan,"shelf":shelf_id,"trophy":trophy_key}
 if not parked.is_empty() or not change.is_empty():
  payload.fleet={"model":change.get("model",model),"parked":change.get("parked",parked)}
 if not change.is_empty():
  payload.flight=change.flight
  payload.drift={"stock":change.stock,"due":drift.deadlines}
 elif not drift.stock.is_empty() or not drift.deadlines.is_empty():payload.drift=drift.snapshot(region_state.get("now",0))
 if splitter_trial_used:payload.splitter_trial_used=true
 if not companion.is_empty():payload.companion=companion
 if not personal_modules.is_empty():payload.personal_modules=personal_modules
 var active_hold:Dictionary=change.get("locker",locker.held)
 if not Locker.valid_hold(active_hold) or (payload.has("fleet") and not valid_fleet(payload.fleet)):
  error="Fleet records could not be read. Your saved ships have been kept.";return false
 if not active_hold.is_empty():payload.locker=active_hold
 if bloom_pack!=[0,0,0]:payload.bloom_pack=bloom_pack
 if shore_berth>=0:payload.shore_berth=shore_berth
 if not recall.is_empty():payload.recall=recall
 if hare_started:payload.hare_started=true
 if not deferred_research.is_empty():payload.deferred_research=deferred_research
 # Commit a newly accepted assignment and its first pin in the same write.
 var pin:String=choose_pin.call(tracked_job) if choose_pin.is_valid() else tracked_job
 if pin!="":payload.tracked_job=pin
 var chart:=frontier.snapshot()
 # A tool can open and save a checked home without entering flight. Keep
 # the paired journal until the simulator owns it, never regenerate either.
 if frontier.launches==null and not _launch_log.is_empty():
  if chart.is_empty():chart={"chart":frontier.VERSION,"sites":[]}
  chart.launches=_launch_log
 if _origin==Origin.MATCHED or chart.has("launches") or region_state.has("launch_fund"):
  if region_state.get("schema")!=11 or not LaunchFund.valid_region(owner,frontier,region_state,chart.get("launches")):
   error="Outpost record could not be read. Your save has been kept.";return false
  payload.layoutRevision=4
  payload.economyRevision=PricesArchive.REVISION
 if pilot:
  var voyage:=pilot.snapshot()
  if voyage.is_empty() or pilot.profile!=owner or payload.layoutRevision!=4 or region_state.get("keel_book")!=pilot.world.keel.snapshot():
   error="The pilot record does not match this port. Your save has been kept.";return false
  payload.layoutRevision=5
  payload.pilot=voyage
 if not chart.is_empty():payload.frontier=chart
 if not region_state.is_empty():payload.region_state=region_state
 if not territories.is_empty():payload.territories=territories
 if not meadows.is_empty():payload.meadows=meadows
 var memory:=discoveries()
 payload.field_memory=memory.keys()
 var content:=JSON.stringify(payload) if pilot else JSON.stringify(payload,"\t")
 # Preserve space for existing full homes when the permanent log is added.
 if content.to_utf8_buffer().size()>MAX_HOME_BYTES:content=JSON.stringify(payload)
 # A complete Atlas plus full wildlife books may outgrow plain JSON.
 # Keep the old representation until needed. Verify our own conversion
 # before committing, and keep the existing outer file and byte limit.
 if content.to_utf8_buffer().size()>MAX_HOME_BYTES and payload.has("frontier"):
  var archive:=AtlasArchive.pack(payload.frontier)
  if archive.is_empty():error="Could not finish saving your home.";return false
  if JSON.stringify(archive).length()<JSON.stringify(payload.frontier).length():
   payload.frontier=archive
   content=JSON.stringify(payload)
 if content.to_utf8_buffer().size()>MAX_HOME_BYTES and payload.has("territories"):
  payload.erase("territories")
  content=JSON.stringify(payload)
 if content.to_utf8_buffer().size()>MAX_HOME_BYTES and payload.has("meadows"):
  payload.erase("meadows")
  content=JSON.stringify(payload)
 if content.to_utf8_buffer().size()>MAX_HOME_BYTES:error="Home storage is full.";return false
 if not _preserve_home() or not _before_prices.preserve(path()):
  error="Saving failed. Your previous layout is safe.";return false
 _before_fund_path=""
 var temp=path()+".tmp";var f=FileAccess.open(temp,FileAccess.WRITE)
 if f==null:error="Could not write your home. Your previous layout is safe.";return false
 f.store_string(content);f.flush()
 var result=f.get_error();f.close()
 if result!=OK:error="Saving failed. Your previous layout is safe.";return false
 if DirAccess.rename_absolute(temp,path())!=OK:error="Could not finish saving your home.";return false
 _before_prices=PricesArchive.new()
 field_memory=memory;tracked_job=pin
 error="";saved.emit();return true

# A field sample already has an identity: one SKU and harvest day per profile.
# One choice per species keeps the physical shelf usable with years of harvests.
func shelf_samples(activity:String) -> Array:
 var choices:Array=[]
 var cargo:Dictionary=botany if activity=="botany" else ore
 var catalogue:Array=preload("res://scripts/botanical_garden.gd").PLANTS if activity=="botany" else preload("res://scripts/ore_outcrop.gd").ORES
 for sku in catalogue:
  var days:Array=cargo.get(sku,{}).get("days",[])
  var id:=""
  if shelf_id.begins_with(str(sku)+"/") and owns_sample(shelf_id):id=shelf_id
  elif not days.is_empty():id="%s/%d"%[sku,int(days[0])]
  elif inventory_specimens.has(sku):id=sku+"/"+str(inventory_specimens[sku])
  if id!="":choices.append({"id":id,"sku":sku})
 return choices

func shelf_probe() -> String:
 var item:=shelf_id.get_slice("/",1)
 return item if item.length()==36 else ""

func update_specimens(rows:Array,data:Dictionary) -> void:
 inventory_specimens=data.get("specimens",{}).duplicate()
 var item:=shelf_probe()
 if item!="" and data.get("checked_specimen")==item and not owns_sample(shelf_id):
  select_specimen(rows,"")

func owns_sample(id:String) -> bool:
 const Punch=preload("bazaar_stamp/proof.gd")
 if id==Punch.ID:return Punch.owned(region_state)
 var parts:=id.split("/")
 if parts.size()!=2:return false
 if not parts[1].is_valid_int():return inventory_specimens.get(parts[0])==parts[1]
 var day:=int(parts[1])
 if str(day)!=parts[1]:return false
 var days:Array=field_cargo(parts[0]).get(parts[0],{}).get("days",[])
 return days.any(func(value):return int(value)==day)

func select_specimen(rows:Array,id:String) -> bool:
 if id!="" and not owns_sample(id):error="This sample is no longer aboard.";return false
 var old:=shelf_id
 shelf_id=id
 if save(rows):return true
 shelf_id=old;return false

func field_cargo(sku:String) -> Dictionary:
 if sku=="reedhare":return hunts
 return ore if sku in preload("res://scripts/ore_outcrop.gd").ORES else botany

func record_harvest(rows:Array,sku:String,day:int,player:String="") -> String:
 var cargo:=field_cargo(sku)
 var entry:Dictionary=cargo.get(sku,{"last":-1,"days":[]}).duplicate(true)
 if entry.last==day or entry.days.any(func(sample):return int(sample)==day):return "Already gathered today"
 if player!="":
  if not entry.has("targets"):entry.targets={}
  entry.targets[str(day)]=player
 entry.last=day;entry.days.append(day);entry.days.sort()
 return save_samples(rows,cargo,sku,entry)

func bind_harvest(rows:Array,sku:String,day:int,player:String) -> bool:
 var cargo:=field_cargo(sku)
 var entry:Dictionary=cargo[sku].duplicate(true)
 if not entry.has("targets"):entry.targets={}
 entry.targets[str(day)]=player
 return save_samples(rows,cargo,sku,entry)==""

func confirm_sample_transfer(rows:Array,sku:String,day:int,item:String="") -> String:
 var cargo:=field_cargo(sku)
 if not cargo.has(sku):return ""
 var entry:Dictionary=cargo[sku].duplicate(true)
 entry.days=entry.days.filter(func(sample):return int(sample)!=day)
 if entry.has("targets"):entry.targets.erase(str(day))
 var pinned:=shelf_id
 var previous:=inventory_specimens.duplicate()
 if item!="":
  if pinned=="%s/%d"%[sku,day]:shelf_id=sku+"/"+item
  if not inventory_specimens.has(sku) or pinned!=shelf_id:inventory_specimens[sku]=item
 var problem:=save_samples(rows,cargo,sku,entry)
 if problem!="":shelf_id=pinned;inventory_specimens=previous
 return problem

func save_samples(rows:Array,cargo:Dictionary,sku:String,entry:Dictionary) -> String:
 var previous:Variant=cargo.get(sku)
 var old_display:=shelf_id
 cargo[sku]=entry
 if shelf_id!="" and shelf_probe()=="" and not owns_sample(shelf_id):shelf_id=""
 if save(rows):return ""
 shelf_id=old_display
 if previous==null:cargo.erase(sku)
 else:cargo[sku]=previous
 return error if error!="" else "Could not save samples"

const ORIGINAL_FURNISHINGS = [
  {"item":"armchair","x":-1.95,"z":-0.90,"angle":PI},
  {"item":"low-table","x":-1.9,"z":0.30,"angle":0.0},
  {"item":"plant","x":-4.35,"z":0.35,"angle":0.0},
  {"item":"plant","x":2.05,"z":0.98,"angle":0.0},
  {"item":"lamp","x":-3.7,"z":0.60,"angle":0.0},
  {"item":"rug","x":-2.2,"z":-0.65,"angle":0.0},
  {"item":"stool","x":-3.60,"z":2.65,"angle":0.0}]

static func _original_furnishings(rows:Array,pattern:Array) -> bool:
 if rows.size()!=pattern.size():return false
 for i in rows.size():
  var r=rows[i];var old=pattern[i]
  if absf(float(r.get("y",0)))>.001 or r.has("image"):return false
  if r.item!=old.item or not is_equal_approx(float(r.x),float(old.x)) or not is_equal_approx(float(r.z),float(old.z)) or not is_equal_approx(float(r.angle),float(old.angle)):return false
 return true

static func previous_defaults() -> Array:
 # One conversation group beside the aquarium. The chair faces the built-in
 # bench across the table. The galley stool tucks under its breakfast ledge.
 return [
  {"item":"armchair","x":1.61,"z":0.81,"angle":-1.26},
  {"item":"low-table","x":3.03,"z":0.26,"angle":-0.50},
  {"item":"plant","x":-4.02,"z":2.65,"angle":0.0},
  {"item":"plant","x":-2.20,"z":-1.35,"angle":0.0},
  {"item":"lamp","x":2.86,"z":1.70,"angle":0.0},
  {"item":"rug","x":2.40,"z":0.69,"angle":0.0},
  {"item":"stool","x":-3.02,"z":-0.03,"angle":0.45}]

static func defaults() -> Array:
 # Leave the central cross aisle and both access paths to the lift open.
 return [
  {"item":"armchair","x":2.49,"z":2.21,"angle":0.51},
  {"item":"low-table","x":3.27,"z":1.43,"angle":-0.32},
  {"item":"lamp","x":3.74,"z":2.68,"angle":0.0},
  {"item":"rug","x":2.95,"z":1.94,"angle":-0.32},
  {"item":"plant","x":2.42,"z":-3.53,"angle":0.0},
  {"item":"plant","x":-3.15,"z":4.42,"angle":0.0}]
