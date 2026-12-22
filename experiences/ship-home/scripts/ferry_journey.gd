# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A read-only estimate in regional time. Check every connection at the
## predicted arrival, not at the instant the ticket window was opened.
const Line=preload("public_line.gd")
const L=preload("game_language.gd")

static func t(text:String)->String:return L.t(text,"ferries")
static func clock(seconds:int)->String:return "%d:%02d"%[seconds/60,seconds%60]

static func notice(message:String)->String:
 var prefix:="Ticket issued · Pier "
 if message.begins_with(prefix):
  var amount:=message.get_slice(" · −",1).trim_suffix(" cr")
  var receipt:=t("Ticket issued · Pier %s")%message.trim_prefix(prefix).get_slice(" · ",0)
  if amount.is_valid_int():receipt+=" · −"+t("%d cr")%int(amount)
  return receipt
 if message.begins_with("Need ") and message.ends_with(" more credits."):
  var value:=message.get_slice(" ",1)
  if value.is_valid_int():return t("Need %d more credits.")%int(value)
 return t(message)

static func quote(origin:int,destination:int,now:int,plan:String)->Dictionary:
 if origin==destination or origin not in Line.PORTS or destination not in Line.PORTS:return {}
 var stops:=Line.path_between(origin,destination,plan if plan in Line.PLANS else "")
 if stops.size()<2:return {}
 var at:=now
 var legs:Array[Dictionary]=[]
 var waiting:=0
 for i in stops.size()-1:
  var line:=Line.route_at(stops,i)
  if line<0 or (line==Line.LINK and plan not in Line.PLANS):return {}
  var board:=at+Line.wait_at(stops[i],at,line,plan)
  var run:=Line.service(board,line,plan)
  var seats:int=Line.PLANS[plan].seats if line==Line.LINK else Line.CAPACITY
  # The current timetable protects seat 01. Do not assume a free seat
  # when a later service changes capacity or the boarding window.
  if not run.docked or run.origin!=stops[i] or run.dest!=stops[i+1] or run.riders>=seats:return {}
  var wait:int=run.leave-at
  waiting+=wait
  legs.append({"line":line,"run":run.number,"origin":stops[i],"dest":stops[i+1],"board":board,
   "leave":run.leave,"arrive":run.arrive,"wait":wait,"flight":run.arrive-run.leave,"free":seats-run.riders,"seats":seats})
  at=run.arrive
 return {"stops":stops,"legs":legs,"duration":at-now,"waiting":waiting,"fare":2*Line.FARE*legs.size(),"arrival":at}
