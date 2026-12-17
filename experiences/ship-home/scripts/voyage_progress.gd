# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Saved separately from certificates. No port, wallet, cargo or course is replicated here.
const COURSE:=2
const STAGES:=["walk","deck","booking","chart","flight","approach","receipt","shore","scanner","sample","hold","finish"]
const STEPS:=[3,2,4,1,4,3,4,1,4,3,3,1]
var coach
var host
var chapter:="walk"
var step:=0
var decision:="unset"
var field_only:=false
var version:=0
var dirty:=false
var welcome:="manual"
var account:=""
var ticket:=""
var sent:Dictionary={}
var fetched:=false
var retry:=0

func setup(owner,client) -> void:
 coach=owner;host=client
 host.dispatch_reply.connect(_reply)

func snapshot() -> Dictionary:
 return {"course":COURSE,"version":version,"chapter":chapter,"decision":decision,"step":step,"field_only":field_only}

func _apply(data:Dictionary) -> void:
 if int(data.get("course",0))!=COURSE or data.get("chapter") not in STAGES:return
 if data.get("decision") not in ["later","skip","started","complete"]:return
 decision=data.decision;chapter=data.chapter
 step=clampi(int(data.get("step",0)),0,STEPS[STAGES.find(chapter)]-1)
 field_only=data.get("field_only")==true
 version=maxi(0,int(data.get("version",0)))

func reset(data:Dictionary) -> void:
 ticket="";sent={};account="";welcome="manual";retry=0;fetched=false
 chapter="walk";step=0;version=0;decision="unset";field_only=false
 _apply(data)
 dirty=decision!="unset" and data.get("dirty")==true

func mark(state:String,id:="walk",n:=0,explore:=false) -> void:
 if coach.pilot=="" or coach.pilot!=coach.ship.profile:return
 decision=state;chapter=id;step=n;field_only=explore
 welcome="manual";dirty=true
 coach._save()

func poll() -> void:
 if not host.voyage_capable or not host.boarding_authorized or host.profile_id!=coach.pilot or host.dispatch_player=="":
  ticket="";account="";fetched=false;welcome="manual";return
 if account!=host.dispatch_player:
  account=host.dispatch_player;ticket="";fetched=false;welcome="manual";retry=0
 if not ticket.is_empty() or (fetched and not dirty) or Time.get_ticks_msec()<retry:return
 # Coalesce step changes. A pilot may start playing before the initial read returns.
 sent=snapshot() if fetched else {}
 var args:=sent.duplicate()
 args.expected_player_id=account
 ticket=host.send_dispatch("voyage",args)

func _reply(id:String,method:String,data:Dictionary,issue:String) -> void:
 if method!="voyage" or ticket=="" or id!=ticket:return
 ticket=""
 if coach.ship.profile!=coach.pilot or host.profile_id!=coach.pilot or host.dispatch_player!=account:return
 if issue!="" or data.get("player_id")!=account or int(data.get("course",0))!=COURSE:
  fetched=false
  retry=Time.get_ticks_msec()+(500 if issue=="voyage_changed" else 60000)
  return
 var remote:=int(data.get("version",-1))
 if remote<version:
  retry=Time.get_ticks_msec()+60000;return
 fetched=true
 if not sent.is_empty():
  dirty=sent!=snapshot()
  version=remote
 elif remote>version:
  # Another device advanced. Never replace an active hint or submit an older
  # checkpoint over it. Re-enter from Training to continue from the new point.
  var recovered:=snapshot()
  recovered.version=remote
  var same:bool=recovered.keys().all(func(key):return recovered[key]==data.get(key))
  if coach.voyage and not same:
   coach.stop()
   coach.ship.notify("Voyage updated on another device. Resume in Training.")
  if not same:coach.trip.clear_receipts()
  _apply(data);dirty=false;welcome="manual"
 elif remote==0 and decision=="unset" and data.get("welcome") in ["new","returning"]:
  welcome=data.welcome
 coach._save()
