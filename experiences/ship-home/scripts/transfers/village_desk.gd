# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A local welcome uses the operator's existing frontage even when the
## district has no passenger line. Do not put a timetable on an idle pier.
const Place=preload("../platform_island/landing.gd")
const Ledger=preload("manifest.gd")
var guest:Transform3D
var portrait:Transform3D
var resident:Transform3D
var resident_portrait:Transform3D

func build(shore,_links:Array[int])->void:
 name="VillageWelcome"
 var place:=Place.new(shore.town.plan)
 guest=place.guest;portrait=place.portrait
 resident=place.resident;resident_portrait=place.resident_portrait

func tick(_dt:float,_eye:Camera3D)->void:
 pass

static func offer(v,out:Array)->void:
 var book=v.ship.store.frontier
 var record=book.passengers
 var trip=v.ship.flight.expedition
 if record.can_request(book,trip.plan,trip.selected):
  out.push_front(["garden_request",Ledger.garden("Call a specialist")+"  ·  "+Ledger.person(v.id),v.id])
 elif record.express() and not record.arrived and record.target==v.id:
  out.push_front(["garden_directions",Ledger.garden("Departure garden")+"  ·  "+book.address(record.origin),v.id])
  out.append(["garden_withdraw",Ledger.garden("Withdraw the request"),v.id])

static func choose(v,row:Array)->void:
 var book=v.ship.store.frontier
 var record=book.passengers
 var id:int=row[2]
 var action:String=row[0]
 if v.contact!="town" or v.nearby()!="town" or v.id!=id or not v.shore.town or not book.available(v.ship) or v.ship.paused:
  v.close_menu();return
 if action=="garden_directions":
  v.close_menu()
  if record.target==id and not record.arrived and record.express() and record.mark(v.ship,id):
   v.guide="ship";v.notify(record.direction(v.ship,id))
  return
 if action not in ["garden_request","garden_withdraw"]:
  v.close_menu();return
 if not v.confirm:
  var text:String=row[1]
  if action=="garden_request":text=Ledger.caption(book,id)+"    ·    "+book.address(book.Yards.source(book,id))
  v.open_menu([["close",book.t("Back")],[action,text,id]],"town")
  v.confirm=true;v.panel.reset()
  return
 var issue:String=record.change(v.ship,action,id)
 v.close_menu()
 if not issue.is_empty():
  v.notify(issue);v.ship.sound.cue("warn",-12.,.9)
  return
 if action=="garden_request":
  if v.ship.store.tracked_job==Ledger.key(id):record.mark(v.ship,id)
  v.guide="ship"
  v.notify(record.direction(v.ship,id))
  v.ship.sound.cue("moor",-9.,.94)
 else:
  v.notify(Ledger.t("Reservation cancelled"));v.ship.sound.cue("clear",-8.)

static func hint(v,row:Array)->String:
 if row[0]=="garden_request":return Ledger.garden("Your jump and auto-approach are paid for both ways")
 if row[0]=="garden_withdraw":return Ledger.t("They will wait for another trip.")
 return Ledger.caption(v.ship.store.frontier,row[2])
