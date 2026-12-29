# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## Share the district cutting bench between the platform and rolling stock.
const TIDE := Color("13848a")
const VELVET := Color("b24c31")
const LIGHT := Color("ffe6a7")

func begin() -> void:
	k = K.new("city",Transform3D.IDENTITY,0,["0e6071","eeb570","efdec7","58ffdf",.18])

func take() -> ArrayMesh:
	var mesh := k.sheet.mesh()
	k.sheet = K.Sheet.new()
	k.place()
	return mesh

func finish() -> void:
	k.root.free()
	k = null
