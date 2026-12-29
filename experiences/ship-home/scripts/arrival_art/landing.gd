# SPDX-License-Identifier: GPL-3.0-or-later
extends "craft.gd"
## Three generations of repairs. All heights are measured from the one flat
## floor supplied by the island. The attendant stands on that floor, next to
## the boards. There is no excavation or duplicate ground plane.
const PRIMARY := Vector3(0,.10,0)
const SPARE := Vector3(-1.42,.10,.16)
const DUTY := Vector3(1.56,0,.62)
const RISE := .036
const OLD := .018
const RAMP := .095
const BOARD_BACK := -2.611
const BOARD_NOTCH := 1.831
const SHORE_BIRD := Vector3(-.49,.023,2.32)
const LEFT_END := 2.513
const RIGHT_END := 2.457
const SLATE := Color("666071")
const FOAM := Color("ead6a4")

# No depth reads, screen texture or autonomous time. All of the appliqué,
# the running stitches and the welts settle with the fabric. Only the edges
# flex, leaving a flat contact patch of radius .29 at each pair of feet.
const LINEN := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
uniform vec2 since_landing = vec2(4.);
varying vec3 dye;
varying vec2 cloth;
varying float elapsed;
float recoil(float t) {
	return smoothstep(.0,.061,t)*(1.-smoothstep(.061,.42,t));
}
void vertex() {
	bool spare = VERTEX.x < -.8;
	vec2 p = VERTEX.xz - (spare ? vec2(-1.42,.16) : vec2(0.));
	float age = spare ? since_landing.y : since_landing.x;
	float r = length(p);
	float t = age - r*.19;
	// The quilt and the stitches sit on one stiffened face. Compress
	// only the rolled piping, so thread cannot sink into the cover.
	float hem = smoothstep(.06,.081,VERTEX.y)*(1.-smoothstep(.093,.099,VERTEX.y));
	float gather = recoil(t)*hem;
	VERTEX.y -= gather*(.007-.003*sin(t*34.));
	VERTEX.xz += p*gather*.012;
	elapsed = age;
	cloth = p;
	dye = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
}
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float bruise = recoil(elapsed-length(cloth)*.19);
	vec2 q = cloth*vec2(6.7,5.9);
	vec4 nap = texture(fibre,q*.89);
	vec2 weave = vec2(q.x+q.y,q.y-q.x);
	// A change of nap on alternate quilted diamonds. Filter the ridges
	// before they get narrower than a pixel on the handheld.
	vec2 seam = abs(fract(weave*.5)-.5);
	float d = min(seam.x,seam.y);
	float fade = 1.-smoothstep(.09,.34,length(fwidth(weave)));
	float cord = (1.-smoothstep(.0,.057,d))*fade;
	float sheen = pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	vec3 hue = dye*(.98 + (nap.a-.5)*.23 + (nap.g-.5)*.22);
	hue *= 1. - .18*cord + fade*.054*sin(weave.x*3.14159)*sin(weave.y*3.14159);
	NORMAL = n;
	ALBEDO = hue;
	EMISSION = hue*(vec3(.09,.071,.069)+sheen*.18)+bruise*vec3(.067,.217,.196);
	ROUGHNESS = .82;
	SPECULAR = .26;
}
"""

func build(kit: K) -> ShaderMaterial:
	k = kit
	k.place()
	_foundation()
	_boards()
	_feeds()
	k.seal()
	# Keep the old backing visible from the air when the stitching retires.
	var large := Vector2(1.563,2.238)
	var small := Vector2(1.196,2.042)
	_underlay(PRIMARY,large,SEA)
	_underlay(SPARE,small,PLUM)
	k.seal()
	k.sheet = K.Sheet.new()
	_cover(PRIMARY,large,BRINE,JADE,EMBER)
	_cover(SPARE,small,PLUM,EMBER,Color("fba84b"))
	var shader := Shader.new()
	shader.code = LINEN
	var fabric := ShaderMaterial.new()
	fabric.resource_name = "Threshold · calico"
	fabric.shader = shader
	fabric.set_shader_parameter("fibre",K.Finish.shared().get_shader_parameter("grain"))
	var blankets := MeshInstance3D.new()
	blankets.name = "Counterpanes"
	blankets.mesh = k.sheet.mesh()
	blankets.material_override = fabric
	blankets.visibility_range_end = 40.
	blankets.visibility_range_end_margin = 2.
	blankets.extra_cull_margin = .027
	blankets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.root.add_child(blankets)
	k.hulls.append(k.root.transform*blankets.get_aabb().grow(.02))
	k.use(K.FRAME)
	k.place()
	return fabric

func _foundation() -> void:
	# The surviving arc stops before the newer road joint at (-4,0,-1).
	# Its damaged lip remains flush enough to cross with a small capsule.
	# One simple collision strip covers the fan.
	var contacts := PackedVector3Array()
	var centre := Vector3(-.49,0,-.25)
	var stone: Array[Color] = [Color("a18478"),Color("897376"),Color("987c71"),Color("ab9381")]
	k.use(K.FRAME)
	k.age = .84
	for j in 20:
		var a := (.01+j/22.)*PI
		var b := (.01+(j+1)/22.)*PI
		var outer := 3.78+sin(j*7.11)*.071
		var inner := 2.769+.081*cos(j*2.15)
		if j in [8,9,10,11,12,13]:
			inner -= .69
		if j in [2,16]:
			outer -= .233
		var near_ray := Vector3(cos(a),0,sin(a))
		var far_ray := Vector3(cos(b),0,sin(b))
		# Order on the upper surface is clockwise as seen by the physics ray.
		var p := centre+near_ray*inner+Vector3.UP*OLD
		var q := centre+near_ray*outer+Vector3.UP*OLD
		var r := centre+far_ray*outer+Vector3.UP*OLD
		var s := centre+far_ray*inner+Vector3.UP*OLD
		contacts.append_array(PackedVector3Array([p,q,r,p,r,s]))
		var inset := (far_ray-near_ray).normalized()*.007
		var rim: Array[Vector3] = [p+inset,s-inset,r-inset,q+inset]
		k.face(rim[0],rim[1],rim[2],rim[3],stone[j%4],K.STONE)
		for i in 4:
			var u := rim[i]
			var v := rim[(i+1)%4]
			k.face(u,v,v-Vector3.UP*OLD,u-Vector3.UP*OLD,SLATE,K.STONE)
		# Tarnished slivers separated by deep joints. Replacement pieces
		# skip the old pattern. Some glazed stones survive under the wood.
		if j in [2,16]:
			continue
		k.use(K.INSIDE)
		var kiln := FOAM if j%3 else JADE
		for i in 3:
			var f := near_ray.lerp(far_ray,.029+.333*i)
			var g := near_ray.lerp(far_ray,.313+.333*i)
			var o := centre+Vector3.UP*.0215
			var lo := 3.286-.054*float((i+j)%2)
			k.face(o+f*lo,o+g*lo,o+g*3.49,o+f*3.49,kiln if i != 1 else SEA,K.TILE)
			var ray := (f+g)*.5
			k.face(o+ray*3.037,o+g*3.184,o+f*3.184,o+f*3.184,COPPER,K.METAL)
		var base := centre+Vector3.UP*.022
		k.face(base+near_ray*3.54,base+far_ray*3.54,base+far_ray*3.586,base+near_ray*3.586,BRASS,K.METAL)
		k.use(K.FRAME)
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(contacts)
	var contact := CollisionShape3D.new()
	contact.name = "OldCircle"
	contact.shape = ground
	k.body.add_child(contact)
	# One early version of the emblem where two short boards expose it.
	k.frame = Transform3D(Basis(Vector3.RIGHT,-PI*.5),SHORE_BIRD)
	k.use(K.CARVING)
	k.hoop(Vector3.ZERO,Vector3.BACK,.352,.049,.005,VERDIGRIS,K.TILE,20)
	tern(Vector3.ZERO,.27,K.BONE,K.STONE)
	k.place()

func _boards() -> void:
	k.age = .72
	k.use(K.FRAME)
	var timber: Array[Color] = [Color("ce8852"),Color("ad704d"),Color("ca9564"),Color("b38061"),K.OAK]
	# The inner two planks end early, exposing the old shore bird.
	for j in 14:
		var x := -2.37+.244*(j+.5)
		var start := BOARD_BACK+((j*7)%5-2)*.009
		var end := LEFT_END if j < 6 else (RIGHT_END if j >= 10 else BOARD_NOTCH)
		end += ((j*4)%7-3)*.007
		var join := 1.428 if j%2 else -1.41
		for pass_id in 2:
			var a := start if pass_id == 0 else join+.006
			var b := join-.006 if pass_id == 0 else end
			var pos := Vector3(x,RISE*.5,(a+b)*.5)
			var colour := timber[(j*3+pass_id)%timber.size()]
			# Cut along X for continuous grain, then turn the board down the pier.
			k.box(pos,Vector3(b-a,RISE,.235),colour,K.WOOD,Basis(Vector3.UP,PI*.5))
			k.use(K.INSIDE)
			for z: float in [a+.067,b-.069]:
				k.drum(Vector3(x+(.047 if pass_id else -.047),RISE+.001,z),.022,.005,
					BRASS if j in [2,8,11] else K.BEAM,K.METAL,-1.,6)
			k.use(K.FRAME)
	# Walking boxes are continuous across the grain and all the nail heads.
	_plank_bed(-.662,3.416,BOARD_BACK,BOARD_NOTCH)
	_plank_bed(-1.638,1.464,BOARD_NOTCH,LEFT_END)
	_plank_bed(.558,.976,BOARD_NOTCH,RIGHT_END)
	k.use(K.CARVING)
	for x: float in [-2.014,.641]:
		k.pad(Vector3(x,.039,1.438),Vector3(.208,.006,.249),.034,VERDIGRIS,K.METAL)
		for z: float in [1.354,1.522]:
			k.drum(Vector3(x,.044,z),.023,.006,BRASS,K.METAL,-1.,6)
	k.age = .32

func _plank_bed(x: float, width: float, start: float, end: float) -> void:
	k.solid(Vector3(x,RISE*.5,(start+end)*.5),Vector3(width,RISE,end-start))

func _feeds() -> void:
	# Three surviving copper feeds from the shoe into the stone apron.
	# Low, broad strips cross the two nearby walking paths like an inlay.
	k.use(K.CARVING)
	for i in 3:
		var x: float = [-2.29,-.801,.964][i]
		var z: float = [2.002,1.76,2.182][i]
		var start := Vector3(x,.038,-2.539)
		var finish := Vector3(x,.038,z)
		k.beam(start,finish,.008,.056,COPPER,K.METAL,Vector3.RIGHT)
		k.beam(start+Vector3.UP*.005,finish+Vector3.UP*.005,.004,.019,BRASS,K.METAL,Vector3.RIGHT)
		for dz: float in [-2.374,-1.542,1.274]:
			k.box(Vector3(x,.043,dz),Vector3(.106,.016,.047),INK,K.METAL)
		var next := Vector3(x+float(i-1)*.227,.027,z+.253)
		k.beam(finish,next,.014,.051,COPPER,K.METAL,Vector3.RIGHT)
		k.drum(next,.079,.018,BRASS,K.METAL,.052,8)
	k.place()

func _underlay(p: Vector3, size: Vector2, dye: Color) -> void:
	k.use(K.FRAME)
	k.pad(Vector3(p.x,.052,p.z),Vector3(size.x,.032,size.y),.103,dye,K.CLOTH)
	# A single bevel around the outer edge, shared by the collision and
	# visible profile. No vertical .10 m step on the reverse trip.
	var hull := ConvexPolygonShape3D.new()
	hull.margin = .002
	var points := PackedVector3Array()
	for sign_x: float in K.SIDES:
		for sign_z: float in K.SIDES:
			for j in 2:
				var edge := Vector3(sign_x*(size.x*.5-.104*j),0,sign_z*(size.y*.5-.104*(1-j)))
				points.append(Vector3(p.x,RISE,p.z)+edge)
				points.append(p+edge-Vector3(sign_x*RAMP,0,sign_z*RAMP))
	hull.points = points
	var patch := CollisionShape3D.new()
	patch.name = "FirstMat" if p == PRIMARY else "SecondMat"
	patch.shape = hull
	k.body.add_child(patch)

func _cover(p: Vector3, size: Vector2, base: Color, facing: Color, cord: Color) -> void:
	k.place(Vector3(p.x,0,p.z))
	var u := size.x*.5
	var v := size.y*.5
	var bottom := _outline(u,v,.057,.107)
	var lip := _outline(u-.011,v-.011,.081,.107)
	var roll := _outline(u-.038,v-.038,.093,.102)
	var top := _outline(u-RAMP,v-RAMP,.10,.102)
	for i in top.size():
		var j := (i+1)%top.size()
		k.face(bottom[i],bottom[j],lip[j],lip[i],base,K.CLOTH)
		k.face(lip[i],lip[j],roll[j],roll[i],cord,K.CLOTH)
		k.face(roll[i],roll[j],top[j],top[i],facing,K.CLOTH)
		k.face(Vector3.UP*.1,top[i],top[j],top[j],base,K.CLOTH)
	# A top-stitched double seam, with a few missing links at the darn.
	var seam := _outline(u-.141,v-.141,.102,.091)
	for i in seam.size():
		var a := seam[i]
		var b := seam[(i+1)%seam.size()]
		var tangent := (b-a).normalized()
		var count := maxi(1,roundi(a.distance_to(b)/.081))
		for j in count:
			var middle := a.lerp(b,(j+.5)/count)
			_stitch(middle,tangent,.047,.009,FOAM if j%5 else cord)
	for s: float in K.SIDES:
		var z := (v-.259)*s
		for i in 5:
			var x := (i-2)*.129
			var a := Vector3(x-.061,.102,z+.024*s)
			var b := Vector3(x,.102,z-.036*s)
			var c := Vector3(x+.061,.102,z+.024*s)
			k.face(a,b,c,c,cord if i%2 else facing,K.CLOTH)
	var flat := k.frame
	# Leave the centre under the soles at exactly .100, including the art.
	k.frame = flat*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.1025,v*.433))
	var radius := minf(.364,u-.277)
	tern(Vector3.ZERO,radius,SHELL,K.CLOTH)
	for s: float in K.SIDES:
		var angle := PI*(.5+.5*s)
		ribbon(radius*.879,.022,.001,.001,angle+.5,angle+PI-.5,14,cord,K.CLOTH)
	k.frame = flat*Transform3D(Basis(Vector3.UP,.23 if p == PRIMARY else -.19),
		Vector3(u-.238,.103,-v+.44) if p == PRIMARY else Vector3(-u+.251,.103,-v+.418))
	var patch := Color("d29054") if p == PRIMARY else VERDIGRIS
	k.face(Vector3(-.106,0,.109),Vector3(.102,0,.096),Vector3(.111,0,-.129),
		Vector3(-.095,0,-.111),patch,K.CLOTH)
	for i in 5:
		for s: float in K.SIDES:
			_stitch(Vector3(.097*s,.002,i*.042-.087),Vector3(1,0,.44*s).normalized(),.059,.009,SHELL)
			_stitch(Vector3(i*.042-.083,.002,.106*s),Vector3(.34*s,0,1).normalized(),.048,.009,base)
	k.place()

static func _outline(x: float, z: float, y: float, cut: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(cut-x,y,z),Vector3(x-cut,y,z),Vector3(x,y,z-cut),Vector3(x,y,cut-z),
		Vector3(x-cut,y,-z),Vector3(cut-x,y,-z),Vector3(-x,y,cut-z),Vector3(-x,y,z-cut)])

func _stitch(p: Vector3, dir: Vector3, length_m: float, width: float, dye: Color) -> void:
	var h := dir*length_m*.5
	var w := dir.cross(Vector3.UP)*width*.5
	k.face(p-h+w,p+h+w,p+h-w,p-h-w,dye,K.CLOTH)
