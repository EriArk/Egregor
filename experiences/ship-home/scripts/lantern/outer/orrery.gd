# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Three geared rings in the observation salon, turning about fixed inclined axes.
const Kit = preload("res://scripts/lantern/kit.gd")
const TILT := [.543, -.419, .32]
const SPEED := [.239, -.153, .097]
var phase := PackedFloat32Array([.526, 2.428, 4.748])
var arms: Array[MeshInstance3D] = []

func build() -> void:
	name = "Orrery"
	position = Vector3(.44, Kit.SALON+1.181, 17.37)
	for i in TILT.size():
		arms.append(Kit.mount(self, "outer/_field%d"%i, 94.))
	_process(0.)
	set_process(false)

func _process(delta: float) -> void:
	for i in arms.size():
		phase[i] = fposmod(phase[i]+SPEED[i]*delta, TAU)
		arms[i].basis = Basis(Vector3.BACK,TILT[i])*Basis(Vector3.UP,phase[i])
