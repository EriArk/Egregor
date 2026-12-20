# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A pin is a preference, not a route, a contract or a receipt. Rebuild the
## baseline on load so that a deliberately hidden job stays hidden.
const Entries=preload("journal_entries.gd")
var ship
var pilot:=""
var known:Dictionary={}
var proposed:Dictionary={}
var waiting:=""

func setup(home)->void:
 ship=home
 ship.store.choose_pin=choose
 ship.store.saved.connect(committed)
 var feed=ship.computer.captain_freight
 feed.confirmed.connect(confirmed)
 feed.changed.connect(manifest)

func owner_here()->bool:
 return pilot!="" and pilot==ship.profile and pilot==ship.store.owner and not ship.crew.bridge.guest and not ship.flight.remote_helm

func bind_profile()->void:
 pilot=ship.profile;waiting=""
 known=local_jobs() if owner_here() else {}
 proposed=known

func local_jobs()->Dictionary:
 var jobs:={}
 for row:Dictionary in Entries.active(ship):
  var key:String=row.key
  # Network manifests disappear during refresh and are never a new acceptance.
  if not key.begins_with("carrier/") and not key.begins_with("linden/"):jobs[key]=true
 return jobs

func finished(key:String)->bool:
 if key.begins_with("carrier/") or key.begins_with("linden/"):return false
 var world=ship.flight.avionics.world
 if key.begins_with("case/"):
  return world.expedition.get("phase")=="done" and key=="case/"+str(world.expedition.slot)
 if key.begins_with("party/") or key.begins_with("cargo/"):
  var id:=key.substr(key.find("/")+1)
  return world.deliveries.any(func(item):return item.id==id)
 return Entries.history(ship).any(func(row):return row.key==key)

func choose(current:String)->String:
 if not owner_here():return current
 proposed=local_jobs()
 if current!="":
  if not proposed.has(current) and finished(current):return ""
  return current
 for key:String in proposed:
  if not known.has(key):return key
 return ""

func committed()->void:
 if not owner_here():return
 known=proposed
 ship.job_tracker.cooldown=0.

func confirmed(profile:String,id:String,stage:int)->void:
 if profile!=pilot or not owner_here():return
 var feed=ship.computer.captain_freight
 if feed.profile!=pilot or feed.submitted_lot!=id:return
 var lot:Dictionary=ship.computer.freight.network(feed.active)
 if stage in [1,2]:
  # Loading a reservation must not undo a manual Untrack.
  if stage==1 or lot.is_empty():waiting=id
  return
 if stage not in [0,3] or lot.get("id")!=id:return
 waiting=""
 if ship.store.tracked_job==Entries.freight(ship,lot).key:Entries.pin(ship,"")

func manifest()->void:
 var feed=ship.computer.captain_freight
 if waiting=="" or not owner_here() or feed.profile!=pilot or not feed.ready_manifest:return
 var lot:Dictionary=ship.computer.freight.manifest()
 if lot.get("id")!=waiting or not lot.get("shared",false) or lot.get("stage") not in [1,2]:return
 if ship.store.tracked_job!="" or Entries.pin(ship,Entries.freight(ship,lot).key)=="":waiting=""
