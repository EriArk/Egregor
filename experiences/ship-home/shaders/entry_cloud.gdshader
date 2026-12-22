// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform float presence = 0.0;
varying float seed;
varying float near_fade;
void vertex() {
 seed = INSTANCE_CUSTOM.r;
 vec4 center = MODELVIEW_MATRIX * vec4(0.0,0.0,0.0,1.0);
 float width=length(MODEL_MATRIX[0].xyz), height=length(MODEL_MATRIX[1].xyz);
 float relative=length(center.xyz)/width;
 float front=mix(0.04,1.0,smoothstep(0.34,0.78,INSTANCE_CUSTOM.g));
 near_fade=mix(front,1.0,presence)*smoothstep(0.07,0.60,relative)*mix(1.0,0.45,smoothstep(1.4,4.0,relative));
 // Remove sub-visible quads before rasterization on distant island chains.
 center.xy+=VERTEX.xy*vec2(width,height)*smoothstep(.0,.003,near_fade*presence);
 POSITION=PROJECTION_MATRIX*center;
}
void fragment(){
 vec2 p=UV*2.-1.;
 vec2 uv=p*vec2(.29,.19)+vec2(seed*3.1,seed*7.9);
 float banks=texture(eddies,uv).r;
 float wisp=texture(eddies,uv*2.7+vec2(.5+.003*TIME,seed)).r;
 float shape=1.-dot(p,p)+(banks-.54)*1.18+(wisp-.5)*.36;
 float edge=smoothstep(.12,.72,shape);
 float silver=smoothstep(.12,.42,shape)*(1.-smoothstep(.42,.91,shape));
 float light=clamp(.52-.57*p.y+.65*(banks-.45),0.,1.);
 ALBEDO=mix(vec3(.06,.12,.33),vec3(.74,.85,.97),light)
        + silver*mix(vec3(.12,.22,.26),vec3(.42,.26,.12),light);
 ALPHA=edge*near_fade*presence*mix(.49,.86,smoothstep(.24,.88,presence))*(1.-smoothstep(.73,.995,max(abs(p.x),abs(p.y))));
}
