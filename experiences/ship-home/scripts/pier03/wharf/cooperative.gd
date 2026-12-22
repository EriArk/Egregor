# SPDX-License-Identifier: GPL-3.0-or-later
## Echo Orchard's packing house faces the garden, off the public promenade.
## The actual press, rollers, staff, light, parcel and charter remain those
## of a port workroom. Only the fixed timber surround is island-specific.
extends "res://scripts/port_workroom.gd"

const Wharf := preload("wharf.gd")

func install(quay: Node3D, art: ShipInterior, layer: int, site: int, district: Dictionary) -> void:
	contact = site
	product_class = district.output
	role = district.id
	tone = district.color
	open_title = ["ISLAND PACKERS", "METAL WORKS", "SAMPLE LAB"][product_class]
	parent.name = "Workroom"
	parent.position = OFFSET
	quay.add_child(parent)
	kit.body.collision_layer = layer
	kit.body.collision_mask = 0
	parent.add_child(kit.body)
	Wharf.install_art(parent, true)
	_approach(art)
	shell(art)
	lighting()
	equipment(art)
	kit.flush(parent, art, 86.)
	kit.batches.clear()
	kit.body = null
	motion_parts(art)
	show_team(false, false)

func _approach(art: ShipInterior) -> void:
	# Plank centres in cooperative.py are local to OFFSET. The west end
	# reaches the garden at -0.025; the last sloped board meets +0.08 m.
	var tilt := Basis(Vector3.BACK, atan2(0.105, 2.0))
	var top := Vector3(-12.94, -0.0525, -1.635)
	var ramp := Transform3D(tilt, top + tilt * Vector3.DOWN * 0.07)
	kit.collision(ramp, Vector3(Vector2(2, 0.105).length(), 0.14, 3.29))
	solid(Vector3(-4.405, -0.1, -1.635), Vector3(15.07, 0.2, 3.29))
	solid(Vector3(0, -0.1, 1.005), Vector3(6.26, 0.2, 1.99))
	solid(Vector3(-7.56, 0.34, -3.05), Vector3(8.57, 0.68, 0.16))
	for x: float in [-11.683, -6.15]:
		solid(Vector3(x, 0.55, -3.05), Vector3(0.319, 1.1, 0.319))
	solid(Vector3(-9.48, 0.938, -3.12), Vector3(1.91, 0.49, 0.128))
	art.label(parent, "WORKROOM  →", Vector3(-9.48, 1., -3.053), 0., 42, Color(CREAM))
	for z: float in [-3.084, 1.807]:
		solid(Vector3(0, 0.34, z), Vector3(5.96, 0.68, 0.134))
	solid(Vector3(2.906, 0.311, -0.638), Vector3(0.122, 0.622, 4.859))

func shell(art: ShipInterior) -> void:
	art.label(parent, open_title, Vector3(0, 2.30, -1.39), PI, 76, Color(CREAM))
	signboard = parent.get_child(-1)
	signboard.visibility_range_end = 50.
	solid(Vector3(0, 0.74, 0.43), Vector3(5.51, 1.48, 2.56))
	solid(Vector3(0, 2.30, -1.284), Vector3(3.94, 0.56, 0.151))
	for x: float in [-2.68, 2.68]:
		for z: float in [-0.76, 1.62]:
			solid(Vector3(x, 2.09, z), Vector3(0.223, 1.22, 0.223))
	solid(Vector3(0, 3.067, 0.415), Vector3(6.13, 0.276, 3.54))
