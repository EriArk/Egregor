# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One living garden per chamber, attached before Field.layer(room).
## The caller owns both contacts, time, pause, persistence and departure.
const Garden = preload("garden.gd")
const Runnels = preload("runnels.gd")
const Cavern = Garden.Cavern
const SETTLED := 8.
var _skin: ShaderMaterial
var _mist: ShaderMaterial
var _inverse := Transform3D.IDENTITY
var _frame := Transform3D.IDENTITY
var _state := Vector4(0.,-1.,-1.,-1.)
var _quartz := Vector3.ZERO
var _water := Vector3.ZERO
var _mask := 0


func _rgb(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r,c.g,c.b)


func build(room: Cavern) -> void:
	if _skin or not room or room.trail.size()<4 or room.apertures.size()<2:
		return
	name = "GeodeLife"
	_quartz = room.ore+Vector3.UP
	_water = room.spring.lerp(room.fall,.52)
	var beds := Garden.new(room)
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://shaders/geode_life/canopy.gdshader")
	_mist = ShaderMaterial.new()
	_mist.shader = preload("res://shaders/geode_life/spores.gdshader")
	var ink: Array = room.PALETTES[room.biome]
	_both(&"quartz",_quartz)
	_both(&"basin",_water)
	_both(&"crest",_rgb(ink[4]))
	_both(&"pool",_rgb(ink[5]))
	_skin.set_shader_parameter(&"air",_rgb(ink[6]))
	_skin.set_shader_parameter(&"moss",_rgb(ink[3]))
	_skin.set_shader_parameter(&"entry",room.mouth)
	_skin.set_shader_parameter(&"opening",room.apertures[0])
	_skin.set_shader_parameter(&"shaft",room.apertures[1])
	_state.x = beds.stripe
	beds.mount(self,_skin)
	Runnels.new(beds).mount(self,_skin)
	_orbs(beds)
	tick(.0,room.spawn)


# A handful of feathered light fringes and pollen specks. The pendants,
# flowers and insects have actual opaque geometry in the other batches.
func _orbs(beds: Garden) -> void:
	var group := MultiMesh.new()
	group.mesh = QuadMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	var count := beds.capsules.size()
	group.instance_count = beds.spores.size()*3+count*4
	var k := 0
	for i in beds.spores.size():
		var where := beds.spores[i]
		for j in (7 if i<count else 3):
			var tint := .5
			if i<count:
				tint = .0 if where.distance_squared_to(_quartz)<where.distance_squared_to(_water) else 1.
			var gene := Color(beds.rng.randf(),beds.rng.randf(),tint,1. if j else (.65 if i<count else .32))
			group.set_instance_transform(k,Transform3D(Basis.IDENTITY,where))
			group.set_instance_custom_data(k,gene)
			k+=1
	var motes := MultiMeshInstance3D.new()
	motes.name = "Spores"
	motes.multimesh = group
	motes.material_override = _mist
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.extra_cull_margin = 1.44
	add_child(motes)


func _both(key: StringName, value: Variant) -> void:
	_skin.set_shader_parameter(key,value)
	_mist.set_shader_parameter(key,value)


func activate(mask: int, animate: bool) -> void:
	if not _skin or mask<0 or mask>3 or (animate and _mask==mask):
		return
	var added := mask & ~_mask
	var start := .0 if animate else SETTLED
	if not animate or added&1 or (mask&1)==0:
		_state.y = start if mask&1 else -1.
	if not animate or added&2 or (mask&2)==0:
		_state.z = start if mask&2 else -1.
	_state.w = start if mask==3 else -1.
	_mask = mask
	_both(&"source",_water if added==2 else _quartz)
	_both(&"clock",_state)


# Use bounded contact ages. The hot path only updates shader constants,
# independent of the size of the cave or the number of living specimens.
func tick(dt: float, feet: Vector3) -> void:
	if not _skin or not is_finite(dt) or dt<0. or not feet.is_finite():
		return
	if is_inside_tree() and _frame!=global_transform:
		_frame = global_transform
		_inverse = _frame.affine_inverse()
		_both(&"local_from_world",_inverse)
	_state.x += dt
	if _state.y>=.0:_state.y = minf(SETTLED,_state.y+dt)
	if _state.z>=.0:_state.z = minf(SETTLED,_state.z+dt)
	if _state.w>=.0:_state.w = minf(SETTLED,_state.w+dt)
	_both(&"clock",_state)
	_skin.set_shader_parameter(&"feet",feet)
