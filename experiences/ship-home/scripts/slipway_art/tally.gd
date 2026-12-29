# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two impressions of one die. Neither the die nor the light is a receipt.
const K = preload("bench.gd")
const Hull = preload("../wayfarer_hull.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FRAME := Vector3(-43.98,1.179,41.58)
const PLATE := Vector3(-31.431,1.283,57.4)
const EYES := 1.15
var face: Node3D
var number: Label3D
var seal: MeshInstance3D
var wings: MeshInstance3D
var glint: MeshInstance3D

func build(k: K, parent: Node3D, ramp: bool) -> void:
	face = Node3D.new()
	face.name = "RampDie" if ramp else "MasterDie"
	face.position = PLATE if ramp else FRAME
	face.rotation.y = -PI*.5 if ramp else PI
	parent.add_child(face)
	k.begin_part()
	k.box(-Z*.079, Vector3(1.774,.438,.122), K.INK, K.METAL)
	k.box(-Z*.035, Vector3(1.714,.364,.047), K.TAR, K.ENAMEL)
	for s: float in K.SIDES:
		k.box(Vector3(0,s*.195,-.017), Vector3(1.818,.046,.065), K.CU, K.METAL)
		k.box(Vector3(s*.854,0,-.018), Vector3(.088,.366,.063), K.GOLD, K.METAL)
		for y: float in [-.136, 0., .136]:
			k.stud(Vector3(s*.856,y,.013), Z, .027, K.INK)
		# The ramp is pitched. Each hook reaches its own leaf, entirely
		# outboard of the stepping surface and the vehicle wheel tracks.
		if ramp:
			var x := s*.674
			var lip := PLATE.z + x - 48.
			var y := 5.352+Hull.bay_height(lip,-5.35)-PLATE.y-.061
			var heel := Vector3(x,y,-.112)
			k.beam(Vector3(x,.078,-.11), heel, .083, .077, K.CU, K.METAL, X)
			k.box(heel-Z*.079, Vector3(.097,.067,.183), K.STEEL, K.METAL)
		else:
			k.box(Vector3(.653*s,-.27,-.153), Vector3(.086,.382,.112), K.CU, K.METAL)
	k.box(Vector3(0,.23,-.054), Vector3(.51,.078,.13), K.PLATE, K.METAL)
	k.part(face, "Rivets", Vector3.ZERO, 0., 42.)
	k.begin_part()
	k.hoop(Y*.29,Z,.137,.037,.058,K.GOLD)
	k.rod(Y*.29-Z*.026,Y*.29+Z*.034,.081,K.GLINT,K.LIT)
	k.box(Vector3(0,.29,.041),Vector3(.041,.122,.022),K.BEAM,K.METAL)
	seal = k.part(face, "WorkshopSeal", Vector3.ZERO, 0., 36.)
	k.begin_part()
	for s: float in K.SIDES:
		k.beam(Vector3(0,.252,0), Vector3(s*.283,.375,0), .075,.058,K.CYAN,K.LIT)
		k.beam(Vector3(s*.091,.248,0),Vector3(s*.197,.284,0),.043,.038,K.GOLD,K.METAL)
	k.stud(Vector3(0,.298,.024),Z,.054)
	wings = k.part(face, "PilotWings", Vector3.ZERO, 0., 36.)
	k.begin_part()
	k.box(Vector3(0,-.134,.007),Vector3(1.486,.022,.017),K.CYAN,K.LIT)
	k.box(Vector3(0,.135,.007),Vector3(1.486,.012,.017),K.GLINT,K.LIT)
	glint = k.part(face, "Readback", Vector3.ZERO, 0., 29.)
	number = Label3D.new()
	number.name = "StampedNumber"
	number.font_size = 64
	number.outline_size = 0
	number.double_sided = false
	number.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.visibility_range_end = 28.
	number.visibility_range_end_margin = 2.
	face.add_child(number)
	stamp("", false)

func stamp(serial: String, issued: bool) -> void:
	if serial != number.text:
		number.text = serial
		if not serial.is_empty():
			var pixels := ThemeDB.fallback_font.get_string_size(serial, HORIZONTAL_ALIGNMENT_LEFT, -1, number.font_size)
			number.pixel_size = minf(.00274, 1.49 / maxf(1.,pixels.x))
	number.visible = not serial.is_empty()
	number.modulate = K.CYAN if issued else K.MILK
	wings.visible = number.visible and issued
	seal.visible = number.visible and not issued
	glint.hide()

func read(feet: Vector3, forward: Vector3) -> String:
	if not number.visible or not number.is_visible_in_tree() or not feet.is_finite() or not forward.is_finite():
		return ""
	var ray := face.position - feet - Y*EYES
	if absf(ray.y) > .67 or ray.length_squared() > 2.5*2.5 or ray.dot(face.basis.z) > -.18:
		return ""
	if not forward.is_zero_approx() and ray.normalized().dot(forward.normalized()) < .55:
		return ""
	return number.text

func respond(seconds: float, reduced: bool) -> void:
	glint.visible = number.visible and seconds > 0.
	if glint.visible:
		glint.scale.x = 1. if reduced else lerpf(.06,1.,smoothstep(0.,.32,1.-seconds))
