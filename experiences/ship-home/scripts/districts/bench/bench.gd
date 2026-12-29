# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
## Optional pressure test. This instrument owns only a preview. The visitor
## owns input, elapsed play time, withdrawal, confirmation and the real works.
signal pulse(cue: String, db: float, pitch: float)

const Miniature = preload("miniature.gd")
const Survey = preload("../survey.gd")
const Circuit = preload("circuit.gd")
const ART := "res://assets/frontier/bench/"
const FACE := Vector2(960, 540)
const TURN := Circuit.TURN
const REVEAL := 1.21
const SEAL := Vector2(790, 386)
const JAR := Vector2(790, 235)
const REACH := 100.
const LAMP := {
	"conservatory":Color("bded73"), "condenser":Color("64e4ff"), "mill":Color("ffb263"),
	"kiln":Color("ff7a36"), "observatory":Color("90b4ff"), "derrick":Color("ffcb5f")
}

var selected := 0
var aligned := 0
var solved := false
var done := false
var family := ""

var _panel: Control
var _case: Texture2D
var _parts: Texture2D
var _model: Miniature
var _circuit := Circuit.new()
var _positions := PackedInt32Array()
var _age: Array[float] = [TURN, TURN, TURN]
var _swing: Array[float] = [0., 0., 0.]
var _phase := .0
var _needle := .0
var _light := .0


func _init() -> void:
	layer = 2


static func layout(key: String) -> PackedInt32Array:
	# Three independent nonzero quarter-turns from the working position.
	# No world RNG. Every address takes 3–6 turns, or at most nine taps.
	var result := PackedInt32Array()
	var code := (key+"/bench").hash()
	for seat: int in Circuit.SEATS:
		result.append((seat+1+code%3)%4)
		code = floori(code/3.)
	return result


func build(plan: Survey) -> void:
	if _panel or not plan or not Miniature.Works.FAMILY.has(plan.craft):
		return
	name = "WorkshopBench"
	family = Miniature.Works.FAMILY[plan.craft]
	_positions = layout(plan.key)
	_case = load(ART+"case.png")
	_parts = load(ART+"fittings.png")
	_model = Miniature.new()
	add_child(_model)
	_model.build(plan.craft)
	_panel = Control.new()
	_panel.name = "PressurePlate"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_paint)


func _active() -> bool:
	return _panel != null and visible and is_inside_tree() and not get_tree().paused and not is_queued_for_deletion()


func select(direction: int) -> bool:
	if not _active() or solved or absi(direction)!=1:
		return false
	selected = posmod(selected+direction, 3)
	_panel.queue_redraw()
	pulse.emit("toggle", -17., .97+selected*.05)
	return true


func _remaining(i: int) -> float:
	var u := 1.-_age[i]/TURN
	return _swing[i]*u*u*(2.13*u-1.13)


func turn(direction: int) -> bool:
	if not _active() or solved or absi(direction)!=1:
		return false
	# Retarget even during a turn. Extra full revolutions do not delay input.
	var i := selected
	_swing[i] = fmod(_remaining(i)+direction, 4.)
	_age[i] = 0.
	if _positions[i] == Circuit.SEATS[i]:
		aligned -= 1
	_positions[i] = posmod(_positions[i]+direction, 4)
	var seats: bool = _positions[i] == Circuit.SEATS[i]
	if seats:
		aligned += 1
	_circuit.feed(_positions, _age, 0.)
	solved = aligned == 3
	_panel.queue_redraw()
	if seats:
		pulse.emit("latch", -11., .91+.085*aligned)
	else:
		pulse.emit("relay", -14., 1.04+.07*direction)
	return true


func _fit() -> Transform2D:
	var zoom := minf(_panel.size.x/FACE.x, _panel.size.y/FACE.y)
	return Transform2D(Vector2.RIGHT*zoom, Vector2.DOWN*zoom, (_panel.size-FACE*zoom)*.5)


func dial_center(i: int) -> Vector2:
	return _fit()*Circuit.DIALS[i]


func tap(screen_pos: Vector2) -> bool:
	if not _active() or solved or not screen_pos.is_finite() or _panel.size.x<=0. or _panel.size.y<=0.:
		return false
	var point := _fit().affine_inverse()*screen_pos
	for i in 3:
		if point.distance_squared_to(Circuit.DIALS[i]) <= REACH*REACH:
			selected = i
			return turn(1)
	return false


func tick(dt: float) -> void:
	if not _active() or done or dt<=0. or not is_finite(dt):
		return
	dt = minf(dt, 2.)
	_phase += dt
	var delivered := _circuit.feed(_positions, _age, dt)
	for i in 3:
		_age[i] = minf(TURN, _age[i]+dt)
	_needle = lerpf(_needle, float(aligned), 1.-exp(-dt*11.))
	if solved and delivered>0.:
		var first := _light==0.
		_light = minf(1., _light+delivered/REVEAL)
		_model.pose(_light)
		done = _light>=1.
		if first:
			pulse.emit("clear", -12., 1.09)
	_panel.queue_redraw()


# Parts atlas clips are in instrument units. Each texture pixel is half a unit.
func _stamp(p: Vector2, source: Rect2, angle := .0, tint := Color.WHITE, zoom := 1.) -> void:
	var size := source.size*zoom
	_panel.draw_set_transform_matrix(_fit()*Transform2D(angle, p))
	_panel.draw_texture_rect_region(_parts, Rect2(-size*.5, size),
		Rect2(source.position*2., source.size*2.), tint)


func _glow(p: Vector2, tint: Color, width: float) -> void:
	_stamp(p, Rect2(416, 384, 64, 64), 0., tint, width/64.)


func _wheel(i: int) -> void:
	var p: Vector2 = Circuit.DIALS[i]
	var steps := _positions[i]-_remaining(i)
	var nearest := roundi(steps)
	var angle := (steps-nearest)*PI*.5
	_stamp(p, Rect2(posmod(nearest, 4)*192, 0, 192, 192), angle)
	if _positions[i] == Circuit.SEATS[i] and _age[i] >= TURN:
		var mark := p+Vector2(0., 37. if i!=1 else -37.)
		_stamp(mark, Rect2(544, 192, 64, 64))
	if selected==i and not solved:
		_stamp(p, Rect2(208, 192, 208, 208), 0., Color.WHITE, 1.+.018*sin(_phase*4.4))


func _response(drive: float, tone: Color) -> void:
	# Tiny telltales on the inside of the bell, local to the moving part.
	var symbol := Rect2(484+40*Miniature.SYMBOL[family], 396, 40, 40)
	var count := 8 if family=="derrick" else 12
	for i in count:
		var u := fposmod(.37*i+_light*1.2, 1.)
		var side := -1. if i%2 else 1.
		var wave := sin(4.2*i+u*3.)
		var p := Vector2((59.+13.*wave)*side, 74.-u*146.)
		var angle := .0
		var dot_size := .35
		match family:
			"conservatory": # leaves drift up from under the glazing
				angle = side*(.4+wave)
			"condenser": # beads sliding down the cold glass
				p.y = -p.y
				dot_size += .07*wave
			"mill": # gusts behind the sails
				p = Vector2(-78.+156.*u, 67.-12.*i+wave*6.)
				dot_size = .48
			"kiln": # hot cinders
				angle = .33*wave
			"observatory": # a star chart around the polar axis
				var a := PI+PI*(i+.5)/count
				p = Vector2(0., -34.)+Vector2.from_angle(a)*(60.+11.*sin(i*2.2))
				dot_size = .46
			"derrick": # vertical lift indicators on the two guides
				p.x = side*66.
		var shimmer := drive*sin(u*PI)
		_glow(JAR+p, Color(tone, shimmer*.8), 17.)
		_stamp(JAR+p, symbol, angle, Color(Color.WHITE, shimmer), dot_size*(.5+.5*shimmer))


func _cloche() -> void:
	var t := smoothstep(0., .22, _light)
	var tone: Color = LAMP[family]
	if t>0.:
		_glow(JAR+Vector2(0., 20.), Color(tone, t*.61), 199.)
		_glow(SEAL, Color(tone, t*.53), 79.)
		if family=="mill":
			_response(t, tone)
	_panel.draw_set_transform_matrix(_fit())
	_panel.draw_texture_rect(_model.get_texture(), Miniature.WINDOW, false)
	if t>0. and family!="mill":
		_response(t, tone)
	_stamp(JAR, Rect2(0, 192, 208, 256))
	_stamp(SEAL, Rect2(416+56*Miniature.SYMBOL[family], 328, 56, 56))


func _paint() -> void:
	_panel.draw_rect(Rect2(Vector2.ZERO, _panel.size), Color("041321a9"))
	_panel.draw_set_transform_matrix(_fit())
	_panel.draw_texture_rect(_case, Rect2(0, 62, 960, 416), false)
	for i in 12:
		var u := fposmod(i*.634+_phase*(.28+.053*(i%5)), 1.)
		var p := Vector2(115.+11.*sin(4.21*i+u*3.), 387.-u*89.)
		_panel.draw_circle(p, (.9+(i%4)*.51)*sin(u*PI), Color("f7ffd5ae"), true, -1., true)
	_stamp(Circuit.SOURCE, Rect2(416, 192, 128, 128), deg_to_rad(150.+80.*_needle+.84*sin(5.*_phase)))
	for i in 3:
		_wheel(i)
	_panel.draw_set_transform_matrix(_fit())
	_circuit.paint(_panel, _phase)
	_glow(_circuit.at_distance(_circuit.tip), Color("54ffdda1"), 47.+8.*sin(_phase*4.))
	_cloche()
