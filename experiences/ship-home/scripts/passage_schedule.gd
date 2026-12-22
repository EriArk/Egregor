# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A programme stores intentions and physical destinations only. No ledger
## operation, permission, marker alias, inferred goods or completion state
## is restored from a bookmark. Each programme lives on its own ship.
const R=preload("egregore_regions.gd")
const MAX_STOPS:=12
const MAX_SAVED:=8
const PURPOSES:=["Visit","Refuel","Explore","Gather","Trade","Pick up","Deliver"]
const ICONS:=["pin","fuel","radar","cargo","market","ship","ticket"]
const HARD:=["Pick up","Deliver"]
var pending:Array[int]=[]
var details:Array=[]
var saved:Array=[]

func active()->bool:return not pending.is_empty()
func goal()->int:return pending.back() if active() else -1
func next()->int:return pending[0] if active() else -1
func clear():pending.clear();details.clear()
func wants_landing(id:int)->bool:return next()==id and not details.is_empty() and details[0].land

static func address(id:int)->String:
 var site:=R.BERTH_CONTACT.find(id)
 return str(ShipLayoutStore.BERTH_KEYS[site]) if site>=0 else ""

static func entry(id:int,purpose:="Visit",pin:=false,land:=false)->Dictionary:
 return {"id":id,"intent":purpose,"pin":pin,"land":land}

static func ids(rows:Array)->Array:
 return rows.map(func(row):return row.id)

static func rows_for(points:Array)->Array:
 var rows:=[]
 for i in points.size():
  var station:bool=R.CONTACTS[points[i]].kind=="station"
  rows.append(entry(points[i],"Refuel" if station and i+1<points.size() else "Visit"))
 return rows

static func valid(rows:Array)->bool:
 if rows.is_empty() or rows.size()>MAX_STOPS:return false
 var prev:=-1
 for row in rows:
  if not row is Dictionary or not row.get("id") is int or row.id not in R.BERTH_CONTACT or row.id==prev:return false
  if row.get("intent") not in PURPOSES or not row.get("pin") is bool or not row.get("land") is bool:return false
  if row.intent=="Refuel" and R.CONTACTS[row.id].kind!="station":return false
  prev=row.id
 return true

static func encode(rows:Array)->Array:
 var data:=[]
 for row in rows:
  data.append({"place":address(row.id),"intent":row.intent,"pin":row.pin,"land":row.land})
 return data

static func decode(raw:Variant)->Array:
 if not raw is Array or raw.size()>MAX_STOPS:return []
 var result:=[]
 for row in raw:
  if not row is Dictionary:return []
  var key:Variant=row.get("place")
  if not key is String or key.is_empty() or key.length()>160:return []
  var site:=ShipLayoutStore.BERTH_KEYS.find(key)
  if site<0 or site>=R.BERTH_CONTACT.size():return []
  var draft:Dictionary=row.duplicate()
  draft.id=R.BERTH_CONTACT[site]
  result.append(draft)
 if not valid(result):return []
 return result.map(func(row):return entry(row.id,row.intent,row.pin,row.land))

func snapshot()->Dictionary:
 var data:={"version":1,"pending":encode(details),"saved":[]}
 for route in saved:data.saved.append({"name":route.name,"stops":encode(route.stops)})
 return data

func restore(raw:Variant):
 clear();saved=[]
 if not raw is Dictionary or raw.get("version")!=1:return
 set_stops(decode(raw.get("pending")))
 if not raw.get("saved") is Array or raw.saved.size()>MAX_SAVED:return
 for row in raw.saved:
  if not row is Dictionary or not row.get("name") is String:continue
  var title:=clean_title(row.name)
  var path:=decode(row.get("stops"))
  if not title.is_empty() and title==row.name and not path.is_empty():
   saved.append({"name":title,"stops":path})

func set_stops(rows:Array):
 details=rows.duplicate(true)
 pending.assign(ids(details))

static func clean_title(text:String)->String:
 var title:=""
 for c in text.strip_edges():
  if c.unicode_at(0)>=32 and c.unicode_at(0)!=127 and c not in ["\u202d","\u202e","\u2066","\u2067","\u2068","\u2069"]:title+=c
 return title.left(32).strip_edges()

func store_template(f,title:String,rows:Array,remove:=-1)->bool:
 var h=f.get_parent()
 if h.crew.bridge.guest or f.remote_helm or not h.store.writable:return false
 var previous:=saved.duplicate(true)
 var prior:Dictionary=h.store.systems.duplicate(true)
 if remove>=0:
  if remove>=saved.size():return false
  saved.remove_at(remove)
 else:
  var text:=clean_title(title)
  if saved.size()>=MAX_SAVED or text.is_empty() or not valid(rows):return false
  saved.append({"name":text,"stops":rows.duplicate(true)})
 if h.store.save(h.rows):return true
 saved=previous;h.store.systems=prior
 return false
