# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Per-counter cache. Only a requested component is baked, never a whole
## dish. Moving or hiding one topping cannot disturb the others.
const Sections := preload("sections.gd")
const Carving := preload("carving.gd")
const Garden := preload("garden.gd")
const Utensils := preload("utensils.gd")
var cache: Dictionary[String,ArrayMesh] = {}


func herbs(count: int) -> ArrayMesh:
	var key := "herbs%d"%count
	if not cache.has(key):
		var m := Sections.new()
		Garden.leaves(m,count,false)
		cache[key] = m.mesh()
	return cache[key]


func model(key: String) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var m := Sections.new()
	match key:
		"steak","fillet": Carving.joint(m,key=="fillet")
		"sear","flakes": Carving.marks(m,key=="flakes")
		"egg_half": Carving.half_egg(m)
		"steak_slices","tamago_slices": Carving.slices(m,key=="steak_slices")
		"lettuce": Garden.leaves(m,9,true)
		"wakame","garlic_chips": Garden.chips(m,key=="wakame")
		"tomato_wedges","cucumber_slices": Garden.salad(m,key=="tomato_wedges")
		"pancake_stack": _stack(m)
		"rice_mound": _rice(m)
		"scallion_bits","noodles": _loops(m,key=="noodles")
		"ladle": Utensils.ladle(m)
		"spatula": Utensils.spatula(m)
		_:
			push_error("Unknown galley shape "+key)
			return null
	cache[key] = m.mesh()
	return cache[key]


static func _stack(m: Sections) -> void:
	var edge := Color("cf7533")
	var crumb := Color("eda64b")
	for i in 4:
		var rim := Sections.oval(77,77,24)
		for j in rim.size():
			var a := TAU*j/rim.size()
			rim[j] *= .98+.013*cos(3*a+i)+.007*sin(5*a-i)
		m.frame.origin = Vector3(3*sin(i),6+i*12,0)
		m.loft(rim,[Vector2(.93,-5.5),Vector2(.99,-3.2),Vector2(1,1),
			Vector2(.98,4),Vector2(.93,6),Vector2(.79,8),Vector2(.50,8)],
			[edge.darkened(.21),edge,crumb.lightened(.26),crumb,edge,crumb,crumb.lightened(.09)])


static func _rice(m: Sections) -> void:
	var rice := Carving.RICE
	var edge := Sections.oval(79.5,69.5,24)
	for i in edge.size():
		edge[i] *= .976+.024*cos(TAU*7*i/edge.size())
	m.loft(edge,[Vector2(.67,-45.5),Vector2(.96,-14),Vector2(1,0),Vector2(.93,17),
		Vector2(.79,28),Vector2(.54,39),Vector2(.34,44),Vector2(.2,45.5)],
		[rice.darkened(.23),rice.darkened(.16),rice.darkened(.09),rice,
		rice,rice.lightened(.05),rice.lightened(.1),rice])
	# Short rows of grains lie along the shoulder, leaving the crown for garlic.
	for i in 18:
		var a := 2.4*i
		var outer := i%2 == 0
		var r := .76 if outer else .53
		var p := Vector3(79.5*r*cos(a),28. if outer else 39.,69.5*r*sin(a))
		var normal := Basis(Vector3.UP,-a)*Basis(Vector3.BACK,-.59 if outer else -.37)
		m.frame = Transform3D(normal*Basis(Vector3.UP,sin(i*3.7)),p)
		var tone := Carving.MILK if i%3 else rice.lerp(Color("cd7143"),.46)
		m.loft(Sections.oval(3,6,6),[Vector2(.72,-3),Vector2(1,1),Vector2(.58,3.3)],
			[tone.darkened(.12),tone,tone])


static func _loops(m: Sections, noodle: bool) -> void:
	# Same nest, offsets and oval stretch as the nine torus garnishes.
	# The much smaller scallion rings need only eight sides.
	var count := 28 if noodle else 8
	for i in (9 if noodle else 12):
		var r := 49.+2.*i if noodle else 5.
		var w := 3. if noodle else 2.
		var p := Vector3(sin(i*3.4)*52,12-i%3,cos(i*2.3)*27)
		m.frame = Transform3D(Basis.IDENTITY,p)
		if noodle:
			m.frame.origin = Vector3(sin(i*1.7)*18,i*.6,cos(i)*9)
			m.frame.basis = Basis(Vector3.UP,i*.48)*Basis.from_scale(Vector3(1,1,.62))
		var first := m.points.size()
		for j in 6:
			var angle := TAU*j/6.
			var radius := r+w*cos(angle)
			var row := m.points.size()
			for k in count:
				var a := TAU*k/count
				m.vertex(Vector3(radius*cos(a),w*sin(angle),radius*sin(a)),Color.WHITE)
			if j: m.bridge(row-count,row,count)
		m.bridge(m.points.size()-count,first,count)
