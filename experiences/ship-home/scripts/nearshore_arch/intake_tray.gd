# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## Orri's counter faces the main door (+Z). The clasp and the visitor's
## stance are in reception metres. Only the room owns the moving parts.
const Icons = preload("../bridge_symbols.gd")
const SYMBOL := "ticket"
const BASE := Vector3(2.60,0,-1.87)
const CLASP := Vector3(0,.72,.415)
const SLOT := BASE + CLASP
const STAND := BASE + Vector3(0,0,1.26)
const REACH := .68
const BED := Vector3(0,.902,0)
const SLOPE := .36
const HINGE := Vector3(0,.088,-.266)
const COAT := Vector3(-.296,.012,0)
const KEY := Vector3(.065,.012,0)
const PASS := Vector3(.36,.012,0)
const ITEMS := ["uniform","key","pass"]

# The architecture can be surveyed without a pilot. Keep the three static
# batches intact and fit the moving parts once, when the island is bound.
class Display extends Node3D:
	var shapes: Dictionary[String,ArrayMesh] = {}
	var views: Dictionary[String,MeshInstance3D] = {}
	var travel := 0.

var _display: Display


static func reception(isle) -> Node3D:
	if isle == null or not isle.get("rooms") is Dictionary:
		return null
	var room: Node3D = isle.rooms.get("reception")
	return room if is_instance_valid(room) and not room.is_queued_for_deletion() else null


func bind(isle) -> bool:
	step(0.,false,[],false,true)
	_display = null
	var room := reception(isle)
	if not room:
		return false
	_display = room.get_node_or_null(^"IntakeTray") as Display
	if not is_instance_valid(_display) or _display.is_queued_for_deletion():
		return false
	if _display.views.is_empty():
		for id: String in _display.shapes:
			var part := MeshInstance3D.new()
			part.name = id
			part.mesh = _display.shapes[id]
			part.material_override = K.Finish.shared()
			part.visible = id == "lid"
			_fit(part,_display)
			_display.views[id] = part
		_display.shapes.clear()
		var lid := _display.views["lid"]
		lid.position = HINGE
		var pane := PlaneMesh.new()
		pane.size = Vector2(1.052,.446)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		glass.albedo_color = Color(.49,.86,.90,.12)
		glass.roughness = .22
		pane.material = glass
		var window := MeshInstance3D.new()
		window.name = "Glazing"
		window.position = -Z*HINGE.z
		window.mesh = pane
		_fit(window,lid)
	step(0.,false,[],false,true)
	return true


func _fit(part: MeshInstance3D, parent: Node3D) -> void:
	part.visibility_range_end = 39.
	part.visibility_range_end_margin = 3.
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


# Visibility follows confirmed contents even while the lid is moving.
# Taking the last item leaves the empty wells on view until the book closes.
func step(dt: float, prepared: bool, unclaimed: Array, opened: bool, reduced: bool) -> void:
	if not is_instance_valid(_display) or _display.is_queued_for_deletion():
		return
	var parts := _display.views
	var left := false
	for id: String in ITEMS:
		var present := prepared and unclaimed.has(id)
		parts[id].visible = present
		left = left or present
	parts["ready"].visible = left
	var goal := 1. if prepared and opened else 0.
	if _display.travel == goal:
		return
	_display.travel = goal if reduced or not prepared else move_toward(_display.travel,goal,maxf(dt,0.)*3.5)
	parts["lid"].basis = Basis(X,-2.05*smoothstep(0.,1.,_display.travel))


func build(kit: K) -> void:
	k = kit
	k.use(K.INSIDE)
	k.place(BASE)
	_counter()
	var bench := k.frame
	var deck := Transform3D(Basis(X,SLOPE),BED)
	k.frame = bench*deck
	_wells()
	var display := Display.new()
	display.name = "IntakeTray"
	display.transform = k.frame
	k.root.add_child(display)
	k.frame = deck.affine_inverse()
	k.sheet = K.Sheet.new()
	_signal_lights()
	display.shapes["ready"] = k.sheet.mesh()
	k.place()
	k.sheet = K.Sheet.new()
	_lid()
	display.shapes["lid"] = k.sheet.mesh()
	k.sheet = K.Sheet.new()
	_uniform()
	display.shapes["uniform"] = k.sheet.mesh()
	k.sheet = K.Sheet.new()
	_key()
	display.shapes["key"] = k.sheet.mesh()
	k.sheet = K.Sheet.new()
	_pass()
	display.shapes["pass"] = k.sheet.mesh()
	k.use(K.FRAME)
	k.place()


# One broad contact. The hinge swings over the back of the counter, never
# into the gallery, and the catch is just proud of the front collision face.
func _counter() -> void:
	k.solid(Y*.51,Vector3(1.20,1.02,.78))
	form(Vector3.ZERO,DECK,[
		[.534,.32,.081,0.,GASKET,K.METAL],
		[.554,.338,.084,.076,BRONZE,K.METAL],
		[.524,.32,.078,.107,k.paint,K.ENAMEL],
		[.545,.337,.092,.582,WALNUT,K.WOOD],
		[.577,.357,.086,.625,JADE,K.ENAMEL],
		[.577,.357,.086,.658,K.HONEY,K.WOOD],
		[.60,.39,.092,.678,K.HONEY,K.WOOD],
		[.60,.39,.092,.742,K.HONEY,K.WOOD],
		[.58,.37,.082,.76,K.HONEY,K.WOOD]],2)
	for s: float in K.SIDES:
		k.beam(Vector3(s*.424,.105,.316),Vector3(s*.424,.591,.334),.034,.026,K.GOLD,K.METAL)
		k.box(Vector3(s*.318,.71,.393),Vector3(.314,.061,.019),GASKET,K.ENAMEL)
		# Rear props support the sloping bed above the wood.
		k.pad(Vector3(s*.438,.846,-.208),Vector3(.104,.172,.104),.02,JADE,K.ENAMEL)
	var seal := CLASP-Z*.012
	k.rod(seal-Z*.076,seal,.139,K.GOLD,K.METAL,.129,16)
	k.rod(seal,seal+Z*.006,.111,JADE,K.ENAMEL,-1.,16)
	# Same ticket and perforations as the reception mark on the walking chart.
	for row: Array in Icons.STROKES[SYMBOL]:
		var a := CLASP+Vector3(row[0]-12,12-row[1],0)*.008
		for i in range(2,row.size(),2):
			var b := CLASP+Vector3(row[i]-12,12-row[i+1],0)*.008
			k.beam(a,b,.015,.014,K.MILK,K.ENAMEL)
			a = b


func _signal_lights() -> void:
	for s: float in K.SIDES:
		k.box(Vector3(s*.318,.71,.404),Vector3(.276,.031,.01),MINT,K.LIT)
	k.hoop(CLASP-Z*.008,Z,.126,.009,.006,MINT,K.LIT,20)


func _wells() -> void:
	# The three separate cloth beds stay in the room after collection.
	plate(-Y*.025,Vector3(1.143,.566,.05),.064,JADE,K.ENAMEL,DECK)
	form(Vector3.ZERO,DECK,[
		[.569,.281,.064,-.019,TEAL,K.ENAMEL],
		[.569,.281,.064,.046,BRONZE,K.METAL],
		[.555,.267,.054,.07,GASKET,K.ENAMEL],
		[.524,.229,.036,.07,JADE,K.ENAMEL],
		[.517,.223,.034,-.014,JADE,K.ENAMEL]],2,RIM)
	for p: Vector3 in [COAT,KEY,PASS]:
		var width := .423 if p == COAT else (.246 if p == KEY else .276)
		k.pad(p-Y*.006,Vector3(width,.012,.406),.035,LENS,K.CLOTH)
	for x: float in [-.071,.205]:
		k.box(Vector3(x,.016,0),Vector3(.014,.032,.459),BRONZE,K.METAL)
	for s: float in K.SIDES:
		var pin := HINGE+X*s*.39
		k.rod(pin-X*.084,pin+X*.084,.031,K.GOLD)


# A glazed hatch keeps the three articles legible before opening. The brass
# lift bar, red sill and inner gasket travel together around the rear pin.
func _lid() -> void:
	var mid := -Z*HINGE.z
	form(mid,DECK,[
		[.558,.268,.056,-.017,k.paint,K.ENAMEL],
		[.558,.268,.056,.009,K.GOLD,K.METAL],
		[.546,.256,.044,.022,k.paint,K.ENAMEL],
		[.517,.213,.032,.022,BRONZE,K.METAL],
		[.512,.21,.03,.01,JADE,K.ENAMEL],
		[.512,.21,.03,-.017,GASKET,K.ENAMEL]],2,RIM)
	# Carry the grip beyond the front rail to clear the sightline to the key.
	var grip := Vector3(0,.045,.57)
	for s: float in K.SIDES:
		k.rod(Vector3(s*.138,.012,.509),grip+X*s*.138,.019,BRONZE)
	k.rod(grip-X*.166,grip+X*.166,.02,K.GLINT,K.METAL,-1.,10)
	k.rod(-X*.31,X*.31,.023,JADE,K.ENAMEL)


func _uniform() -> void:
	# Double fold with contrasting cuffs, a turned-down collar and brass snaps.
	plate(COAT+Y*.017,Vector3(.376,.345,.034),.042,TEAL,K.CLOTH,DECK)
	plate(COAT+Y*.039,Vector3(.345,.33,.029),.039,K.LAGOON,K.CLOTH,DECK)
	k.box(COAT+Y*.054,Vector3(.026,.006,.314),TEAL,K.CLOTH)
	for s: float in K.SIDES:
		var elbow := COAT+Vector3(s*.157,.049,-.071)
		var wrist := COAT+Vector3(s*.082,.052,.105)
		k.beam(elbow,wrist,.068,.02,TEAL,K.CLOTH,Y)
		k.beam(elbow.lerp(wrist,.83),wrist,.069,.022,K.BONE,K.CLOTH,Y)
		k.beam(COAT+Vector3(s*.08,.056,-.143),COAT+Vector3(0,.058,-.066),
				.043,.014,IVORY,K.CLOTH,Y)
	for i in 3:
		k.drum(COAT+Vector3(0,.058,i*.066-.013),.01,.008,K.GLINT)


func _key() -> void:
	var bow := KEY+Vector3(-.042,.012,-.119)
	k.hoop(bow,Y,.067,.019,.023,K.GLINT,K.METAL,14)
	var end := KEY+Vector3(.064,.012,.099)
	var neck := bow.move_toward(end,.057)
	k.beam(neck,end,.029,.021,K.GOLD,K.METAL,Y)
	k.beam(neck+Y*.011,end+Y*.011,.008,.004,K.GLINT,K.METAL,Y)
	for t: float in [.66,.85]:
		var tooth := neck.lerp(end,t)
		k.beam(tooth,tooth+Vector3(-.05,0,.024),.023,.019,K.GOLD,K.METAL,Y)


func _pass() -> void:
	plate(PASS+Y*.009,Vector3(.205,.314,.018),.025,PEARL,K.ENAMEL,DECK)
	var face := PASS+Y*.019
	k.box(face-Z*.103,Vector3(.199,.005,.047),k.paint,K.ENAMEL)
	k.pad(face-X*.044,Vector3(.079,.005,.101),.012,TEAL,K.ENAMEL)
	k.drum(face+Vector3(-.044,.004,-.015),.018,.004,K.BONE,K.ENAMEL)
	k.pad(face+Vector3(-.044,.004,.021),Vector3(.057,.004,.032),.012,K.BONE,K.ENAMEL)
	for i in 3:
		k.box(face+Vector3(.044,0,i*.029-.027),Vector3(.074,.004,.01),JADE,K.ENAMEL)
	k.box(face+Z*.093,Vector3(.164,.005,.021),K.GOLD,K.METAL)
