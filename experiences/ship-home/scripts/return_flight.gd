# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The receiver's private memory is local to this pilot. It is neither a public
## transmission nor a dispatch order. Only First Voyage owns its checkpoints.
const L=preload("game_language.gd")
const KEY:="return-flight/home"
const CHANNEL:="radio-scanner"
const TITLE:="Return flight"
const CHAPTER:="A new home"
const DAY:=86400
const PHASES:=["signal","later","free","active","complete"]
var coach
var ship:
 get:return coach.ship
var record:Dictionary={}
var quiet:=0.
var preview:=0.
var speaker:AudioStreamPlayer3D

func text(source:String)->String:
 return L.t(source,"return-flight") if ship.desktop_input else source

func reset(data)->void:
 silence()
 record={};quiet=0.
 if not data is Dictionary or data.get("version")!=1 or data.get("phase") not in PHASES:return
 if not data.get("received") is int or data.received<1 or data.received>253402214399:return
 if not data.get("call") is String or data.call.strip_edges()=="" or data.call.length()>64:return
 if not data.get("heard") is bool or (data.phase in ["active","complete"] and not data.heard):return
 record=data.duplicate()
 if record.phase=="active" and coach.trip.progress.decision=="complete":record.phase="complete"

func available()->bool:
 return coach!=null and coach.pilot!="" and coach.pilot==ship.profile and ship.store.owner==ship.profile and not ship.crew.bridge.guest and not ship.flight.remote_helm and not ship.crew.seat

func callsign()->String:
 var display=coach.display
 if display:
  var identity=display.get_meta(&"boarding_call",{})
  if identity.get("key")==coach.pilot.sha256_text():
   var name:=str(identity.get("name","")).strip_edges()
   if name!="":return name.left(24)
 # Ship Home need not have a desktop display or an active crew session.
 return ship.store.Fleet.MODELS[ship.store.model].title

func write(changes:Dictionary)->bool:
 if not available() or not ship.store.writable:return false
 var previous:=record
 record=record.merged(changes,true)
 if not coach._save():
  record=previous
  return false
 return true

func capture()->bool:
 if not available():return false
 if not record.is_empty():return true
 var world=ship.flight.avionics.world
 return write({"version":1,"phase":"signal","heard":false,"call":callsign(),
  "received":int(Time.get_unix_time_from_system()),"at":world.now,"berth":ship.flight.berth,
  "source":CHANNEL,"hull":ship.store.model})

func stamp(sent:bool)->String:
 return Time.get_datetime_string_from_unix_time(record.received+(DAY if sent else 0),true).left(16)+" UTC"

func tab()->int:
 if not available() or record.is_empty():return -1
 var book=ship.menu.journal
 if record.phase=="complete":return book.HISTORY
 if record.phase in ["later","free"]:return book.LATER
 return book.ACTIVE

func open_receiver()->void:
 if ship.paused or ship._station()!=CHANNEL or not capture():return
 silence()
 ship._pause(true)
 ship.menu.open_journal()
 ship.menu.journal_from_desk=true
 var book=ship.menu.journal
 if book.tab!=tab():book.section(tab())
 book.select_job(KEY)

func heard()->bool:
 if not available() or record.is_empty():return false
 if record.heard:return true
 if coach.trip.progress.decision=="complete":return write({"heard":true,"phase":"complete"})
 return write({"heard":true,"phase":"active"})

func defer(free:bool)->bool:
 if record.is_empty() or record.phase=="complete":return false
 var guiding:bool=coach.voyage and (record.phase=="active" or coach.lesson in ["walk","deck"])
 if not write({"phase":"free" if free else "later"}):return false
 if guiding:coach.stop()
 silence()
 return true

func follow()->bool:
 if not available() or record.is_empty() or not record.heard or record.phase=="complete":return false
 if coach.trip.progress.decision=="complete":return write({"phase":"complete"})
 if coach.lesson!="" and not coach.voyage:return false
 if not write({"phase":"active"}):return false
 coach.begin_voyage()
 return coach.voyage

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
 if not coach.trip.safe_deck() or ship.walker.helm_transfer.active or ship.foot.wheel:return false
 if coach.lesson!="" and not (coach.voyage and coach.lesson in ["walk","deck"]):return false
 if coach.voyage and ship.walker.is_moving:return false
 if not coach.intro and coach.timer>0.:return false
 var a=ship.flight.avionics
 return ship.store.tracked_job=="" and a.route<0 and a.world.calls.download==null and ship.computer.freight.manifest().is_empty()

func tick(dt:float)->bool:
 if not available():
  if preview>0. or ship.studio.radio_light.echo:silence()
  quiet=0.
  return false
 if record.get("phase")=="active" and coach.trip.progress.decision=="complete":
  # A later account reply can confirm the voyage without repeating it.
  finish();coach._save()
 var lamp=ship.studio.radio_light
 lamp.echo=record.get("phase")=="signal" and not record.get("heard",false)
 if not record.is_empty() and preview<=0.:return false
 if not _calm():
  if preview>0.:silence()
  quiet=0.
  return false
 if record.is_empty():
  quiet+=dt
  if quiet<5.:return coach.intro
  quiet=0.
  if not capture():return false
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
