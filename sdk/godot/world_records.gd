# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bounded star transport. Links are scoped to one instance and host generation.
signal received(peer: String, payload: Dictionary)
signal offer_ready
var links := {}
var host := ""
var visit := ""
var scope := ""
var retry_at := {}

static func runtime() -> PackedStringArray:
	var base:=OS.get_environment("XDG_DATA_HOME")
	if base.is_empty():base=OS.get_environment("HOME").path_join(".local/share")
	# Standalone packages own a relocatable runtime, also on clean Windows.
	if OS.has_environment("EGREGORE_TITLE") and not OS.has_environment("TRAINEROS_RECORD_HELPER") and not OS.has_environment("TRAINEROS_RECORD_PYTHON"):
		var pack:=ProjectSettings.globalize_path("res://").path_join("../records").simplify_path()
		var engine:=pack.path_join("python.exe" if OS.get_name()=="Windows" else "python3")
		if FileAccess.file_exists(engine):return [engine,pack.path_join("secure-channel.py")]
	var directory:=base.path_join("TrainerOS/platform/records")
	if not FileAccess.file_exists(directory.path_join("secure-channel.py")):
		directory=base.path_join("TrainerOS/emulators/melonds-netplay/transport")
	var executable:=OS.get_environment("TRAINEROS_RECORD_PYTHON")
	var helper:=OS.get_environment("TRAINEROS_RECORD_HELPER")
	if executable.is_empty():executable=directory.path_join("venv/bin/python")
	if helper.is_empty():helper=directory.path_join("secure-channel.py")
	return [executable,helper]

static func _usable(paths:PackedStringArray) -> bool:
	if not FileAccess.file_exists(paths[0]) or not FileAccess.file_exists(paths[1]):return false
	if OS.get_name()!="Linux":return true
	# A copied runtime may have lost all execute bits. Do not reserve a seat for it.
	var execute:=FileAccess.UNIX_EXECUTE_OWNER | FileAccess.UNIX_EXECUTE_GROUP | FileAccess.UNIX_EXECUTE_OTHER
	return (FileAccess.get_unix_permissions(paths[0]) & execute)!=0

static func available() -> bool:
	return _usable(runtime())

func clear() -> void:
	for peer in links.keys():drop(peer)
	retry_at.clear()

func drop(peer: String) -> void:
	if links.has(peer):
		var io:Dictionary=links[peer].io
		io.stdio.close()
		io.stderr.close()
		if OS.is_process_running(int(io.pid)):OS.kill(int(io.pid))
		links.erase(peer)
		retry_at[peer]=Time.get_ticks_msec()+1500

func connect_peer(peer: String, code: String) -> void:
	if Time.get_ticks_msec()<int(retry_at.get(peer,0)):return
	var paths:=runtime()
	var executable:=paths[0]
	var helper:=paths[1]
	if not _usable(paths):return
	var address:=OS.get_environment("TRAINEROS_ISLAND_NEARBY")
	if host!=visit and code.begins_with("near:") and address.is_empty():return
	var io:=OS.execute_with_pipe(executable,["-I","-B",helper],false)
	if io.is_empty():return
	links[peer]={"io":io,"buffer":"","code":code,"connected":false,"credit":0,"sent_at":[],"latency":0,"activity":Time.get_ticks_msec()}
	var guest:=peer if host==visit else visit
	var config:Dictionary={"host":host==visit,"identity":(scope+"/"+host+"/"+guest).sha256_text()}
	if (host==visit and not address.is_empty()) or code.begins_with("near:"):
		config.mode="nearby";config.address=address
		if host!=visit:
			var parts:=code.split(":")
			if parts.size()!=4:drop(peer);return
			config.port=int(parts[1]);config.fingerprint=parts[2];config.token=parts[3]
	elif host!=visit:config.code=code
	write(peer,config)

func write(peer: String, value: Dictionary) -> void:
	var pipe:FileAccess=links[peer].io.stdio
	if not pipe.store_buffer((JSON.stringify(value)+"\n").to_utf8_buffer()):drop(peer)

func send(peer:String, encoded:String, defer_once:=false) -> bool:
	if not links.has(peer) or not links[peer].connected:return false
	var link:Dictionary=links[peer]
	if link.credit>=3:
		# A changed manifest gets one turn when the next ack arrives. Never
		# enqueue poses or commands. Dropping the link discards this slot.
		if not defer_once or link.has("deferred"):return false
		link.deferred=encoded
		return true
	link.credit+=1
	link.sent_at.append(Time.get_ticks_msec())
	write(peer,{"send":encoded})
	return links.has(peer)

func _ack(peer:String,link:Dictionary) -> void:
	link.credit=maxi(0,int(link.credit)-1)
	if not link.sent_at.is_empty():
		var delay:=Time.get_ticks_msec()-int(link.sent_at.pop_front())
		link.latency=delay if link.latency==0 else roundi(lerpf(link.latency,delay,.2))
	if link.has("deferred"):
		var encoded:String=link.deferred
		link.erase("deferred")
		send(peer,encoded)

func pump(peer: String) -> void:
	var link:Dictionary=links[peer]
	var pipe:FileAccess=link.io.stdio
	# The worker allows 45 s for admission. Keep the live-channel watchdog separate.
	var timeout_ms:=30000 if link.connected else 46000
	if not OS.is_process_running(int(link.io.pid)) or Time.get_ticks_msec()-link.activity>timeout_ms:
		drop(peer);return
	var count:=mini(24576,pipe.get_length())
	if count<=0:return
	link.activity=Time.get_ticks_msec()
	link.buffer+=pipe.get_buffer(count).get_string_from_utf8()
	if link.buffer.length()>65536:drop(peer);return
	var lines:PackedStringArray=link.buffer.split("\n")
	link.buffer=lines[lines.size()-1]
	for i in lines.size()-1:
		var msg=JSON.parse_string(lines[i])
		if not msg is Dictionary:drop(peer);return
		match msg.get("event"):
			"ready":
				if host==visit:
					var ep=msg.get("endpoint")
					if ep is Dictionary:link.code="near:%d:%s:%s"%[int(ep.port),ep.fingerprint,ep.token]
					elif msg.get("code") is String:link.code=msg.code
					offer_ready.emit()
			"connected":link.connected=true
			"ack":_ack(peer,link)
			"data":
				var payload=JSON.parse_string(Marshalls.base64_to_raw(str(msg.get("data",""))).get_string_from_utf8())
				if payload is Dictionary:received.emit(peer,payload)
				write(peer,{"consume":int(msg.sequence)})
			"error","closed":drop(peer);return
		if not links.has(peer):return
