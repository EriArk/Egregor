# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://tests/pier03_ferry.gd"
## Reuse the public ferry input fixture, but walk in the station's own frame.
const Kit = preload("res://scripts/lantern/kit.gd")
const Watch = preload("res://scripts/lantern/observatory.gd")
const LANDING := Vector3(-2.91,0,17.908)
const EXIT := Watch.BASE+Vector3(0.,0.,Watch.ANCHOR.z)
const UP := Vector3.UP*Kit.SALON
var room
var gallery

func tick(n:int) -> void:
	for i in n:await physics_frame

func cancel() -> void:
	for down in [true,false]:
		var event:=InputEventAction.new()
		event.action="cancel_ship"
		event.pressed=down
		root.push_input(event,true)

func aim(id:String) -> bool:
	var key:String=h._station()
	return check(key==id,"%s at %s (got %s)"%[id,foot(),key]) and check(h._station_target(id)!=null,"Marker for "+id)

func ride(cancel_at:float=-1.) -> void:
	var lens:float=h.walker.camera.near
	var chase:float=h.walker.arm.spring_length
	use()
	if not check(h.lantern_visit==gallery and h.riding,"Board at "+str(foot())):return
	if cancel_at>=0.:
		await tick(ceili(cancel_at*60.))
		cancel()
	else:
		for i in 430:
			if not h.riding:break
			await physics_frame
	await tick(16)
	check(not h.riding and h.lantern_visit==null and h.walker.can_explore(),"Control returned at landing")
	check(not h.walker.lift_view and is_equal_approx(lens,h.walker.camera.near) and is_equal_approx(h.walker.arm.spring_length,chase),"Restore view")
	check(h.walker.is_on_floor(),"Solid landing at "+str(foot()))

func telescope(id:String) -> void:
	if not aim(id):return
	var previous:=root.get_camera_3d()
	use()
	await tick(3)
	if not check(gallery.optics.active and root.get_camera_3d()==gallery.optics.eye,"Telescope "+id):return
	var pitch:float=gallery.optics.pan.y
	var event:=InputEventMouseMotion.new()
	event.relative=Vector2(125.,-125.)
	root.push_input(event,true)
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	root.push_input(wheel,true)
	await tick(16)
	check(gallery.optics.pan.x<0. and gallery.optics.pan.y>pitch and gallery.optics.zoom>1.6,"Move and zoom at "+id)
	if id==Watch.FRONT:cancel()
	else:use()
	await tick(4)
	check(h.walker.can_explore() and root.get_camera_3d()==previous and not gallery.optics.active,"Exit optics "+id)

func sit() -> void:
	if not aim("rest"):return
	var before:=foot()
	use()
	await tick(33)
	check(h.walker.stationary and is_instance_valid(h.leisure),"Sit at "+str(before))
	use()
	await tick(41)
	check(h.walker.is_on_floor() and h.walker.can_explore() and before.distance_to(foot())<.16,"Leave chair at "+str(before))

func recital() -> void:
	# Approach from the workshop along the real aisle. There is a solid
	# departures display on the other side of the portico.
	for p:Vector3 in [Vector3(-6.8,0.,18.86), Vector3(-12.65,0.,18.86),
			Vector3(-13.5,0.,20.923),Vector3(-17.25,0.,20.923),
			Vector3(-20.59,0.,20.55),Vector3(-20.605,0.,18.328)]:
		await walk(p)
	var piano=gallery.piano
	if not aim(Watch.Piano.START):return
	use()
	await tick(32)
	check(piano.playing and h.walker.can_explore(),"Listen while still on foot")
	check(piano.player.stream and piano.player.stream.get_length()>53.,"Play the supplied recording")
	check(piano.cursor>0 and not piano.struck.is_empty(),"Drive keys from the score")
	check(room.concourse.route(Vector2(foot().x,foot().z),"mess").size()>4,"Exit through the salon door")
	if aim(Watch.Piano.STOP):
		use()
		await tick(28)
		check(not piano.playing and piano.struck.is_empty() and not piano.is_processing(),"Stop the roll and return keys")
	use()
	await walk(Vector3(-21.26,0.,20.875))
	await sit()
	check(piano.playing,"The music continues at the bench")
	await walk(Vector3(-15.16,0.,20.923))
	await walk(Vector3(-13.5,0.,20.923))
	await walk(Vector3(-12.65,0.,18.86))
	await walk(Vector3(-9.3,0.,18.86))
	await tick(26)
	check(not piano.playing and not piano.is_processing(),"Leave the instrument without carrying audio to the rest of the station")
	print("Played the roll, took a seat and walked back to the workshop")

func run() -> void:
	h=load("res://main.tscn").instantiate()
	root.add_child(h)
	h.avatar_client.unavailable.disconnect(h._identity_lost)
	h.avatar_client.disconnect_host()
	h.store.directory="user://lantern-"+str(Time.get_ticks_usec())
	h._load_profile("walker")
	h._pause(false)
	var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
	if avatar!="":
		check(h.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(avatar))),"Install test avatar")
	w=h.flight.avionics.world
	h.flight.reset(0)
	h.store.berth=0
	room=h.flight.station_rooms[0]
	boat=room
	gallery=room.observatory
	h.studio.set_exit_height(h.flight.GROUND_Y)
	h._outside(true)
	h.walker.global_position=room.to_global(Vector3(0,.06,6.74))
	h.walker.velocity=Vector3.ZERO
	await tick(14)
	# Walk through both sliding doors. Crossing the garden does not operate
	# the fuel console in the airlock on the other side of the pressure wall.
	for z in [9.77,11.42,14.15]:
		await walk(Vector3(0.,0.,z))
	await walk(Vector3(-2.96,0.,14.08))
	await walk(Vector3(-2.96,0.,11.49))
	await sit()
	await walk(Vector3(-2.96,0.,14.08))
	await walk(Vector3(2.96,0.,14.08))
	await walk(Vector3(2.96,0.,11.4))
	aim("departures")
	check(room.desk_point("departures",foot()).x>2.4,"Desk in this room")
	check(is_instance_valid(gallery.desk.spoke) and gallery.desk.dots.visible_instance_count>0,"Visible live traffic")
	print("Through lock, garden and harbourmaster at ",foot())
	await walk(Vector3(2.96,0.,14.08))
	await walk(Vector3(-.54,0.,14.08))
	await walk(Vector3(-.62,0.,17.92))
	await walk(LANDING)
	if aim(Watch.GALLERY):
		await ride(.87)
		check(foot().distance_to(LANDING)<.13,"Early cancel returns to arrivals")
		room.concourse.track("mess")
		await ride()
	if check(foot().distance_to(EXIT+UP)<.15,"Arrived upstairs at "+str(foot())):
		check(room.concourse.destination=="mess","Guide retained upstairs")
		var trace:PackedVector2Array=room.concourse._upper_path(Vector2(-1.35,22.1))
		check(trace[-1]==room.concourse.LIFT_EXIT,"Upstairs route leads to the lift")
		check(gallery.nearest(foot())=="","Clear exit without an immediate new prompt")
		await walk(Vector3(-1.449,Kit.SALON,17.93))
		await walk(Vector3(-1.449,Kit.SALON,12.49))
		await telescope(Watch.FRONT)
		await walk(Vector3(-2.655,Kit.SALON,12.4))
		await sit()
		await walk(Vector3(-1.44,Kit.SALON,12.49))
		await walk(Vector3(-1.44,Kit.SALON,22.17))
		await telescope(Watch.REAR)
		await walk(Vector3(-1.44,Kit.SALON,17.93))
		await walk(LANDING+UP)
		if aim(Watch.HALL):
			h.walker.sight.enabled=true
			await tick(3)
			await ride()
			check(h.walker.sight.active,"Preserve first-person camera on descent")
			h.walker.sight.enabled=false
			await tick(4)
		check(foot().distance_to(EXIT)<.15,"Returned to arrivals")
		check(room.concourse.destination=="mess","Resume original destination downstairs")
	print("Landing at ",foot(),", controls ",h.walker.can_explore())
	await recital()
	await walk(Vector3(-12.65,0.,18.86))
	await walk(Vector3(-12.65,0.,23.88))
	await walk(Vector3(-13.18,0.,26.54))
	aim("mess")
	await walk(Vector3(-12.65,0.,23.63))
	await walk(Vector3(-12.65,0.,18.86))
	await walk(Vector3(-8.63,0.,18.86))
	await walk(Vector3(-3.63,0.,18.86))
	await walk(LANDING)
	if aim(Watch.GALLERY):
		await ride(3.73)
		check(foot().distance_to(EXIT+UP)<.15,"Late cancel uses the upper landing")
		await walk(LANDING+UP)
		if aim(Watch.HALL):await ride()
		check(foot().distance_to(EXIT)<.15,"Can return after interruption")
	if errors==0:print("PASS: two pressure doors, winter garden, harbour desk and radar, gallery lift, trip interruption, two telescopes, music salon, seating, canteen, return with guide.")
	h._finish_exit(0 if errors==0 else 1)
