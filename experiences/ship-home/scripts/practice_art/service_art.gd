# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One shore, two fixed sheets, one sheet for completed work and one lever.
## Local X = 0 is the contact plane. All relief is cut back into the case.
const K = preload("bay.gd")
const Service = preload("service_targets.gd")
const SIGNAL := "service_signal"
const SEAM := "service_seam"
const CIRCUIT := "service_circuit"
const SOIL := "service_soil"
const HANDLE := "service_handle"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LIMIT := 49.
const STOP := .54
const SPLIT := [
	Vector3(.025,-.267,-.019),Vector3(.025,-.16,.028),Vector3(.025,-.079,-.035),
	Vector3(.025,.004,.0),Vector3(.025,.098,-.023),Vector3(.025,.164,.036),
	Vector3(.025,.267,.008),
]

var k: K
var _writer: K
var _work: MeshInstance3D
var _lever: MeshInstance3D
var _marks := {}
var _pulled := false
# The first sync must set the physical rest angle, even at zero travel.
var _travel := -1.
var _motion := false


# Fixed housings share each yard's existing close-detail surface. The
# contact planes come from Service, so keep the original flight envelopes.
func build(bay: K) -> void:
	if bay.kind not in ["range","ring"]:
		return
	k = bay
	k.seal()
	k.use(K.CARVING)
	if k.kind == "ring":
		_handle()
	else:
		_stands()
	k.flush()
	k.use(K.FRAME)
	k.place(-k.root.position)
	k = null


func _stands() -> void:
	_writer = k
	for id: String in [SIGNAL,SEAM,CIRCUIT,SOIL]:
		_place(id)
		var spec: Dictionary = Service.TARGETS[id]
		match id:
			SIGNAL:
				_brackets(spec.size,-1.,35.4-spec.point.z)
				_lantern()
			SEAM:
				_stand(spec.size,spec.feet.y-spec.point.y)
				_plates()
			CIRCUIT:
				_stand(spec.size,spec.feet.y-spec.point.y)
				_switchboard()
			SOIL:
				_brackets(spec.size,1.,45.4-spec.point.z)
				_planter()
	_work = MeshInstance3D.new()
	_work.name = "FittedParts"
	_work.material_override = K.Finish.shared()
	_work.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_work.visibility_range_end = LIMIT
	_work.visibility_range_end_margin = 2.
	_work.hide()
	k.root.add_child(_work)


func ready() -> void:
	# Reuse one drawing sheet without retaining a whole gallery's CPU data.
	k = _writer
	_writer = null
	for i in k.sheets.size():
		k.sheets[i] = K.Sheet.new()
	k.use(K.FRAME)
	sync(null)


func _place(id: String) -> void:
	k.place(Service.TARGETS[id].point-k.root.position)


func sync(service) -> void:
	if not is_instance_valid(_work) or not is_instance_valid(_lever):
		return
	var live: bool = service is Object and is_instance_valid(service)
	var handle: Dictionary = service.state(HANDLE) if live else {}
	_pulled = handle.get("pulled",false)
	if not _pulled or not _motion:
		_turn(1. if _pulled else 0.)
	# Keep only active flags and the exact local strikes. Repeated syncs,
	# including a held beam, never recut a sheet or add scene nodes.
	var marks := {}
	if live:
		for id: String in [SIGNAL,SEAM,CIRCUIT,SOIL]:
			var row: Dictionary = service.state(id)
			var spec: Dictionary = Service.TARGETS[id]
			for flag: String in spec.effects.values():
				if row.get(flag,false):
					marks[flag] = row.get(flag+"_at",spec.point)-spec.point
	if marks == _marks:
		return
	_marks = marks
	if marks.is_empty():
		_work.hide()
		_work.mesh = null
		return
	k.begin_part()
	_place(SIGNAL)
	if marks.has("tethered"): _thread(marks.tethered)
	if marks.has("lit"): _beacon(marks.lit)
	if marks.has("sealed"):
		_place(SEAM)
		_weld()
	if marks.has("powered"):
		_place(CIRCUIT)
		_bridge()
	if marks.has("sprouted"):
		_place(SOIL)
		_sprout(marks.sprouted)
	_work.mesh = k.sheet.mesh()
	k.use(K.FRAME)
	_work.show()


# Without a motion clock sync settles directly into each detent. Leaving
# a loan always restores the handle immediately, even during the swing.
func tick(dt: float, reduced: bool) -> void:
	if not is_instance_valid(_lever):
		return
	_motion = not reduced
	if not _pulled or _travel >= 1. or not is_finite(dt):
		return
	_turn(1. if reduced else minf(1.,_travel+maxf(0.,dt)/.24))


func _turn(fraction: float) -> void:
	if _travel == fraction:
		return
	_travel = fraction
	_lever.basis = Basis(X,lerpf(STOP,PI-STOP,smoothstep(0.,1.,fraction)))


# Short wall dogs over the sand stops and two narrow, through-bolted feet
# on the dividing marks. No crossbar runs through a firing lane.
func _brackets(size: Vector3, side: float, wall: float) -> void:
	for sign_y: float in K.SIDES:
		var a := Vector3(.075,sign_y*size.y*.32,wall-side*.11)
		var b := Vector3(.075,a.y,side*(size.z*.5-.026))
		k.box(a,Vector3(.09,.134,.076),K.INDIGO,K.ENAMEL)
		k.beam(a,b,.047,.06,K.CU,K.METAL,X)
		k.beam(a-Y*.057,b,.026,.035,K.GOLD,K.METAL,X)


func _stand(size: Vector3, floor_y: float) -> void:
	var foot := Vector3(.06,floor_y,0)
	var neck := Vector3(.078,-size.y*.5-.08,0)
	k.pad(foot+Y*.035,Vector3(.12,.07,.34),.024,K.PLATE,K.METAL)
	k.beam(foot+Y*.05,neck+Y*.09,.095,.076,K.OAK,K.WOOD,X)
	k.box(foot+Y*.113,Vector3(.111,.094,.154),K.CU,K.METAL)
	for side: float in K.SIDES:
		k.drum(foot+Y*.075+Z*.126*side,.019,.021,K.GOLD,K.METAL,-1.,6)
		k.beam(neck-Y*.088,neck+Y*.067+Z*.116*side,.044,.055,K.INDIGO,K.ENAMEL,X)
	k.box(neck+Y*.047,Vector3(.084,.071,.292),K.GOLD,K.METAL)


# A boat lantern in a brass cage, with a line reel and fairlead below it.
func _lantern() -> void:
	k.box(Vector3(.085,-.095,0),Vector3(.07,.51,.42),K.INDIGO,K.ENAMEL)
	k.box(Vector3(.113,.255,0),Vector3(.014,.19,.42),K.DARK,K.METAL)
	k.pad(Vector3(.063,.147,0),Vector3(.11,.047,.42),.039,K.CU,K.METAL)
	k.pad(Vector3(.064,.234,0),Vector3(.084,.138,.241),.032,K.DARK,K.GLASS)
	k.pad(Vector3(.06,.314,0),Vector3(.12,.041,.356),.044,K.GOLD,K.METAL)
	k.box(Vector3(.064,.34,0),Vector3(.074,.02,.157),K.CARMINE,K.ENAMEL)
	for side: float in K.SIDES:
		k.rod(Vector3(.058,.16,side*.176),Vector3(.058,.318,side*.147),.019,K.GOLD,K.METAL)
		k.box(Vector3(.044,-.092,side*.194),Vector3(.045,.503,.029),K.CU,K.METAL)
		k.drum(Vector3(.061,-.233+side*.076,-.086),.057,.023,K.GOLD,K.METAL)
	k.drum(Vector3(.062,-.233,-.086),.046,.137,K.LINEN,K.CLOTH)
	for i in 3:
		k.drum(Vector3(.062,-.274+i*.041,-.086),.048,.013,K.CARMINE,K.CLOTH)
	k.hoop(Vector3(.029,.061,.108),X,.055,.021,.051,K.GOLD,K.METAL,10)
	k.arrow(Vector3(.047,-.018,-.057),Y,Z,.065,K.LINEN)


# Keep the contact centre even on a grazing hit. Only the head shrinks.
func _pin(id: String, at: Vector3, radius: float, tint: Color, finish: int, recess := 0.) -> void:
	var half: Vector3 = Service.TARGETS[id].size*.5
	var r := minf(radius,minf(half.z-absf(at.z),half.y-absf(at.y)))
	if r > .002:
		k.rod(Vector3(recess,at.y,at.z),Vector3(.11,at.y,at.z),r,tint,finish,r*.65,6)


func _thread(at: Vector3) -> void:
	var guide := Vector3(.011,.061,.108)
	var bend := Vector3(.011,-.117,.025)
	k.beam(Vector3(.011,-.221,-.084),bend,.019,.008,K.MILK,K.CLOTH,X)
	k.beam(bend,guide,.019,.008,K.MILK,K.CLOTH,X)
	# A split pennant on the standing line remains visible even if the
	# free end is pinned immediately next to the guide.
	var a := Vector3(.005,-.112,.028)
	var b := Vector3(.005,-.038,.062)
	var notch := Vector3(.005,-.074,.14)
	k.face(a,b,Vector3(.005,-.044,.184),notch,K.CARMINE,K.CLOTH)
	k.face(a,notch,Vector3(.005,-.147,.17),Vector3(.005,-.147,.17),K.FLARE,K.CLOTH)
	var end := Vector3(0,at.y,at.z)
	var start := Vector3(.002,guide.y,guide.z)
	if start.distance_squared_to(end) > .0001:
		var edge := X.cross(end-start).normalized()*.01
		k.face(start-edge,start+edge,end,end,K.FOAM,K.CLOTH)
	# The ferrule seats under the beacon when both land at the same spot.
	_pin(SIGNAL,at,.022,K.GOLD,K.METAL,.003)


func _beacon(at: Vector3) -> void:
	k.pad(Vector3(.015,.233,0),Vector3(.027,.117,.221),.01,K.FLARE,K.LIT)
	for side: float in K.SIDES:
		k.box(Vector3(.009,.234,side*.083),Vector3(.018,.127,.016),K.GOLD,K.METAL)
		k.beam(Vector3(.019,.217,side*.106),Vector3(.019,.255,side*.2),.037,.026,K.FOAM,K.ENAMEL,X)
	_pin(SIGNAL,at,.041,K.GLINT,K.LIT)


# Two hull coupons, torn edges rolled into the dark gap. The repair
# follows those same bends with overlapping ridges of deposited metal.
func _plates() -> void:
	var size: Vector3 = Service.TARGETS[SEAM].size
	k.box(X*.089,Vector3(.062,size.y,size.z),K.DARK,K.METAL)
	for side: float in K.SIDES:
		var edge := side*(size.z*.5-.018)
		var tint := K.TEAL if side < 0. else K.INDIGO
		k.box(Vector3(.046,0,edge),Vector3(.049,.541,.036),K.CU,K.METAL)
		for i in SPLIT.size()-1:
			var a: Vector3 = SPLIT[i]+Z*.024*side
			var b: Vector3 = SPLIT[i+1]+Z*.024*side
			var lip := Vector3(.034,0,-side*.01)
			k.face(a,Vector3(a.x,a.y,edge),Vector3(b.x,b.y,edge),b,tint,K.ENAMEL)
			k.face(a,b,b+lip,a+lip,K.CU,K.METAL)
		var dog := Vector3(.035,side*.289,0)
		k.box(dog,Vector3(.061,.062,.37),K.PLATE,K.METAL)
		k.box(dog-X*.026,Vector3(.018,.039,.173),K.LINEN,K.ENAMEL)
		for z: float in K.SIDES:
			var bolt := dog+Z*.139*z
			k.rod(bolt-X*.035,bolt,.021,K.GOLD,K.METAL,-1.,6)


func _weld() -> void:
	var half := Z*.039
	for i in SPLIT.size()-1:
		var a: Vector3 = SPLIT[i]
		var b: Vector3 = SPLIT[i+1]
		for j in 3:
			var lo := a.lerp(b,j/3.)
			var hi := a.lerp(b,(j+1)/3.)
			var crown := lo.lerp(hi,.38)-X*.025
			k.face(lo-half,lo+half,crown,crown,K.GLINT,K.METAL)
			k.face(lo+half,hi+half,crown,crown,K.GOLD,K.METAL)
			k.face(hi+half,hi-half,crown,crown,K.LINEN,K.METAL)
			k.face(hi-half,lo-half,crown,crown,K.CU,K.METAL)


# Stand a chamfered joinery pad on edge, flush to the back of the socket.
func _case(id: String, cut: float, tint: Color) -> void:
	var size: Vector3 = Service.TARGETS[id].size
	# A full backing receives edge hits beyond the clipped enamel corners.
	k.box(X*(size.x-.007),Vector3(.014,size.y,size.z),K.PLATE,K.METAL)
	var frame := k.frame
	k.frame = frame*Transform3D(Basis(Z,-PI*.5),X*(size.x-.038))
	k.pad(Vector3.ZERO,Vector3(size.y-.012,.052,size.z-.012),cut,tint,K.ENAMEL)
	k.frame = frame


# Porcelain bushings and open copper rails feeding a three-pane pilot lamp.
func _switchboard() -> void:
	_case(CIRCUIT,.066,K.INDIGO)
	for side: float in K.SIDES:
		var pin := Vector3(.046,0,.14*side)
		var elbow := pin+Y*.16
		k.beam(pin,elbow-Y*.016,.032,.024,K.CU,K.METAL,X)
		k.beam(elbow,elbow-Z*.076*side,.032,.024,K.CU,K.METAL,X)
		k.rod(pin-X*.019,pin+X*.017,.083,K.MILK,K.ENAMEL,-1.,10)
		k.rod(pin-X*.033,pin,.051,K.CU,K.METAL,-1.,8)
		k.box(pin-X*.02+Y*.108,Vector3(.02,.024,.067),K.GOLD,K.METAL)
		k.arrow(Vector3(.053,-.14,.104*side),-Z*side,Y,.047,K.LINEN)
	k.box(Vector3(.041,.16,0),Vector3(.045,.094,.198),K.DARK,K.METAL)
	for i in 3:
		k.box(Vector3(.021,.16,(i-1)*.057),Vector3(.019,.057,.041),K.TEAL,K.GLASS)


func _bridge() -> void:
	k.box(X*.01,Vector3(.018,.068,.3),K.GOLD,K.METAL)
	k.box(X*.014,Vector3(.028,.114,.123),K.TEAL,K.ENAMEL)
	for side: float in K.SIDES:
		var lug := Vector3(0,0,.14*side)
		k.rod(lug,lug+X*.022,.039,K.GLINT,K.METAL,-1.,6)
	for i in 3:
		k.box(Vector3(.011,.16,(i-1)*.057),Vector3(.018,.061,.045),K.FOAM,K.LIT)


# A vertical bed of furrowed earth with a drip rail and a glazed catch lip.
func _planter() -> void:
	_case(SOIL,.052,K.OAK)
	k.box(X*.059,Vector3(.022,.399,.536),K.BEAM,K.STONE)
	for i in 4:
		var p := Vector3(.046,-.159+.086*i,0)
		k.beam(p-Z*.261,p+Z*.261+Y*.041,.024,.014,K.OAK,K.STONE,X)
		k.box(p+Vector3(-.009,.05,.207*sin(i*4.)),Vector3(.013,.019,.037),K.HONEY,K.STONE)
	for side: float in K.SIDES:
		k.box(Vector3(.043,0,side*.283),Vector3(.044,.379,.044),K.CU,K.METAL)
	k.pad(Vector3(.059,-.219,0),Vector3(.098,.078,.582),.044,K.TEAL,K.ENAMEL)
	k.box(Vector3(.01,-.197,0),Vector3(.02,.022,.512),K.LINEN,K.ENAMEL)
	k.rod(Vector3(.053,.21,-.27),Vector3(.053,.21,.27),.027,K.CU,K.METAL)
	for i in 3:
		k.drum(Vector3(.056,.178,(i-1)*.184),.022,.041,K.GOLD,K.METAL,.013,6)


func _sprout(at: Vector3) -> void:
	# The seed catches on the mesh at the strike. The shoot turns towards
	# the centre of the trellis even when it lodges right on the rim.
	var seed := Vector3(0,at.y,at.z)
	var fork := Vector3(.018,clampf(at.y+.07,-.063,.016),at.z*.22)
	var root := fork-Y*.068
	var bud := fork+Y*.084+Z*.019
	_pin(SOIL,at,.024,K.HONEY,K.WOOD)
	k.face(seed,root+Z*.029,root-Z*.029,root-Z*.029,K.GLINT,K.LEAF)
	k.rod(root,bud,.016,K.MOSS,K.LEAF,.009,5)
	_leaf(fork,fork+Vector3(0,.108,-.208),.062)
	_leaf(fork+Y*.021,fork+Vector3(0,.073,.207),.056)
	_leaf(bud,bud+Vector3(0,.134,.073),.04)


func _leaf(a: Vector3, b: Vector3, width: float) -> void:
	var rib := a.lerp(b,.49)-X*.012
	var side := X.cross(b-a).normalized()*width
	var centre := a.lerp(b,.45)+X*.011
	k.face(rib,a,centre-side,b,K.MOSS,K.LEAF)
	k.face(rib,b,centre+side,a,K.APPLE,K.LEAF)
	var vein := rib-X*.005
	k.face(vein-side*.14,a,vein+side*.14,b,K.LINEN,K.LEAF)


# Clamp to the existing left banner standard. Only the T grip and crank
# turn about X. The receiver and both end stops stay on the fixed plate.
func _handle() -> void:
	_place(HANDLE)
	var standard := Vector3(28.08,0,Service.P.guard.z-4.02)
	var p: Vector3 = Service.TARGETS[HANDLE].point
	for side: float in K.SIDES:
		var a := Vector3(standard.x-p.x,.176*side,standard.z-p.z+.076)
		var b := Vector3(.078,a.y,-.187)
		k.box(a,Vector3(.08,.148,.115),K.CU,K.METAL)
		k.beam(a,b,.065,.068,K.BEAM,K.WOOD,X)
		k.beam(a,b-Y*.139*side,.036,.048,K.GOLD,K.METAL,X)
	_case(HANDLE,.083,K.INDIGO)
	k.hoop(Vector3(.057,0,0),X,.206,.026,.01,K.CU,K.METAL,16)
	for side: float in K.SIDES:
		var stop := Vector3(.041,side*.246,.091)
		k.box(stop,Vector3(.055,.051,.168),K.RUBBER,K.CLOTH)
		k.box(stop-X*.025,Vector3(.016,.031,.115),K.LINEN,K.CLOTH)
	k.rod(X*.029,X*.071,.079,K.GOLD,K.METAL,-1.,10)
	k.begin_part()
	k.box(Vector3(.026,.089,0),Vector3(.036,.18,.051),K.CU,K.METAL)
	k.rod(Vector3.ZERO,X*.047,.044,K.PLATE,K.METAL,-1.,8)
	var grip := Vector3(.026,.177,0)
	k.rod(grip-Z*.092,grip+Z*.092,.023,K.CARMINE,K.CLOTH,-1.,8)
	for side: float in K.SIDES:
		var band := grip+Z*.066*side
		k.rod(band-Z*.011,band+Z*.011,.026,K.LINEN,K.CLOTH,-1.,8)
	_lever = k.finish_part("HaulLever",p,LIMIT)
