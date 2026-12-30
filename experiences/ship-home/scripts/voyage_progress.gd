# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The optional guide has one cursor in the captain's existing training file.
## The Academy owns certification and account sync. This is never a dispatch.
const Issue=preload("ship_call/issue.gd")
const FORMAT:=1
# Stable indices are shared by the lesson card, Training poster and journal.
# The deck and flight drills are already covered by the trial.
const STAGES:=["walk","deck","booking","chart","flight","approach","receipt","shore","scanner","sample","hold","finish"]
const STEPS:=[3,2,4,1,4,3,4,1,4,3,3,1]
var coach
var chapter:="booking"
var step:=0
var decision:="unset"
var field_only:=false
var owner:=""
var _retry:=0

func setup(guide) -> void:
 coach=guide

func snapshot() -> Dictionary:
 return {"format":FORMAT,"owner":owner,"chapter":chapter,"decision":decision,"step":step,"field_only":field_only}

func _valid(state:String,id:String,n:int,explore:bool) -> bool:
 if state not in ["started","complete"] or (state=="complete" and id!="finish"):return false
 if id not in STAGES or id in ["walk","deck","flight"] or (explore and id in ["booking","receipt"]):return false
 return n>=0 and n<STEPS[STAGES.find(id)]

func reset(data:Dictionary) -> void:
 chapter="booking";step=0;decision="unset";field_only=false;_retry=0
 var pilot=coach.ship.store.pilot
 owner=Issue.owner_key(pilot)
 if not pilot or not pilot.course.graduated or data.get("owner")!=owner or data.get("format")!=FORMAT:return
 if not data.get("chapter") is String or not data.get("decision") is String:return
 if not data.get("step") is int or not data.get("field_only") is bool:return
 if not _valid(data.decision,data.chapter,data.step,data.field_only):return
 decision=data.decision;chapter=data.chapter;step=data.step;field_only=data.field_only

func mark(state:String,id:="booking",n:=0,explore:=false,choice:=false) -> bool:
 var trip=coach.trip
 if not trip.story.available() or trip.story.record.get("owner")!=owner:return false
 if not _valid(state,id,n,explore):return false
 if id=="finish" and not trip.verified(explore):return false
 var previous:=snapshot()
 var recording:Dictionary
 if state=="complete":
  if decision!="started" or chapter!="finish" or explore!=field_only or not trip.ready_to_file():return false
  recording=trip.story.record
  trip.story.record=recording.duplicate()
  trip.story.finish()
 decision=state;chapter=id;step=n;field_only=explore
 if coach._save():
  _retry=0
  return true
 # Retry earned progress locally. Never advertise a choice or a completed
 # report before the atomic write of both the guide and the recording.
 if choice or state=="complete":
  if state=="complete":trip.story.record=recording
  decision=previous.decision;chapter=previous.chapter;step=previous.step;field_only=previous.field_only
 else:_retry=Time.get_ticks_msec()+5000
 return false

func poll() -> void:
 if _retry<=0 or Time.get_ticks_msec()<_retry:return
 if coach.trip.story.available() and coach.trip.story.record.get("owner")==owner:
  _retry=0 if coach._save() else Time.get_ticks_msec()+5000
