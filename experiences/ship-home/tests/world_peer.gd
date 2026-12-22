# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Invoked by services/backend/tests/world_peer_rehearsal.py on loopback only.
const Session = preload("res://addons/avatar/world_session.gd")
var session:=Session.new()
var seat:=int(OS.get_environment("WORLD_SEAT"))
var step:=0
var joined:=false
var next:=0
var former:=""
var label:=""

func _initialize() -> void:
	root.add_child(session)
	session.capture_pose=func():return [seat,step]
	session.valid_pose=func(value):return Session.numbers(value,2,100000)
	session.capture_world=func():return {"step":step}
	session.restore_world=accept_snapshot
	session.select_world("egregore.0","Public")

func accept_snapshot(snapshot:Dictionary) -> bool:
	if not Session.numbers([snapshot.get("step")],1,100000):return false
	step=int(snapshot.step)
	return true

func _process(_delta:float) -> bool:
	var now:=Time.get_ticks_msec()
	if now>65000:
		printerr("Peer timeout ",seat," ",session.status," poses=",session.poses.size())
		quit(2);return false
	if now<next:return false
	next=now+100
	if session.is_host():step+=1
	var state:="%s %d %d"%[session.status,session.members.size(),session.poses.size()]
	if state!=label:
		print(seat," ",state," step=",step)
		label=state
	if not joined and session.poses.size()==2 and step>5:
		joined=true
		former=session.generation
		print("ALL_JOINED")
	if joined and session.generation!=former and session.members.size()==2 and session.poses.size()==1 and step>5:
		print("TRANSFERRED ",session.is_host())
		joined=false
	if FileAccess.file_exists(OS.get_environment("WORLD_STOP")):
		next=999999
		close.call_deferred()
	return false

func close() -> void:
	await session.shutdown()
	quit(0)
