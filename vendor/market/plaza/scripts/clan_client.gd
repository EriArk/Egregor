# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/avatar_client.gd"
signal snapshot(action:String, data:Dictionary)
signal rejected(code:String)
var action:=""

func start() -> void:
	app_id="org.traineros.bazaar"
	action="hello"
	connect_host()

func ask(op:String,args:={}) -> void:
	if action!="":return
	if not active:
		_fail("Connect your OctoFox account first")
		return
	action=op
	args.action=op
	_request("bazaar.clan",args)
	pending[str(serial)].deadline=Time.get_ticks_msec()+15000

func _packet(packet:Dictionary) -> void:
	if packet.has("event"):
		if packet.event in ["host.stopping","context.revoked"]:_fail("Sign in again to access your clan")
		return
	if not pending.erase(str(packet.get("id",""))):return
	var op:=action
	action=""
	if packet.has("error"):
		rejected.emit(str(packet.error.get("code","unavailable")))
		return
	var data:Dictionary=packet.get("result",{})
	if op=="hello":
		if data.get("capabilities",{}).get("bazaar.clan")!=1:
			_fail("Update OctoFox or Egregore for clan support")
		else:ask("status")
	elif data.has("clan"):snapshot.emit(op,data)
	else:_fail("Missing clan information")
