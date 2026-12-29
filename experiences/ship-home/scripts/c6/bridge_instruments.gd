# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## C6 coaming. Panel coordinates are local to helm_root like the controls.
## The caller owns flight data and the single instance of helm_display.
const C := preload("command_chair.gd")
const F := preload("frames.gd")
const Fleet := preload("res://scripts/fleet.gd")
const Bison := preload("res://scripts/bison.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DARK := Color("0c1d26")
const MARKS := ["Cu", "Ti", "Si", "Fe", "Al", "+"]
var bins := Bison.new()
var labels: MeshInstance3D
var slides: Array[Node3D] = []
var art: ShipInterior


func build(p: C.Press) -> void:
	art = p.art
	var root := art.helm_root
	# Crossmember and two cable trunks leave the middle open for boots.
	p.plate(Vector3(0., .473, -.59), Vector3(1.948, .134, .301), C.SHELL)
	p.plate(Vector3(0., .539, -.565), Vector3(1.966, .052, .333), C.INK)
	p.plate(Vector3(0., .473, -.434), Vector3(1.896, .035, .025), F.OXIDE)
	p.plate(Vector3(0., .605, -.575), Vector3(.888, .143, .299), C.BOOT)
	p.solid(root, Vector3(0., .486, -.575), Vector3(1.96, .16, .346))
	p.solid(root, Vector3(0., .62, -.575), Vector3(.89, .116, .301))
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: int in [-1, 1]:
		var leg := Vector3(s * .395, .207, -.569)
		p.plate(leg, Vector3(.194, .614, .26), F.JADE)
		p.solid(root, leg, Vector3(.194, .614, .26))
		p.plate(leg + Z * .128, Vector3(.134, .485, .038), C.BOOT)
		for i in 7:
			p.plate(leg + Z * .151 + Y * (.022 + i * .027), Vector3(.089, .009, .012), C.STEEL)
		p.hose([leg + Vector3(.077 * s, -.24, .04), Vector3(.578 * s, .05, -.52),
			Vector3(.621 * s, .16, -.52), Vector3(.621 * s, .44, -.52),
			Vector3(.711 * s, .533, -.52)], .017, C.OCHRE)
		_gauge(p, s)
		_panel(p, s, ink)
	_scope(p)
	p.flush(root, "Crossmember")
	labels = p.show_mesh(root, "BinLegend", ink.commit())
	labels.material_override = art.material(F.MILK)
	labels.hide()
	for s: int in [-1, 1]:
		_cassette(p, s)
	# The light controls are the two read/write sockets of helm_display.tick.
	art.helm_light = _light(Vector3(-.54, 1.56, 1.02), Vector3(0., .66, -.03),
		F.WARM, art.HELM_KEY, 2.35)
	art.foot_light = _light(Vector3(0., .476, -.43), Vector3(0., .08, .18),
		F.ICE, .68, 1.03)


func _light(at: Vector3, target: Vector3, tone: Color, power: float, reach: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.transform = Transform3D(Basis.looking_at(target - at), at)
	light.light_color = tone
	light.light_energy = power
	light.light_specular = .42
	light.light_cull_mask = F.CABIN_LAYER
	light.spot_angle = 56.
	light.spot_range = reach
	art.helm_root.add_child(light)
	return light


func _socket(title: String, at: Vector3, pitch: float, yaw := 0.) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.transform = Transform3D(Basis(Y, yaw) * Basis(X, pitch), at)
	art.helm_root.add_child(node)
	return node


func _gauge(p: C.Press, s: int) -> void:
	var dial := _socket("Drive" if s < 0 else "FireControl", Vector3(s * .304, .805, -.611), -.37, -s * .24)
	art.helm_dials.append(dial)
	p.frame = dial.transform
	p.pin(-Z * .071, Z * .136, .136, F.JADE, 36)
	p.pin(-Z * .009, Z * .016, .129, C.STEEL, 36)
	p.pin(-Z * .003, Z * .012, .116, DARK, 40)
	p.solid(art.helm_root, -Z * .066, Vector3(.265, .265, .14))
	for i in 8:
		var angle := i * TAU / 8.
		p.pin(Vector3(.123 * cos(angle), .123 * sin(angle), 0.), Z * .006, .004, C.INK, 6)
	p.frame = Transform3D.IDENTITY


func _panel(p: C.Press, s: int, ink: SurfaceTool) -> void:
	var key := _socket("Contacts" if s < 0 else "Power", Vector3(s * .71, .77, -.60), -.384, -s * .40)
	art.helm_keys.append(key)
	p.frame = key.transform
	p.plate(Vector3(0., -.044, -.074), Vector3(.501, .351, .128), F.JADE)
	p.plate(-Z * .023, Vector3(.481, .24, .042), C.SHELL)
	p.plate(-Z * .007, Vector3(.457, .205, .018), C.INK)
	p.plate(-Z * .002, Vector3(.446, .193, .012), DARK)
	p.solid(art.helm_root, Vector3(0., -.044, -.066), Vector3(.50, .35, .14))
	# Two banks of three repeat the real sorter's order. The chemical
	# marks are raised type on the strip, not screen-space instructions.
	p.plate(Vector3(0., -.163, -.003), Vector3(.462, .092, .024), C.INK)
	for i in 3:
		var at := Vector3((i - 1) * .144, -.157, .011)
		var glyph := TextMesh.new()
		glyph.font = ThemeDB.fallback_font
		glyph.font_size = 48
		glyph.pixel_size = .00084
		glyph.depth = .001
		glyph.text = MARKS[bins.lamps.size()]
		ink.append_from(glyph, 0, p.frame.translated_local(at))
		p.plate(at - Y * .031, Vector3(.098, .014, .007), C.STEEL)
		var lamp := art.box(key, at - Y * .031 + Z * .005, Vector3(.087, .009, .005), Bison.AQUA, false, true)
		lamp.layers = F.CABIN_LAYER
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.hide()
		bins.lamps.append(lamp)
	for x: float in [-.23, .23]:
		for y: float in [-.104, .104]:
			p.pin(Vector3(x, y, -.001), Z * .012, .007, C.STEEL, 6)
	p.frame = Transform3D.IDENTITY


## Pass the same stock and effective availability used by the hold, after
## a change or model switch. A dead bus extinguishes even the legend.
func sync_cargo(stock: Dictionary, online: bool) -> void:
	labels.visible = online
	bins.sync(stock if online else {}, Fleet.MINERALS)


func _scope(p: C.Press) -> void:
	art.radar = _socket("Scanner", Vector3(0., .806, -.535), .29)
	p.frame = art.radar.transform
	p.pin(-Y * .103, Y * .17, .149, C.BOOT, 32)
	p.pin(-Y * .029, Y * .044, .158, F.JADE, 40)
	p.pin(-Y * .009, Y * .018, .144, C.STEEL, 40)
	p.pin(-Y * .001, Y * .012, .134, DARK, 40)
	p.solid(art.helm_root, -Y * .086, Vector3(.294, .178, .287))
	# Geometry is in metres. Only the projected scanner has a scale.
	art.radar.scale = Vector3.ONE * .75
	p.frame = Transform3D.IDENTITY


func _cassette(p: C.Press, s: int) -> void:
	var track := _socket("PortTrack" if s < 0 else "StarboardTrack",
		Vector3(1.26 * s, .494, -.402), -.087, -.855 * s)
	# Receiver lips straddle the leaf. The guides stay below the side
	# windows. No telescoping stem through the workshop ceiling.
	p.plate(Basis(X, .087) * (-Y * .572), Vector3(.698, .044, .22), C.INK, Basis(X, .087))
	for z: float in [-.083, .064]:
		p.plate(Vector3(0., -.284, z), Vector3(.709, .565, .038), F.JADE if z < 0. else C.SHELL)
	p.solid(track, Vector3(0., -.284, -.011), Vector3(.72, .565, .191))
	for x: float in [-.208, .208]:
		var bar := Vector3(x, .063, -.079)
		p.plate(bar, Vector3(.068, .595, .038), C.STEEL)
		p.plate(bar + Z * .019, Vector3(.026, .571, .009), C.INK)
		p.solid(track, bar, Vector3(.069, .596, .05))
	for end: float in [-.35, .35]:
		p.plate(Vector3(end, -.285, -.01), Vector3(.024, .558, .181), C.BOOT)
	p.plate(Vector3(0., -.067, .084), Vector3(.683, .088, .024), F.OXIDE)
	p.plate(Vector3(0., -.012, .063), Vector3(.704, .029, .05), C.INK)
	for i in 6:
		p.plate(Vector3(0., -.25 - .032 * i, .083), Vector3(.473, .015, .019), C.BOOT)
	p.flush(track, "Guide")
	var leaf := Node3D.new()
	leaf.name = "Slide"
	leaf.position.y = -.222
	leaf.hide()
	track.add_child(leaf)
	slides.append(leaf)
	p.plate(-Z * .026, Vector3(.669, .436, .047), C.BOOT)
	p.plate(-Z * .013, Vector3(.645, .406, .024), C.STEEL)
	p.plate(-Z * .006, Vector3(.617, .377, .01), DARK)
	p.flush(leaf, "Carrier")


## Call once after the real display binds to this art. Reuse its two
## projected touch surfaces, rim shaders, textures, drawer motion and focus
## calculation. Keep the original cabinet hidden under this same root.
func fit_display(display) -> bool:
	if not is_instance_valid(display) or not display.f or display.f.art != art \
			or display.surfaces.size() != 2 or slides.size() != 2:
		return false
	var rims: Array[MeshInstance3D] = []
	for i in 2:
		var carrier: Node3D = display.surfaces[i].get_parent()
		if carrier == slides[i] or carrier.get_parent().get_parent() != art.helm_root:
			return false
		for face in carrier.get_children():
			if face is MeshInstance3D and face.material_override is ShaderMaterial \
					and face.material_override.shader == preload("res://shaders/instrument_rim.gdshader"):
				rims.append(face)
		if rims.size() != i + 1:
			return false
	for i in 2:
		var carrier: Node3D = display.surfaces[i].get_parent()
		carrier.get_parent_node_3d().hide()
		display.surfaces[i].reparent(slides[i], false)
		rims[i].reparent(slides[i], false)
		slides[i].position.y = display.STOWED_Y
	# The C6 windscreen is closer. Scale both axes and projection depth
	# uniformly so canopy_display.glass_point still intersects the same ray.
	display.canopy.position = Vector3(0., 1.156, -.435)
	display.canopy.scale = Vector3.ONE * .45
	for mesh: GeometryInstance3D in art.helm_root.find_children("*", "GeometryInstance3D", true, false):
		mesh.layers = F.CABIN_LAYER
	return true
