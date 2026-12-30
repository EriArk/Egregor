# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The old note is the passenger's, the case is on the conductor's
## desk. Discovering a matching description doesn't move the parcel.
const Letters=preload("afterword.gd")
const Text=preload("lettering.gd")
const Case=preload("case_model.gd")
const Save=preload("../yard_work/desk.gd")
const Story=preload("correspondence.gd")
const ASK:="ors/lost"
const TAKE:="ors/carry"
const SEND:="ors/hand"
const PATH:="OrsGlassesCase"

static func offered(w)->bool:
 var note:Dictionary=w.record.clock_post
 return note.get("choice")=="private" and note.found.is_empty()

static func close(boat)->void:
 var thing=boat.get_node_or_null(PATH)
 if thing:
  thing.hide()
  boat.remove_child(thing)
  thing.queue_free()

static func show(boat,options:Dictionary)->Node3D:
 var next:=Story.collect(boat.home.flight.avionics.world)
 if next.is_empty():return null
 var carrying:bool=next.sent.is_empty()
 options.choices=[{"id":TAKE if carrying else SEND,"title":Letters.t("hand" if carrying else "return")}]
 options.height=0.
 # Local anchor. A portrait bound to this point inherits the scale and
 # pitch of the desk shot, while the parcel itself stays at real size.
 var thing:=Case.new()
 boat.add_child(thing)
 thing.position=Vector3(-.31,.901,-2.55)
 thing.rotation.y=-.22
 var mark:=Marker3D.new()
 mark.name="Cuff"
 thing.add_child(mark)
 mark.position=Case.FOCUS
 mark.rotation.x=-.46
 mark.scale=Vector3.ONE*.205
 return mark

static func accept(h,answer:String)->String:
 var w=h.flight.avionics.world
 var next:=Story.collect(w)
 if next.is_empty():return ""
 var aboard:bool=not next.sent.is_empty()
 # Crossing a pier while the question is open changes the action.
 if answer!=(SEND if aboard else TAKE):return Text.t("error")
 var before:Dictionary=w.record.clock_post
 w.record.clock_post=next
 if not h.store.writable or not Save.save_campaign(h):
  w.record.clock_post=before
  return Text.t("error")
 return Letters.t("taken" if aboard else "receipt")
