# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local fittings of the current Wayfarer. The port's two dies stay on shore.
## One fixed body under the service-deck visibility group. No lights or process.
const K = preload("../slipway_art/bench.gd")
const Weapon = preload("../armory_art/model.gd")
const L = preload("../game_language.gd")
const Art = preload("../interior.gd")
const Studio = preload("../studio.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const RACK := Vector3(6.10, Art.LOWER_Y, .55)
const RACK_YAW := -PI * .5
const POST := Vector3(Studio.EXIT_CENTER.x + .48, Art.LOWER_Y, Studio.EXIT_CENTER.y - .65)
const POST_YAW := -.58
const PLAQUE := Vector3(0, 1.17, -.147)
const SELECTOR := .63
const DOMAIN := "school-deck"

var root: Node3D
var body: StaticBody3D
var number: Label3D
var holder: Label3D
var wings: MeshInstance3D
var die: MeshInstance3D
var rack: Node3D
var legend: Label3D
var display: Node3D
var _shown := {}

static func t(source: String) -> String:
	return L.t(source, DOMAIN)

func mount(parent: Node3D) -> void:
	if is_instance_valid(root):
		return
	var k := K.new(0)
	root = k.root
	root.name = "WayfarerOutfit"
	body = k.body
	body.name = "DeckFittings"
	root.hide()
	parent.add_child(root)
	_plate(k)
	_lockers(k)

static func _label(parent: Node3D, key: String, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = key
	label.position = at
	label.font_size = 64
	label.outline_size = 0
	label.double_sided = false
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = 10.
	label.visibility_range_end_margin = 1.
	parent.add_child(label)
	return label

static func letter(label: Label3D, value: String, width: float, height: float, ink: Color) -> void:
	label.font = L.font_for(L.current())
	label.modulate = ink
	label.text = value
	var pixels := label.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	label.pixel_size = minf(width / maxf(1., pixels.x), height / maxf(1., pixels.y))

func _plate(k: K) -> void:
	# Bolt to the BACK of the low lift-call bollard, outside the moving
	# tread, handles and rim. The old call button faces +Z at height .31.
	var post := Node3D.new()
	post.name = "DockRegister"
	post.position = POST
	post.rotation.y = POST_YAW
	Art.Trim.mark(post, Art.Trim.SAUCER)
	root.add_child(post)
	k.begin_part()
	k.rod(Vector3(0, .115, -.042), Vector3(0, .115, -.19), .043, K.CU)
	k.rod(Vector3(0, .073, -.18), Vector3(0, 1.24, -.18), .036, K.TAR)
	for y: float in [.147, .68, .973]:
		k.drum(Vector3(0, y, -.18), .047, .028, K.GOLD)
	for s: float in K.SIDES:
		k.beam(Vector3(0, .717, -.18), Vector3(s*.262, 1.078, -.18), .034, .037, K.CU, K.METAL)
	k.box(PLAQUE, Vector3(.807, .307, .064), K.INK, K.METAL)
	k.box(PLAQUE+Z*.034, Vector3(.762, .265, .015), K.TAR, K.ENAMEL)
	for s: float in K.SIDES:
		k.box(PLAQUE+Y*s*.145, Vector3(.824, .023, .079), K.CU, K.METAL)
		k.box(PLAQUE+X*s*.385, Vector3(.043, .279, .083), K.GOLD, K.METAL)
		for h: float in [-.098, 0., .098]:
			k.stud(PLAQUE+Vector3(s*.386, h, .037), Z, .011, K.INK)
	k.box(PLAQUE+Vector3(0, -.025, .043), Vector3(.653, .005, .006), K.CU, K.METAL)
	k.box(PLAQUE+Vector3(0, .207, -.015), Vector3(.052, .158, .036), K.TAR, K.METAL)
	# Pocket-sized version of the split gravity collar on Brin's blocks.
	# Keep the six spokes, patina, three copper repairs and mismatched pins.
	var hub := PLAQUE+Y*.293
	k.hoop(hub, Z, .136, .033, .043, K.PATINA, K.METAL, 22)
	k.hoop(hub+Z*.023, Z, .131, .008, .009, K.CU, K.METAL, 22)
	k.hoop(hub+Z*.026, Z, .1, .007, .014, K.GOLD, K.METAL, 20)
	for i in 6:
		var d := Basis(Z, PI*i/3.)*X
		k.beam(hub+d*.024, hub+d*.112, .015, .017, K.CU if i < 3 else K.INK, K.METAL)
	for i in 16:
		var axes := Basis(Z, PI*i/8.)
		var pin := hub+axes.x*.118+Z*.027
		if i in [2, 3, 4]:
			k.box(pin, Vector3(.035, .034, .009), K.CU, K.METAL, axes)
		k.rod(pin, pin+Z*.012, .008, K.GOLD if i < 6 else K.INK, K.METAL, .006, 6)
	k.rod(hub-Z*.031, hub+Z*.036, .05, K.TAR, K.ENAMEL, .037, 12)
	k.part(post, "CollarAndPlaque", Vector3.ZERO, 0., 14.)
	k.begin_part()
	k.rod(hub+Z*.036, hub+Z*.043, .022, K.GLINT, K.LIT)
	k.box(hub+Z*.044, Vector3(.009, .03, .004), K.TAR, K.METAL)
	die = k.part(post, "FoundrySeal", Vector3.ZERO, 0., 14.)
	k.begin_part()
	for s: float in K.SIDES:
		k.beam(hub+Vector3(.023*s, -.013, .047), hub+Vector3(.216*s, .054, .047), .027, .014, K.CYAN, K.LIT)
		k.beam(hub+Vector3(.056*s, -.034, .047), hub+Vector3(.148*s, -.001, .047), .015, .011, K.GOLD, K.METAL)
	k.rod(hub+Z*.036, hub+Z*.059, .031, K.GOLD)
	wings = k.part(post, "CaptainWings", Vector3.ZERO, 0., 14.)
	number = _label(post, "HullNumber", PLAQUE+Vector3(0, .053, .046))
	holder = _label(post, "RegisteredTo", PLAQUE+Vector3(0, -.078, .046))
	k.place(POST, POST_YAW)
	k.solid(PLAQUE, Vector3(.82, .317, .1))
	k.solid(Vector3(0, .539, -.18), Vector3(.083, 1.07, .082))
	k.solid(hub, Vector3(.27, .27, .088))

func _lockers(k: K) -> void:
	# Two free liner panels at 90 degrees. The sockets occupy 70 degrees,
	# the gravity emitter 109. Neither the trolley nor its reader moves here.
	rack = Node3D.new()
	rack.name = "Armory"
	rack.position = RACK
	rack.rotation.y = RACK_YAW
	Art.Trim.mark(rack, Art.Trim.SAUCER)
	root.add_child(rack)
	# show_hull also runs during paused previews where Day does not tick.
	# Never let a preview turn the owner's hidden parent back on.
	rack.visibility_changed.connect(_contacts)
	k.begin_part()
	k.box(Y*1.046, Vector3(1.796, 1.926, .094), K.TAR, K.ENAMEL)
	for i in 9:
		k.box(Vector3((i-4)*.176, 1.02, .054), Vector3(.169, 1.639, .031), K.BEAM if i%2 else K.OAK)
	for side: float in K.SIDES:
		var x := side*.856
		k.box(Vector3(x, 1.04, .082), Vector3(.083, 1.856, .112), K.PLATE, K.METAL)
		for h: float in [.21, .71, 1.32, 1.89]:
			k.stud(Vector3(x, h, .137), Z, .016)
			k.rod(Vector3(x, h, -.166), Vector3(x, h, -.037), .031, K.CU)
		# Left/right detents are in-world selectors, reachable by stepping
		# sideways. The centre is the only catch that moves an item.
		var pad := Vector3(side*SELECTOR, 1.08, .098)
		k.box(pad, Vector3(.219, .351, .055), K.JADE, K.ENAMEL)
		k.hoop(pad+Z*.044, Z, .1, .014, .043, K.CU)
		k.rod(pad+Z*.029, pad+Z*.062, .086, K.INK, K.ENAMEL, .076, 16)
		for s: float in K.SIDES:
			k.beam(pad+Vector3(-side*.026, s*.043, .066), pad+Vector3(side*.027, 0, .066), .014, .01, K.GLINT, K.LIT)
	for y: float in [.147, 1.95]:
		k.box(Y*y+Z*.06, Vector3(1.84, .127, .178), K.INK, K.METAL)
		k.box(Y*y+Z*.152, Vector3(1.71, .011, .014), K.GOLD, K.METAL)
	for y: float in [.53, 1.49]:
		k.box(Y*y+Z*.081, Vector3(.946, .08, .033), K.TAR, K.ENAMEL)
		for i in 11:
			k.box(Vector3((i-5)*.079, y, .099), Vector3(.041, .02, .006), K.INK, K.METAL)
		for s: float in K.SIDES:
			var foot := Vector3(s*.183, y, .127)
			k.box(foot, Vector3(.083, .168, .055), K.CU, K.METAL)
			k.rod(foot+Z*.014, foot+Z*.115, .023, K.PLATE)
			k.rod(foot+Z*.112, foot+Z*.145+Y*.046, .027, K.TAR, K.ENAMEL)
	# Short arms rest in this central saddle even when neither long hook
	# reaches the muzzle. Keep the brass springs below the selector knobs.
	k.box(Vector3(0, 1., .106), Vector3(.321, .287, .077), K.INK, K.ENAMEL)
	for s: float in K.SIDES:
		var shoe := Vector3(s*.132, .94, .152)
		k.rod(shoe, shoe+Z*.065, .031, K.CU)
		k.beam(shoe+Z*.056, shoe+Vector3(-s*.046, .108, .077), .024, .021, K.GOLD, K.METAL)
		k.drum(shoe+Vector3(-s*.046, .113, .077), .024, .031, K.TAR, K.ENAMEL)
	k.box(Vector3(0, 1.801, .094), Vector3(1.48, .126, .043), K.INK, K.ENAMEL)
	for s: float in K.SIDES:
		k.box(Vector3(s*.674, 1.801, .12), Vector3(.073, .017, .008), K.CYAN, K.LIT)
	k.part(rack, "LeatherAndBrass", Vector3.ZERO, 0., 14.)
	legend = _label(rack, "Catch", Vector3(0, 1.801, .122))
	k.place(RACK, RACK_YAW)
	k.solid(Vector3(0, 1.013, .087), Vector3(1.84, 2.026, .418))

func _contacts() -> void:
	if is_instance_valid(body) and is_instance_valid(rack):
		body.collision_layer = 1 if root.visible and rack.visible else 0

func show_owner(serial: String, issued: bool) -> void:
	var active := not serial.is_empty()
	root.visible = active
	_contacts()
	wings.visible = active and issued
	die.visible = active and not issued
	if not active:
		number.text = ""
		holder.text = ""
		legend.text = ""
		exhibit({})
		return
	letter(number, serial, .667, .119, K.CYAN if issued else K.MILK)
	letter(holder, t("Threshold · Your ship") if issued else t("Threshold · Yard trial"), .674, .077, K.MILK)

func exhibit(item: Dictionary) -> void:
	if _shown == item:
		return
	_shown = item.duplicate(true)
	if is_instance_valid(display):
		display.free()
		display = null
	if item.is_empty():
		return
	var finish := item.duplicate()
	finish.pose = "wall"
	display = Weapon.build(item.sku, finish)
	if not display:
		return
	rack.add_child(display)
	display.transform = Weapon.mount_transform(display)
	# Fit the full silhouette, including long blades, folded links, sights
	# and the partner of paired equipment. Preserve proportions and finish.
	var bounds := _bounds(display, Transform3D.IDENTITY)
	if bounds.size.x > bounds.size.y:
		display.transform = Transform3D(Basis(Z, PI*.5), Vector3.ZERO)*display.transform
		bounds = _bounds(display, Transform3D.IDENTITY)
	var fit := minf(1., minf(.92/maxf(.001, bounds.size.x), 1.442/maxf(.001, bounds.size.y)))
	fit = minf(fit, .178/maxf(.001, bounds.size.z))
	display.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*fit),
			Vector3(0, 1., .205)-bounds.get_center()*fit)*display.transform

static func _bounds(node: Node3D, parent: Transform3D) -> AABB:
	var placement := parent*node.transform
	var total := AABB()
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		total = placement*(node as VisualInstance3D).get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var part := _bounds(child, placement)
			if part.size != Vector3.ZERO:
				total = total.merge(part) if total.size != Vector3.ZERO else part
	return total
