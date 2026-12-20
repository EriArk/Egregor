# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A coin-free player grand at the western window. Every moving key and
## the paper feed follow the same roll as the acoustic recording.
const Kit=preload("kit.gd")
const Languages=preload("res://scripts/game_language.gd")
const AT:=Vector3(-20.676,0.,17.608)
const YAW:=.102
const ROOT:="res://assets/audio/recital/"
const START:="lantern_player"
const STOP:="lantern_silence"
const LENGTH:=55.91
const IVORY:=45
const SHARPS:=31
const PITCH:=.02614
const FIRST:=33
var rows:Array[MultiMesh]=[]
var hinges:=PackedVector3Array()
var bank:=PackedInt32Array()
var slots:=PackedInt32Array()
var struck:Dictionary={}
var roller:MeshInstance3D
var keys:Array
var player:AudioStreamPlayer3D
var cursor:=0
var clock:=0.
var output_delay:=0.
var playing:=false
var crossfade:=0.
var home

func _keyboard(key:String,count:int) -> MultiMesh:
	var group:=MultiMeshInstance3D.new()
	group.name=key.trim_prefix("_").capitalize()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=load(Kit.ROOT+"recital/"+key+".res")
	mm.instance_count=count
	group.multimesh=mm
	group.material_override=Kit.material(false,false)
	group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.visibility_range_end=32.
	add_child(group)
	return mm

func install(room:Node3D) -> void:
	Kit.mount(room,"recital/grand",110.)
	room.add_child(self)
	name="Player Grand"
	position=AT
	rotation.y=YAW
	Kit.box(self,Vector3(0.,.435,-.508),Vector3(1.50,.87,1.046))
	Kit.box(self,Vector3(-.265,.435,-1.52),Vector3(.976,.87,.964))
	rows.append(_keyboard("_natural",IVORY))
	rows.append(_keyboard("_sharp",SHARPS))
	var first_key:=-float(IVORY-1)*.5
	var count:=[0,0]
	for midi in range(FIRST,FIRST+IVORY+SHARPS):
		var sharp:=int(midi%12 in [1,3,6,8,10])
		var x:float=(first_key+count[0]-.5*sharp)*PITCH
		hinges.append(Vector3(x,.662,-.208))
		bank.append(sharp)
		slots.append(count[sharp])
		count[sharp]+=1
		_press(midi,0.)
	roller=Kit.mount(self,"recital/_cylinder",35.)
	roller.position=Vector3(0.,1.003,-.407)
	player=AudioStreamPlayer3D.new()
	player.position=Vector3(0.,.82,-.36)
	# Keep the mix steady as the third-person boom turns about the pilot.
	player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.panning_strength=.65
	player.bus=&"Music"
	player.max_db=-3.
	player.max_distance=12.5
	player.attenuation_filter_cutoff_hz=11500.
	add_child(player)
	# Mix after the adaptive score has calculated this frame's deck levels.
	# Nothing is registered on the global buses or saved in the profile.
	process_priority=40
	set_process(false)

func _press(midi:int,value:float) -> void:
	var n:=midi-FIRST
	var t:=Transform3D(Basis(Vector3.RIGHT,value*(.089 if bank[n] else .074)),hinges[n])
	rows[bank[n]].set_instance_transform(slots[n],t)

func nearby(foot:Vector3) -> String:
	var q:Vector3=transform.affine_inverse()*foot
	if q.z<.045 or q.z>1.24 or absf(q.y)>.24 or absf(q.x)>.954:return ""
	return STOP if playing else START

func target() -> Vector3:
	return to_global(Vector3(0.,.694,-.06))

static func caption(key:String) -> String:
	if key==START:return Languages.t("Start the player piano","lantern")
	return Languages.t("Stop the player piano","lantern")

func toggle(h) -> void:
	if playing:
		playing=false
		return
	if keys.is_empty() and FileAccess.file_exists(ROOT+"roll.json"):
		var roll=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"roll.json"))
		if roll is Array:keys=roll
	if not player.stream and ResourceLoader.exists(ROOT+"last_window.ogg"):
		player.stream=load(ROOT+"last_window.ogg")
	if not player.stream or keys.is_empty():
		h.notify(Languages.t("The piano roll is missing. Check the game files.","lantern"))
		return
	h.kit.stow()
	h.sound.cue("relay",-15.,.82)
	home=h
	playing=true
	cursor=0
	clock=0.
	_reset_keys()
	set_process(true)
	if h.sound.enabled:
		output_delay=AudioServer.get_output_latency()
		player.volume_db=-36.
		player.play()

func _reset_keys() -> void:
	for note:int in struck:_press(note,0.)
	struck.clear()

func silence() -> void:
	if not home:return
	_reset_keys()
	player.stop()
	player.stream_paused=false
	set_process(false)
	playing=false
	crossfade=0.
	home=null

func _perform(t:float) -> void:
	while cursor<keys.size() and float(keys[cursor][0])<=t+.028:
		var hit:Array=keys[cursor]
		struck[int(hit[1])]=hit
		cursor+=1
	for midi:int in struck.keys():
		var key:Array=struck[midi]
		var age:=t-float(key[0])
		var held:=float(key[2])
		if age>=held+.045:
			_press(midi,0.)
			struck.erase(midi)
		else:
			_press(midi,smoothstep(-.028,.023,age)*(1.-smoothstep(held-.034,held+.045,age)))
	roller.rotation.x=t*.714

func _process(dt:float) -> void:
	if not home.lantern_port() or not is_visible_in_tree():
		silence()
		return
	var mix=home.sound
	if mix.enabled:
		if player.stream_paused!=mix.silent:player.stream_paused=mix.silent
		if mix.silent:return
	var distance:=global_position.distance_to(home.walker.global_position)
	if distance>=10.5:playing=false
	var blend:=1.-smoothstep(5.1,10.5,distance) if playing else 0.
	crossfade=move_toward(crossfade,blend,dt*(2.6 if playing else 3.5))
	if not playing and crossfade<=.0:
		silence()
		return
	if mix.enabled:
		if not player.playing:playing=false
		var audio_time:float=player.get_playback_position()+AudioServer.get_time_since_last_mix()-output_delay
		clock=maxf(clock,audio_time)
		# Leave normal port ambience and the music slider in control.
		player.volume_linear=.464*crossfade*(.4 if home.paused else 1.)
		for deck in mix.score.decks:
			if deck.playing:deck.volume_linear*=1.-crossfade
	else:
		clock+=dt
		if clock>=LENGTH:playing=false
	_perform(clock)
