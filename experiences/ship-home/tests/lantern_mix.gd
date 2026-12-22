# SPDX-License-Identifier: GPL-3.0-or-later
## Run with the dummy audio driver in a clean, isolated test profile.
## Capture the actual music bus, including the adaptive score on exit.
extends "res://tests/lantern_visit.gd"

func wait_seconds(seconds:float) -> void:
	var end:=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		await process_frame
		OS.delay_msec(12)

func level(capture:AudioEffectCapture) -> float:
	var count:=capture.get_frames_available()
	if count==0:return .0
	var samples:=capture.get_buffer(count)
	var power:=0.
	for sample in samples:power+=sample.length_squared()
	return sqrt(power/(2.*count))

func run() -> void:
	h=load("res://main.tscn").instantiate()
	root.add_child(h)
	h.avatar_client.unavailable.disconnect(h._identity_lost)
	h.avatar_client.disconnect_host()
	h.store.directory="user://lantern-sound-"+str(Time.get_ticks_usec())
	h._load_profile("mix")
	h._pause(false)
	w=h.flight.avionics.world
	h.flight.reset(0)
	h.store.berth=0
	room=h.flight.station_rooms[0]
	boat=room
	gallery=room.observatory
	var piano=gallery.piano
	h.studio.set_exit_height(h.flight.GROUND_Y)
	h._outside(true)
	h.walker.global_position=room.to_global(Vector3(-20.604,.037,18.331))
	h.walker.velocity=Vector3.ZERO
	var audio=h.sound
	audio.enabled=true
	var bus:=AudioServer.get_bus_index("Music")
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=2.
	AudioServer.add_bus_effect(bus,capture)
	await wait_seconds(2.7)
	var normal:=level(capture)
	print("Mix music ",audio.values.Music," regular level ",normal," score ",audio.score.title()," ready ",h.cabin_ready," silent ",audio.silent)
	if aim(Watch.Piano.START):
		use()
		await wait_seconds(.866)
		capture.clear_buffer()
		await wait_seconds(1.6)
		var heard:=level(capture)
		print("Music playback seconds ",piano.clock," RMS ",heard," fade ",piano.crossfade," key ",piano.cursor)
		check(heard>.0003 and piano.clock>1.75 and piano.cursor>3,"Recorded audible output")
		for deck in audio.score.decks:
			if deck.playing:check(deck.volume_linear<.001,"Background music inaudible during solo")
		h.suspended_for_focus=true
		await wait_seconds(.23)
		var frozen:float=piano.clock
		await wait_seconds(.26)
		check(piano.player.stream_paused and piano.clock==frozen,"Keep focus pause")
		h.suspended_for_focus=false
		await wait_seconds(.33)
		check(not piano.player.stream_paused and piano.clock>frozen,"Resume playback")
		piano.toggle(h)
		await wait_seconds(.53)
		capture.clear_buffer()
		await wait_seconds(1.4)
		var restored:=level(capture)
		print("Restored music ",restored)
		check(restored>.0001 and not piano.player.playing,"Return to score after last note")
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	if errors==0:print("PASS: captured audio, attenuation, pause, resume and return")
	h._finish_exit(0 if errors==0 else 1)
