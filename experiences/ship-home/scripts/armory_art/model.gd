# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Art only. The caller owns every returned root and drives its pose explicitly.
const Workshop = preload("workshop.gd")
const Edge = preload("edges.gd")
const Cord = preload("rigging.gd")
const Gun = preload("ordnance.gd")
const Bow = preload("bows.gd")
const Optic = preload("optics.gd")
const Movement = preload("movement.gd")
const LIMIT := 48
static var _patterns := {}
static var _ink: StandardMaterial3D


static func supports(id: String) -> bool:
	return id == "hands" or id in Workshop.BLADES or id in Workshop.SHAFTS or id in Workshop.SOFT \
		or id in Workshop.FIREARMS or id in Workshop.BOWS or id in Workshop.OPTICS


static func build(id: String, finish: Dictionary = {}) -> Node3D:
	if not supports(id):
		return null
	var style := _style(id,finish)
	var model := _make(id,style,finish.get("engraving",""))
	if id in Workshop.PAIRS and finish.get("side","pair") not in ["left","right"]:
		style.left = true
		var other := _make(id,style,finish.get("engraving",""))
		other.name = "Partner"
		model.add_child(other)
		other.position = Vector3(0.,-.2,0.) if id in ["bracers","gauntlets"] else Vector3(0.,-.045,.188)
		model.get_node("Support").position = other.position
	motion(model,0.,"idle")
	return model


## Socket faces out of a wall or away from the spine along its local +Z.
## Root transform is left untouched until the caller places it.
static func mount_transform(model: Node3D) -> Transform3D:
	if not is_instance_valid(model) or not model.has_meta("armory"):
		return Transform3D.IDENTITY
	var data: Dictionary = model.get_meta("armory")
	var flat := Basis(Vector3.UP, PI if data.front==Vector3.FORWARD else -PI*.5)
	var tall: bool = data.sku in Workshop.BLADES or data.sku in Workshop.SHAFTS or data.sku=="bow"
	var angle := 0.
	if data.back:
		angle = -.49 if tall else 1.08
		if data.sku in ["spear","halberd","glaive","scythe"]:
			angle = -.72
		elif data.sku in ["shield","chakram","chain","whip"]:
			angle = 0.
		elif data.sku in Workshop.BLADES:
			angle += PI
		if data.left:
			angle = -angle
	var basis := Basis(Vector3.BACK,angle)*flat
	var socket := model.get_node("Mount") as Marker3D
	return Transform3D(basis,-(basis*socket.position))


static func motion(model: Node3D, t: float, action: String = "use", level: float = 1.0,
		heat: float = 0.0) -> void:
	if not is_instance_valid(model) or not model.has_meta("armory"):
		return
	var phase := clampf(t,0.,1.) if is_finite(t) else 0.
	var reserve := clampf(level,0.,1.) if is_finite(level) else 0.
	var warmth := clampf(heat,0.,1.) if is_finite(heat) else 0.
	Movement.apply(model,phase,action,reserve,warmth)
	var partner := model.get_node_or_null("Partner") as Node3D
	if partner != null:
		Movement.apply(partner,phase,action,reserve,warmth)


static func _style(id: String, item: Dictionary) -> Dictionary:
	var pose := _choice(item,"pose",["hand","wall","back","sheathed","case"])
	var grip := _choice(item,"grip",["plain","wrap","inlay","cuff"])
	var sheath := _choice(item,"sheath",["clip","strap","scabbard","sling"])
	var finish := _choice(item,"finish",["brushed","matte","lacquer"])
	var head := _choice(item,"head",["standard","thread","beacon"]) if id in Workshop.BOWS else "standard"
	var closed: bool = pose=="case" or item.get("closed",pose in ["back","sheathed"])==true
	if id in Workshop.BLADES and sheath not in ["sling","scabbard"]:
		sheath = "scabbard"
	if id in ["shield","bracers","gauntlets"]:
		sheath = "strap"
	if id in ["bracers","gauntlets"] and grip!="wrap":
		grip = "cuff"
	var color := Color("9eb6bf")
	var hex: Variant = item.get("color","")
	if hex is String and hex.length()==6 and Color.html_is_valid(hex):
		color = Color.html(hex)
	var mods: Array = []
	var requested: Variant = item.get("mods",[])
	if requested is Array:
		for part: String in ["balance","guard","sight","sink","lens"]:
			if part in requested:
				mods.append(part)
	return {"pose":pose,"grip":grip,"sheath":sheath,"finish":finish,"head":head,
		"closed":closed,"color":color,"mods":mods,"left":item.get("side","")=="left"}


static func _choice(item: Dictionary, key: String, choices: Array) -> String:
	var value: Variant = item.get(key,null)
	return value if value is String and value in choices else choices[0]


static func _pattern(id: String, style: Dictionary) -> Dictionary:
	# The key is canonical and bounded. Engraving, owner, ammunition, charge and
	# animation time do not enter the cache. Eviction cannot invalidate a model.
	var handed: bool = style.left and id in ["gauntlets","bracers"]
	var key := str([id,style.pose,style.grip,style.sheath,style.finish,style.head,
		style.closed,style.color.to_html(false),style.mods,handed])
	if _patterns.has(key):
		var saved: Dictionary = _patterns[key]
		_patterns.erase(key)
		_patterns[key] = saved
		return saved
	var maker
	if id in Workshop.BLADES or id in Workshop.SHAFTS:
		maker = Edge.new()
	elif id in Workshop.SOFT:
		maker = Cord.new()
	elif id in Workshop.FIREARMS:
		maker = Gun.new()
	elif id in Workshop.BOWS:
		maker = Bow.new()
	elif id in Workshop.OPTICS:
		maker = Optic.new()
	else:
		maker = Workshop.new()
	maker.begin(id,style)
	maker.rig["head"] = style.head
	if id!="hands":
		maker.make()
		if maker.mounted:
			maker.part("Harness")
			maker.hanger()
	if _patterns.size()>=LIMIT:
		_patterns.erase(_patterns.keys()[0])
	_patterns[key] = maker.finish_pattern()
	return _patterns[key]


static func _make(id: String, style: Dictionary, lettering: Variant) -> Node3D:
	var recipe := _pattern(id,style)
	var root := Node3D.new()
	root.name = {"pulse":"pulse_sidearm","prism":"Prism"}.get(id,id)
	var data: Dictionary = recipe.rig.duplicate()
	data["rest"] = {}
	data["left"] = style.left
	for key in recipe.sockets:
		var mark := Marker3D.new()
		mark.name = key
		mark.position = recipe.sockets[key]
		root.add_child(mark)
	if data.has("sight"):
		var sight := Marker3D.new()
		sight.name = "Sight"
		sight.position = data.sight
		root.add_child(sight)
	for label in recipe.members:
		var part: Array = recipe.members[label]
		if label=="Links":
			var links := MultiMeshInstance3D.new()
			links.name = label
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = part[0]
			batch.instance_count = data.count
			links.multimesh = batch
			root.add_child(links)
		else:
			var node := MeshInstance3D.new()
			node.name = label
			node.mesh = part[0]
			node.position = part[1]
			data.rest[label] = node.position
			root.add_child(node)
	if not recipe.tag.is_empty() and lettering is String and not lettering.is_empty():
		_inscribe(root,recipe.tag,lettering)
	data["tip"] = recipe.sockets.Tip
	root.set_meta("armory",data)
	return root


static func _inscribe(root: Node3D, tag: Dictionary, value: String) -> void:
	if value.length()>24 or value!=value.strip_edges():
		return
	for i in value.length():
		var code := value.unicode_at(i)
		if code<32 or (code>=127 and code<=159) or (code>=0x2028 and code<=0x202e) \
				or (code>=0x2066 and code<=0x2069) or code in [60,62,91,93]:
			return
	var letters := TextMesh.new()
	letters.font = ThemeDB.fallback_font
	letters.font_size = 48
	letters.pixel_size = .0003
	letters.depth = 0.
	letters.text = value
	var bounds := letters.get_aabb()
	if bounds.size.x<=0. or bounds.size.y<=0.:
		return
	if _ink==null:
		_ink = StandardMaterial3D.new()
		_ink.albedo_color = Color("392921")
		_ink.roughness = .6
	letters.material = _ink
	var node := MeshInstance3D.new()
	node.name = "Engraving"
	node.mesh = letters
	var fit := minf(tag.width/bounds.size.x,tag.height/bounds.size.y)
	var scale_by := Basis.IDENTITY.scaled(Vector3.ONE*fit)
	node.transform = tag.at * Transform3D(scale_by,-(scale_by*bounds.get_center()))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
