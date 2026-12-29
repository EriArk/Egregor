# SPDX-License-Identifier: GPL-3.0-or-later
extends "avatar_client.gd"
## One authenticated SDK connection per game. Discovery carries no gameplay.
## Game callbacks validate numeric poses and bounded, non-economic snapshots.
const Records = preload("world_records.gd")
const MODES := ["Public", "Friends", "Solo"]
const INTERVAL_MS := 4000
const SILENCE_MS := 3200
var records := Records.new()
var capture_pose: Callable
var valid_pose: Callable
## Optional cosmetic data never blocks the world checkpoint or changes a pose.
var capture_visual: Callable
var valid_visual: Callable
var visuals := {}
var capture_world: Callable
var restore_world: Callable
## Only Egregore regions supply this callback. No gameplay data goes to matchmaking.
var can_encounter: Callable
var _encounter_at := 0
var members := {}
var poses := {}
var last_seen := {}
var visit := ""
var host := ""
var instance := ""
var generation := ""
var checkpoint := 0
var status := "Solo"
var world := ""
var visibility := ""
var desired := []
var legacy := false
var admitted := false
var releasing := false
var retry := 0
var heartbeat_at := 0
var lease_until := 0
var frame_at := 0
var last_snapshot := 0
var leaving_sent:=false
var account := ""
var linked := false
signal generation_ended
signal invitation_result(reason:String)
var _join_ticket:=""
var _joining:=false

func request_seat(ticket:String,region:String,policy:String)->bool:
	if not active or not admitted or legacy or releasing or ticket.is_empty() or _join_ticket:return false
	if world!=region or visibility!=policy:return false
	_join_ticket=ticket
	heartbeat_at=0
	return true

func _resolve_ticket(reason:String):
	if _join_ticket.is_empty():return
	_join_ticket="";_joining=false
	invitation_result.emit(reason)


func _init() -> void:
	app_id="org.octofox.world"
	records.received.connect(_receive)
	records.offer_ready.connect(func():heartbeat_at=0)
	unavailable.connect(_lost)

static func uuid() -> String:
	var bytes:=Crypto.new().generate_random_bytes(16)
	bytes[6]=(bytes[6]&15)|64
	bytes[8]=(bytes[8]&63)|128
	var hex:=bytes.hex_encode()
	return "%s-%s-%s-%s-%s"%[hex.left(8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]

static func numbers(value: Variant, count:int, limit:float) -> bool:
	if not value is Array or value.size()!=count:return false
	for n in value:
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(n)) or absf(n)>limit:return false
	return true

func is_host() -> bool:
	return not host.is_empty() and host==visit

func select_world(key:String, mode:String, path:="", owner:="") -> void:
	var request:Array=[] if key.is_empty() or mode not in ["Public","Friends"] else [key,mode.to_lower(),path,owner]
	if desired==request:return
	desired=request
	_reset_links()
	if active and not world.is_empty() and admitted:
		releasing=true
		heartbeat_at=0
	else:_switch()

func _switch() -> void:
	disconnect_host()
	_reset_links()
	releasing=false
	admitted=false
	legacy=false
	world=""
	retry=0
	if desired.is_empty():
		status="Solo"
		return
	world=desired[0]
	visibility=desired[1]
	endpoint_override=desired[2]
	account=desired[3]
	visit=uuid()
	_encounter_at=Time.get_ticks_msec()+30000
	status="Connecting"

func _reset_links() -> void:
	var had_generation:=not generation.is_empty()
	_resolve_ticket("world_changed")
	records.clear()
	host="";instance="";generation="";checkpoint=0;last_snapshot=0
	poses.clear();visuals.clear();members.clear();last_seen.clear()
	linked=false
	if had_generation:generation_ended.emit()

func _lost(reason:String) -> void:
	if releasing:
		_switch()
		return
	_reset_links()
	admitted=false
	status="Offline"
	if reason=="visit_in_use":status="Other device"
	if reason in ["unauthorized","sign_in_required","identity_changed"]:status="Sign in"
	if reason in ["bazaar_access_denied","bazaar_not_found"]:status="Access denied"
	if reason in ["unsupported_method","world_unavailable","unsupported_bazaar_read"]:status="Update required"
	retry=Time.get_ticks_msec()+6000

func _packet(packet:Dictionary) -> void:
	if packet.has("event"):
		if packet.event in ["context.revoked","host.stopping"]:_fail("account_changed")
		return
	var id:String=packet.get("id","")
	if not pending.has(id):_fail("Unexpected reply");return
	var method:String=pending[id].method
	pending.erase(id)
	if packet.has("error"):
		var problem:=str(packet.error.get("code","offline"))
		if _joining and problem in ["world_full","world_changed","friends_only","invite_expired","invalid_request","unsupported_bazaar_read"]:
			_resolve_ticket(problem);heartbeat_at=0;return
		_fail(problem);return
	var result:Variant=packet.get("result")
	if not result is Dictionary:_fail("Invalid reply");return
	if method=="hello":
		var caps:Dictionary=result.get("capabilities",{})
		legacy=caps.get("world.visit")!=1
		if legacy and (world!="bazaar.mika-island" or visibility!="public" or caps.get("bazaar.counter")!=1):
			_fail("world_unavailable");return
		admitted=true
		heartbeat_at=0
	elif releasing:
		if leaving_sent:_switch()
	elif not account.is_empty() and result.get("player_id")!=account:
		_fail("account_changed")
	else:
		if _joining:_resolve_ticket("" if result.get("joined",false)==true else "world_changed")
		_roster(result)

func _priority() -> int:
	# A checkpoint is always more important than a faster prospective host.
	var rank:=clampi(OS.get_processor_count()/4,0,3)
	if OS.get_name()=="Linux":
		var batteries:=DirAccess.open("/sys/class/power_supply")
		if batteries:
			for name in batteries.get_directories():
				var path:=batteries.get_current_dir().path_join(name).path_join("status")
				var status_file:=FileAccess.open(path,FileAccess.READ) if FileAccess.file_exists(path) else null
				if status_file and status_file.get_line().strip_edges()=="Discharging":
					rank=mini(rank,1)
	if records.links.has(host) and records.links[host].latency>200:rank=maxi(0,rank-1)
	return rank

func _heartbeat(now:int) -> void:
	var offers:=[]
	if is_host():
		for peer in records.links:
			var code:String=records.links[peer].code
			if not code.is_empty() and not records.links[peer].connected:offers.append({"guest":peer,"code":code})
	var body:={"visit":visit,"leave":releasing,"offers":offers}
	if not legacy:
		body.merge({"protocol":1,"world":world,"visibility":visibility,"generation":generation,
			"checkpoint":checkpoint,"priority":_priority()})
	_joining=not releasing and not _join_ticket.is_empty()
	if _joining:
		body["join"]=_join_ticket
		body.erase("offers")
	elif not legacy and not releasing and visibility=="public" and world.begins_with("egregore.") and can_encounter.is_valid():
		if not is_host() or members.size()!=1 or not records.links.is_empty():
			_encounter_at=now+30000
		elif now>=_encounter_at and can_encounter.call():
			body["encounter"]=true
			_encounter_at=now+30000
	leaving_sent=releasing
	_request("bazaar.visit" if legacy else "world.visit",body)
	heartbeat_at=now+(3000 if legacy else INTERVAL_MS)

func _roster(reply:Dictionary) -> void:
	var next_host:=str(reply.get("host",""))
	var room:=str(reply.get("instance",reply.get("bazaar_id","")))
	var epoch:=str(reply.get("generation",next_host))
	var roster:={}
	for seat in reply.get("members",[]):
		roster[str(seat.visit_id)]=str(seat.display_name).left(48)
	if not roster.has(visit) or not roster.has(next_host) or room.is_empty() or epoch.is_empty():
		_fail("Invalid membership");return
	if host!=next_host or generation!=epoch or instance!=room:
		_reset_links()
		host=next_host;instance=room;generation=epoch
		records.host=host;records.visit=visit
		records.scope="island/"+room if legacy else "world/v1/"+world+"/"+room+"/"+epoch
	members=roster
	for peer in records.retry_at.keys():
		if not members.has(peer):records.retry_at.erase(peer)
	lease_until=Time.get_ticks_msec()+17000
	for peer in records.links.keys():
		if not members.has(peer):records.drop(peer)
	for peer in poses.keys():
		if not members.has(peer):poses.erase(peer);visuals.erase(peer);last_seen.erase(peer)
	if is_host():
		for peer in members:
			if peer!=visit and not records.links.has(peer):records.connect_peer(peer,"")
	elif reply.get("code") is String:
		if records.links.has(host) and records.links[host].code!=reply.code:
			records.drop(host)
			records.retry_at.erase(host)
		if not records.links.has(host):records.connect_peer(host,reply.code)

func _receive(peer:String, packet:Dictionary) -> void:
	if releasing or not members.has(peer) or peer==visit:return
	if not legacy and packet.get("epoch")!=generation:return
	var now:=Time.get_ticks_msec()
	if is_host():
		# Assign the sender from the authenticated channel. A guest can never
		# supply a roster, other players' poses, or the shared simulation.
		if valid_pose.call(packet.get("pose")):
			poses[peer]=packet.pose
			_read_visual(peer,packet.get("visual"))
			last_seen[peer]=now
		return
	if peer!=host or not packet.get("poses") is Dictionary:return
	if not legacy:
		var serial_no:Variant=packet.get("seq")
		if not numbers([serial_no],1,2147483647) or int(serial_no)<=checkpoint:return
		if not packet.get("state") is Dictionary or not restore_world.call(packet.state):return
		checkpoint=int(serial_no)
	last_snapshot=now
	var frames=packet.get("visuals",{})
	for id in packet.poses:
		if id!=visit and members.has(id) and valid_pose.call(packet.poses[id]):
			poses[id]=packet.poses[id]
			_read_visual(id,frames.get(id) if frames is Dictionary else null)
			last_seen[id]=now

func _read_visual(id:String, frame:Variant) -> void:
	if not valid_visual.is_valid():return
	if frame!=null and valid_visual.call(frame):visuals[id]=frame
	else:visuals.erase(id)

func _broadcast() -> void:
	var own:Variant=capture_pose.call()
	if not valid_pose.call(own):return
	var packet:={"pose":own}
	if is_host():
		var bundle:=poses.duplicate()
		bundle[visit]=own
		packet={"poses":bundle}
		if not legacy:
			checkpoint+=1
			packet.seq=checkpoint
			packet.state=capture_world.call()
	if not legacy:packet.epoch=generation
	if capture_visual.is_valid() and not legacy:
		var visual:Variant=capture_visual.call()
		if is_host():
			var frames=visuals.duplicate()
			if visual!=null:frames[visit]=visual
			if not frames.is_empty():packet.visuals=frames
		elif visual!=null:packet.visual=visual
	var raw:=JSON.stringify(packet).to_utf8_buffer()
	if raw.size()>8192 and (packet.erase("visuals") or packet.erase("visual")):
		raw=JSON.stringify(packet).to_utf8_buffer()
	if raw.size()>8192:return
	var encoded:=Marshalls.raw_to_base64(raw)
	for peer in records.links.keys():records.send(peer,encoded)

func _process(delta:float) -> void:
	if world.is_empty():return
	var now:=Time.get_ticks_msec()
	if not active:
		if now<retry:return
		if not Records.available():
			status="Transport missing";retry=now+15000;return
		connect_host()
	super._process(delta)
	if not active or not admitted:return
	if pending.is_empty() and now>=heartbeat_at:_heartbeat(now)
	if releasing or host.is_empty():return
	if now>lease_until:_fail("Lease expired");return
	for peer in records.links.keys():records.pump(peer)
	for peer in last_seen.keys():
		if now-int(last_seen[peer])>SILENCE_MS:
			last_seen.erase(peer);poses.erase(peer);visuals.erase(peer)
	linked=is_host() or (last_snapshot>0 and now-last_snapshot<=SILENCE_MS)
	status=("Hosting" if is_host() else "Connected") if linked else "Joining"
	if is_host() and members.size()>1 and poses.is_empty():status="Waiting for peers"
	if now>=frame_at and not records.links.is_empty():
		frame_at=now+125
		_broadcast()

func shutdown() -> void:
	select_world("","Solo")
	var until:=Time.get_ticks_msec()+1200
	while releasing and is_inside_tree() and Time.get_ticks_msec()<until:
		await get_tree().process_frame
	disconnect_host()
	_reset_links()
	world=""

func _exit_tree() -> void:
	records.clear()
	super._exit_tree()
