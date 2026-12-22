# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The opaque deck can occlude the furnishings of a whole floor. The
## station walls, glazing, navigation and simulation stay live. Never cull
## by pilot position: chase cameras and both telescopes can be outdoors.
const Salon = preload("outer.gd")
enum Floor { BOTH, GROUND, OBSERVATORY }
var downstairs:Array[Node3D]=[]
var upstairs:Array[Node3D]=[]
var current:=Floor.BOTH

func bind(room,apron:Node3D) -> void:
	if not upstairs.is_empty() or not apron:return
	for id in ["Watch","Orrery","TelescopeFront","TelescopeRear"]:
		upstairs.append(apron.get_node(id))
	upstairs.append_array(room.people.observers)
	for id in ["Dispatch","Warehouse","Seating","Grand"]:
		downstairs.append(room.get_node(id))
	for id in ["Interior","Lounge","Workshop","Kitchen","Office","Garden","Recital"]:
		downstairs.append(room.concourse.get_node(id))
	var locals=room.people
	for node:Node3D in [locals.clerk,locals.porter,locals.mechanic,locals.driver,
			locals.parcel,locals.reader,locals.ticket,locals.botanist,locals.diner]:
		downstairs.append(node)
	downstairs.append_array(locals.listeners)
	for part in room.observatory.piano.get_children():
		if part is GeometryInstance3D:downstairs.append(part)

func floor_at(eye:Vector3) -> Floor:
	var xz:=Vector2(eye.x-Salon.SALON.x,eye.z-Salon.SALON.z).abs()
	var radius:=(xz-Vector2(3.55,4.65)).max(Vector2.ZERO)
	if radius.length_squared()>2.06*2.06:return Floor.BOTH
	# Stay outside the slab and the rim. The lift's enclosed shaft is the
	# only hole. Its passenger has a dedicated camera that travels with it.
	if eye.y>.04 and eye.y<2.61:return Floor.GROUND
	if eye.y>3.50 and eye.y<5.54:return Floor.OBSERVATORY
	return Floor.BOTH

func show(level:Floor) -> void:
	if current==level:return
	current=level
	for node in downstairs:node.visible=level!=Floor.OBSERVATORY
	for node in upstairs:node.visible=level!=Floor.GROUND
