# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## A single SDK import in flight. Never attach a stale result to a viewport.
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
signal finished(model:Node3D)
var worker:=Thread.new()
var current:Dictionary={}
var requested:Dictionary={}
var prepared:Node3D
var profile_key:=""
var boarding:=false

func start(spec:Dictionary):
 requested=spec.duplicate(true)
 if not worker.is_started():_launch()

func _launch():
 current=requested
 if worker.start(Presenter.from_descriptor.bind(current))!=OK:
  current={};requested={}
  finished.emit(null)
 else:
  preload("res://assets/transit/transit.gd").guard_import(worker)
  set_process(true)

func cancel():
 requested={}
 if is_instance_valid(prepared):prepared.free()
 prepared=null

func _process(_dt:float):
 if not worker.is_started() or worker.is_alive():return
 set_process(false)
 var model:Node3D=worker.wait_to_finish()
 if current!=requested:
  if is_instance_valid(model):model.free()
  current={}
  if not requested.is_empty():_launch()
  elif boarding:queue_free()
  return
 if boarding:
  prepared=model
 else:
  requested={};current={}
  finished.emit(model)

func _exit_tree():
 cancel()
 if worker.is_started():
  var unused=worker.wait_to_finish()
  if is_instance_valid(unused):unused.free()

## The title transfers no login authority. The normal SDK appearance event
## must identify both the same account and the exact model before use.
static func board(display:Node,data:Dictionary):
 var spec:Dictionary=data.get("boardingModel",{})
 var identity:=str(data.get("settingsKey",""))
 if spec.is_empty() or identity.is_empty() or display.has_node("BoardingModel"):return
 var loadout:=new()
 loadout.name="BoardingModel"
 loadout.boarding=true;loadout.profile_key=identity
 display.add_child(loadout)
 loadout.start(spec)

func claim(descriptor:Dictionary) -> Node3D:
 if worker.is_started() and not worker.is_alive():_process(0.)
 var model:Node3D
 if profile_key==str(descriptor.get("profile","")).sha256_text() and is_instance_valid(prepared):
  var matches:=true
  for field in ["sha256","revision","rig","schema","format","glb","actions","eyeHeight"]:
   if descriptor.get(field)!=current.get(field):matches=false;break
  if matches:
   model=prepared;prepared=null
   model.profile_id=descriptor.profile
 retire()
 return model

func retire():
 cancel()
 # A discarded import must not stall the scene at the end of this frame.
 if not worker.is_started():queue_free()
