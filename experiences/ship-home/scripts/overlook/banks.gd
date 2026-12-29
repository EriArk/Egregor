# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two coherent silhouettes, scattered young growth, the actual moving
## bodies, their highlights and one contact layer. Five draws per landing.
const Site := preload("site.gd")
const Motion := preload("motion.gd")
const LAYER := 1 << 15
const ASSETS := "res://assets/overlook/"
const COVER := preload("res://shaders/overlook/bank.gdshader")
const SHELL := preload("res://shaders/overlook/flight.gdshader")
const GLINT := preload("res://shaders/overlook/glint.gdshader")
const ROOT := preload("res://shaders/overlook/roots.gdshader")
const CLIP := AABB(Vector3(-5.,-1.8,-3.6),Vector3(10.,8.4,7.2))
const Y := Vector3.UP
var motion: Motion
var paint := ShaderMaterial.new()
var shell := ShaderMaterial.new()
var glint := ShaderMaterial.new()
var shade := ShaderMaterial.new()

static func _layer(parent: Node3D, node: GeometryInstance3D, label: String, distance: float) -> void:
	node.name = label
	node.layers = LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = distance
	parent.add_child(node)

static func _batch(parent: Node3D, label: String, mesh: Mesh, material: ShaderMaterial,
		n: int, distance: float, moving := false) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = mesh
	row.use_custom_data = true
	# The compatibility backend multiplies vertex tint by the optional
	# colour channel even when only instance custom data was requested.
	row.use_colors = RenderingServer.get_current_rendering_method()=="gl_compatibility"
	row.instance_count = n
	if row.use_colors:
		for i in n: row.set_instance_color(i,Color.WHITE)
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = row
	patch.material_override = material
	patch.extra_cull_margin = .84
	if moving:
		patch.custom_aabb = CLIP
	_layer(parent,patch,label,distance)
	return row

# The foliage shader receives a shared Cartesian wind. Preserve each
# clump's heading so opposite banks and independently turned seedlings
# can transform that wind into their own local bend directions.
static func _foliage(rng: RandomNumberGenerator, yaw: float) -> Color:
	return Color(rng.randf(),rng.randf(),.5+.5*cos(yaw),.5+.5*sin(yaw))

func build(parent: Node3D, site: Site, plan: Dictionary, layer: int) -> void:
	var family := Motion.KINDS.find(site.biome)
	motion = Motion.new(family,Site.Seed.sample(site.key+"/dance"))
	motion.map_floor(site,parent.transform)
	paint.shader = COVER
	paint.set_shader_parameter(&"grain",load("res://assets/pier03/coast/ripples.res"))
	shell.shader = SHELL
	glint.shader = GLINT
	glint.set_shader_parameter(&"light_tint",Color(Motion.HALO[family]))
	paint.set_shader_parameter(&"family",family)
	shell.set_shader_parameter(&"family",family)
	var path := ASSETS + site.biome
	var bed := load(path+"_bank.res") as ArrayMesh
	var banks := _batch(parent,"Banks",bed,paint,2,106.)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Site.Seed.sample(site.key+"/shape")*2147483647.)
	var here := parent.transform.affine_inverse()
	var feet := PackedVector3Array()
	# The two roots always bracket the pass. Use the real attachment
	# points, even on differently elevated banks of the same island.
	for i in 2:
		var root: Vector3 = plan.banks[i] - Y*Site.Coast.GAP
		var turn := rng.randf_range(-.39,.39)+PI*i
		var width := rng.randf_range(.83,.95)
		if site.biome=="ember": width *= .9
		var h := rng.randf_range(.95,1.1) if i==0 else rng.randf_range(.8,1.035)
		if rng.randf()<.31: h *= 1.07
		var basis := Basis(Y,turn)*Basis.from_scale(Vector3(width,h,width))
		var frame := Transform3D(basis,here*root)
		banks.set_instance_transform(i,frame)
		banks.set_instance_custom_data(i,_foliage(rng,turn))
		motion.tips.append(frame*(bed.get_meta(&"source") as Vector3))
		feet.append(root)
		_foot(parent,frame.origin,layer,width,h)
	feet.append_array(_scatter(site,plan.distance))
	var edges := _contacts(parent,site,feet,here)
	var row := _batch(parent,"Seedlings",load(path+"_edge.res"),paint,edges.size(),62.)
	for i in edges.size():
		var at := edges[i]
		var size := rng.randf_range(.43,.92)
		var turn := rng.randf()*TAU
		var pose := Basis(Y,turn).scaled(Vector3.ONE*size)
		row.set_instance_transform(i,Transform3D(pose,here*at))
		row.set_instance_custom_data(i,_foliage(rng,turn))
	motion.bodies = _batch(parent,"Passage",load(path+"_flight.res"),shell,motion.count,63.,true)
	var lens := QuadMesh.new()
	lens.size = Vector2.ONE*(1.51 if family==Motion.PRISM else .92)
	motion.glints = _batch(parent,"Glimmer",lens,glint,motion.count,56.,true)

func _foot(parent: Node3D, at: Vector3, layer: int, width: float, h: float) -> void:
	# Soft stems give way. Only the solid heel of the trunk / outcrop
	# needs a collider. Never extend one into a hollow or across the trail.
	var radius: float = [.163,.138,0.,0.,.344,.323,.48][motion.kind]
	if radius == .0:
		return
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = radius*width
	shape.height = h*(1.67 if motion.kind in [Motion.ORCHARD,Motion.AUTUMN] else .86)
	var owner := body.create_shape_owner(body)
	body.shape_owner_add_shape(owner,shape)
	body.position = at + Y*(shape.height*.5-.06)
	parent.add_child(body)

# A few echoes of the silhouette lead from the instruments to the parent
# plants or seam. Keep them either side of the walking line and out of town.
static func _scatter(site: Site, d: float) -> PackedVector3Array:
	var edges := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Site.Seed.sample(site.key+"/understory")*2147483647.)
	var count := clampi(ceili((d-14.)*.6),4,10)
	for i in count+4:
		var side := -1. if i%2==0 else 1.
		var x := rng.randf_range(1.68,3.03)
		var station := d-rng.randf_range(.89,1.35)
		if i<count:
			station = lerpf(14.7,d-2.23,(i+rng.randf())/count)
		elif i>=count+2:
			x = rng.randf_range(1.38,1.68)
			station = d+rng.randf_range(-.36,.49)
		var p := site.point(station,side*x)
		if site.biome=="ember" and Vector2(p.x,p.z).distance_to(Site.VENT)<2.09:
			continue
		if p.y > Site.FLOOR_LIMIT:
			edges.append(p-Y*Site.Coast.GAP)
	return edges

# Small ground shadows follow the polar terrain triangles. They never
# change the borrowed shore material, its cached canopy map or its lights.
static func _rim(site: Site, p: Vector3, small: bool) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var radius := .39 if small else 1.16
	for j in 10:
		var q := Vector2(p.x,p.z)+Vector2.from_angle(TAU*j/10.)*radius
		var y := site.height(q)-Site.Coast.GAP
		# A small sprig on a broken ledge would float on one side.
		# Reuse the shadow samples rather than doing another survey.
		if small and absf(y-p.y)>.126:
			return PackedVector3Array()
		ring.append(Vector3(q.x,y+.009,q.y))
	return ring

func _contacts(parent: Node3D, site: Site, feet: PackedVector3Array,
		here: Transform3D) -> PackedVector3Array:
	var edges := PackedVector3Array()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := 0
	for i in feet.size():
		var p := feet[i]
		var ring := _rim(site,p,i>=2)
		if ring.is_empty(): continue
		if i>=2: edges.append(p)
		surface.set_color(Color(.0,.0,.0,.78 if i<2 else .5))
		surface.set_uv(Vector2.ZERO)
		surface.add_vertex(here*(p+Y*.018))
		for j in ring.size():
			surface.set_color(Color.TRANSPARENT)
			surface.set_uv(Vector2.from_angle(TAU*j/ring.size()))
			surface.add_vertex(here*ring[j])
			surface.add_index(centre)
			surface.add_index(centre+1+j)
			surface.add_index(centre+1+(j+1)%ring.size())
		centre += ring.size()+1
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	shade.shader = ROOT
	node.material_override = shade
	_layer(parent,node,"Roots",41.)
	return edges

func pose(time: float, beat: float, rush: float, wind: Vector2, day: float,
		rain: float, dawn: float, moving: bool) -> void:
	var bloom := minf(1., .12+.43*(1.-day)+.12*rain+.81*rush)
	# All shader frequencies are integer multiples of .01 rad/s. Keep
	# float precision over long saves, including the fast wing hinges.
	var age := fposmod(motion.phase_time(time),TAU*100.)
	paint.set_shader_parameter(&"age",age)
	paint.set_shader_parameter(&"wind",wind)
	paint.set_shader_parameter(&"wet",rain)
	paint.set_shader_parameter(&"bloom",bloom)
	paint.set_shader_parameter(&"day",day)
	paint.set_shader_parameter(&"rush",rush)
	if moving:
		shell.set_shader_parameter(&"age",age)
		shell.set_shader_parameter(&"day",day)
		shell.set_shader_parameter(&"rush",rush)
		glint.set_shader_parameter(&"age",age)
		glint.set_shader_parameter(&"rush",rush)
		motion.pose(time,beat,rush,wind,day,rain,dawn)
