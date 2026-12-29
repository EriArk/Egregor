# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One draw for both physical percentage displays, the three gauges, two
## demand indicators and the outgoing contact. No fonts or screen overlays.
const K = preload("../nearshore_arch/joinery.gd")
const DIGITS := [63,6,91,79,102,109,125,7,127,111]
const SEGMENTS := [
	Vector2(0,.531),Vector2(.298,.266),Vector2(.298,-.266),Vector2(0,-.531),
	Vector2(-.298,-.266),Vector2(-.298,.266),Vector2.ZERO]
const CYAN := Color("4cffe0")
const ORANGE := Color("ffae41")
const BLUE := Color("78d4ff")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _leds := MultiMesh.new()
var _used := 0
var _previous := -1
var _banks: Array
var _desk: Transform3D
var _outlet: Vector3

func mount(parent: Node3D, kit: K, banks: Array, desk: Transform3D, outlet: Vector3) -> void:
	_banks = banks
	_desk = desk
	_outlet = outlet
	kit.place()
	kit.sheet = K.Sheet.new()
	kit.face(Vector3(-.5,-.5,0),Vector3(.5,-.5,0),Vector3(.5,.5,0),Vector3(-.5,.5,0),Color.WHITE,K.LIT)
	_leds.transform_format = MultiMesh.TRANSFORM_3D
	_leds.use_colors = true
	_leds.mesh = kit.sheet.mesh()
	kit.use(K.FRAME)
	_leds.instance_count = 72
	_leds.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.name = "PowerReadings"
	view.multimesh = _leds
	view.material_override = K.Finish.shared()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 111.
	view.visibility_range_end_margin = 3.
	view.add_to_group(&"scenery_lod")
	# Keep the range origin stable as digits disappear. Includes the
	# switchboard on the south edge with or without an active order.
	view.custom_aabb = AABB(Vector3(-131,6.31,-24.2),Vector3(50,4.4,22.19))
	parent.add_child(view)
	show_state(0.,0.,0.,false,false,0)

func _segment(p: Vector3, width: float, height: float, colour: Color, axes := Basis.IDENTITY) -> void:
	var direction := Basis(axes.x*width,axes.y*height,axes.z)
	_leds.set_instance_transform(_used,Transform3D(direction,p))
	_leds.set_instance_color(_used,colour)
	_used += 1

func _digit(p: Vector3, value: int, dye: Color) -> void:
	var glyph: int = DIGITS[value]
	for j in SEGMENTS.size():
		if (glyph & (1<<j))==0:
			continue
		var offset: Vector2 = SEGMENTS[j]
		var level := j%3==0
		_segment(p+Vector3(offset.x,offset.y,0.),.487 if level else .096,
				.096 if level else .422,dye)

func _percentage(at: Vector3, amount: int, flow: int) -> void:
	# Each bank reports the common bus. Never split the stored charge or
	# manufacture an independent capacity for a decorative group of cells.
	var dye := CYAN if amount>=25 else ORANGE
	var p := at+Vector3(.385,.239,.019)
	if amount==100:
		_digit(p-X*1.756,1,dye)
	if amount>=10:
		_digit(p-X*.878,floori(amount*.1)%10,dye)
	_digit(p,amount%10,dye)
	p += X*.948
	_segment(p,.098,1.081,dye,Basis(Z,-.513))
	_segment(p+Vector3(-.214,.302,0),.192,.204,dye)
	_segment(p+Vector3(.214,-.302,0),.192,.204,dye)
	if amount>0:
		var w := amount*.0492
		_segment(at+Vector3(w*.5-2.46,-.692,.021),w,.177,dye)
	if flow:
		var lead := at+Vector3(-2.181,.237,.022)
		for side: float in [-1.,1.]:
			_segment(lead+Y*side*.145,.427,.087,CYAN if flow>0 else ORANGE,
					Basis(Z,-flow*side*.783))

func show_state(wind: float, sun: float, storage: float, reserve: bool, active: bool, flow: int) -> void:
	# Rebuild only on a visible change. Integer units match the dial marks.
	var charge := roundi(storage*100.)
	var breeze := roundi(wind*100.)
	var solar := roundi(sun*100.)
	var key := ((charge*101+breeze)*101+solar)*12+(flow+1)*4+int(active)*2+int(reserve)
	if key==_previous:
		return
	_previous = key
	_used = 0
	for bank: Vector3 in _banks:
		_percentage(bank,charge,flow)
	for j in 3:
		var level: int = [breeze,solar,charge][j]
		if level:
			var width := level*.0148
			var at := _desk*Vector3(-1.027+width*.5,.272-.272*j,.016)
			_segment(at,width,.103,[BLUE,ORANGE,CYAN][j],_desk.basis)
	if reserve:
		_segment(_desk*Vector3(.962,.174,.02),.412,.126,ORANGE,_desk.basis)
	if active:
		_segment(_desk*Vector3(.962,-.169,.02),.412,.126,CYAN,_desk.basis)
		_segment(_outlet+Vector3(0,.628,-.155),1.445,.072,CYAN)
	_leds.visible_instance_count = _used
