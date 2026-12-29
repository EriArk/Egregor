# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Contact points are in the same island space as the walker and the builders.
## Keep the foot target separate from the raised prompt on the object.
const Site = preload("site.gd")
const Landing = preload("../arrival_art/landing.gd")
const Rooms = preload("../nearshore_arch/rooms.gd")
const Walls = preload("../nearshore_arch/walls.gd")
const Language = preload("../game_language.gd")
const Foundry = preload("../city_works/works.gd")
const Energy = preload("../city_power/park.gd")
const Loft = preload("../slipway_art/loft.gd")
const Pods = preload("../campus_arch/pods.gd")
const Studios = preload("../campus_arch/syllabus.gd")
const Tryout = preload("../school_range/tryout.gd")
# Centre of the slot in Walls._pass_tray(), on the outside of the main sill.
const PASS_SLOT := Vector3(2.926,.794+.193,Walls.DEPTH+.369+.309)
const CONTACTS := {"old_mat":Site.LANDING+Landing.SHORE_BIRD,
	"load_meter":Energy.PANEL_FACE, "press":Foundry.REPORT_FACE,
	"collar":Loft.JOINT, "fastener":Foundry.JOINT_FACE}
var objects := {}

func add(id: String, at: Vector3, radius: float, title: String, lift := 1.12) -> void:
	objects[id] = {"at":at, "distance":radius * radius, "title":title, "lift":lift}

func bind(isle) -> void:
	objects.clear()
	for side: String in Tryout.PANELS:
		var rack: Dictionary = Tryout.PANELS[side]
		add(side,Site.frame("smith")*rack.at,Tryout.REACH,rack.title)
	for id: String in Studios.PROGRAMS:
		add(id,Pods.STOPS[id],1.24,Studios.NAMES[id])
	add("old_mat",CONTACTS.old_mat+Vector3.BACK*.53,1.26,"Inspect the old boards")
	# Stand on the street. Keep the entire reach in front of the slot.
	var street := Vector3(PASS_SLOT.x,0,PASS_SLOT.z+1.16)
	add("pass_tray",Site.frame("reception") * street,1.15,"Check the pass tray")
	add("load_meter",Energy.PANEL,1.33,"Read the load meter")
	add("press",Foundry.REPORT,1.24,"Assembly line")
	add("collar",Loft.JOINT*Vector3(1,0,1)+Vector3.BACK*1.31,1.23,"Study the old joint")
	add("fastener",Foundry.JOINT,1.27,"Inspect the new joint")
	# The veranda wraps the building. Neither side of the dressing mirror
	# should be usable through the wall from outside.
	add("mirror",Site.frame("dorm") * (Rooms.MIRROR + Vector3(-.96,0,.84)),1.34,"Dressing mirror")
	add("reader",isle.centre.points.stabilize,1.4,"Diagnostic ring",1.76)
	add("chamber",isle.centre.points.capsule,1.63,"Enhancement chamber")
	add("board",Site.frame("council") * Vector3(-.50,0,-2.08),1.13,"Qualification board")
	add("offers",Site.frame("council") * Vector3(.92,0,-1.86),1.19,"Harbour jobs",1.76)
	add("timetable",preload("../slipway_art/pressure_dock.gd").CLOCK,1.14,"Ferry timetable",1.537)

func reaches(id: String, feet: Vector3) -> bool:
	if not objects.has(id):
		return false
	var point: Vector3 = objects[id].at
	return absf(point.y-feet.y) < .76 and point.distance_squared_to(feet) < objects[id].distance

func nearest(feet: Vector3, course, best: float) -> String:
	var found := ""
	for id: String in objects:
		if id == "old_mat" and not course.completed("rise"):
			continue
		if id == "pass_tray" and not (course.completed("register") and course.completed("stabilize")):
			continue
		if id == "reader" and not course.completed("register"):
			continue
		if id == "mirror" and not course.completed("badge"):
			continue
		if id == "chamber" and not course.completed("stabilize"):
			continue
		if id == "board" and not course.graduated:
			continue
		if not reaches(id,feet):
			continue
		var point: Vector3 = objects[id].at
		var d := point.distance_squared_to(feet)
		if d < best:
			found = id
			best = d
	return found

func focus(id: String) -> Vector3:
	if Tryout.PANELS.has(id):
		return Site.frame("smith") * Tryout.PANELS[id].face
	if CONTACTS.has(id):
		return CONTACTS[id]
	if id == "pass_tray":
		return Site.frame("reception") * PASS_SLOT
	var target: Vector3 = objects[id].at + Vector3.UP * objects[id].lift
	if id == "timetable":
		target.x += .51
	elif id == "offers":
		target = Site.frame("council") * Vector3(.76,1.876,-3.647)
	return target

func text(source: String) -> String:
	return Language.t(source,"nearshore-rooms")

func caption(id: String) -> String:
	return text(objects[id].title)
