// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
varying vec3 stone_pos;
varying vec3 face;
void vertex(){ stone_pos=VERTEX;face=NORMAL; }
void fragment(){
 vec3 n=normalize(face);
 vec2 p=stone_pos.xz;
 float slope=1.0-smoothstep(0.53,0.91,n.y);
 float bed=texture(eddies,p*.021+stone_pos.y*.007).r;
 float grain=texture(eddies,p*.13+stone_pos.y*.04).r;
 float turf=smoothstep(.003,.055,COLOR.g-COLOR.r);
 vec3 pigment=mix(COLOR.rgb,COLOR.rgb*vec3(.62,.88,.9),turf);
 vec3 shadow=mix(vec3(.42,.52,.68),vec3(1.04,1.,.92),smoothstep(.05,.9,dot(n,vec3(-.47,.77,-.42))));
 vec3 rock=pigment*shadow*(.56+.51*bed+.22*grain);
 rock+=vec3(0.025,0.022,0.025)*slope;
 ALBEDO=rock;
}
