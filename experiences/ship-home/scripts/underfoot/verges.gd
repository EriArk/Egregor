# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## Small neighbouring shoots share Underfoot's 4 m cells, never its RNG or
## instance slots. All frames are in FieldLanding metres, like the specimens.
const Patches := preload("patches.gd")
const Corridors := preload("../irises/corridors.gd")
const REACH := Vector3(10.7,7.5,5.7)
const RADIUS := .24 # encloses tilt, opening leaf and maximum gust
const FOOT := .062
const CAP := 1166 # six opaque triangles each
# Dry tip, sheltered tip, new growth. Darken towards the buried root.
const TINTS := {
	"orchard":["acb552","60bd59","ebec81"],
	"autumn":["cc7c33","a54727","ffbd50"],
	"reed":["d0c95a","56a44f","d5ee87"],
	"fen":["729953","368571","98efbe"],
	"steppe":["d79143","afb051","ffe08a"],
	"prism":["7d78b7","4299ad","98f4fa"],
	"ember":["724037","514155","fa8b43"]
}

class Sprig:
	var frame: Transform3D
	var ink: Color
	var tier: int
	var cropped := false
	var shown := false
	var blocked := false

	func pose() -> Transform3D:
		if not cropped:
			return frame
		var shortened := frame
		var height := minf(frame.basis.y.length(),.06+.029*ink.b)
		shortened.basis.y = frame.basis.y.normalized()*height
		return shortened

var _patches: Patches
var _origin: Vector2
var _mineral := false
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _ink := ShaderMaterial.new()
var _lanes := Corridors.new()
var _beach: Corridors
var _cove := -1
var _lookout := Vector2.INF
var _cells: Dictionary[Vector2i,Array] = {}
var _live: Array[Sprig] = []
var _eye := Vector3.INF
var _limit: Vector3
var _density: float
var _parked := Transform3D.IDENTITY
var _inverse := Transform3D.IDENTITY
var _away := false
var _heavy := false
var _age := .0

func build(field, patches: Patches, earth: ShaderMaterial) -> void:
	name = "FrontierVerges"
	_patches = patches
	_origin = Vector2(patches.offset.x,patches.offset.z)
	_mineral = patches.biome in ["prism","ember"]
	_noise.seed = patches.seed_id+41257
	_noise.frequency = .38
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_lanes.bind(field)
	if field.overlook and not field.overlook.waypoints.is_empty():
		var centre: Vector3 = field.overlook.focus
		_lookout = Vector2(centre.x,centre.z)
	_ink.shader = preload("res://shaders/underfoot/verge.gdshader")
	_ink.set_shader_parameter(&"mineral",_mineral)
	_ink.set_shader_parameter(&"island_origin",field.terrain.global_position)
	for key: StringName in [&"occlusion",&"shade_scale"]:
		_ink.set_shader_parameter(key,earth.get_shader_parameter(key))
	var palette: Array = TINTS[patches.biome]
	_ink.set_shader_parameter(&"dry_tip",Color(palette[0]))
	_ink.set_shader_parameter(&"wet_tip",Color(palette[1]))
	_ink.set_shader_parameter(&"bud",Color(palette[2]))
	field.shade_materials.append(_ink)
	material_override = _ink
	layers = field.SKY_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _model()
	multimesh.instance_count = CAP
	multimesh.visible_instance_count = 0
	hide()

# One open fan and a folded young leaf, or a pair of fractured points.
# UV carries face brightness and the amount of the lighter tip pigment.
func _model() -> ArrayMesh:
	var points := PackedVector3Array()
	var tones := PackedVector2Array()
	if _mineral:
		# Fresh glass fractures into tall splinters. Cooled clinker breaks
		# into a lower, wider pair of flakes with a warm inner face.
		var glass := _patches.biome=="prism"
		for i in 2:
			var foot := Vector3(.14 if i else -.1,-.09,.0)
			var head := Vector3(.73,.52,-.13) if i else Vector3(-.32,1.,.25)
			if not glass:
				head = Vector3(.84,.39,-.18) if i else Vector3(-.62,.77,.19)
			for j in 3:
				for k in [j,j+1]:
					points.append(foot+Vector3.RIGHT.rotated(Vector3.UP,TAU*k/3.+i)*(.21 if glass else .27))
					tones.append(Vector2(.18+.07*j,.0))
				points.append(head)
				tones.append(Vector2(.61+.24*j,.22+.31*j))
	else:
		var slim := _patches.biome in ["steppe","reed"]
		for i in 4:
			var ray := Vector3.RIGHT.rotated(Vector3.UP,2.4*i)
			var stem := ray*.19-Vector3.UP*.07
			var half_width := ray.cross(Vector3.UP)*(.105 if slim else .14)
			var tip := ray*(.48+.15*i)*(.78 if slim else 1.)
			points.append_array(PackedVector3Array([stem-half_width,stem+half_width,
					tip+Vector3.UP*[.89,.65,.79,.42][i]]))
			tones.append_array(PackedVector2Array([Vector2(.13,0.),Vector2(.31,0.),Vector2(1.-.09*i,.08)]))
		var base := Vector3(.0,-.075,.0)
		var a := Vector3(-.12,.42,.13)
		var b := Vector3(.17,.55,.05)
		var top := Vector3(.19,1.,.37)
		match _patches.biome:
			"autumn": # broad downturned copper leaf
				a = Vector3(-.39,.36,.43)
				b = Vector3(.34,.43,.31)
				top = Vector3(.12,.29,.93)
			"fen": # cupped blade
				a = Vector3(-.27,.59,.27)
				b = Vector3(.29,.63,.14)
				top = Vector3(.08,.86,.65)
			"reed","steppe": # folded flag
				a = Vector3(-.10,.58,.12)
				b = Vector3(.11,.69,.03)
				top = Vector3(.07,1.,.13 if _patches.biome=="reed" else .46)
		points.append_array(PackedVector3Array([base,a,b, a,top,b]))
		tones.append_array(PackedVector2Array([Vector2(.19,0.),Vector2(.62,.2),Vector2(.85,.25),
				Vector2(.54,.3),Vector2(1.,1.),Vector2(.76,.5)]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = tones
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func settings(reach: float, density: float, step: float) -> void:
	_density = density
	var range_scale := minf(reach,8. if density<.5 else REACH.x)/REACH.x
	var radii := REACH*range_scale
	_ink.set_shader_parameter(&"reach",radii)
	var buffered := radii+Vector3.ONE*step
	_limit = buffered*buffered
	if density<.5:
		_limit.y = -1.
		_limit.z = -1.

func shadow(parked: Vector4, axis: Vector2) -> void:
	_ink.set_shader_parameter(&"parked",parked)
	_ink.set_shader_parameter(&"starboard",axis)

# A confirmed walking route can arrive after the hull has stopped moving.
# Observe it without starting another path search or touching the guide.
func refresh(field, dt: float, posed: Transform3D) -> bool:
	_age = fposmod(_age+dt,TAU*20.)
	var weather = field.climate.weather
	_ink.set_shader_parameter(&"flow",Vector4(weather.wind.x,weather.wind.y,weather.rain,_age))
	var changed := _lanes.refresh(field)
	var coast = field.get(&"coast_life")
	var cove: int = coast.way.cove if coast and not field.away and coast.way.ready() else -1
	if cove != _cove:
		_cove = cove
		_beach = null
		if cove >= 0:
			_beach = Corridors.new()
			_beach._add(coast.way.points)
		changed = true
	if _away != field.away or _parked != posed or _heavy != field.hull.industrial:
		_away = field.away
		_parked = posed
		_inverse = posed.affine_inverse()
		_heavy = field.hull.industrial
		changed = true
	return changed

# One anchor per square metre and two progressively closer neighbours.
# Each stays in its square. Even before thinning, the three discs contain
# at most sum(PI*(reach+1.5+sqrt(2))^2) < CAP squares. No visible tuft
# must be evicted to make room for another when the camera advances.
func populate(cell: Vector2i, specimens: Array) -> void:
	var bed: Array[Sprig] = []
	_cells[cell] = bed
	_rng.seed = hash(Vector3i(cell.x,cell.y,_patches.seed_id+53171))
	var corner := Vector2(cell)*Patches.CELL
	for i in 16:
		var square := corner+Vector2(i%4,i/4)
		var hub := Vector2(_rng.randf(),_rng.randf())
		var p := square+hub
		var plane := _patches.shelf.planting_plane(p-_origin)
		if not plane.is_finite() or plane.y<.82 or plane.w<Patches.Coast.SEA_Y+.14:
			continue
		var wet := _patches.shelf.cover_at(p-_origin,plane.w,plane.y)
		var patch := smoothstep(-.52,.47,_noise.get_noise_2dv(p))
		var fit := .48*wet+.52*patch
		var grade := lerpf(.34,1.,smoothstep(.82,.987,plane.y))
		var strength := (.48+2.88*fit)*grade
		if _mineral:
			strength = (.68+2.06*patch)*(1.08-.17*wet-.14*grade)
		var count := mini(3,floori(strength+_rng.randf()))
		var angle := _rng.randf()*TAU
		for j in count:
			var at := p
			var hit := plane
			if j:
				var offset := Vector2.from_angle(angle+2.4*j)*_rng.randf_range(.17,.43)
				# Fold strays back into this square without snapping to a seam.
				at = square+Vector2.ONE-(Vector2.ONE-(hub+offset).abs()).abs()
				if at.distance_squared_to(p)<.014:
					continue
				hit = _patches.shelf.planting_plane(at-_origin)
			if not _can_root(at,hit,specimens):
				continue
			var height := clampf(.078+.083*fit+_rng.randf_range(-.026,.045)-.017*j,.06,.19)
			if _mineral:
				height *= .5+.4*wet
			var spread := _rng.randf_range(.088,.134)
			var normal := Vector3(hit.x,hit.y,hit.z)
			var tilt := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,_rng.randf()*TAU)
			var item := Sprig.new()
			item.frame = Transform3D(tilt.scaled_local(Vector3(spread,height,spread)),
					Vector3(at.x,hit.w+_patches.offset.y,at.y))
			item.ink = Color((j+.5)/3.,clampf(wet+.43*(patch-.5),.0,1.),_rng.randf(),_rng.randf())
			item.tier = j
			bed.append(item)
			if item.frame.origin.distance_squared_to(_eye)<=_limit[j]:
				_offer(item)

func _can_root(p: Vector2, face: Vector4, specimens: Array) -> bool:
	if not face.is_finite() or face.y<.82 or face.w<Patches.Coast.SEA_Y+.14:
		return false
	if not _patches.open_ground(p,RADIUS):
		return false
	if Patches.Site.reserved(p,RADIUS) and (not _lookout.is_finite() or p.distance_to(_lookout)<4.+RADIUS):
		return false
	for plant: Patches.Specimen in specimens:
		var root := plant.frame.origin
		if p.distance_squared_to(Vector2(root.x,root.z))<.18*.18:
			return false
	return _patches._supported(p-_origin,face,FOOT)

func _offer(item: Sprig) -> void:
	if item.tier==2 and item.ink.a>_density:
		return
	var at := item.frame.origin
	var p := Vector2(at.x,at.z)
	# A stationary ship can cover hundreds of roots. Remember rejections
	# until the footprint or an accepted route actually changes.
	item.blocked = true
	if not _lanes.clear(p,RADIUS) or (_beach and not _beach.clear(p,RADIUS)):
		return
	var shoulder := Corridors.SEARCH-Corridors.PASSAGE
	item.cropped = Patches.Site.reserved(p,RADIUS) or not _lanes.clear(p,shoulder) \
			or (_beach and not _beach.clear(p,shoulder))
	if _away:
		var local := _inverse*at
		var q := Vector2(local.x,local.z)
		if Patches.boarding(q,RADIUS,_heavy):
			return
		item.cropped = item.cropped or Patches.boarding(q,.86,_heavy)
	item.blocked = false
	item.shown = true
	_write(_live.size(),item)
	_live.append(item)

func _write(slot: int, item: Sprig) -> void:
	multimesh.set_instance_transform(slot,item.pose())
	multimesh.set_instance_custom_data(slot,item.ink)

# Moving the eye only replaces the departed slots with the tail. A change
# of landing or walking reservations rechecks the cached roots in place.
func select(eye: Vector3, retained: Dictionary, box: AABB, revised: bool) -> void:
	_eye = eye
	multimesh.custom_aabb = box
	for i in range(_live.size()-1,-1,-1):
		var item := _live[i]
		if not revised and item.frame.origin.distance_squared_to(eye)<=_limit[item.tier] \
				and (item.tier!=2 or item.ink.a<=_density):
			continue
		item.shown = false
		var tail: Sprig = _live.pop_back()
		if i<_live.size():
			_live[i] = tail
			_write(i,tail)
	for cell: Vector2i in _cells.keys():
		if not retained.has(cell):
			_cells.erase(cell)
			continue
		for item: Sprig in _cells[cell]:
			if revised:
				item.blocked = false
			if not item.shown and not item.blocked and item.frame.origin.distance_squared_to(eye)<=_limit[item.tier]:
				_offer(item)

func publish() -> void:
	if multimesh.visible_instance_count != _live.size():
		multimesh.visible_instance_count = _live.size()
		visible = not _live.is_empty()
