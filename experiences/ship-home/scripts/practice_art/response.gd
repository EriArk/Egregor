# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each anvil owns an independent imprint and recoil. The most recent
## contact in each yard moves its short glint, including burst fire.
const K = preload("bay.gd")
const Plan = preload("layout.gd")
const Contact = preload("contact.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

class Dial:
	var crown: MeshInstance3D
	var mark: MeshInstance3D
	var pulse: MeshInstance3D
	var age := 1.
	var force := 0.
	var life := 0.
	var turn := 0.
	var rest := 0.
	var kicked := false

var _dials: Dictionary = {}
var _shapes: Dictionary = {}
var _pulses := {}
var _lit := {}


func _cut_stamps(k: K) -> void:
	k.begin_part()
	k.rod(Vector3.ZERO,X*.018,.06,K.DARK,K.METAL,.082)
	k.hoop(Vector3.ZERO,X,.094,.028,.018,K.CU,K.METAL,10)
	_shapes.dent = k.sheet.mesh()
	k.begin_part()
	k.rod(Vector3.ZERO,X*.018,.078,K.BEAM,K.WOOD,.047)
	for i in 5:
		var dir := Y.rotated(X,i*1.257)
		k.rod(dir*.034,dir*(.118+.035*(i%3))-X*.078,.026,K.LINEN,K.WOOD,.007,5)
	_shapes.split = k.sheet.mesh()
	k.begin_part()
	for side: float in K.SIDES:
		var v := Vector3(0,.134,.11)
		k.beam(-v+Y*side*.023,v+Y*side*.023,.04,.012,K.LINEN,K.CLOTH,X)
	k.beam(Vector3(0,-.15,-.12),Vector3(0,.15,.12),.04,.024,K.DARK,K.CLOTH,X)
	_shapes.cut = k.sheet.mesh()
	k.begin_part()
	k.hoop(Vector3.ZERO,X,.153,.043,.018,K.CARMINE,K.ENAMEL,12)
	k.rod(-X*.008,X*.011,.108,K.DARK,K.METAL)
	k.hoop(-X*.012,X,.091,.023,.012,K.FLARE,K.LIT,12)
	_shapes.burn = k.sheet.mesh()
	k.begin_part()
	for i in 3:
		var axes := Basis(X,i*TAU/3.)
		k.box(axes.y*.077,Vector3(.015,.173,.043),K.FOAM,K.LIT,axes)
	k.hoop(Vector3.ZERO,X,.137,.023,.019,K.TEAL,K.ENAMEL,12)
	_shapes.trace = k.sheet.mesh()
	for effect: String in ["chips","field","heat"]:
		var tint := K.FLARE if effect == "chips" else (K.FOAM if effect == "field" else K.CARMINE)
		k.begin_part()
		if effect != "chips":
			k.hoop(Vector3.ZERO,X,.51,.051,.028,tint,K.LIT,18)
		for i in 8:
			var dir := Z.rotated(X,i*TAU/8.)
			var a := dir*.203-X*.073
			var b := dir*(.32+.104*(i%3))-X*(.108+.101*(i%2))
			k.rod(a,b,.034,tint if i%3 else K.LINEN,K.LIT,.007,4)
		_shapes[effect] = k.sheet.mesh()
	k.place(-k.root.position)
	k.use(K.FRAME)


func add(k: K, id: String, crown: MeshInstance3D) -> void:
	if _shapes.is_empty():
		_cut_stamps(k)
	var dial := Dial.new()
	dial.crown = crown
	_dials[id] = dial
	# The pad itself advances a notch. No extra imprint or pulse meshes.
	if id == "pivot":
		return
	for prefix: String in ["Imprint","Pulse"]:
		if prefix == "Pulse" and _pulses.has(k.kind):
			dial.pulse = _pulses[k.kind]
			continue
		var part := MeshInstance3D.new()
		part.name = prefix+id.to_pascal_case()
		part.material_override = crown.material_override
		part.visibility_range_end = 51.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		k.root.add_child(part)
		if prefix == "Pulse":
			_pulses[k.kind] = part
			dial.pulse = part
		else:
			dial.mark = part


static func _stamp(result: Dictionary) -> String:
	if result.id == "dummy":
		return "cut"
	if result.mark or result.effect in ["disrupt","bridge","repel","lift","echo","thread","beacon"]:
		return "trace"
	if result.discharged or result.sku in ["beam","plasma","pulse","rail"]:
		return "burn"
	if result.surface == "wood" or result.sku in ["bow","crossbow","needle"]:
		return "split"
	return "dent"


func shot(result: Dictionary, hit: Dictionary, reduced: bool) -> bool:
	if not result.get("ok",false) or not result.get("training",false) or result.get("zone") != "range":
		return false
	var id: String = result.get("id","")
	if not _dials.has(id) or not hit.get("clear",false) or hit.get("id") != id:
		return false
	if hit.has("swing") and (hit.swing != result.swing or hit.instance != result.instance):
		return false
	if not hit.get("position") is Vector3 or not Contact.on_face(id,hit.position):
		return false
	var dial: Dial = _dials[id]
	var delta: Vector3 = hit.position-Plan.POINTS[id]
	dial.age = 0.
	dial.force = clampf(result.feedback,.12,1.)
	dial.turn = -1. if delta.z < 0. else 1.
	dial.kicked = true
	if id == "pivot":
		dial.rest = dial.crown.rotation.x
		return true
	var type := _stamp(result)
	dial.life = maxf(.6,result.status_time) if type == "trace" else 0.
	dial.mark.mesh = _shapes[type]
	# Only shrink the footprint near the outer edge. Keep the actual contact.
	var margin: float = Plan.TARGETS[id].radius-delta.length()
	dial.mark.scale = Vector3.ONE*clampf(margin/.164,.29,1.+.37*dial.force)
	dial.mark.position = dial.crown.position+delta-X*.039
	dial.mark.rotation.x = dial.turn*.34
	dial.mark.show()
	var field: bool = result.surface == "field" or type == "trace" or result.discharged
	dial.pulse.mesh = _shapes.field if field else (_shapes.heat if type == "burn" else _shapes.chips)
	_lit[dial.pulse] = id
	dial.pulse.rotation.x = 0.
	dial.pulse.position = dial.mark.position-X*.041
	dial.pulse.scale = Vector3.ONE*.33
	dial.pulse.visible = not reduced
	return true


func tick(dt: float, reduced: bool) -> void:
	for key: String in _dials:
		var dial: Dial = _dials[key]
		if dial.life > 0.:
			dial.life = maxf(0.,dial.life-dt)
			if dial.life <= 0.: dial.mark.hide()
		if not dial.kicked:
			continue
		dial.age += dt
		var t := minf(1.,dial.age/.61)
		var spring := sin(t*TAU*1.34)*(1.-t)*(1.-t)
		if key == "pivot":
			var step := smoothstep(0.,.32,t)*PI*.25 + spring*dial.force*.55
			dial.crown.rotation.x = dial.rest+dial.turn*(PI*.25 if reduced else step)
			dial.kicked = not reduced and t < 1.
			continue
		dial.crown.rotation.x = 0. if reduced else spring*dial.turn*(.28+.72*dial.force)
		if _lit.get(dial.pulse) == key:
			if reduced or dial.age >= .23:
				dial.pulse.hide()
				_lit.erase(dial.pulse)
			else:
				var s := dial.age/.23
				dial.pulse.scale = Vector3.ONE*(.4+1.3*s)*(.7+dial.force*.5)
				dial.pulse.rotation.x = s*.38*dial.turn
		if t >= 1.:
			dial.kicked = false
