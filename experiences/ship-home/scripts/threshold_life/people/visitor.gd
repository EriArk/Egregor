# SPDX-License-Identifier: GPL-3.0-or-later
extends "actor.gd"
## The one exception is the Alder passenger, in the same clothes as in the
## cabin. Company creates this branch only after validating an actual arrival.
const Port = preload("../../port_resident.gd")
var citizen: Port.Citizen

func setup(person: Dictionary) -> void:
	identify(person,Port.PASSENGER_HEIGHT)
	citizen = Port.Citizen.new()
	add_child(citizen)
	citizen.build(identity,person.model,person.uniform,Port.PASSENGER_HEIGHT,"",true)
	rig = citizen.rig
	player = citizen.player
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	citizen.set_process(false)
	phase = citizen.clock
	cadence = .89 + .021 * (int(citizen.look.seed) % 12)

func rest(seconds := 0.) -> void:
	super.rest(seconds)
	citizen.head.emote(_beat,0.,citizen.look.joy)

func _pose(path: Walk, _target: Vector3, dt: float, fresh: bool, reduced: bool) -> void:
	var pose := &"Idle"
	var rate := cadence
	if not listening:
		if activity == "walk":
			pose = &"Walk"
			rate = clampf(.94 * path.stride / (.444 * Port.PASSENGER_HEIGHT),.35,2.32)
		elif activity == "inspect" and fposmod(_beat,8.7) < 1.7:
			pose = &"PickUp"
		elif activity == "signal" and not reduced and fposmod(_beat,7.9) < 1.48:
			pose = &"Wave"
	if _clip != pose or fresh:
		_clip = pose
		player.play(pose,0. if fresh else .17)
		if fresh and pose in [&"Idle",&"Walk"]:
			player.seek(fposmod(_beat,player.get_animation(pose).length),true)
	player.advance(minf(dt*rate,.28))
	if _detail == 2:
		var smile := maxf(citizen.look.joy,.88 if pose == &"Wave" else 0.)
		citizen.head.emote(_beat,_strength*smoothstep(0.,.12,_speech),smile)
	else:
		citizen.head.still(citizen.look.joy)
