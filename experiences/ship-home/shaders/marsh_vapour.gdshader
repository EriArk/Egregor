// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform vec4 mist : source_color;
uniform vec3 airflow;
uniform float presence = 0.;
varying float seed;
varying float weight;

void vertex(){
    // Billboards stay parallel to the horizon and use the actual roots as
    // anchors. Collapse distant banks before rasterisation, including in flight.
    vec4 center=MODELVIEW_MATRIX[3];
    seed=INSTANCE_CUSTOM.x;
    float depth=length(center.xyz);
    weight=presence*smoothstep(3.5,11.,depth)*(1.-smoothstep(28.,56.,depth));
    float swing=sin(seed*18.+TIME*.13);
    vec2 size=vec2(11.5+seed*6.,2.6+seed*1.6);
    center.xyz+=mat3(VIEW_MATRIX)*airflow*(2.3*swing);
    center.y+=.23*swing;
    center.xy+=VERTEX.xy*size*smoothstep(.0,.02,weight);
    POSITION=PROJECTION_MATRIX*center;
}
void fragment(){
    vec2 p=UV*2.-1.;
    vec2 tex=UV*vec2(.69,.31)+vec2(seed*11.-TIME*.005,seed);
    float haze=texture(eddies,tex).r;
    float wisps=texture(eddies,tex*2.2+vec2(-TIME*.012,.07)).r;
    p.y+=(haze-.5)*.78;
    float soft=1.-smoothstep(.10,.98,dot(p,p));
    float density=smoothstep(.24,.76,haze*.62+wisps*.38);
    ALBEDO=mist.rgb*(1.18+.86*density);
    ALPHA=.39*weight*soft*density;
}
