# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Palm, curved fingers, ribbed cuff and the pilot's deck sleeve in one mesh.
static var cached:ArrayMesh

static func pad(st:SurfaceTool,p:Vector3,r:Vector3,shade:Color,angle:=0.):
 var rot:=Basis(Vector3.FORWARD,angle)
 for y in 7:
  for x in 12:
   for uv:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
    var v:=PI*((y+uv.y)/7.-.5)
    var u:=TAU*(x+uv.x)/12.
    var n:=Vector3(cos(u)*cos(v),sin(v),sin(u)*cos(v))
    st.set_normal(rot*(n/r).normalized())
    st.set_color(shade);st.add_vertex(p+rot*(n*r))

static func glove()->ArrayMesh:
 if cached:return cached
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var liner:=Color("1b3343")
 var leather:=Color("465763")
 var brass:=Color("da9959")
 pad(st,Vector3(.115,-.177,.123),Vector3(.069,.136,.084),Color("227072"),.52)
 pad(st,Vector3(.079,-.101,.084),Vector3(.072,.051,.082),liner,.52)
 pad(st,Vector3(.071,-.083,.071),Vector3(.068,.031,.077),brass,.52)
 pad(st,Vector3(.062,-.071,.064),Vector3(.066,.034,.071),liner,.52)
 pad(st,Vector3(.036,-.02,.023),Vector3(.051,.071,.057),leather,.31)
 for i in 4:
  var at:=Vector3(-.002,.031-i*.027,-.024)
  pad(st,at,Vector3(.056,.016,.032),liner)
  pad(st,at+Vector3(-.043,0,.024),Vector3(.018,.015,.037),leather)
 pad(st,Vector3(-.016,.002,.045),Vector3(.054,.022,.023),liner,.54)
 pad(st,Vector3(-.04,.018,.053),Vector3(.024,.015,.017),leather,.54)
 st.index()
 cached=st.commit()
 var skin:=StandardMaterial3D.new();skin.vertex_color_use_as_albedo=true;skin.vertex_color_is_srgb=true
 skin.roughness=.72;skin.cull_mode=BaseMaterial3D.CULL_DISABLED
 cached.surface_set_material(0,skin)
 return cached
