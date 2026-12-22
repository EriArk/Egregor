// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
varying vec3 spark;
void vertex(){
 vec4 p=MODELVIEW_MATRIX[3];
 float phase=MODEL_MATRIX[3].x+MODEL_MATRIX[3].z*3.;
 float t=TIME*.76+phase;
 p.xyz+=vec3(sin(t*.62),cos(t),sin(t))*.31;
 float flicker=.64+.36*cos(t*3.);
 p.xy+=VERTEX.xy*flicker;
 POSITION=PROJECTION_MATRIX*p;
 spark=mix(vec3(.16,.98,.83),vec3(1.,.77,.22),step(.27,sin(phase)))*flicker;
}
void fragment(){
 float d=length(UV-.5);
 ALBEDO=spark;
 ALPHA=1.-smoothstep(.008,.051,d)+.4*pow(max(0.,1.-d*2.),3.);
}
