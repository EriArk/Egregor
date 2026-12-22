# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local +Z is forward. Meshes are shared by component, never by resident ID
## or dye. The resident controller advances expression alongside the body pose.

const CHEEKS := preload("portrait/cheeks.gdshader")
const SILK := preload("portrait/locks.gdshader")
const TRIM := preload("portrait/milliner.gdshader")
const GLASS := preload("portrait/lens.gdshader")
const FACES := {
	"soft": preload("portrait/soft.res"),
	"round": preload("portrait/round.res"),
	"heart": preload("portrait/heart.res")
}
const STYLES := {
	"wave": preload("portrait/wave.res"),
	"quiff": preload("portrait/quiff.res"),
	"silver": preload("portrait/silver.res"),
	"buns": preload("portrait/buns.res"),
	"crop": preload("portrait/crop.res")
}
const HATS := {
	"straw": preload("portrait/straw.res"),
	"band": preload("portrait/band.res"),
	"top": preload("portrait/top.res"),
	"toque": preload("portrait/toque.res"),
	"sage": preload("portrait/sage.res"),
	"cap": preload("portrait/cap.res")
}
const GLASSES := preload("portrait/glasses.res")
const LENSES := preload("portrait/glasses_glass.res")
const READERS := preload("portrait/reading.res")
const HALF_LENSES := preload("portrait/reading_glass.res")
const WHISKERS := preload("portrait/whiskers.res")
const BROWS := preload("portrait/brows.res")

static var _tailor: ShaderMaterial
static var _glass: ShaderMaterial
var _pieces: Array[MeshInstance3D] = []
var _face: ShaderMaterial
var _mane: ShaderMaterial
var _brows: MeshInstance3D
var _whiskers: MeshInstance3D
var _phase := 0.
var _period := 3.
var _arc := false

func build(look: Dictionary) -> void:
	var shape: String = look.get("face","soft")
	var cut: String = look.get("hair","wave")
	var hat: String = look.get("hat","none")
	var tint: Color = look.get("hair_color",Color("b84a23"))
	var eye: String = look.get("eyes","oval")
	var whiskers: bool = look.get("beard",false)
	var seed_value: int = look.get("seed",0)
	_phase = float(posmod(seed_value,97))*.046
	_period = 3.35+.022*posmod(seed_value,67)
	_arc = eye=="arc"
	if _face:
		for previous in _pieces:
			if is_instance_valid(previous): previous.free()
		_pieces.clear()
		_brows = null
		_whiskers = null
	if not _tailor: _tailor = _finish(TRIM)
	_face = _finish(CHEEKS)
	_face.set_shader_parameter("skin",look.get("skin", Color("f4b184")))
	_face.set_shader_parameter("iris",look.get("iris", Color("633237")))
	_face.set_shader_parameter("brow",tint.darkened(.31))
	_face.set_shader_parameter("features",Vector3(2. if _arc else (1. if eye=="almond" else 0.),float(look.get("freckles",false)),float(whiskers)))
	_surface("Face",FACES.get(shape,FACES.soft),_face)
	_mane = _finish(SILK)
	_mane.set_shader_parameter("dye",tint)
	_mane.set_shader_parameter("under_hat",float(HATS.has(hat) and hat!="band"))
	_surface("Locks",STYLES.get(cut,STYLES.wave),_mane)
	if whiskers:
		var ivory := _finish(SILK)
		ivory.set_shader_parameter("dye",tint)
		_brows = _surface("Brows",BROWS,ivory)
		_whiskers = _surface("Whiskers",WHISKERS,ivory)
	if HATS.has(hat): _surface("Hat",HATS[hat],_tailor)
	if look.get("glasses",false):
		if not _glass: _glass = _finish(GLASS)
		_surface("Frames", READERS if _arc else GLASSES, _tailor)
		var lenses := _surface("Lenses", HALF_LENSES if _arc else LENSES, _glass)
		lenses.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emote(0.,0.,.55)

static func _finish(shader: Shader) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	return result

func _surface(label: String, mesh: ArrayMesh, finish: ShaderMaterial) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.material_override = finish
	add_child(piece)
	_pieces.append(piece)
	return piece

## Choose a point between blinks for a still photograph. The closed
## crescent smile is intentional and follows the resident's usual mood.
func still(joy: float) -> void:
	emote(.72 - _phase, 0., joy)

func emote(time: float, speech: float, joy: float) -> void:
	var elapsed := time+_phase
	var blink := smoothstep(.025,.109,absf(fposmod(elapsed,_period)-.22))
	var open := blink*(1.-smoothstep(.45,.77,joy)) if _arc else blink
	var syllable := speech*(.57+.43*sin(24.*time))
	_face.set_shader_parameter("expression",Vector3(open,syllable,joy))
	_face.set_shader_parameter("glance",Vector2(2.5*sin(elapsed*1.16),1.6*sin(elapsed*.87)))
	_mane.set_shader_parameter("clock",elapsed)
	if _whiskers:
		_brows.position.y = .003*syllable + .002*joy
		_whiskers.position.y = .002*syllable
