# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One indexed bed. CUSTOM0.xyz folds a vertex back into the bud.
## Its fourth channel staggers opening along the existing growth envelope.
## Zero is reserved for the other half of a mixed spell.
const BLOOM := """
shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
	float phase = TIME * 2.9 + UV.y;
	float delay = abs(CUSTOM0.w);
	if (delay == 0.) {
		// Keep the companion effect in step with spell_garden.gdshader.
		VERTEX.xz += vec2(sin(phase),cos(phase*.91)) * UV.x * .085;
		VERTEX.y += UV.x * (.09 + .08 * sin(phase*1.67));
		COLOR.rgb *= .91 + .14 * sin(phase) * UV.x;
	} else {
		float growth = length(MODEL_MATRIX[1].xyz);
		float opened = smoothstep(delay, delay + .41, growth);
		VERTEX += (1. - opened) * CUSTOM0.xyz;
		// The head and its cup ride the same bend. No independent tip flicker.
		float bend = sin(phase);
		VERTEX.xz += vec2(.038*bend,.021*cos(phase)) * UV.x * growth;
		VERTEX.y += .013 * bend * UV.x;
		if (CUSTOM0.w < 0.) {
			float drift = phase * .71;
			VERTEX += vec3(.060*cos(drift), .042*sin(drift), .046*bend) * opened;
		}
	}
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * .87;
}
"""
const Y := Vector3.UP
const SHADE := Color("12543e")
const GREEN := Color("49a14b")
const LIME := Color("aadd65")
const HONEY := Color("ffa239")
const CREAM := Color("ffface")
static var _finish: ShaderMaterial
var _points := PackedVector3Array()
var _colours := PackedColorArray()
var _wind := PackedVector2Array()
var _fold := PackedFloat32Array()
var _near := PackedInt32Array()
var _far := PackedInt32Array()
var _phase: float
var _delay: float


static func paint() -> ShaderMaterial:
	if not _finish:
		var shader := Shader.new()
		shader.code = BLOOM
		_finish = ShaderMaterial.new()
		_finish.shader = shader
	return _finish


func _point(at: Vector3, dye: Color, flex: float, fold := Vector3.ZERO) -> int:
	_points.append(at)
	_colours.append(dye)
	_wind.append(Vector2(flex, _phase))
	_fold.append(fold.x)
	_fold.append(fold.y)
	_fold.append(fold.z)
	_fold.append(_delay)
	return _points.size()-1


static func _tri(dst: PackedInt32Array, a: int, b: int, c: int) -> void:
	dst.append(a)
	dst.append(b)
	dst.append(c)


static func _quad(dst: PackedInt32Array, a: int, b: int, c: int, d: int) -> void:
	_tri(dst, a,b,c)
	_tri(dst, a,c,d)


func plant(root: Vector3, dir: Vector3, height: float, radius: float, i: int,
		tone: Color, dust: Color, pollen: bool) -> void:
	# Radius is in the unit disc, including in long directional furrows.
	var turn := sin(i*5.17+.7)
	var side := dir.cross(Y)
	_phase = -4.7*radius + .51*root.x - .37*root.z + .24*turn
	_delay = .13 + .34*radius + .033*turn
	# Fifteen steps of the planting spiral spread buds across different bearings.
	var age := (i*2+7)%15
	var aperture := .12 if age == 0 else (.53 if age < 5 else 1.)
	var h := height*(.81+.17*aperture) + .043*turn
	var elbow := root + Y*h*.46 + side*(.037*turn) + dir*.022
	var neck := root + Y*h + dir*(.075+.052*turn) + side*.042*cos(i*2.1)
	var up := (Y + dir*(.17+.19*turn) + side*.24*cos(i*3.73)).normalized()
	var outward := dir.slide(up).normalized()
	var size := (.155+.044*height+.014*cos(i*4.71))*(.91+.09*aperture)
	_stalk(root, elbow, neck, dir)
	_leaf(root.lerp(elbow,.68), dir.rotated(Y,.55+turn), .21+.085*height, .22)
	_leaf(elbow, dir.rotated(Y,3.42-.44*turn), .18+.044*height, .32)
	var centre := neck + up*size*.23
	_bloom(centre, up, outward, size, aperture, tone, i)
	# Each pollen head carries the grain from the neighbouring wind slot too.
	if aperture > .2:
		_delay = -_delay
		_grain(centre, up*(.143+.036*turn)+side*.049, dust, .022)
		if pollen:
			_phase += 1.82
			_grain(centre, up*(.237-.061*turn)-side*.088, dust, .027)


func _stalk(root: Vector3, elbow: Vector3, neck: Vector3, dir: Vector3) -> void:
	var first := _points.size()
	for i in 6:
		var ray := dir.rotated(Y, TAU*i/6.)
		var sun := .5+.5*ray.x
		_point(root - Y*.036 + ray*.024, SHADE.lerp(GREEN,.34*sun), 0.)
		_point(elbow + ray*.020, SHADE.lerp(GREEN,.38+.62*sun), .32)
		_point(neck + ray*.016, GREEN.lerp(LIME,.43*sun), 1.)
	for i in 6:
		var a := first+3*i
		var b := first+3*((i+1)%6)
		_quad(_near, a,b,b+1,a+1)
		_quad(_near, a+1,b+1,b+2,a+2)
		if i%2 == 0:
			var c := first+3*((i+2)%6)
			_quad(_far, a,c,c+1,a+1)
			_quad(_far, a+1,c+1,c+2,a+2)


# The ridge, two shoulders and rolled lip make a broad spoon even in silhouette.
func _leaf(base: Vector3, dir: Vector3, length: float, flex: float) -> void:
	var side := dir.cross(Y)*length
	var reach := dir*length
	var rise := Y*length
	var start := _point(base, SHADE, flex)
	for s in [-1.,1.]:
		var across: Vector3 = side*s
		var ink := GREEN.lerp(SHADE,.24 if s < 0. else .04)
		_point(base+reach*.38+rise*.20+across*.26, ink, flex+.09, (rise-reach)*.16)
		_point(base+reach*.76+rise*.32+across*.24, GREEN, flex+.18, (rise-reach)*.34)
		_point(base+reach*.94+rise*.43+across*.12, GREEN.lerp(LIME,.56), flex+.23, (rise-reach)*.42)
	var tip := _point(base+reach+rise*.51, LIME, flex+.25, (rise-reach)*.46)
	var rib := _point(base+reach*.54+rise*.34, LIME, flex+.13, (rise-reach)*.25)
	for k in [start+1,start+4]:
		_tri(_near, start,k,rib)
		_tri(_near, k,k+1,rib)
		_tri(_near, k+1,k+2,rib)
		_tri(_near, k+2,tip,rib)
	_quad(_far, start,start+2,tip,start+5)


func _bloom(p: Vector3, up: Vector3, outward: Vector3, size: float, aperture: float,
		tone: Color, seed: int) -> void:
	var axis := up*size
	var base := _point(p-axis*.38, GREEN, 1.)
	var heart := _point(p+axis*.39, CREAM, 1.)
	var rim := _points.size()
	for i in 6:
		var ray := outward.rotated(up, (i-.5)*TAU/6.)*size
		_point(p+ray*.33, tone.darkened(.37), 1.)
		_point(p+ray*.23+axis*.23, HONEY.lerp(CREAM,.32*(i%2)), 1.)
	for i in 6:
		var a := rim+2*i
		var b := rim+2*((i+1)%6)
		# A green cup flares into a recessed throat and a domed pollen disc.
		_tri(_near, base,b,a)
		_quad(_near, a,b,b+1,a+1)
		_tri(_near, a+1,b+1,heart)
		_tri(_far, base,b,a)
		_tri(_far, a,b,heart)
		var ray := outward.rotated(up, i*TAU/6.)*size
		var curl := sin(i*2.71+seed*1.81)
		_petal(p, ray, up.cross(ray), axis, tone, aperture, curl, a, b)


# Both edges spring directly from the cup. The two rounded ends of the lip
# meet above the heart while folded, then roll back to expose the warm centre.
func _petal(p: Vector3, ray: Vector3, side: Vector3, up: Vector3, tone: Color,
		aperture: float, curl: float, left: int, right: int) -> void:
	var reach := ray*(1.+.061*curl)
	var lift := .20+.10*curl
	var dye := tone.lightened(.055+.045*curl)
	var first := _points.size()
	for s in [-1.,1.]:
		var edge: Vector3 = side*s
		var belly := p+reach*.62+edge*.33+up*(.12+lift*.21)
		var shoulder := p+reach*.88+edge*.276+up*(lift+.058)
		var lip := p+reach*.984+edge*.116+up*(lift+.107)
		_folded(belly, p+ray*.326+edge*.188+up*.41, dye, aperture)
		_folded(shoulder, p+ray*.238+edge*.137+up*.72, dye.lightened(.22), aperture)
		_folded(lip, p+ray*.042+edge*.024+up*.88, dye.lightened(.40), aperture)
	var ridge := _folded(p+reach*.61+up*.071, p+ray*.427+up*.45, dye.lightened(.16), aperture)
	for i in 2:
		var k := first+3*i
		_tri(_near, ridge,left if i == 0 else right,k)
		_tri(_near, ridge,k,k+1)
		_tri(_near, ridge,k+1,k+2)
	_tri(_near, ridge,first+2,first+5)
	_tri(_near, ridge,right,left)
	_quad(_far, left,first+1,first+4,right)
	_quad(_far, first+1,first+2,first+5,first+4)


func _folded(open: Vector3, bud: Vector3, ink: Color, aperture: float) -> int:
	var at := bud.lerp(open, aperture)
	return _point(at, ink, 1., bud-at)


func _grain(p: Vector3, drift: Vector3, dye: Color, r: float) -> void:
	var c := p+drift
	var bottom := _point(c-Y*r, dye.darkened(.23), 1., -drift)
	var top := _point(c+Y*r, CREAM, 1., -drift)
	var first := _points.size()
	for i in 4:
		_point(c+Vector3.RIGHT.rotated(Y,i*PI*.5)*r, dye, 1., -drift)
	for i in 4:
		var j := first+(i+1)%4
		_tri(_near, top,first+i,j)
		_tri(_near, bottom,j,first+i)


# Keep the existing wind, lightning, ash or frost triangles in the same draw.
# Both levels of detail share all vertices and exactly the same opening wave.
func mesh(companion: SurfaceTool) -> ArrayMesh:
	if companion:
		var other := companion.commit_to_arrays()
		var vertices: PackedVector3Array = other[Mesh.ARRAY_VERTEX]
		var first := _points.size()
		_points.append_array(vertices)
		_colours.append_array(other[Mesh.ARRAY_COLOR])
		_wind.append_array(other[Mesh.ARRAY_TEX_UV])
		var still := PackedFloat32Array()
		still.resize(vertices.size()*4)
		still.fill(0.)
		_fold.append_array(still)
		for i in range(first,_points.size()):
			_near.append(i)
			_far.append(i)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _points
	data[Mesh.ARRAY_COLOR] = _colours
	data[Mesh.ARRAY_TEX_UV] = _wind
	data[Mesh.ARRAY_CUSTOM0] = _fold
	data[Mesh.ARRAY_INDEX] = _near
	var result := ArrayMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {.028: _far}, flags)
	result.custom_aabb = result.get_aabb().grow(.21)
	return result
