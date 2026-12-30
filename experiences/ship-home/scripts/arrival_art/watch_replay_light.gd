# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Share only the two immutable chart surfaces. A different sector can be
## using the very same water material, even with the pause book open.
const Site = preload("../nearshore/site.gd")
const Biome = preload("../island_biome.gd")
const SkyField = preload("../field_sky.gd")
const PavingShade = preload("../paving_shade.gd")
var sun: DirectionalLight3D
var _earth: ShaderMaterial
var _sky: ShaderMaterial
var _water: ShaderMaterial
var _phase := 0.

static func available(chart: Array) -> bool:
	if chart.size() < 2:
		return false
	for i in 2:
		var mesh := chart[i] as Mesh
		if not mesh or not mesh.get_surface_count() or not mesh.surface_get_material(0) is ShaderMaterial:
			return false
	return true

func _surface(parent: Node3D, mesh: Mesh, label: String) -> ShaderMaterial:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	var ink := mesh.surface_get_material(0).duplicate() as ShaderMaterial
	part.material_override = ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return ink

func build(origin: Node3D, chart: Array, clock: float, phase: float) -> bool:
	# lighting() advances Weather. Sample the port's actual hour on a
	# private front, never on flight.climates or the current ship's sky.
	var climate := Biome.new(Site.KEY, "ridge")
	var light := climate.lighting(clock)
	var ceiling := Biome.Weather.base_height(Site.RADIUS)
	# Keep the baked canopy and its UV scale together. At scale zero the
	# *whole* hillside samples the single shadow at the centre of town.
	_earth = _surface(origin, chart[0], "Terrain")
	climate.ground = _earth
	climate.shade(light, 1., 0, Basis.IDENTITY, ceiling)
	_water = _surface(origin, chart[1], "Water")
	_water.set_shader_parameter("lamp_count", 0)
	_water.set_shader_parameter("light_filter", light.light)
	_water.set_shader_parameter("shallows", Color(climate.recipe.water))
	_water.set_shader_parameter("channel", Color(climate.recipe.water).darkened(.38))
	_phase = phase
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://shaders/space.gdshader")
	_sky.set_shader_parameter("coast", _water.get_shader_parameter("coast"))
	_sky.set_shader_parameter("eddies", _water.get_shader_parameter("eddies"))
	_sky.set_shader_parameter("cloud_steps", 0)
	SkyField.new().configure(_sky, Site.Channel.SECTOR)
	for ink: ShaderMaterial in [_sky, _water]:
		climate.weather.bind(ink, ceiling)
		climate.weather.drift(ink, phase)
		ink.set_shader_parameter("local_air", 1.)
		ink.set_shader_parameter("day_factor", light.day)
		ink.set_shader_parameter("twilight", light.edge)
		ink.set_shader_parameter("vault_light", light.ray)
		ink.set_shader_parameter("mist_tint", light.haze)
		ink.set_shader_parameter("hollow", light.haunted)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = _sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# A later visit can put the sun almost normal to the pale roofs and
	# ramps. Keep highlight headroom without dimming the night shift.
	var overhead := smoothstep(.46, .88, light.ray.y) * float(light.day)
	env.tonemap_white = lerpf(1., 1.18, overhead)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = light.ambient
	env.ambient_light_energy = light.fill
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = lerpf(9., 3., light.mist)
	env.fog_depth_end = light.reach
	env.fog_light_color = light.haze
	env.fog_light_energy = .72
	env.fog_density = light.mist
	env.fog_sky_affect = light.mist * .17
	origin.get_world_3d().environment = env
	sun = DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-light.ray, Vector3.UP)
	sun.light_color = light.sun
	sun.light_energy = light.power * lerpf(1., .72, overhead)
	sun.light_specular = lerpf(1., .68, overhead)
	# One short orthogonal shadow pass, only with exterior shadows enabled.
	# Never join egregore_sun: the paused camera may itself be indoors.
	var display = origin.get_node_or_null(^"/root/GameDisplay")
	sun.shadow_enabled = display != null and display.values.get("Shadows") == "Full"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.
	sun.shadow_opacity = .72
	origin.add_child(sun)
	return true

# A cold chart can predate the first resident canopy. Draw just the survey's
# contact shadows into the replay material, never into a shared chart mesh.
func shade(plan) -> void:
	if _earth.get_shader_parameter(&"occlusion"):
		return
	var image := Image.create(384, 384, false, Image.FORMAT_R8)
	image.fill(Color.WHITE)
	var uv := 1. / (2.65 * Site.RADIUS)
	PavingShade.draw(image, Vector2.ONE * 192., 384. * uv, plan.shade())
	image.generate_mipmaps()
	_earth.set_shader_parameter(&"occlusion", ImageTexture.create_from_image(image))
	_earth.set_shader_parameter(&"shade_scale", uv)

func frame(lens: Camera3D, seconds: float) -> void:
	_sky.set_shader_parameter("island_eye", lens.position)
	_sky.set_shader_parameter("field_time", _phase + seconds)
	_water.set_shader_parameter("flow_time", _phase + seconds)
