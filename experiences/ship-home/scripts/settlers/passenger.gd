# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/frontier_art/worker.gd"
## Same SDK face, uniform, scale, palm IK and identity as the shore shift.
## Store two footprints per station. Only the swinging foot interpolates,
## so planted soles stay fixed to the tread even while turning downhill.
const Launch := preload("launch.gd")
const AXIS := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ROLES := ["fitter", "attendant", "botany"]
const START := [3.75, 3.84, 3.90]
const FINISH := [9.73, 10.63, 10.98]
const SEATS := [-.62, -1.63, -2.614]
const MARKS := [Vector2(.944, 4.127), Vector2(-.919, 3.924), Vector2(.027, 3.427)]
const HEADING := [.435, .184, .126]
const STEPS := [22, 25, 26]
const ANKLE := .068 * HEIGHT
var index: int
var luggage: MeshInstance3D
var shade: MeshInstance3D
var track := PackedVector3Array()
var soles := PackedVector3Array()
var angles := PackedVector2Array()
var surface: Launch
var wave := .0

func join(launch: Launch, key: String, turn: int, livery: Color) -> void:
	index = turn
	surface = launch
	var job: String = ROLES[turn]
	var colors := [Color("217986"), livery, Color("608636")]
	outfit("frontier/" + key + "/" + job, job, colors[index])
	# Use the SDK's lighter garment and hair meshes on the long shot.
	# Adjust only this cast's instances. Keep fingers and expressions crisp.
	for piece: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if piece.get_parent() == rig and piece.name != &"hands_none":
			piece.lod_bias = .39
		elif piece.name == &"Locks" or piece.name == &"Hat":
			piece.lod_bias = .55
	if index < 2:
		# Keep the short coats over both trouser cuts when the hips turn.
		for side in 2:
			rig.set_bone_pose_scale(Rig.CLOTH+2+side, Vector3(1.036, 1., 1.052))
			rig.set_bone_pose_scale(Rig.CLOTH+4+side, Vector3(1.08, 1., 1.105))
	luggage = launch.mount(get_parent(), ["pack", "kitbag", "sapling"][index])
	var plane := PlaneMesh.new()
	plane.size = Vector2(.858, .666)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://shaders/settlers_step.gdshader")
	contact.render_priority = -1
	shade = Launch.part(get_parent(), "Footfall", plane, contact)
	_stage()
	visible = false
	luggage.hide()
	shade.hide()

func deck(x: float, z: float) -> float:
	if z > Launch.END:
		return surface.soil_y(x, z + Launch.BERTH.z)
	return Launch.HINGE.y - Launch.DROP * clampf((z - Launch.HINGE.z) / Launch.RUN, 0., 1.)

func _stage() -> void:
	var line := Curve2D.new()
	line.bake_interval = .028
	var first := Vector2(0., SEATS[index])
	var last: Vector2 = MARKS[index]
	line.add_point(first)
	line.add_point(Vector2(0., Launch.END+.045), Vector2.ZERO, Vector2(0., .624))
	line.add_point(last, Vector2(-.36*sin(HEADING[index]), -.36*cos(HEADING[index])))
	var n: int = STEPS[index]
	var stride := line.get_baked_length() / n
	for i in n+1:
		var pt := line.sample_baked(stride*i)
		var delta := line.sample_baked(stride*i+.18) - line.sample_baked(stride*i-.18)
		var heading := lerp_angle(atan2(delta.x, delta.y), HEADING[index], smoothstep(n-3., n, i))
		track.append(Vector3(pt.x, heading, pt.y))
		for s: float in [-1., 1.]:
			var shoe: Vector3 = Vector3(pt.x, 0., pt.y) + X.rotated(AXIS, heading) * (.074*HEIGHT*s*look.shape)
			# Contact plane through heel and toe. The crown of the hinge
			# can rise above their chord, so also sample beneath the ankle.
			var heel := deck(Launch.BERTH.x + shoe.x, shoe.z - .068)
			var toe := deck(Launch.BERTH.x + shoe.x, shoe.z + .145)
			var grade := (heel - toe) / .213
			shoe.y = maxf(deck(Launch.BERTH.x + shoe.x, shoe.z), heel - .068 * grade) + ANKLE * sqrt(1. + grade*grade)
			soles.append(shoe + Launch.BERTH)
			angles.append(Vector2(heading, atan(grade*look.shape)))

func _limit(leg: int, foot: Vector3, inverse: Transform3D) -> float:
	var aim := inverse * foot - Rig.rest(leg)
	var reach := rig.get_bone_rest(leg+1).origin.length() + rig.get_bone_rest(leg+2).origin.length() - .001
	return (aim.y + sqrt(maxf(0., reach*reach - aim.x*aim.x - aim.z*aim.z))) * HEIGHT

func _bend(leg: int, goal: Vector3, angle: Vector2, inverse: Transform3D) -> void:
	var reach := inverse * goal - Rig.rest(leg)
	var upper := rig.get_bone_rest(leg+1).origin
	var lower := rig.get_bone_rest(leg+2).origin
	var span := clampf(reach.length(), .01, upper.length()+lower.length()-.0001)
	var axis := reach.normalized()
	var yaw := Quaternion(AXIS, angle.x - rotation.y)
	var pole := yaw * Vector3(.09 if leg == 4 else -.09, 0., 1.)
	var along := (upper.length_squared() - lower.length_squared() + span*span) / (2. * span)
	var knee := axis * along + pole.slide(axis).normalized() * sqrt(maxf(0., upper.length_squared()-along*along))
	var hip := Quaternion(upper.normalized(), knee.normalized())
	var shin := Quaternion(lower.normalized(), (axis*span-knee).normalized())
	rig.set_bone_pose_rotation(leg, hip)
	rig.set_bone_pose_rotation(leg+1, hip.inverse()*shin)
	rig.set_bone_pose_rotation(leg+2, shin.inverse()*yaw*Quaternion(X, angle.y))

func _step(t: float) -> Vector2:
	var n: int = STEPS[index]
	var beat := clampf((t - START[index]) / (FINISH[index] - START[index]), 0., 1.) * (n+1)
	var j := mini(n, floori(beat))
	var f := beat - j
	var moving := smoothstep(.0, .95, beat) * (1. - smoothstep(n+.07, n+1., beat))
	var anchor := (j + index) % 2
	var here := j*2 + anchor
	var start := maxi(j-1, 0) * 2 + 1 - anchor
	var end := mini(j+1, n) * 2 + 1 - anchor
	var swing := smoothstep(.043, .957, f)
	var rise := sin(PI * clampf((f-.04) / .92, 0., 1.))
	var lift := rise*rise * (1. if j>0 and j<n else .73)
	var foot := soles[start].lerp(soles[end], swing) + AXIS * (.058 * lift)
	var tilt := angles[start].lerp(angles[end], swing)
	tilt.y += .185 * sin(TAU*f) * lift
	var center := beat - .5
	if j == 0:
		center = f*f*.5
	elif j == n:
		center = n - .5*(1.-f)*(1.-f)
	var k := mini(floori(center), n-1)
	var spine := track[k].lerp(track[k+1], center-k)
	var lateral := .016 * sin(PI*f) * (1. if anchor else -1.) * moving
	rotation.y = spine.y
	position = Launch.BERTH + Vector3(spine.x, 0., spine.z) + basis.x * lateral
	var inverse := (transform * rig.transform).affine_inverse()
	var stance := 4 if anchor else 7
	var free_leg := 7 if anchor else 4
	var limit := minf(_limit(stance, soles[here], inverse), _limit(free_leg, foot, inverse))
	# The pelvis rides the grade, not the last 17 mm tread lip. Blend
	# across one step while keeping the contacts on their true planes.
	var grade := 1. - smoothstep(Launch.END-.16, Launch.END+.08, spine.z)
	grade *= smoothstep(Launch.HINGE.z-.16, Launch.HINGE.z+.03, spine.z)
	var floor_y := deck(position.x, spine.z)
	if absf(spine.z-Launch.END) < .15:
		var landing := surface.soil_y(position.x, position.z)
		var incline := Launch.HINGE.y - Launch.DROP * (spine.z - Launch.HINGE.z) / Launch.RUN
		floor_y = lerpf(incline, landing, smoothstep(Launch.END-.15, Launch.END+.15, spine.z))
	var drop := .01 + moving * (.025 + .023*grade - .013 * rise * rise)
	position.y = minf(limit, floor_y - drop)
	inverse = (transform * rig.transform).affine_inverse()
	_bend(stance, soles[here], angles[here], inverse)
	_bend(free_leg, foot, tilt, inverse)
	_shadow(spine.z, soles[here] if anchor else foot, foot if anchor else soles[here])
	var phase := cos(PI*f) * (1. if anchor else -1.) * moving
	# The SDK coats and apron share six pairs of cloth pins. Let the
	# front follow the leading thigh while the trailing hem swings back.
	var knee := maxf(rig.get_bone_global_pose(5).origin.z, rig.get_bone_global_pose(8).origin.z)
	var advance := maxf(.0, knee-.036)
	if index < 2:
		var edge := Rig.CLOTH+4
		rig.set_bone_pose_position(edge, rig.get_bone_rest(edge).origin + Z*(.009+.496*advance))
		rig.set_bone_pose_position(edge+1, rig.get_bone_rest(edge+1).origin - Z*(.008+.009*moving))
	else:
		for row in 6:
			var pin := Rig.CLOTH + 2*row
			var fold := smoothstep(.78, 4., row)
			var hem := smoothstep(2., 5., row)
			var front := Vector3(0., .18*hem, fold) * advance
			rig.set_bone_pose_position(pin, rig.get_bone_rest(pin).origin + front)
			rig.set_bone_pose_position(pin+1, rig.get_bone_rest(pin+1).origin - Z*.031*hem*moving)
	return Vector2(phase, moving)

func _shadow(z: float, a: Vector3, b: Vector3) -> void:
	shade.position = Vector3(position.x, deck(position.x, z)+.008, position.z)
	shade.rotation.x = Launch.SLOPE if z > Launch.HINGE.z and z <= Launch.END else 0.
	shade.material_override.set_shader_parameter("left", Vector2(a.x-position.x, a.z-position.z+.027))
	shade.material_override.set_shader_parameter("right", Vector2(b.x-position.x, b.z-position.z+.027))

func _arm(left: bool, swing: float, t: float) -> void:
	var arm := 10 if left else 13
	var pitch := .445 * swing - .022 + .029 * sin(t*2.73 + clock)
	var s := 1. if left else -1.
	var raise := wave if left else 0.
	var beat := sin(9.68 * (t-9.44))
	# Open the elbow on the inside beat to keep the palm clear of the face.
	var elbow := .069 * s + raise * (1.795 + .066*beat)
	rig.set_bone_pose_rotation(arm, Quaternion(Z, elbow) * Quaternion(X, lerpf(pitch, -.296, raise)))
	rig.set_bone_pose_rotation(arm+1, Quaternion(Z, raise * (.65 + .205*beat)) * Quaternion(X, -.173))
	rig.set_bone_pose_rotation(arm+2, Quaternion(Z, raise*.412*beat) * Quaternion(AXIS, -1.21*raise))

func pose(t: float) -> void:
	# They are inside the opaque cabin through the flare and touchdown.
	visible = t >= 3.25
	luggage.visible = visible
	shade.visible = visible
	if not visible:
		return
	var gait := _step(t)
	var swing := gait.x
	var moving := gait.y
	var settle := smoothstep(FINISH[index]-.48, FINISH[index]+.18, t)
	var down := smoothstep(4.32 + index, 4.87 + index, t) - smoothstep(6.7 + index, 7.41 + index, t)
	var tilt := .236 * down - .092 * settle + .038 * sin(t * 3.21 + clock)
	var yaw := .128 * sin(1.93*t+clock) + settle * (.42-rotation.y)
	var lean := .084 * moving + .027
	match index:
		0:
			wave = smoothstep(9.12, 9.74, t) - smoothstep(10.93, 11.58, t)
			var check := smoothstep(7.31, 8.03, t) - smoothstep(8.36, 9.06, t)
			look_at_work(t, tilt-.064*wave, yaw - .724*check + .036*wave, lean)
			_arm(true, swing, t)
			_arm(false, -swing, t)
			head.emote(t+clock, 0., .59+.35*wave)
			var chest := rig.get_bone_global_pose(2)
			luggage.transform = (transform * rig.transform * chest *
					Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / HEIGHT), Vector3(0., -.037, -.088)))
		1:
			look_at_work(t, tilt+.105*sin(2.56*t), yaw+.18, lean)
			_arm(true, swing, t)
			luggage.position = position + basis.orthonormalized() * Vector3(-.264*look.shape,
					.449 + .008*sin(4.23*t), .048 + .059*swing)
			luggage.rotation = Vector3(.19*down - .163*swing, rotation.y-.057, -.046)
			hold_at(false, luggage.position, -.25)
		2:
			var offer := smoothstep(10.67, 11.32, t)
			# The narrowest build carries the same pot a little closer.
			var depth := .239 - .205 * maxf(.0, .97-look.shape)
			look_at_work(t, tilt+.086-.154*offer, yaw+.092, lean*.68)
			luggage.position = position + basis.orthonormalized() * Vector3(-.009 + .011*swing,
					.494 + .032*offer + .007*sin(4.59*t), depth + .024*offer)
			luggage.rotation = Vector3(.078 + .037*swing, rotation.y, .034 + .032*swing)
			for side: float in Launch.SIDES:
				hold_at(side > 0., luggage.transform * Vector3(.151*side, 0, 0), -1.157, -.15*side)
