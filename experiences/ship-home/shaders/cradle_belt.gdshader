// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 atlas_eye;
uniform float visibility=1.;
varying vec3 rock;
varying float coverage;
void vertex(){
 // The belt and the inner weave span the same atlas scale.
 vec3 eye=atlas_eye/12.8;
 vec3 point=VERTEX-eye;
 vec3 ray=normalize(point);
 // An island behind the heart disappears at the far limb. Foreground
 // islands remain silhouetted against the luminous, much larger surface.
 float impact=length(cross(eye,ray));
 coverage=dot(point,VERTEX)>0.?smoothstep(4.,4.55,impact):mix(.47,1.,smoothstep(2.4,4.6,impact));
 vec3 sun=-normalize(VERTEX);
 float grazing=1.-abs(dot(NORMAL,ray));
 float day=max(0.,dot(NORMAL,sun));
 rock=vec3(.004,.006,.012)+(.011+.24*day+pow(grazing,3.)*.32)*vec3(1.,.55,.24);
 POSITION=PROJECTION_MATRIX*vec4(mat3(MODELVIEW_MATRIX)*point,1.);
 POSITION.z=CLIP_SPACE_FAR*POSITION.w;
}
void fragment(){
 ALBEDO=rock;
 ALPHA=visibility*coverage;
}
