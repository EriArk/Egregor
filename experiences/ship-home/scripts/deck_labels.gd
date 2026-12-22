# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Wording for the interacting pilot. Identifiers, ledger entries, and network
## messages stay canonical so a language switch never changes a transaction.
const L=preload("game_language.gd")
const Parts=preload("yard_catalog.gd")
const Slots=preload("device_slots.gd")

static func t(text:String)->String:return L.t(text,"devices")

static func name_for(id:String)->String:
 match id:
  "switchboard":return t("Reactor")
  "shield-core":return t("Shield generator")
  "shift-core":return t("Shift core")
  "fuel-loop":return t("Fuel system")
  "sorter":return t("Ore sorter")
  "buggy-bay":return t("Surface buggy")
  "fighter-bay":return "Kite"
  "radio-scanner":return t("Receiver")
  "workbench":return t("Fabricator")
  "computer":return t("Ship computer")
 return t(Slots.NAMES.get(id,id))

static func interact(id:String,original:String)->String:
 if id in Parts.FITTINGS:
  return t("Inspect · %s")%t(Parts.FITTINGS[id].name)
 return t(original)

static func shortfall(ship,id:String)->String:
 var slots=ship.flight.avionics.world.devices
 return t("%s · Check Gear or your other ship")%name_for(id) if int(ship.store.personal_modules.get(slots.FACTORY[id],0))<1 else t("Fit module · %s")%name_for(id)

static func hint(ship,id:String,caption:String)->String:
 var a=ship.flight.avionics
 var slots=a.world.devices
 if ship.module_hold==id and not ship.pointer_hold and ship.hold_elapsed>.2:
  var action:=t("Remove module") if slots.online(id) else t("Fit module")
  return action+"  ·  %d%%"%mini(100,roundi(100*ship.hold_elapsed/ship.HOLD_MODULE))
 if not slots.online(id):
  if id=="wardrobe":return t("Open wardrobe  ·  Hold to fit dye module")
  return shortfall(ship,id)
 if id in slots.POWER and slots.fault(a,id)!="":
  var why:=power_fault(a,id)
  if a.plant.health.get(id,100.)<100.:why+=" · %d%%"%floori(a.plant.health[id])
  return why
 if id=="fighter-bay" and a.plant.deployed:return t("Fighter away · Recover before servicing")
 if id=="buggy-bay" and (ship.rover.touring() or not ship.rover.berthed()):return t("Buggy away · Recover before servicing")
 if id in slots.POWER and ship.flight.mode!=ship.flight.Mode.BERTH:return caption
 if slots.blocked(ship,id)!="":return caption
 return caption+"  ·  "+t("Hold to remove dye module" if id=="wardrobe" else "Hold to remove module")

static func power_fault(a,id:String)->String:
 var d=a.world.devices
 match d.fault(a,id):
  "NO MOD":return t("Fit the controller at this socket")
  "NO BUS":return t("Fit the reactor module at Power distribution")
  "OFF":
   if a.f.mode!=a.f.Mode.BERTH:return t("Enable at Power distribution after docking")
   if id.ends_with("-drive"):return t("Reconnect thrusters at Power distribution")
   return t("Reconnect shields at Power distribution" if id=="shield-core" else "Reconnect the shift drive at Power distribution")
 return ""
