# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The receiver's private memory is local to this pilot. It is neither a public
## transmission nor a dispatch order. Only First Voyage owns its checkpoints.
const L=preload("game_language.gd")
const Issue=preload("ship_call/issue.gd")
const KEY:="return-flight/home"
const CHANNEL:=Issue.SOURCE
const TITLE:="Return flight"
const CHAPTER:="A new home"
const DAY:=Issue.DAY
var issue:=Issue.new()
var _pending:Dictionary={}
var _retry:=0
var _missing_call:=false
var coach
var ship:
 get:return coach.ship
var record:Dictionary={}
var quiet:=0.
var preview:=0.
var speaker:AudioStreamPlayer3D

func text(source:String)->String:
 if not ship.desktop_input:return source
 var line:=L.t(source,"return-flight")
 return L.t(source,"ship-call") if line==source else line

func _origin()->Dictionary:
 var pilot=ship.store.pilot
 return pilot.world.keel.issue_echo(pilot.actor) if pilot and pilot.world else {}

func _valid(data)->bool:
 if not Issue.valid(data,ship.store.pilot):return false
 var origin:=_origin()
 return origin.is_empty() or (data.at==origin.at and data.received==origin.received \
  and (origin.call.is_empty() or data.call==origin.call))

func reset(data)->void:
 silence()
 record={};quiet=0.;_retry=0;_missing_call=false
 if not _valid(_pending):_pending={}
 issue=Issue.new()
 if not _valid(data):return
 _pending={}
 record=data.duplicate()

func available()->bool:
 if coach==null or not issue.matches(ship,coach.pilot,coach.trip.progress.owner):return false
 return record.is_empty() or issue.owns(record)

func _printed_call(origin:Dictionary)->String:
 var original:String=origin.get("call","")
 return ship.store.pilot.card.callsign if original.is_empty() else original

func callsign()->String:
 if not available():return ""
 if not record.is_empty():return record.call
 if not _pending.is_empty() and issue.owns(_pending):return _pending.call
 return _printed_call(_origin())

func write(changes:Dictionary)->bool:
 if not available() or not ship.store.writable:return false
 if not record.is_empty():
  for key in changes:
   if key not in ["phase","heard","announced"]:return false
 var previous:=record
 var next:=record.merged(changes,true)
 if not _valid(next):return false
 record=next
 if not coach._save():
  record=previous
  return false
 return true

# Called immediately after a successful handover, even ashore or during a
# menu. A missed callback (sync, interruption) is recovered from the same act.
func on_handover()->bool:
 if not available():return false
 if not record.is_empty():return true
 if not issue.owns(_pending):
  # The yard commit can outlive both this callback and the training file.
  # Only an act without a printed call needs today's card.
  var origin:=_origin()
  _pending=issue.original(_printed_call(origin))
  if not _pending.is_empty() and not origin.is_empty():
   _pending.received=origin.received
   _pending.sent=origin.received+DAY
 if _pending.is_empty():
  if not _missing_call:ship.notify(text("Set your call sign at the dorm mirror to receive the recording."))
  _missing_call=true;_retry=Time.get_ticks_msec()+1000
  return false
 # Freeze the envelope before attempting I/O. A retry after a rename,
 # launch or rejected write must not change its time, address or call sign.
 if not write(_pending):
  _retry=Time.get_ticks_msec()+5000
  return false
 _pending={}
 return true

func capture()->bool:
 return on_handover()

func _passed()->bool:
 var decision:String=coach.trip.progress.decision
 return decision=="complete" or (decision=="unset" and coach.trip.has_passage())

func recover()->void:
 if Time.get_ticks_msec()<_retry:return
 if record.is_empty():
  on_handover()
 elif record.heard and record.phase!="complete" and available() and _passed():
  # Someone may reach Reed pier without ever enabling the guide.
  # Archive the heard recording only. This does not complete a voyage.
  if not write({"phase":"complete"}):_retry=Time.get_ticks_msec()+5000

func stamp(sent:bool)->String:
 return Time.get_datetime_string_from_unix_time(record.sent if sent else record.received,true).left(16)+" UTC"

func tab()->int:
 if not available() or record.is_empty():return -1
 var book=ship.menu.journal
 if record.phase=="complete":return book.HISTORY
 if record.phase in ["later","free"]:return book.LATER
 return book.ACTIVE

func open_receiver()->void:
 if ship.paused or not available() or ship._station()!=CHANNEL or not capture():return
 silence()
 ship._pause(true)
 ship.menu.open_journal()
 ship.menu.journal_from_desk=true
 var book=ship.menu.journal
 if book.tab!=tab():book.section(tab())
 book.select_job(KEY)

func heard()->bool:
 if not available() or record.is_empty():return false
 if record.phase=="complete":return true
 if _passed():return write({"heard":true,"phase":"complete"})
 if record.heard:return true
 return write({"heard":true,"phase":"active"})

func defer(free:bool)->bool:
 if record.is_empty() or record.phase=="complete":return false
 var guiding:bool=coach.voyage
 if not write({"phase":"free" if free else "later"}):return false
 if guiding:coach.stop()
 silence()
 return true

func follow(survey:=false)->bool:
 if not available() or record.is_empty() or not record.heard or record.phase=="complete":return false
 if _passed():return write({"phase":"complete"})
 if coach.lesson!="" and not coach.voyage:return false
 # The decision and its first checkpoint must survive or fail together.
 return coach.trip.start(survey)

func finish()->void:
 if available() and record.get("phase")=="active" and record.heard:
  record.phase="complete"
  record.finished_at=ship.flight.avionics.world.now
  record.outcome="survey" if coach.trip.progress.field_only else "voyage"

func silence()->void:
 if is_instance_valid(speaker):speaker.stop()
 if is_instance_valid(ship.studio.radio_light):ship.studio.radio_light.echo=false
 if preview>0.:coach.hide()
 preview=0.

func _calm()->bool:
 if not coach.trip.safe_deck() or coach._covered() or ship.foot.wheel:return false
 if coach.lesson!="" or ship.walker.is_moving or ship.message_time>0. or ship.speech.visible:return false
 if not coach.intro and coach.timer>0.:return false
 var a=ship.flight.avionics
 return ship.store.tracked_job=="" and a.route<0 and a.world.calls.download==null and ship.computer.freight.manifest().is_empty()

func tick(dt:float)->bool:
 if not available():
  if preview>0. or ship.studio.radio_light.echo:silence()
  quiet=0.
  return false
 var lamp=ship.studio.radio_light
 lamp.echo=record.get("phase")=="signal" and not record.get("heard",false)
 if not lamp.echo:
  if preview>0.:silence()
  quiet=0.
  return false
 if preview<=0. and record.announced:return false
 if not _calm():
  if preview>0.:silence()
  quiet=0.
  return false
 if preview<=0.:
  quiet+=dt
  if quiet<5.:return coach.intro
  quiet=0.
  if not write({"announced":true}):return false
  if coach.intro:coach.dismiss_intro()
  preview=8.
  lamp.echo=true
  if not is_instance_valid(speaker):
   speaker=AudioStreamPlayer3D.new()
   speaker.stream=preload("res://assets/audio/return-flight/call.ogg")
   speaker.bus=&"Effects";speaker.volume_db=-8.;speaker.unit_size=5.
   lamp.add_child(speaker)
  speaker.play()
 preview=maxf(0.,preview-dt)
 if preview<=0.:
  coach.hide();return false
 var fragment:=text("…if you can hear this…") if preview>5.8 else text("The receiver behind the helm")
 coach._hint("",fragment,text("A recording from tomorrow. Check the right side of the console or open Journal."))
 return true
