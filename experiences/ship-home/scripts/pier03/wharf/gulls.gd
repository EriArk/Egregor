# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Orchard | gulls over the harbour
# Four birds share one mesh, with independent turns and wing beats.
extends Node3D

# Stagger along path, average elevation, lateral separation, wingspan scale.
const LANES := [
	Vector4( 0.126, 5.32,  1.40, 1.06),
	Vector4( 0.055, 4.49, -0.82, 0.93),
	Vector4(-0.026, 6.13,  1.96, 1.01),
	Vector4(-0.143, 5.72, -2.67, 0.96),
]

const FLIGHT_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform vec3 stroke = vec3(0.);
mat2 rotate(float a){
	float s=sin(a), c=cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	// In a recovery stroke the tips lag behind the lifting arm. Twist the
	// primaries around their span first, then articulate wrist and shoulder.
	if (UV.x > 0.5) {
		float side=sign(VERTEX.x);
		VERTEX.x *= side;
		NORMAL.x *= side;
		float lift=smoothstep(0.23,0.65,VERTEX.x);
		mat2 feather=rotate(stroke.z * lift);
		VERTEX.yz=feather*(VERTEX.yz-vec2(0.13,0.01))+vec2(0.13,0.01);
		NORMAL.yz=feather*NORMAL.yz;
		mat2 wrist=rotate(stroke.y * smoothstep(0.325,0.423,VERTEX.x));
		vec2 joint=vec2(0.371,0.168);
		VERTEX.xy=wrist*(VERTEX.xy-joint)+joint;
		NORMAL.xy=wrist*NORMAL.xy;
		mat2 shoulder=rotate(stroke.x);
		vec2 root=vec2(0.040,0.022);
		VERTEX.xy=shoulder*(VERTEX.xy-root)+root;
		NORMAL.xy=shoulder*NORMAL.xy;
		VERTEX.x *= side;
		NORMAL.x *= side;
	}
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.88;
}
"""

const MILK := Color("fff7da")
const PEARL := Color("e7eef0")
const MANTLE := Color("526d89")
const TIP := Color("202c3d")
const LINING := Color("a8b8ca")
const BILL := Color("f2ac3f")
const EYE := Color("271d16")

var _flock: Array[MeshInstance3D] = []

var _seconds := 0.0

func _process(delta: float) -> void:
	_seconds += delta
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(to_global(Vector3(3.5, 5., -68.))) <= 230. * 230.:
		seek(_seconds)

func _ready() -> void:
	var shape := _gull()
	var shader := Shader.new()
	shader.code = FLIGHT_SHADER
	for i in LANES.size():
		var gull := MeshInstance3D.new()
		gull.name = "HarbourGull%d" % (1 + i)
		gull.mesh = shape
		gull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gull.extra_cull_margin = 0.8
		gull.visibility_range_end = 185.0
		var plumage := ShaderMaterial.new()
		plumage.shader = shader
		gull.material_override = plumage
		add_child(gull)
		_flock.append(gull)
	seek(0.0)


func _route(t: float, i: int) -> Vector3:
	# Outbound flight over the water. A deep return arc keeps even the nearest
	# bird beyond the boat and the dock during a longer, continuous shot.
	var lane: Vector4 = LANES[i]
	var a := t * 0.063 - 0.084 + lane.x
	var drift := t * 0.37 + i * 2.55
	return Vector3(
		3.5 - (30.0 + lane.z) * sin(a) + 0.39 * sin(drift),
		lane.y + 0.23 * cos(drift * 1.38) + 0.26 * sin(t * 0.19 + i),
		-68.0 + (24.0 + lane.z) * cos(a) + 0.30 * cos(drift)
	)


func seek(t: float) -> void:
	for i in _flock.size():
		var gull := _flock[i]
		var p := _route(t, i)
		var heading := (_route(t + 0.1, i) - _route(t - 0.1, i)).normalized()
		var cycle := fposmod(t + i * 2.56 + 4.1, 7.81 + sin(i * 12.87) * 2.1)
		var burst := 1.10 + (i % 3) * 0.28
		var effort := smoothstep(0.0, 0.26, cycle) * (1.0 - smoothstep(burst - 0.27, burst, cycle))
		var phase := cycle * TAU * (2.59 + i * 0.12)
		var heave := effort * sin(phase)
		var sweep := effort * cos(phase)
		var feather := Vector3(
			heave * 0.88 - 0.06 * effort + 0.054 * sin(t * 1.47 + i),
			-0.38 * sweep - maxf(0.0, sweep) * 0.24 + 0.036 * cos(t * 2.04 + i),
			sweep * 0.42 - 0.08 * heave
		)
		(gull.material_override as ShaderMaterial).set_shader_parameter("stroke", feather)
		p.y -= heave * 0.026
		var bank := 0.16 + sin(t * 0.53 + i * 1.44) * 0.24
		var attitude := Basis.looking_at(heading, Vector3.UP)
		attitude *= Basis(Vector3.FORWARD, bank) * Basis(Vector3.RIGHT, 0.021 * sweep)
		gull.transform = Transform3D(attitude.scaled(Vector3.ONE * LANES[i].w), p)


# Loft a closed body down local +Z or an airfoil to either side.
# Body rings carry (z, y, width, depth). Wing rings carry
# (distance, elevation, leading edge, trailing edge, thickness).
func _loft(st: SurfaceTool, rings: Array, paint: Color, side := 0, steps := 12, x := 0.0) -> void:
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for ring in rings:
		for j in steps:
			var angle := TAU * j / steps
			var ca := cos(angle)
			var sa := sin(angle)
			var shade := paint
			if side == 0:
				positions.append(Vector3(x + ca * ring[2], ring[1] + sa * ring[3], ring[0]))
				if paint == PEARL:
					var mantle := smoothstep(0.22, 0.81, sa) * smoothstep(-0.15, 0.05, ring[0])
					shade = MILK.lerp(MANTLE, mantle)
			else:
				var chord := (1.0 + sa) * 0.5
				var camber := 0.009 * (1.0 - sa * sa)
				positions.append(Vector3(side * ring[0], ring[1] + camber + ca * ring[4], lerpf(ring[2], ring[3], chord)))
				var dark := smoothstep(0.415, 0.529, ring[0] + 0.045 * sa)
				var white_edge := smoothstep(0.78, 0.96, chord) * (1.0 - dark)
				shade = LINING.lerp(MANTLE, smoothstep(-0.65, 0.28, ca))
				shade = shade.lerp(MILK, white_edge).lerp(TIP, dark)
				if ring[0] >= 0.683:
					shade = shade.lerp(PEARL, 0.9)
			colors.append(shade.srgb_to_linear())

	var last := rings.size() - 1
	for k in last + 1:
		for j in steps:
			var around := positions[k * steps + (j + 1) % steps] - positions[k * steps + (j + steps - 1) % steps]
			var along := positions[mini(last, k + 1) * steps + j] - positions[maxi(0, k - 1) * steps + j]
			var normal := around.cross(along).normalized()
			normals.append(-normal if side < 0 else normal)

	st.set_uv(Vector2(0.0 if side == 0 else 1.0, 0))
	for k in last:
		for j in steps:
			var a := k * steps + j
			var b := k * steps + (j + 1) % steps
			var face := [a, a + steps, b + steps, a, b + steps, b]
			if side < 0:
				face.reverse()
			for v in face:
				st.set_normal(normals[v])
				st.set_color(colors[v])
				st.add_vertex(positions[v])


func _gull() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rounded head, narrow skull base, a tapered breast and narrow rump.
	_loft(st, [
		[-0.229, 0.057, 0.001, 0.001], [-0.217, 0.060, 0.035, 0.037],
		[-0.192, 0.067, 0.051, 0.051], [-0.159, 0.056, 0.054, 0.065],
		[-0.119, 0.018, 0.062, 0.069], [-0.066, 0.002, 0.077, 0.079],
		[0.000, -0.004, 0.081, 0.077], [0.094, 0.004, 0.068, 0.052],
		[0.195, 0.021, 0.039, 0.025], [0.224, 0.026, 0.001, 0.001]
	], PEARL)
	_loft(st, [
		[-0.300, 0.038, 0.001, 0.001], [-0.291, 0.049, 0.010, 0.011],
		[-0.264, 0.053, 0.014, 0.015], [-0.214, 0.055, 0.022, 0.020]
	], BILL, 0, 8)
	_loft(st, [
		[0.105, 0.021, 0.037, 0.009], [0.186, 0.031, 0.059, 0.015],
		[0.268, 0.042, 0.095, 0.010], [0.303, 0.043, 0.088, 0.003],
		[0.311, 0.042, 0.035, 0.001]
	], PEARL)
	for side in [-1, 1]:
		_loft(st, [
			[-0.194,0.074,0.001,0.001], [-0.184,0.074,0.009,0.009],
			[-0.174,0.074,0.001,0.001]
		], EYE, 0, 6, 0.05 * side)
		_loft(st, [
			[0.024, 0.026, -0.091, 0.117, 0.024],
			[0.104, 0.054, -0.099, 0.141, 0.025],
			[0.192, 0.099, -0.089, 0.134, 0.022],
			[0.269, 0.137, -0.104, 0.132, 0.020],
			[0.340, 0.161, -0.137, 0.105, 0.018],
			[0.371, 0.168, -0.140, 0.095, 0.017],
			[0.414, 0.156, -0.122, 0.089, 0.016],
			[0.478, 0.128, -0.087, 0.095, 0.015],
			[0.554, 0.088, -0.034, 0.108, 0.012],
			[0.618, 0.066,  0.026, 0.124, 0.009],
			[0.672, 0.061,  0.084, 0.141, 0.006],
			[0.685, 0.062,  0.102, 0.140, 0.005],
			[0.702, 0.066,  0.132, 0.137, 0.001]
		], MANTLE, side)
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "Orchard gull"
	return mesh
