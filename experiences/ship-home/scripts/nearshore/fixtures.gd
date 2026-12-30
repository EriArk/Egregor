# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Contact points are in the same island space as the walker and the builders.
## Keep the foot target separate from the raised prompt on the object.
const Site = preload("site.gd")
const Landing = preload("../arrival_art/landing.gd")
const Rooms = preload("../nearshore_arch/rooms.gd")
const IntakeTray = preload("../nearshore_arch/intake_tray.gd")
const Language = preload("../game_language.gd")
const Foundry = preload("../city_works/works.gd")
const Energy = preload("../city_power/park.gd")
const Loft = preload("../slipway_art/loft.gd")
const Pods = preload("../campus_arch/pods.gd")
const Studios = preload("../campus_arch/syllabus.gd")
const Tryout = preload("../school_range/tryout.gd")
const PASS_SLOT := IntakeTray.SLOT
const CONTACTS := {"old_mat":Site.LANDING+Landing.SHORE_BIRD,
	"load_meter":Energy.PANEL_FACE, "press":Foundry.REPORT_FACE,
	"collar":Loft.JOINT, "fastener":Foundry.JOINT_FACE}
var objects := {}
var _reception := Site.frame("reception")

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
	# Use the mounted room when available. Model-only scenes use the town plan.
	var room := IntakeTray.reception(isle)
	_reception = room.transform if room else Site.frame("reception")
	add("pass_tray",_reception*IntakeTray.STAND,IntakeTray.REACH,"Open tray")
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

func nearest_tray(feet: Vector3) -> bool:
	if not objects.has("pass_tray"):
		return false
	var at: Vector3 = objects.pass_tray.at
	return absf(at.y-feet.y) < .30 and at.distance_squared_to(feet) < 1.48 * 1.48


func reaches(id: String, feet: Vector3) -> bool:
	if not objects.has(id):
		return false
	var point: Vector3 = objects[id].at
	# The entire tray circle is on the visitor's side of the counter.
	if id == "pass_tray" and absf(point.y-feet.y) >= .30:
		return false
	return absf(point.y-feet.y) < .76 and point.distance_squared_to(feet) < objects[id].distance

# The light hoop is 1.6 m across. The two uprights are on the Z axis.
# The actor's centre has to be inside the hoop with space for shoulders.
func in_reader(feet: Vector3) -> bool:
	if not objects.has("reader"):
		return false
	var delta: Vector3 = feet - objects.reader.at
	return absf(delta.y) < .26 and absf(delta.z) < .44 and Vector2(delta.x,delta.z).length_squared() < .64 * .64


func available(id: String, feet: Vector3, course) -> bool:
	if id == "old_mat" and not course.completed("rise"):
		return false
	if id == "pass_tray" and not course.completed("allot"):
		return false
	if id == "reader" and not course.completed("stabilize") and (not course.completed("register") \
			or not course.examined("scanner_brief") or not in_reader(feet)):
		return false
	if id == "mirror" and not course.completed("settle"):
		return false
	if id == "chamber" and not course.completed("stabilize"):
		return false
	if id == "board" and not course.graduated:
		return false
	return reaches(id,feet)


func nearest(feet: Vector3, course, best: float) -> String:
	var found := ""
	for id: String in objects:
		if not available(id,feet,course):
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
		return _reception * PASS_SLOT
	var target: Vector3 = objects[id].at + Vector3.UP * objects[id].lift
	if id == "timetable":
		target.x += .51
	elif id == "offers":
		target = Site.frame("council") * Vector3(.76,1.876,-3.647)
	return target

func text(source: String) -> String:
	return Language.t(source,"nearshore-rooms")

func caption(id: String) -> String:
	if id == "pass_tray":
		return Language.t(objects[id].title,"arrival-counter")
	return text(objects[id].title)
