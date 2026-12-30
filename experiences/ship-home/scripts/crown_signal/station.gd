# SPDX-License-Identifier: GPL-3.0-or-later
extends "recorder.gd"
## The reel belongs to the expedition. The captain keeps a reading, not
## the machine. Nox walks the bridges and needn't be on duty to use it.
const Words=preload("words.gd")
const Reading=Words.Reading
const Reel=preload("reel.gd")
const Owner=preload("../supper/receipt.gd")
const Save=preload("../yard_work/desk.gd")
const ACTION:="crown_recorder"
const STATION:="crown/watch"
const NOX:="crown/nox"
const RANGER:=2

var _reel:=Reel.new()
var _player:AudioStreamPlayer
var _home
var _transport:=0.
var _reading_light:OmniLight3D


func _ready()->void:
	set_process(false)
	_reading_light=OmniLight3D.new()
	_reading_light.position=Vector3(.24,1.78,.98)
	_reading_light.omni_range=2.2
	_reading_light.light_color=Color("ffdfac")
	_reading_light.light_specular=.18
	_reading_light.light_energy=1.42
	_reading_light.visible=false
	add_child(_reading_light)


func _stop()->void:
	if is_instance_valid(_player):_player.stop()
	set_process(false)
	update_signal(_transport,0.,0.,false)
	_home=null


func _process(dt:float)->void:
	if not is_instance_valid(_home) or _home.closing or not _home.speech.visible \
			or _home.speech.actor!=get_node("Face") or not is_visible_in_tree():
		_stop()
		return
	# A disabled audio driver stays silent for its whole lifetime. Only
	# real pauses should freeze the visual transport in that case.
	var audio:bool=_home.sound.enabled
	var hold:bool=_home.paused or _home.suspended_for_focus or (audio and _home.sound.silent)
	if _player.stream_paused!=hold:_player.stream_paused=hold
	if hold:return
	if (audio and not _player.playing) or _transport>=_reel.duration:
		_stop()
		return
	# The needles are driven by the decoded stereo peaks, including
	# when the listener has muted the Effects bus or is using mono.
	var t:=_player.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
	if not audio:t=_transport+dt
	_transport=clampf(t,_transport,_reel.duration)
	var m:=_reel.meters(_transport)
	update_signal(_transport,m.x,m.y,true)


func _run(h)->void:
	if not _player:
		_player=AudioStreamPlayer.new()
		_player.bus=&"Effects"
		_player.volume_db=-3.
		add_child(_player)
	_home=h
	_transport=0.
	_player.stream=_reel.stream
	_player.stream_paused=false
	_player.play()
	set_process(true)


func _alive(h,stamp:Dictionary)->bool:
	if not is_instance_valid(h) or not h.outside or not Owner.owner(h):return false
	return h.profile==stamp.profile and h.store.pilot.get_instance_id()==stamp.owner \
		and h.passage_site()==Reading.PORT and is_inside_tree() and is_visible_in_tree() \
		and h.store.pilot.world==h.flight.avionics.world and h.flight.lodge.recorder==self


func _bind(h)->Dictionary:
	return {"profile":h.profile,"owner":h.store.pilot.get_instance_id()}


func ranger(h,member:Node3D)->bool:
	if not Owner.owner(h) or h.flight.avionics.world.record.waiting_room.is_empty():return false
	var stamp:=_bind(h)
	if not _alive(h,stamp):return false
	return h.speech.begin(NOX,Words.t("name"),[Words.t("hello")],member,{
		"choices":[_choice("ask"),_choice("petals")],
		"alive":_alive.bind(h,stamp),"done":_reply.bind(h,stamp,member)})


func _reply(answer:String,h,stamp:Dictionary,member:Node3D)->void:
	if answer=="" or not _alive(h,stamp) or not is_instance_valid(member):return
	if answer=="petals":
		member.chat(h,"ranger",RANGER)
	elif answer=="ask":
		var again:bool=not h.flight.avionics.world.record.watch_reel.is_empty()
		var pages:=[Words.t("after")] if again else [Words.t("why"),Words.t("walk")]
		h.speech.begin(NOX,Words.t("name"),pages,member,{"alive":_alive.bind(h,stamp)})


func _choice(key:String)->Dictionary:
	return {"id":key,"title":Words.t(key)}


func listen(h)->void:
	if h.speech.visible or not Owner.owner(h):return
	var stamp:=_bind(h)
	if not _alive(h,stamp):return
	var book=h.flight.avionics.world.record
	h.walker.acknowledge(get_node("Face").global_position)
	if book.waiting_room.is_empty():
		_tell(h,stamp,"plain")
		return
	var saved:Dictionary=book.watch_reel
	stamp.reference=saved.reference if not saved.is_empty() else Reading.calibration(h)
	stamp.room=book.waiting_room.at
	if not saved.is_empty():_tell(h,stamp,"repeat")
	elif stamp.reference=="":_tell(h,stamp,"delay")
	else:_tell(h,stamp,"lens" if stamp.reference==Reading.LAMPS else "tess")


func _tell(h,stamp:Dictionary,part:String)->void:
	var opts:={"alive":_alive.bind(h,stamp),"done":_finish.bind(h,stamp,part),
		"height":0.,"range":3.2,"blocked":true,"shop_front":global_basis.z}
	var lines:Array=[]
	match part:
		"plain","finder":lines=[Words.t(part)]
		"delay":
			lines=[Words.t(part)]
			opts.choices=[_choice("direction")]
		"lens","tess":
			lines=[Words.t(part)]
			opts.choices=[_choice("play")]
		"repeat":
			lines=[Words.t("label")]
			opts.choices=[_choice("again"),_choice("recall")]
		"tape":
			if not _reel.build() or not Reading.plausible(_reel.control_ms,_reel.lead_ms-_reel.control_ms):
				h.notify(Words.t("off"))
				return
			lines=[Words.t("label")]
			opts.choices=[_choice("compare"),_choice("again")]
		"result":
			var note:Dictionary=h.flight.avionics.world.record.watch_reel
			if note.is_empty():return
			lines=[Words.t("zero"),Words.t("gap")%note.lead_ms,Words.t("rue")]
		_:return
	if h.speech.begin(STATION,Words.t("gear"),lines,get_node("Face"),opts):
		_reading_light.visible=true
		if part=="tape":
			# This line is the printed channel legend, not speech. Both
			# sides must be legible before the first mechanical strike.
			if not h.speech.page.full():h.speech.page.consume(h.preferences.values)
			_run(h)


func _finish(answer:String,h,stamp:Dictionary,part:String)->void:
	_reading_light.visible=false
	if part=="tape":_stop()
	if answer.is_empty() or not _alive(h,stamp):return
	match answer:
		"direction":_tell(h,stamp,"finder")
		"play","again":_tell(h,stamp,"tape")
		"recall":_tell(h,stamp,"result")
		"compare":
			if part!="tape" or not _remember(h,stamp):
				h.notify(Words.t("failed"))
				return
			_tell(h,stamp,"result")


func _remember(h,stamp:Dictionary)->bool:
	var w=h.flight.avionics.world
	var book=w.record
	if not book.watch_reel.is_empty():return true
	if not _reel.stream or not h.store.writable or book.waiting_room.get("at")!=stamp.room:return false
	var note:={"at":w.now,"reference":stamp.reference,"control_ms":_reel.control_ms,
		"lead_ms":_reel.lead_ms-_reel.control_ms}
	if not Reading.valid(note,w.now,book.waiting_room):return false
	var pin:String=h.store.tracked_job
	if pin==Words.KEY:h.store.tracked_job=""
	book.watch_reel=note
	if Save.save_campaign(h):
		if book.Meridian.complete(book.escapement):h.notify(preload("../meridian_watch/lettering.gd").t("mailbox"))
		return true
	book.watch_reel={}
	h.store.tracked_job=pin
	return false
