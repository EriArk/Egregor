# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Portable stereo recorder. The receiving bells and the tape deck face +Z.
## All the workshop dimensions, including the tape travel, are millimetres.
const Bench = preload("../bazaar_stamp/counter_goods.gd")
const AXLE := Vector3(214,1124,224)
const PIVOT := Vector3(218,711,196)
const SWEEP := 1.09
const SUPPLY := 143.
const TAKEUP := 105.
const GUIDE := 322.
const TAPE_Y := 909.
const SPEED := 190.5

static var _case: ArrayMesh
static var _wheel: ArrayMesh
static var _pointer: ArrayMesh
static var _splice: ArrayMesh

var _reels: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _joint: MeshInstance3D


func build() -> void:
	if not _reels.is_empty():
		return
	if not _case:
		_case = RecorderBench.new().cabinet()
		_wheel = RecorderBench.new().flange()
		_pointer = RecorderBench.new().needle()
		_splice = RecorderBench.new().splice()
	_mount("Stand", _case, Vector3.ZERO, 46.)
	for side: float in [-1.,1.]:
		var mirror := Vector3(side,1,1)
		_reels.append(_mount("Supply" if side < 0 else "Takeup", _wheel, AXLE * mirror, 32.))
		_hands.append(_mount("Left" if side < 0 else "Right", _pointer, PIVOT * mirror, 16.))
	_joint = _mount("Splice", _splice, Vector3(0,TAPE_Y,216), 12.)
	var face := Marker3D.new()
	face.name = "Face"
	# Keep the swept portrait lens outside the physical cabinet. The
	# marker's unit frames both bells and the moving needles above a card.
	face.position = Vector3(0,1.282,.62)
	face.scale = Vector3.ONE * 1.58
	add_child(face)
	update_signal(0., 0., 0., true)


func _mount(id: String, shape: ArrayMesh, at: Vector3, reach: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = shape
	part.position = at * .001
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = reach
	part.visibility_range_end_margin = 1.
	add_child(part)
	return part


## Absolute transport time. Stopping the tape leaves both meters live.
func update_signal(seconds: float, left: float, right: float, running: bool) -> void:
	if _hands.is_empty():
		return
	_hands[0].rotation.z = lerpf(SWEEP, -SWEEP, clampf(left, 0., 1.))
	_hands[1].rotation.z = lerpf(SWEEP, -SWEEP, clampf(right, 0., 1.))
	if running:
		var travel := seconds * SPEED
		_reels[0].rotation.z = fposmod(travel / SUPPLY + .62, TAU)
		_reels[1].rotation.z = fposmod(travel / TAKEUP - .86, TAU)
		_joint.position.x = (fposmod(travel + 132., 2. * GUIDE) - GUIDE) * .001


class RecorderBench extends Bench:
	const NIGHT := Color("162639")
	const LACQUER := Color("16665f")
	const EDGE := Color("e4a44f")
	const ASH := Color("ac6442")
	const OXIDE := Color("713126")
	const CORAL := Color("ec5631")

	func cabinet() -> ArrayMesh:
		_stand()
		_chest()
		for side: float in [-1.,1.]:
			_receiver(side)
			_transport(side, SUPPLY if side < 0 else TAKEUP)
			_meter(side, Color("ffc469") if side < 0 else Color("80e7ac"))
		_head()
		return _finish_mesh()

	func _panel(o: Vector3, w: float, h: float, cut: float, depth: float, dye: Color, trade: int) -> void:
		var rim: Array[Vector3] = []
		for p in [[-w+cut,-h],[w-cut,-h],[w,-h+cut],[w,h-cut],
				[w-cut,h],[-w+cut,h],[-w,h-cut],[-w,-h+cut]]:
			rim.append(o + Vector3(p[0],p[1],0))
		_press(rim, Z * depth, dye, trade)

	# Four splayed ash legs. Only the flat rubber shoes reach the ground.
	func _stand() -> void:
		_panel(Vector3(0,608,-136),355,36,28,260,NIGHT,K.ENAMEL)
		_turn(Y*562, [[0,-175],[39,-175],[56,-151],[56,-123],[32,-112],[32,21]], BRASS,K.METAL,12)
		for sx: float in [-1.,1.]:
			for sz: float in [-1.,1.]:
				var foot := Vector3(470*sx,0,333*sz)
				var heel := foot + Y*34
				var post := Vector3(267*sx,604,83*sz)
				var axis := heel.direction_to(post)
				var length := heel.distance_to(post)
				_turn(foot, [[0,0],[55,0],[55,20],[46,34],[0,37]], NIGHT,K.ENAMEL,10)
				_turn(heel, [[32,-14],[34,73],[46,length-62],[46,length+4]], ASH,K.WOOD,8,axis)
				_turn(heel, [[37,-6],[40,48],[42,56,K.GLINT],[35,65]], BRASS,K.METAL,8,axis)
				_turn(post, [[45,-112],[53,-103,EDGE],[53,-89],[52,4]], LACQUER,K.ENAMEL,8,axis)
				var pin := heel + axis*210
				_tube([pin,Vector3(28*sx,425,26*sz)], [13,10], BRASS,K.METAL,6)
				_turn(pin, [[41,-16],[42,16]], WALNUT,K.WOOD,8,axis)

	func _chest() -> void:
		var o := Y*980
		_panel(o-Z*182,486,360,61,315,ASH,K.WOOD)
		_panel(o-Z*196,458,335,49,15,LACQUER,K.ENAMEL)
		_panel(o-Z*145,489,363,63,16,BRASS,K.METAL)
		_panel(o+Z*119,489,363,63,23,EDGE,K.METAL)
		_panel(o+Z*141,478,351,55,11,LACQUER,K.ENAMEL)
		_panel(o+Z*151,458,331,43,5,K.GOLD,K.METAL)
		_panel(o+Z*155,453,326,41,5,Color("103b40"),K.ENAMEL)
		# Leather-wrapped carrying bow between the two bells.
		_tube([Vector3(-145,1334,0),Vector3(-140,1422,0),Vector3(-116,1450,0),
			Vector3(116,1450,0),Vector3(140,1422,0),Vector3(145,1334,0)], [16],EDGE)
		_turn(Y*1450, [[16,-112],[25,-98],[28,0],[25,98],[16,112]], WALNUT,K.CLOTH,12,X)
		for side: float in [-1.,1.]:
			_turn(Vector3(145*side,1339,0), [[38,0],[33,15],[16,22]], BRASS,K.METAL,12)
			_detail = true
			for dy: int in [-236,0,236]:
				var bolt := o + Vector3(467*side,dy,152)
				_turn(bolt, [[9,0],[8,5],[0,6]], K.GLINT,K.METAL,8,Z)
				_stroke(bolt+Vector3(-6,-3,7),bolt+Vector3(6,3,7),Y*1.4,WALNUT)
			for j in 6:
				var slot := o + Vector3(side*217,28*j-70,-197)
				_stroke(slot-X*127,slot+X*127,Y*7,NIGHT)
			_detail = false
		_badge()

	# A little folded brass moth in the space between the reels.
	func _badge() -> void:
		var o := Vector3(0,1198,162)
		for side: float in [-1.,1.]:
			var u := X*side
			var ridge := o + u*32 + Y*33 + Z*10
			var tip := o + u*75 + Y*69
			_face(ridge,o,tip-Y*21,tip,K.GOLD,K.METAL)
			_face(ridge,tip,o+u*18+Y*50,o,K.GLINT,K.METAL)
			_face(o,o+u*35+Y*13,o+u*21-Y*25,o+u*9-Y*31,BRASS,K.METAL)
		_turn(o+Z*7, [[0,-44],[9,0],[6,27],[0,32]], K.GLINT,K.METAL,8)

	func _receiver(side: float) -> void:
		var mouth := Vector3(474*side,1528,145)
		var axis := Vector3(.39*side,.2,.9).normalized()
		var hinge := mouth - axis*331
		var socket := Vector3(hinge.x,1338,hinge.z+34)
		_tube([socket,hinge], [36,23], LACQUER,K.ENAMEL,10)
		_turn(socket, [[51,0],[49,12],[31,21]], BRASS,K.METAL,12)
		_turn(hinge, [[0,-64],[40,-59],[42,53],[31,68],[0,71]], EDGE,K.METAL,12,X*side)
		_turn(mouth, [[0,-402],[28,-400],[37,-374,BRASS],[51,-368],[53,-312],
			[43,-286],[46,-249],[68,-204]], LACQUER,K.ENAMEL,16,axis)
		_turn(mouth, [[48,-248],[55,-244],[62,-221],[60,-217]], K.GOLD,K.METAL,16,axis)
		_bell(mouth,axis)
		# Corrugated diaphragm inside its dark suspension, with a spun centre.
		_turn(mouth, [[92,-106],[92,-97],[85,-91],[76,-93],[73,-100]], NIGHT,K.ENAMEL,24,axis)
		_turn(mouth, [[76,-100],[71,-92],[65,-96,DEEP],[59,-88],[52,-92,JADE],
			[45,-85],[33,-81],[0,-80]], SILVER,K.METAL,24,axis)
		_turn(mouth, [[31,-82],[26,-73],[16,-69],[0,-68]], EDGE,K.METAL,16,axis)
		_lead(side,mouth-axis*392)

	# Eight shallow lobes run continuously from the lacquered neck over
	# the rolled lip and down the copper lining to the diaphragm.
	func _bell(o: Vector3, axis: Vector3) -> void:
		var u := Y.slide(axis).normalized()
		var v := axis.cross(u)
		var profile := [
			[57,-228,LACQUER],[94,-143,JADE],[149,-75,LACQUER],[204,-25,DEEP],
			[216,-20,EDGE],[220,-10,K.GOLD],[215,0,K.GLINT],[206,3,K.BONE],
			[197,-4,BRASS],[160,-31,EDGE],[121,-71,K.CU],[91,-104,WALNUT]]
		var last := 0
		for i in profile.size():
			var row: Array = profile[i]
			var a: Array = profile[maxi(0,i-1)]
			var b: Array = profile[mini(i+1,profile.size()-1)]
			var slope := Vector2(b[0]-a[0],b[1]-a[1]).normalized()
			var start := _sheet.vertices.size()
			var fold := maxf(0.,row[0]-92.)*.14
			for j in 32:
				var angle := TAU*j/32.
				var ray := u*cos(angle) + v*sin(angle)
				var valley := .5-.5*cos(8.*angle)
				var r: float = row[0]-fold*valley
				var p: Vector3 = o + ray*r + axis*(row[1]-fold*valley*.42)
				var n := ray*slope.y - axis*slope.x
				n += axis.cross(ray)*(4.*fold*sin(8.*angle)*(slope.y-.42*slope.x)/r)
				var tint: Color = row[2]
				_vertex(p,n.normalized(),tint.darkened(.22*valley),K.ENAMEL if i < 3 else K.METAL)
			if i > 0:
				_join(last,start,32)
			last = start

	func _lead(side: float, start: Vector3) -> void:
		var jack := Vector3(480*side,836,0)
		_turn(jack, [[37,0],[39,19],[24,28],[22,61],[15,71],[0,71]], BRASS,K.METAL,12,X*side)
		var path := [start]
		for p in [[310,1436,-265],[331,1410,-308],[394,1373,-320],
				[509,1317,-276],[585,1228,-193],[629,1097,-113],[643,944,-51],
				[665,821,-17],[658,744,0],[635,701,4],[605,694,4],
				[581,715,3],[579,747,1],[593,790,0],[590,815,0],[573,832,0],[544,836,0]]:
			path.append(Vector3(p[0]*side,p[1],p[2]))
		_tube(path,[12],NIGHT,K.CLOTH,8)

	# Each free span is the common outside tangent of a roll and its guide.
	# The flanges turn in front of the tape, leaving the winding visible.
	func _transport(side: float, radius: float) -> void:
		var centre := Vector3(AXLE.x*side,AXLE.y,0)
		var hub := centre + Z*160
		_turn(hub, [[178,0],[178,8],[171,16,BRASS],[157,17],[0,17]], NIGHT,K.METAL,32,Z)
		_turn(hub, [[radius,17],[radius,48],[radius-4,50,OXIDE],[radius-14,50],
			[radius-18,50,OXIDE],[49,50],[0,50]], Color("41222a"),K.CLOTH,32,Z)
		var guide := Vector3(GUIDE*side,TAPE_Y+24,0)
		var span := centre.direction_to(guide)
		var radial := span.rotated(Z,side*acos((radius-24.)/centre.distance_to(guide)))
		_ribbon(centre + radial*radius,guide + radial*24)
		_turn(guide+Z*160, [[24,0],[24,59],[35,60],[36,68],[30,73,K.GLINT],
			[19,73],[14,79,NIGHT],[0,80]], BRASS,K.METAL,16,Z)

	func _ribbon(a: Vector3, b: Vector3) -> void:
		var edge := Z.cross(a.direction_to(b))
		var start := a + Z*213
		var end := b + Z*213
		_face(start-edge*6,end-edge*6,end+edge*3,start+edge*3,OXIDE,K.CLOTH)
		_face(start+edge*3,end+edge*3,end+edge*6,start+edge*6,Color("ce7948"),K.METAL)
		for sign_y: float in [-1.,1.]:
			var offset := edge*6*sign_y
			_face(start+offset,end+offset,end+offset-Z*31,start+offset-Z*31,WALNUT,K.CLOTH)

	func _head() -> void:
		_ribbon(Vector3(-GUIDE,TAPE_Y,0),Vector3(GUIDE,TAPE_Y,0))
		_panel(Vector3(0,936,160),58,19,6,64,NIGHT,K.ENAMEL)
		_panel(Vector3(0,920,221),69,35,13,14,EDGE,K.METAL)
		_panel(Vector3(0,920,234),61,28,11,9,WINE,K.ENAMEL)
		for i in range(-2,3):
			var top := Vector3(15*i,932,244)
			_stroke(top-Y*24,top,X*3,K.GLINT,K.METAL)
		var knob := Vector3(0,765,160)
		_turn(knob, [[34,0],[35,17],[27,22,K.GLINT],[26,43],[20,48],[0,48]], NIGHT,K.ENAMEL,16,Z)
		_stroke(knob+Z*49,knob+Vector3(-11,17,49),X*3,K.MILK)

	func flange() -> ArrayMesh:
		_turn(Vector3.ZERO, [[136,0],[161,0],[168,5],[167,13],[162,17,K.GLINT],
			[144,17],[137,12],[136,0]], EDGE,K.METAL,32,Z)
		for i in 3:
			var ray := Y.rotated(Z,TAU*i/3.)
			var across := Z.cross(ray)
			_press([ray*34-across*26,ray*143-across*16,ray*145+across*35,ray*34+across*22],
				Z*13,K.BONE,K.METAL)
			_detail = true
			_stroke(ray*57+Z*14,ray*131+across*10+Z*14,across*5,JADE,K.ENAMEL)
			_detail = false
		_turn(Vector3.ZERO, [[42,-21],[52,0],[53,14],[46,20,K.GLINT],[39,20],[28,18],[0,18]], JADE,K.ENAMEL,24,Z)
		_turn(Vector3.ZERO, [[23,17],[24,29],[17,36],[0,36]], K.GOLD,K.METAL,12,Z)
		_stroke(Vector3(-13,0,37),Vector3(13,0,37),Y*3,NIGHT)
		_face(Vector3(-17,161,19),Vector3(0,128,19),Vector3(22,161,19),Vector3(22,161,19),CORAL,K.ENAMEL)
		return _finish_mesh()

	func splice() -> ArrayMesh:
		# The joint passes behind both guide caps before it wraps round.
		_face(Vector3(-9,-6,0),Vector3(2,-6,0),Vector3(9,6,0),Vector3(-2,6,0),K.MILK)
		var strip := _sheet.mesh()
		strip.surface_set_material(0,K.Finish.shared())
		return strip

	func _meter(side: float, glow: Color) -> void:
		var frame := Vector3(PIVOT.x*side,770,160)
		_panel(frame,178,100,25,13,WALNUT,K.WOOD)
		_panel(frame+Z*12,173,96,22,11,EDGE,K.METAL)
		_panel(frame+Z*22,164,87,16,5,NIGHT,K.ENAMEL)
		# Backlight falls away under the bezel. No lamp or glass overlay.
		var rim := _sheet.vertices.size()
		for p in [[-144,-81],[144,-81],[157,-68],[157,68],[144,81],[-144,81],[-157,68],[-157,-68]]:
			var dye := glow.darkened(.20 if p[1] < 0 else .09)
			_vertex(frame+Vector3(p[0],p[1],29),Z,dye,K.LIT)
		var lamp := _vertex(frame+Z*29,Z,glow.lightened(.23),K.LIT)
		_strip(_sheet.indices,rim,lamp,8,false,true,1)
		_strip(_far,rim,lamp,8,false,true,1)
		var pivot := Vector3(frame.x,PIVOT.y,191)
		var red := Color("b53022")
		for i in 24:
			var u := Y.rotated(Z,SWEEP*(1.-i/12.))
			var v := Y.rotated(Z,SWEEP*(1.-(i+1)/12.))
			var ink := NIGHT if i < 20 else red
			var radius := 129. if i < 20 else 121.
			_face(pivot+u*radius,pivot+v*radius,pivot+v*134,pivot+u*134,ink)
		_detail = true
		for i in 13:
			var ray := Y.rotated(Z,SWEEP*(1.-i/6.))
			var major := i%3 == 0
			_stroke(pivot+Z+ray*(98 if major else 111),pivot+Z+ray*129,
				ray.cross(Z)*(4.5 if major else 2.), NIGHT if i < 10 else red)
		for sx: float in [-1.,1.]:
			var screw := pivot + Vector3(sx*132,3,0)
			_turn(screw, [[7,0],[6,4],[0,5]], BRASS,K.METAL,8,Z)
		_detail = false

	func needle() -> ArrayMesh:
		_face(Vector3(-6,-15,0),Vector3(6,-15,0),Vector3(3,119,0),Vector3(-3,119,0),NIGHT)
		_face(Vector3(-5,98,1),Vector3(5,98,1),Vector3(0,136,1),Vector3(0,136,1),WINE)
		_turn(Vector3.ZERO, [[17,0],[16,5],[13,8,BRASS],[8,9,K.GLINT],[0,10]], NIGHT,K.METAL,12,Z)
		return _finish_mesh()
