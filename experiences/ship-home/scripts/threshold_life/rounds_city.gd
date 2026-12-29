# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Daily timetables in island metres. Only the public hall and its seats
## belong to a house call. The captain's dorm and the gate stay on Rounds.
const Shift = preload("shift.gd")
const Walk = preload("walk.gd")
const Site = preload("../nearshore/site.gd")
const Biome = preload("../island_biome.gd")
const North = preload("../city_north/residence.gd")
const Green = preload("../city_gardens/green.gd")
const Freight = preload("../city_freight/lane.gd")
const X := Vector3.RIGHT
const Z := Vector3.BACK
const HOME := "residence"
const EAST := [HOME,"college","campus","green","depot","embankment"]
# ID, local hour of taking over, walking speed. Order within a district
# chooses the actual job, not a random stop. Late relays cross midnight.
const DUTIES := {
	"residence": [["pipit",6.4,1.28],["pear",5.8,1.04],["plume",7.9,1.14],
		["twill",10.2,1.09],["larch",13.1,1.17],["wisp",21.6,1.01]],
	"college": [["proof",6.6,1.03],["loupe",7.8,1.12],["coil",12.5,1.19]],
	"campus": [["slate",8.1,1.18],["chime",7.1,1.27],["lumen",17.3,1.09]],
	"green": [["heron",6.2,1.12],["sorrel",5.3,1.09],["swift",7.5,1.29],
		["moss",13.2,1.16],["elm",17.7,1.08]],
	"depot": [["seal",5.5,1.17],["parcel",7.4,1.29],["tally",8.2,1.16],
		["weft",13.6,1.21],["wick",21.4,1.03]],
	"forge": [["flint",5.9,1.14],["ocher",7.7,1.17],["rib",6.9,1.22],
		["batten",10.6,1.12],["cable",14.5,1.24],["spark",21.7,1.09]],
	"utility": [["delta",7.2,1.19],["amp",5.6,1.11],["reedbed",13.7,1.15],["fuse",21.3,1.07]]
}
const HOMES := ["shell","kite","reef","lantern","rain"]
const ALLEYS := ["orchard","veranda","veranda","lantern","veranda"]
var _north := North.routes()
var _streets: Dictionary[String, PackedVector3Array] = {}

func build(plan) -> Dictionary[String, Shift]:
	var result: Dictionary[String, Shift] = {}
	var day := Biome.describe(Site.KEY,"ridge")
	var hour: float = day.cycle / 24.
	# Request each public link once. In particular, do not route a depot
	# commute across the passenger pier, occupied pad or the landing mats.
	_streets[HOME] = PackedVector3Array([North.ENTRY])
	for place: String in ["forge","utility","college"]:
		_streets[place] = plan.route(North.ENTRY,plan.stops[place])
	_streets.campus = PackedVector3Array([Site.at("college"),Site.at("colonnade"),
			Vector3(59,6,-18),Site.at("campus")])
	for place: String in ["green","depot","embankment"]:
		var previous: String = EAST[EAST.find(place)-1]
		_streets[place] = plan.route(Site.at(previous),plan.stops[place])
	for place: String in _streets:
		var street: PackedVector3Array = _streets[place]
		var edge := EAST.find(place)
		var origin := Site.at(EAST[edge-1]) if edge > 0 else North.ENTRY
		if street.is_empty() or not street[0].is_equal_approx(origin) or not street[-1].is_equal_approx(Site.at(place)):
			push_error("Threshold: disconnected street to " + place)
			return result
		_streets[place] = _bends(street)
	var number := 0
	for place: String in DUTIES:
		var team: Array = DUTIES[place]
		for job in team.size():
			var row: Array = team[job]
			var shift := Shift.new(day.cycle)
			var inbound := _commute(place,number,row[2],false)
			shift.start = (row[1] - day.offset) * hour - inbound.length
			shift.add(inbound)
			var patrol := _duty(place,job,row[2])
			if not patrol.ready():
				push_error("Threshold: incomplete duty for " + row[0])
				continue
			# End on a completed patrol. Never time-stretch the walk cycle
			# or cut from the middle of a ramp to the start of a break.
			shift.add(patrol, maxi(1,roundi((3.65 + .16 * job) * hour / patrol.length)))
			shift.add(_recess(place,job,row[2]))
			shift.add(patrol, maxi(1,roundi((4.3 - .12 * job) * hour / patrol.length)))
			shift.add(_commute(place,number,row[2],true))
			if shift.ready():
				result[row[0]] = shift
			else:
				push_error("Threshold: disconnected shift for " + row[0])
			number += 1
	return result

# Plan samples at most 1.35 m apart for navigation. A Walk only needs
# actual changes of direction and grade. Compact each shared link once.
static func _bends(street: PackedVector3Array) -> PackedVector3Array:
	var bends := PackedVector3Array()
	for at: Vector3 in street:
		if bends.size() > 1 and bends[-2].direction_to(bends[-1]).distance_squared_to(
				bends[-1].direction_to(at)) < .000001:
			bends[-1] = at
		else:
			bends.append(at)
	return bends

static func _begin(at: Vector3, speed: float) -> Walk:
	var path := Walk.new()
	path.repeat = false
	path.speed = speed
	path.end = at
	return path

# Stay in the right-hand half of a shared path. Keep both endpoints and
# every grade change. Never patrol a bend across the verge or under a ramp.
static func _move(path: Walk, place: String, points: PackedVector3Array) -> void:
	var road := PackedVector3Array([path.end])
	for p: Vector3 in points:
		if road[-1].is_equal_approx(p):
			continue
		var last := road[-1]
		if last.distance_squared_to(p) > 16.:
			var step := last.direction_to(p) * 1.32
			road.append(last+step)
			road.append(p-step)
		road.append(p)
	var track := road.duplicate()
	for i in range(1,road.size()-1):
		var a := (road[i]-road[i-1]).slide(Vector3.UP)
		var b := (road[i+1]-road[i]).slide(Vector3.UP)
		var right := (a.normalized()+b.normalized()).cross(Vector3.UP)
		if not is_equal_approx(road[i].y,road[i-1].y):
			right = a.normalized().cross(Vector3.UP)*2.
		elif not is_equal_approx(road[i].y,road[i+1].y):
			right = b.normalized().cross(Vector3.UP)*2.
		track[i] += right * minf(.17,.21 * minf(a.length(),b.length()))
	path.walk(place,track)

static func _visit(path: Walk, place: String, via: Array, face: Vector3, action: String, seconds: float) -> void:
	_move(path,place,PackedVector3Array(via))
	path.stay(place,path.end,face,action,seconds)

# A named street always ends at a public entrance. Only the internal
# cross-court from west to south is outside Plan, inside the Academy.
func _road(place: String) -> PackedVector3Array:
	var end := EAST.find(place)
	if end <= 1:
		return _streets[place].duplicate()
	var street := PackedVector3Array()
	for i in range(1,end+1):
		street.append_array(_streets[EAST[i]])
	return street

func _commute(place: String, number: int, speed: float, returning: bool) -> Walk:
	var house := number % HOMES.size()
	var row: Array = North.HOMES[HOMES[house]]
	var centre := Vector3(row[0].x,North.ENTRY.y,row[0].y)
	var side := 1. if number % 10 < 5 else -1.
	var offset := .8 * (floori(number / 10.) % 3 - 1)
	var basis := Basis(Vector3.UP,row[1])
	# Foyer._niche: the tables are opposite the postboxes. Each seat has
	# an aisle position .651 m in front of the actual cushion centre.
	var table := centre + basis * Vector3(side*1.45,0,-side*(1.74+offset))
	var seat := centre + basis * Vector3(side*1.931,0,side*(1.84+offset))
	var street := _road(place)
	var home: PackedVector3Array = _north[ALLEYS[house]].duplicate()
	if house in [1,4]:
		home.reverse()
	# Cut the supplied route at the hall rather than drawing a diagonal
	# from the public entrance through neighbouring buildings.
	var cut := 1
	while cut < home.size() and not Geometry3D.get_closest_point_to_segment(
			centre,home[cut-1],home[cut]).is_equal_approx(centre):
		cut += 1
	var path := _begin(Site.at(place) if returning else table,speed)
	if cut == home.size():
		path.valid = false
		return path
	home.resize(cut)
	home.append(centre)
	if returning:
		street.reverse()
		_move(path,HOME,street)
		home.append(seat)
		_move(path,HOME,home)
		path.stay(HOME,seat,seat-basis.x*side,"meal",66.+4.*(number%8),true)
		_visit(path,HOME,[centre,table],table+basis.x*side,"unpack",28.)
	else:
		path.stay(HOME,table,table+basis.x*side,"read",27.+3.*(number%7))
		home.reverse()
		_move(path,HOME,home)
		_move(path,place,street)
	return path

func _duty(place: String, job: int, speed: float) -> Walk:
	var path := _begin(Site.at(place),speed)
	match place:
		HOME: _terraces(path,job)
		"college","campus": _school(path,place,job)
		"depot": _gates(path,job)
		"green": _park(path,job)
		"forge": _works(path,job)
		"utility": _power(path,job)
	return path

# Split a North circuit at a side visit, preserving all surveyed corners.
# A gardener and a post runner can meet in the same hall without standing
# in one another. The belvedere is approached over both real inclines.
func _terraces(path: Walk, job: int) -> void:
	var key: String = ["veranda","orchard","lantern","lantern","veranda","orchard"][job]
	var lane: PackedVector3Array = _north[key]
	var calls: Dictionary
	match key:
		"orchard":
			calls = {
				3:[Vector3(-42,6,-40),Z,"file" if job == 5 else "report"],
				8:[Vector3(-31.5,6,-54),-Z,"check" if job == 5 else "inspect"]}
		"lantern":
			calls = {
				5:[Vector3(14,6,-44),X,"measure" if job == 2 else "sketch"],
				9:[Vector3(-6,6,-69),-X,"report" if job == 2 else "fit"]}
		"veranda":
			calls = {
				5:[Vector3(-42,6,-72),-X,"file" if job == 0 else "fit"],
				11:[Vector3(-18.95 if job == 0 else -12.,lane[10].y,-92),Z,"read" if job == 0 else "check"],
				17:[Vector3(14,6,-73),X,"unpack" if job == 0 else "inspect"],
				23:[Vector3(-4,6,-40),-Z,"pack" if job == 0 else "report"]}
	var points := PackedVector3Array()
	for i in range(1,lane.size()):
		if calls.has(i):
			var visit: Array = calls[i]
			var at: Vector3 = visit[0]
			var dir: Vector3 = visit[1]
			if not Geometry3D.get_closest_point_to_segment(at,lane[i-1],lane[i]).is_equal_approx(at):
				path.valid = false
				return
			var look := at + dir * 3.
			var stop := at + dir * 1.39
			if key == "veranda" and i == 11:
				stop = at + Z * 3.5
				look = North.ENTRY
			elif job in [3,4,5]:
				stop = at - dir * 1.39
				look = at - dir * 3.
			points.append(at)
			points.append(stop)
			_move(path,HOME,points)
			path.stay(HOME,stop,look,visit[2],34.+float((job*7+i)%19))
			points = PackedVector3Array([at])
		points.append(lane[i])
	_move(path,HOME,points)

static func _school(path: Walk, place: String, job: int) -> void:
	var crossing := Vector3(59,6,-18)
	var trees := Vector3(59,6,-35.5)
	var id: String = DUTIES[place][job][0]
	if place == "college":
		var back := []
		if id == "coil":
			_service_round(path,crossing)
		else:
			var x: float = [59.,74.5][job]
			var north := Vector3(x,6,-35.5)
			var stand := Vector3(x+1.09,6,-46.+2.*job)
			_visit(path,place,[crossing,trees,north,stand],stand + X,
					["study","measure"][job],58.+job*6.)
			back = [north,trees,crossing]
		var ledge := Vector3(47.+job*14.,6,-16.44)
		_visit(path,place,back + [Vector3(ledge.x,6,-18),ledge],
				ledge+Z,["file","inspect","report"][job],49.)
		_move(path,place,PackedVector3Array([Vector3(ledge.x,6,-18),Site.at(place)]))
	else:
		var mark := Vector3(57.65,6,10.-job*7.)
		_visit(path,place,[Vector3(59,6,mark.z),mark],mark-X,
				["sketch","practice","check"][job],48.+job*5.)
		var glass := Vector3(65.+job*9.,6,-19.57)
		_visit(path,place,[crossing,Vector3(glass.x,6,-18),glass],glass-Z,
				["measure","study","inspect"][job],57.)
		if id == "chime":
			_course_table(path,crossing)
		else:
			_move(path,place,PackedVector3Array([Vector3(glass.x,6,-18),crossing,Site.at(place)]))

# The north pier closes the direct route from the arch. Turn at the east
# avenue, then at the chart fork. Work on the exhibit side of both aisles,
# leaving the compass, the boarding marks and the waiting bench clear.
static func _service_round(path: Walk, crossing: Vector3) -> void:
	var fork := Site.at("studios")
	var east := Vector3(crossing.x,fork.y,fork.z)
	var flight := fork + Vector3(1.68,0,2.63)
	var rack := fork + Vector3(1.68,0,-2.63)
	path.walk("studios",PackedVector3Array([path.end,Site.at("colonnade"),crossing,east,fork,
			fork+Z*2.63,flight]))
	path.stay("studios",flight,flight+Z,"fit",70.)
	path.walk("studios",PackedVector3Array([flight,fork+Z*2.63,fork-Z*2.63,rack]))
	path.stay("studios",rack,rack-Z,"check",56.)
	path.walk("college",PackedVector3Array([rack,fork-Z*2.63,fork,east,crossing]))

# Chime comes from the practice wing display, keeps to the opposite end
# of the table and sketches the model's approach before heading back.
static func _course_table(path: Walk, crossing: Vector3) -> void:
	var fork := Site.at("studios")
	var corner := crossing + X*.84
	var east := Vector3(corner.x,fork.y,fork.z+.82)
	var table := fork + Vector3(2.94,0,2.63)
	var turn := Vector3(table.x,table.y,east.z)
	path.walk("studios",PackedVector3Array([path.end,Vector3(path.end.x,6,crossing.z),
			corner,east,turn,table]))
	path.stay("studios",table,table+Z,"study",42.)
	path.stay("studios",table,table-X,"salute",2.4)
	path.stay("studios",table,table+Z-X*.46,"sketch",56.)
	path.walk("campus",PackedVector3Array([table,turn,east,corner,Site.at("campus")]))

static func _gates(path: Walk, job: int) -> void:
	# Approach the live loading apron from the marked pedestrian aisle.
	# Stop before the shutter even when it is open. The pallet centre and
	# the player's control panel on the other side remain unoccupied.
	for turn in 2:
		var index := (job + turn) % Freight.GATES.size()
		var x: float = Freight.GATES[index] + 2.5
		var mouth := Vector3(x,0,80)
		var station := Vector3(x,0,86.2 + 1.24*job)
		_visit(path,"depot",[mouth,station],Freight.pad(index),
				["measure","pack","file","signal","inspect"][job],44.+job*3.)
		var shelter := Vector3(x-1.5+job,0,76.25)
		_visit(path,"depot",[mouth,shelter],shelter-Z,"report" if turn == 0 else "read",22.+job)
	_move(path,"depot",PackedVector3Array([Vector3(path.end.x,0,80),Site.at("depot")]))

static func _park(path: Walk, job: int) -> void:
	# The two links meet the same oval as the running-track inlay.
	# Enter from the west, leave by the shorter southern link.
	var points := PackedVector3Array()
	var start := -PI + asin(7. / Green.AXES.y)
	var finish := PI - asin(6.5 / Green.AXES.y)
	for i in 33:
		var radial := Vector2.from_angle(lerpf(start,finish,i/32.))
		var p := Green.HUB + radial * Green.AXES
		var at := Vector3(p.x,Green.LEVEL,p.y)
		points.append(at)
		if i == 4+job or i == 26-job:
			var side := Vector3(radial.x,0,radial.y)
			var spot := at - side * 1.04
			points.append(spot)
			_move(path,"green",points)
			var what: String = ["measure","inspect","practice","sketch","check"][job]
			path.stay("green",spot,spot-side,what,12. if job == 2 else 37.+job*4.)
			points = PackedVector3Array([at])
	points.append(Vector3(Green.AVENUE_X,Green.LEVEL,45.5))
	points.append(Site.at("parkwalk"))
	points.append(Site.at("green"))
	_move(path,"green",points)

static func _works(path: Walk, job: int) -> void:
	var apron := Vector3(-77.28,0,40)
	if job in [2,3,5]:
		var stair := Vector3(-67,0,51.85)
		var top := Vector3(-91,5.04,51.85)
		# Enter the observation ramp head-on, beyond the end of its rail.
		var turn := Vector3(-65,0,40)
		var run_in := Vector3(turn.x,0,stair.z)
		var view := Vector3(-118.+(job-2)*1.59,5.04,51.27)
		_visit(path,"forge",[turn,run_in,stair,top,Vector3(view.x,top.y,top.z),view],Vector3(-110,2,40),
				"measure" if job == 2 else ("sketch" if job == 3 else "signal"),65.)
		var rail := Vector3(-95.-job*1.7,5.04,51.23)
		_visit(path,"forge",[Vector3(view.x,top.y,top.z),Vector3(rail.x,top.y,top.z),rail],
				rail-Z,"report" if job == 5 else "study",38.)
		_move(path,"forge",PackedVector3Array([top,stair,run_in,turn,Site.at("forge")]))
	else:
		var north := Vector3(-77.28,0,29.+1.36*job)
		var south := Vector3(-77.28,0,58.-.87*job)
		_visit(path,"forge",[apron,north],north-X,{0:"fit",1:"measure",4:"check"}[job],54.)
		_visit(path,"forge",[apron,south],south+Z,"signal" if job == 4 else "inspect",42.)
		_move(path,"forge",PackedVector3Array([apron,Site.at("forge")]))

static func _power(path: Walk, job: int) -> void:
	var north := Vector3(-70.-job*5.1,6,-17.42)
	var south := Vector3(-95.+job*3.3,6,-14.55)
	_visit(path,"utility",[north],north-Z,["measure","fit","inspect","check"][job],47.+job*4.)
	_visit(path,"utility",[Vector3(north.x,6,-16),Vector3(south.x,6,-16),south],
			south+Z,"report" if job == 3 else "inspect",41.)
	_move(path,"utility",PackedVector3Array([Vector3(south.x,6,-16),Site.at("utility")]))

func _recess(place: String, job: int, speed: float) -> Walk:
	# Quieter walks off duty. An evening work party still takes a break
	# after midnight. Stay to the side of the path while watching traffic.
	var path := _begin(Site.at(place),speed*.91)
	var out := PackedVector3Array()
	var stop: String
	var look: Vector3
	if place in ["utility","forge"]:
		out = _road(place)
		out.reverse()
		stop = HOME
		var lane: PackedVector3Array = _north.orchard
		out.append_array(lane.slice(1,3))
		var x := -39.5-job*.97
		var side := 1. if place == "utility" else -1.
		out.append(Vector3(x,6,-40))
		out.append(Vector3(x,6,-40+side*1.32))
		look = out[-1]+Z*side
	elif place in [HOME,"green"]:
		if place == HOME:
			out = _road("college")
			stop = "college"
			var x := 43.+job*2.25
			out.append(Vector3(x,6,-18))
			out.append(Vector3(x,6,-19.55))
		else:
			out = _streets.green.duplicate()
			out.reverse()
			stop = "campus"
			out.append(Vector3(59,6,9.-job*2.65))
			out.append(Vector3(60.46,6,out[-1].z))
		look = out[-1]+Z
	elif place == "depot" and job % 2 == 0:
		out = _streets.embankment.duplicate()
		stop = "embankment"
		# Turn off before the ferry connection.
		out[-1] = Site.at(stop)+Z*(4.+job*2.)
		out.append(out[-1]+X*1.24)
		look = out[-1]+X
	else:
		stop = "green"
		if place == "depot":
			out = _streets.depot.duplicate()
			out.reverse()
		else:
			if place == "college":
				out.append_array(_streets.campus)
			out.append_array(_streets.green)
		var x := 76.+job*2.32
		var side := 1. if place == "college" else -1.
		if place == "depot":
			x = 75.+job*1.89
		out.append(Vector3(x,Green.LEVEL,32))
		out.append(Vector3(x,Green.LEVEL,32+1.44*side))
		look = out[-1]+Z*side
	_move(path,stop,out)
	path.stay(stop,path.end,look,"read" if job%2 == 0 else "sketch",71.+job*5.)
	path.stay(stop,path.end,out[-2],"salute",2.4)
	path.stay(stop,path.end,out[-2],"rest",28.)
	out.reverse()
	_move(path,place,out)
	return path
