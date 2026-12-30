# SPDX-License-Identifier: GPL-3.0-or-later
extends HTTPRequest
## Read the native simulation's published contracts while the captain views dispatch.
const Regions := preload("res://scripts/egregore_regions.gd")
const INTERVAL_MS := 5000
var port := 0
var pending := false
var next_poll := 0
var message := "Connecting to regional dispatch…"
var contracts:Array = []
var tick := -1
const News = preload("broadcast/harbour.gd")
const PAGE_SIZE := 4
var page := 0
var page_count := 1
var last_sector := -1
var cached_page := -1
var cached_text := ""

func _ready() -> void:
 var configured := OS.get_environment("OCTOFOX_EGREGORE_PORT")
 if configured.is_valid_int() and configured.to_int() > 0 and configured.to_int() <= 65535:
  port = configured.to_int()
 timeout = 3.0
 max_redirects = 0
 body_size_limit = 4*1024*1024
 request_completed.connect(received)

func poll() -> void:
 var now := Time.get_ticks_msec()
 if port == 0 or pending or now < next_poll:return
 next_poll = now + INTERVAL_MS
 pending = request("http://127.0.0.1:%d/api/contracts" % port) == OK
 if not pending:message = "Regional dispatch is offline."

func received(result:int,status:int,_headers:PackedStringArray,body:PackedByteArray) -> void:
 pending = false
 message = "Regional dispatch is offline."
 if result != RESULT_SUCCESS or status != 200:return
 var payload:Variant = JSON.parse_string(body.get_string_from_utf8())
 if not payload is Dictionary or not payload.get("data") is Array or not payload.has("tick"):return
 cached_text = ""
 contracts = payload.data
 tick = int(payload.tick)
 message = ""

func site_for(location:String) -> int:
 if not location.begins_with("port-"):return -1
 var key := location.trim_prefix("port-")
 if not key.is_valid_int():return -1
 var site := key.to_int()
 return site if site in Regions.PORT_CONTACT else -1

func bulletin(sector:int) -> String:
 if not message.is_empty():
  page_count = 1
  return News.freight(message)
 if sector != last_sector:
  page = 0
  last_sector = sector
  cached_text = ""
 if cached_page == page and not cached_text.is_empty():return cached_text
 var entries:Array[String] = []
 # Preserve the dispatch order and page boundaries across languages.
 var captions := {}
 for order in contracts:
  if not order is Dictionary or order.get("status","") not in ["posted","accepted","picked_up"]:continue
  var dest := site_for(order.get("destination_location",""))
  if dest < 0 or Regions.CONTACTS[dest].sector != sector:continue
  var category:String = order.get("mission_category","") if order.get("mission_category") else order.get("contract_type","")
  var subject := category.capitalize()
  if category in ["delivery","regional_supply","courier","supply","construction","subsidy"]:
   subject = "%s × %d" % [str(order.get("commodity","")).capitalize(),int(order.get("quantity",0))]
  var key := "%s · %s · %s" % [Regions.CONTACTS[dest].name,subject,str(order.status).capitalize()]
  entries.append(key)
  if subject != category.capitalize():
   subject = "%s × %d" % [News.cargo(str(order.get("commodity","")).capitalize()),int(order.get("quantity",0))]
  captions[key] = "%s · %s · %s" % [News.place(Regions.CONTACTS[dest].name),subject,News.freight(str(order.status).capitalize())]
 entries.sort()
 var lines := PackedStringArray([News.freight("Dispatch cycle %d · %d active") % [tick,entries.size()]])
 page_count = maxi(1,ceili(float(entries.size())/PAGE_SIZE))
 page = clampi(page,0,page_count-1)
 if page_count>1:lines[0] += " · " + News.freight("Page %d/%d") % [page+1,page_count]
 for entry in entries.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE):lines.append(captions[entry])
 cached_page = page
 cached_text = "\n".join(lines)
 return cached_text
