# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## When the Shutters Rise. Local acoustics for a single occupied gallery.
## No authority over jobs, NPCs, the clock, interactions or user settings.
const Stroke := preload("stroke.gd")
const Handoff := preload("res://scripts/cantina/handoff.gd")
const ROOT := "res://assets/frontier/guildsong/"
const MUSIC := &"Music"
const AIR := &"Ambience"
const FX := &"Effects"
const MOTOR_LEVEL := [.206,.16,.199]
const PALM := ["dough","point","seal","seed","primer","leaf"]
const DOOR := Vector3(0.,1.25,5.68)
const CONTACT := {"open":.327, "close":.397, "inquiry":.266, "consent":.309, "decline":.259,
		"supply":.326, "start":.304, "ready":.313, "receive":.322, "depart":.253}
const OBJECTS := {"supply":["flour","vellum","cuttings"], "start":["oven_start","blinds","valve"],
		"ready":["loaves","atlas","leafpot"], "receive":["parcel","tube","hamper"]}
const TONE := {"orchard":.981, "autumn":.942, "reed":1.026, "fen":.958,
		"prism":1.071, "steppe":.917, "ember":.869}


class Point extends AudioStreamPlayer3D:
	var key := ""
	var gain := 0.

	func clear() -> void:
		if stream:
			stop()
			stream = null
		key = ""
		gain = 0.


var _mix
var _profile := ""
var _fade := Handoff.new()
var _rng := RandomNumberGenerator.new()
var _bank := {}
var _last := {}
var _register := {}
var _all: Array[Point] = []
var _bays: Array[Stroke] = []
var _trio: Array[Point] = []
var _beds: Array[Point] = []
var _palms: Array[Point] = []
var _tools: Array[Point] = []
var _touches: Array[Point] = []
var _vault: Point
var _sash: Point
var _names: Array[String] = []
var _outside := ""
var _entry := 0.
var _pitch := 1.
var _material := 1.
var _day := .6
var _focus := -1
var _talk := false
var _eye := DOOR
var _time := 0.
var _trim := 0.
var _leaving := false
var _tail := 1.
var _release := 0.
var _return := 0.


func _source(label: String, bus: StringName, at: Vector3, spread: float) -> Point:
	var p := Point.new()
	p.name = label
	p.bus = bus
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = spread
	p.position = at
	p.volume_db = -100.
	p.finished.connect(p.clear)
	add_child(p)
	_all.append(p)
	return p


func build(spec: Dictionary) -> void:
	if _vault:
		return
	set_process(false)
	var ship = spec.get("ship")
	if not is_inside_tree() or not is_instance_valid(ship) or not is_instance_valid(ship.sound) \
			or not ship.sound.enabled:
		return
	_mix = ship.sound
	_profile = ship.profile
	process_priority = 60
	process_mode = PROCESS_MODE_ALWAYS
	var biome: String = spec.get("biome", "")
	var craft: String = spec.get("craft", "")
	var style: String = spec.get("style", "")
	var address := str(spec.get("key", ""))+"/"+biome+"/"+craft+"/"+style
	_rng.seed = address.hash() ^ int(spec.get("seed",0))
	_day = clampf(spec.get("day",.6),0.,1.)
	_entry = 24.*_rng.randi_range(0,2)
	_pitch = _rng.randf_range(.953,1.042)
	_material = TONE.get(biome,1.)
	var wet := style == "estuary" or craft in ["coolant","fishery"]
	var stone := style == "basin" or biome == "steppe"
	_outside = "rill" if wet else "ridge" if stone else "grove"
	# Pick desks on entry. Changing the light inside the hall reshapes
	# the live balance without restarting a player or changing tuning.
	_names.append("bellows" if wet or craft in ["mine","lodge"] else "parlour")
	_names.append("hammers" if stone or craft in ["glass","research","council"] else "fiddle")
	_names.append("humming" if _day < (.62 if biome in ["fen","autumn"] else .42) else "flute")
	var side := -1. if spec.get("layout") == "elbow" else 1.
	_vault = _source("SunClock", AIR, Vector3(0.,3.52,5.46), .71)
	_sash = _source("Transom", AIR, Vector3(side*4.18,2.54,5.55), .97)
	for i in 3:
		var bay := Stroke.new(i)
		_bays.append(bay)
		_trio.append(_source("Desk%d"%i, MUSIC, bay.frame*Vector3(.0,2.05,-.86), .48))
		_beds.append(_source("Drive%d"%i, AIR, bay.motor, 1.31))
		_palms.append(_source("Hands%d"%i, FX, bay.hand, 1.58))
		_tools.append(_source("Tool%d"%i, FX, bay.motor, 1.51))
	for i in 2:
		_touches.append(_source("Visit%d"%i, FX, DOOR, 1.59))


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) \
			and _profile == _mix.home.profile and not _mix.home.closing


func _held() -> bool:
	var h = _mix.home
	return not is_visible_in_tree() or get_tree().paused or not _mix.enabled or _mix.silent \
			or h.paused or h.suspended_for_focus or h.transit_locked or h.comms.visible \
			or _mix.values.get("Game volume",0) <= 0 or AudioServer.is_bus_mute(0)


func _audible(bus: StringName) -> bool:
	var i := AudioServer.get_bus_index(bus)
	return i > 0 and _mix.values.get(bus,0) > 0 and not AudioServer.is_bus_mute(i)


func _alert() -> bool:
	return _mix.danger > .0 or _mix.score.program == "alert" or _mix.score.program == "rift"


func _priority() -> float:
	if _mix.duck > .0 or _alert():
		return -18.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if _talk or h.frontier.conversation.active() or h.flight.avionics.receiver.playing \
			or h.companion.voice.busy() or _mix.soundings.playing() \
			or (radio and (radio.pending or radio.player.playing)):
		return -13.
	return 0.


func _clip(key: String, loop: bool) -> AudioStreamOggVorbis:
	if not _bank.has(key):
		var path := ROOT+key+".ogg"
		_bank[key] = load(path) if ResourceLoader.exists(path) else null
	var take: AudioStreamOggVorbis = _bank[key]
	return take if take and take.loop == loop else null


func _level(p: Point) -> void:
	var d2 := _eye.distance_squared_to(p.position)
	var gain := p.gain
	if p.bus == MUSIC:
		gain *= _fade.local()/(1.+.0029*d2)
		p.attenuation_filter_db = -2.3*smoothstep(5.,91.,d2)
	else:
		gain *= _tail/(1.+(.035 if p.bus == AIR else .064)*d2)
		p.attenuation_filter_db = -10.*smoothstep(2.,68.,d2)
		p.attenuation_filter_cutoff_hz = 3980.-1720.*smoothstep(4.,72.,d2)
	p.volume_db = linear_to_db(maxf(.00001,gain))+_trim


func _strike(p: Point, key: String, at: Vector3, gain: float, pitch: float) -> void:
	var clip := _clip(key,false)
	if not clip:
		return
	p.clear()
	p.position = at
	p.gain = gain
	p.pitch_scale = pitch
	p.key = key
	p.stream = clip
	_level(p)
	p.play()


func _sustain(p: Point, key: String, gain: float, pitch: float, dt: float) -> void:
	if gain <= 0. and not p.stream:
		p.gain = 0.
		return
	var speed := 27. if p.bus == FX else 4. if p == _sash or p == _vault else 11.
	p.gain = lerpf(p.gain,gain,1.-exp(-dt*speed))
	if p.gain < .001:
		# Keep accumulating a quiet attack, even at short frame intervals.
		if gain <= 0.:
			p.clear()
		return
	p.pitch_scale = move_toward(p.pitch_scale,pitch,dt*1.12) if p.stream else pitch
	if p.stream:
		return
	var clip := _clip(key,true)
	if clip:
		p.key = key
		p.stream = clip
		_level(p)
		p.play(_rng.randf()*clip.get_length()*.89)


func _score(dt: float) -> void:
	if not _trio[0].stream:
		# The shared handoff corrects a late first decoder buffer while
		# silent. No running voice gets re-pitched to fit the work clock.
		var a := _clip(_names[0],true)
		var b := _clip(_names[1],true)
		var c := _clip(_names[2],true)
		if not a or not b or not c:
			return
		var cue := _fade.entry(_mix.score,_entry)
		_trio[0].stream = a
		_trio[1].stream = b
		_trio[2].stream = c
		for i in 3:
			_trio[i].key = _names[i]
			_trio[i].volume_db = -100.
			_trio[i].play(cue)
	# Keep the bass underneath any featured instrument. Redistribute
	# energy rather than stacking three full arrangements at the centre.
	var w := Vector3(.297, .181+.063*_day, .163+.077*(1.-_day))
	var count := 0
	for i in 3:
		var bay := _bays[i]
		var near := 1.-smoothstep(1.85,5.31,_eye.distance_to(bay.counter))
		var busy := .57 if bay.working else .21 if bay.staffed and bay.phase >= 4 else .0
		w[i] *= 1.+.53*near+busy+(.72 if _focus == i else .0)
		count += int(bay.working)
	w = w.normalized()*(.344+.051*(1.-_day)+.018*count)
	for i in 3:
		_trio[i].gain = lerpf(_trio[i].gain,w[i],1.-exp(-dt*2.62))


func _room(dt: float) -> void:
	_sustain(_vault, "vault", .123-.021*_day, _pitch, dt)
	_sustain(_sash, _outside, .082+.083*_day, _material*(.922+.118*_day), dt)


func _vacate(i: int) -> void:
	# A ferry can already have a phase-3 order. Even a zero-time
	# staffing update must stop the previous operator's machinery.
	_beds[i].clear()
	_palms[i].clear()
	_tools[i].clear()
	for p in _touches:
		if p.key == OBJECTS.start[i] or p.key == OBJECTS.ready[i]:
			p.clear()


func _activity(bay: Stroke, dt: float, air: bool, fx: bool) -> void:
	var i := bay.slot
	var near := 1.-smoothstep(1.75,6.,_eye.distance_to(bay.counter))
	var attention := 1. if _focus == i else .71 if _focus >= 0 else .88
	var presence := attention*(.72+.28*near)
	var rate := _pitch*(.913+.087*bay.speed)
	if air:
		var depth: float = MOTOR_LEVEL[i]
		_sustain(_beds[i], Stroke.ROTOR[i], depth*bay.pressure()*presence, rate, dt)
	if not fx:
		return
	if not bay.working or not bay.moving:
		_palms[i].clear()
		_tools[i].clear()
		return
	if i == 1:
		# Only the portion where the needle touches the inclined chart.
		var p := _tools[i]
		var angle := TAU*smoothstep(.06,.76,bay.at)
		var nib := Vector3.RIGHT*.279*cos(angle)+Stroke.PAPER_UP*.223*sin(angle)
		p.position = bay.frame*(Stroke.MACHINE[i]+nib)
		_sustain(p, "nib", .163*bay.pen()*presence, rate, dt)
	if bay.marks == 0:
		return
	for j in Stroke.MARKS[i].size():
		if (bay.marks & (1<<j)) == 0:
			continue
		var mark: Array = Stroke.MARKS[i][j]
		var key: String = mark[1]
		var take := _rng.randi_range(0,2)
		if take == _register.get(key,-1):
			take = (take+_rng.randi_range(1,2))%3
		_register[key] = take
		var palm := key in PALM
		var pitch := _pitch*_rng.randf_range(.976,1.026)
		if key == "glass":
			pitch *= _material
		elif key == "dough":
			# Preserve the 240 ms palm spacing.
			pitch = 1.
		_strike(_palms[i] if palm else _tools[i], key+str(take), bay.point(key),
				mark[2]*presence*_rng.randf_range(.93,1.043), pitch)


func touch(action: String, slot := -1) -> void:
	if _leaving or action not in CONTACT or not _valid() or _held():
		return
	var door := action == "open" or action == "close"
	if not door and (slot < 0 or slot >= 3):
		return
	# A player can still bring supplies or collect a parcel at an empty desk.
	if action == "start" and not _bays[slot].working:
		return
	if action == "ready" and not _bays[slot].staffed:
		return
	if not _audible(FX):
		if action == "close":
			leave()
		return
	var id := action if door else action+str(slot)
	if _time-float(_last.get(id,-1.)) < .19:
		return
	_last[id] = _time
	_trim = minf(_trim,_priority())
	var key := action
	var point := DOOR
	if not door:
		var bay := _bays[slot]
		if action in OBJECTS:
			key = OBJECTS[action][slot]
		match action:
			"start": point = bay.motor
			"supply": point = bay.frame*Vector3(-1.87,.91,-.086)
			"ready": point = bay.frame*Vector3(1.74,.94,.021)
			"depart": point = bay.frame*Vector3(-.63,.91,-.82)
			_: point = bay.counter
	if action == "close":
		# The ongoing tools share the room's release envelope.
		for p in _touches:
			p.clear()
	var hand := _touches[0]
	if hand.stream and (not _touches[1].stream or _touches[1].get_playback_position() > hand.get_playback_position()):
		hand = _touches[1]
	_strike(hand,key,point,CONTACT[action],_pitch*_rng.randf_range(.976,1.026))
	set_process(true)
	if action == "close":
		leave()


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if not _mix or _leaving:
		return
	if not _valid():
		drop()
		return
	if _held() or not eye_global.is_finite() or not is_finite(dt) or dt < 0.:
		hush()
		return
	var phases = state.get("phases")
	var work = state.get("work")
	var staffed = state.get("staffed")
	if phases == null or work == null or staffed == null or phases.size() != 3 \
			or work.size() != 3 or staffed.size() != 3:
		hush()
		return
	var elapsed := dt
	dt = minf(Stroke.MAX_STEP,dt)
	_eye = to_local(eye_global)
	_time += dt
	var light: float = state.get("day", _day)
	if is_finite(light):
		_day = clampf(light,0.,1.)
	_focus = state.get("focus",-1)
	_talk = state.get("talking",false)
	_trim = minf(_priority(),_trim+dt*20.)
	var air := _audible(AIR)
	var fx := _audible(FX)
	for i in 3:
		var bay := _bays[i]
		var occupied := bay.staffed
		bay.follow(elapsed,phases[i],work[i],staffed[i] != 0)
		if bay.staffed:
			_activity(bay,dt,air,fx)
		elif occupied:
			_vacate(i)
	if air:
		_room(dt)
	if _audible(MUSIC) and not _alert():
		_score(dt)
	set_process(true)


func _silence_music() -> void:
	for p in _trio:
		p.clear()
	_fade.release(_mix)


func _process(dt: float) -> void:
	# Post-mixer gains and interruption guards only. The hands and
	# machines above are driven solely by the host's work samples.
	if not _valid():
		drop()
		return
	if _held():
		hush()
		return
	if _leaving:
		_tail = maxf(0.,_tail-dt*_release)
		if is_zero_approx(_tail):
			hush()
			return
	_trim = minf(_trim,_priority())
	# The host listener can already be back on the street, 710 m below.
	# Fade from the last indoor position so the closing latch remains audible.
	if not _leaving and _mix.spatial.ears.is_current():
		_eye = to_local(_mix.spatial.ears.global_position)
	if _trio[0].stream:
		if not _audible(MUSIC):
			_silence_music()
		else:
			var alert := _alert()
			if _leaving or alert or _fade.settled(_mix.score,_trio[0],_trio[1],_trio[2],dt):
				var rate := 6.4 if alert else _return if _leaving else .92
				_fade.scale(_mix,0. if alert or _leaving else 1.,dt*rate)
			if alert and _fade.amount == 0.:
				_silence_music()
	var air := _audible(AIR)
	var fx := _audible(FX)
	var live := false
	for p in _all:
		if not p.stream:
			continue
		if (p.bus == FX and not fx) or (p.bus == AIR and not air):
			p.clear()
		else:
			_level(p)
			live = true
	set_process(live)


func leave(seconds := .45) -> void:
	if not _leaving and _valid() and _fade.linked and _fade.amount >= .99:
		# A long shift can outlive a non-looping suite track.
		var score = _mix.score
		var i: int = score.current
		if i < 0 or score.names[i] not in score.SUITE or not score.decks[i].playing:
			_fade.linked = false
		else:
			AudioServer.lock()
			var gap: float = score.decks[i].get_playback_position()-_trio[0].get_playback_position()
			AudioServer.unlock()
			_fade.linked = absf(wrapf(gap,-36.,36.)) <= .052
	_leaving = true
	if not is_finite(seconds) or seconds <= 0. or not is_processing():
		hush()
		return
	_release = _tail/seconds
	_return = _fade.amount/seconds


func hush() -> void:
	set_process(false)
	for p in _all:
		p.clear()
	for bay in _bays:
		bay.follow(0.,0,0.,false)
	_fade.release(_mix)
	_last.clear()
	_trim = 0.


func drop() -> void:
	hush()
	_bank.clear()
	_mix = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		hush()


func _exit_tree() -> void:
	drop()
