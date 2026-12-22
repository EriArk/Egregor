# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## No post-processing or extra light passes on portable renderers. One
## depth-tested batch tied to the positions of the glass diffusers.
const HALATION=preload("lens.gdshader")
const AMBER:=Color(1.,.348,.060,.395)
const SEA:=Color(.338,1.,.632,.264)
const PILOT:=Color(1.,.344,.097,.198)
const CORNERS:=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]

static func spot(st:SurfaceTool,at:Vector3,radius:float,shift:float,tone:Color) -> void:
	for uv:Vector2 in CORNERS:
		st.set_uv(uv)
		st.set_uv2(Vector2(radius,shift))
		st.set_color(tone)
		st.add_vertex(at)

static func build(root:Node3D) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	spot(st,Vector3(.721,8.49,13.278),3.33,.91,AMBER)
	spot(st,Vector3(0.,2.945,7.905),1.87,.143,AMBER)
	for side:float in [-1.,1.]:
		spot(st,Vector3(side*11.85,1.79,.05),2.35,1.074,SEA)
		spot(st,Vector3(side*1.24,1.17,8.11),1.27,.16,PILOT)
	for i in 20:
		for k in [-1.,0.,1.]:
			var a:float=i*TAU/20.+k*.053
			spot(st,Vector3(sin(a)*8.395,.028,cos(a)*8.395),.673,.034,PILOT)
	var material:=ShaderMaterial.new()
	material.shader=HALATION
	st.set_material(material)
	var halo:=MeshInstance3D.new()
	halo.name="Lanterns"
	halo.mesh=st.commit()
	halo.extra_cull_margin=3.5
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visibility_range_end=740.
	root.add_child(halo)
