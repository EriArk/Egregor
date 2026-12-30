# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The relays repeat the same distress recording. Only its original flight
## identifies a saved transfer, even after a change of watch or a rescue.
const L=preload("../game_language.gd")
const Orders=preload("../drift_orders.gd")
const KEY:="siskin/flight-01"
const CARD:="siskin-radio"
const SECTOR:=0
const PERIOD:=Orders.Signals.PERIOD

static func t(source:String)->String:
 return L.t(source,"siskin-radio")

static func envelope(cycle:int)->Dictionary:
 return {"key":KEY,"kind":"siskin","tone":"rescue","cycle":cycle,"density":0}

static func flight_cycle(book:Variant,now:int)->int:
 if not book is Dictionary or not Orders.integer(book.get("lost"),now):return -1
 if book.lost<=0 or not Orders.integer(book.get("decoded",0),0):return -1
 return int(book.lost/PERIOD)

static func carrier(a,reach:float)->Dictionary:
 if a.sector!=SECTOR or not a.enabled[2] or a.transit>0:return {}
 var w=a.world
 var incident=w.get("siskin")
 if not incident or not incident.beacon() or not w.devices.online("radio-scanner"):return {}
 var cycle:=flight_cycle(incident.book,w.now)
 if cycle<0:return {}
 var distance:=minf(a.range_to(1),a.range_to(0))
 distance=minf(distance,a.range_to(w.R.SISKIN))
 if distance>reach:return {}
 var row:=envelope(cycle)
 row.merge({"distance":distance,"reach":reach})
 return row

static func recorded(w)->bool:
 var incident=w.get("siskin")
 return incident!=null and incident.book.get("decoded",0)>0

static func ticket(row:Dictionary)->bool:
 return row.get("id")==CARD and row.get("id_check")==KEY

static func entry()->Dictionary:
 return {"id":CARD,"id_check":KEY,"symbol":"sos","cta":t("Open journal"),
  "name":t("Siskin"),"measure":t("Distress recording"),
  "body":t("“Veika, hands off! That panel’s still live. The pod’s jammed. Just the two of us here. If you can hear me, cut power to the damaged section before you start repairs.”")}
