// SPDX-License-Identifier: MIT
// Adapted from Small Magic 2.2.1, src/stroke.js. Copyright (c) 2026 Patch.
// See SMALL_MAGIC_LICENSE.txt in this directory.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 tint : source_color;
uniform float power;
void vertex() {
 vec3 p=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 along=mat3(MODELVIEW_MATRIX)*NORMAL;
 vec3 side=normalize(cross(along,p)+vec3(.00001,0.,0.));
 p+=side*(UV.x*2.-1.)*clamp(-p.z*.012,.039,.16)*UV.y;
 POSITION=PROJECTION_MATRIX*vec4(p,1.);
}
void fragment(){
 float u=abs(UV.x*2.-1.);
 float core=exp(-u*u*54.);
 float aura=exp(-u*u*4.);
 ALBEDO=(vec3(.94,.91,1.)*core+tint*aura*.7)*power;
 ALPHA=UV.y;
}
