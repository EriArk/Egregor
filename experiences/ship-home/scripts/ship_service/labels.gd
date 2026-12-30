# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation only. The wallet supplies the quote and the translated verb.
const L=preload("../game_language.gd")

static func t(en:String)->String:
 match en:
  "Full service","Refuel","Partial refuel","Repair","Restock missiles","%d cr":
   return L.t(en,"services-paper")
  "Ship service":return L.t(en,"dock")
  "Ready":return L.t(en,"city-freight")
  "Fuel":return L.t(en,"station")
  "Hull":return L.t(en,"helm")
  "Fighter":return L.t(en,"activities-paper")
  "Reactor","Shift core":return L.t(en,"devices")
 return L.t(en,"ship-service")

static func price(row:Dictionary)->String:
 if row.has("shift"):
  return "+"+(t("%d cr")%row.shift_pay) if row.has("shift_pay") and row.get("cash",true) else row.measure
 return t("%d cr")%row.price if row.price else t("Ready")

static func reading(i:int,v:Array)->String:
 var fmt:String=["%.1f","%d%%","%d%%","%d"][i]
 var value:=fmt%v[0]+("  →  "+fmt%v[1] if v[1]>v[0] else "  /  "+fmt%v[2])
 if i!=0:return value
 if L.current() in ["ru","es","pt_BR"]:value=value.replace(".",",")
 return t("%s units")%value
