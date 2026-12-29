// SPDX-License-Identifier: GPL-3.0-or-later
// The same opaque finish on both sides of the thin sails. The last byte
// selects an inlay or paint recipe, as in the Frontier kit.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D mosaic : repeat_disable, filter_linear_mipmap;
uniform vec3 coat;
uniform vec3 lining;
uniform vec3 line;
uniform vec3 guild;
uniform float orchard;
// Sine phase, fluid phase, discovery, live circulation. No engine clock.
uniform vec4 motion;
varying flat int material;
varying vec3 ink;
varying vec3 point;

void vertex() {
    point = VERTEX;
    material = int(round(COLOR.a * 255.));
    ink = COLOR.rgb;
    if (material == 9) ink *= coat;
    if (material == 10) ink *= lining;
    if (material == 14 || material == 18) ink *= line;
    if (material == 17) ink *= mix(vec3(1.,.68,.33),vec3(.38,1.,.87),motion.z);
    if (material == 19) ink *= guild;
    if (material == 20) {
        // Enamel leaves in the orchard socket of the dispatch board.
        ink = mix(vec3(.96,.477,.16) * (.68+.33*UV.y),ink,orchard);
        VERTEX.y -= .104 * UV.y * (1.-orchard);
    }
}

void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    float edge = 1.-clamp(dot(NORMAL,VIEW),.0,1.);
    vec3 r = reflect(-VIEW,NORMAL);
    float shine = smoothstep(.19,.64,r.y)*(1.-smoothstep(.66,.86,r.y));
    vec3 tint = ink;
    vec2 tile = vec2(point.x+.47*point.y,point.z+.92*point.y);
    vec4 noise = texture(grain, tile*.716);
    float wear = noise.b-.46;
    float nicks = noise.a-.5;
    float rough = .56 + .11*nicks;
    float polish = .054;
    float steel = .0;
    float emit = .13;
    if (material == 16) {
        tint = texture(mosaic,point.xz/vec2(21.2,22.)+.5).rgb;
        tint *= .984 + wear*.221 + nicks*.065;
        polish = .097;
        rough = .58;
    } else if (material == 0) {
        vec2 whorl = texture(grain,UV*vec2(.78,.46)).rg;
        tint *= 1.+.58*(whorl.x-.5)+.35*(whorl.y-.5);
        polish = .099;
    } else if (material == 1) {
        tint *= 1.+.145*wear+.084*nicks;
        polish = .305;
        steel = .32;
        rough = .324+.162*nicks;
    } else if (material == 13 || material == 15) {
        // Blue steel projection of the skylight across the tug windscreen.
        float skyline = smoothstep(.01,.09,r.y);
        tint = mix(tint*vec3(.44,.59,.77),tint*1.35,skyline);
        tint += vec3(.123,.171,.236)*smoothstep(.828,.943,cos(13.*r.x+7.*r.y));
        polish = .433;
        rough = .24;
        emit = .29;
    } else if (material == 11) {
        float wave = point.y*24. - motion.y + sin(8.*point.z+motion.y)*.83;
        float ripple = smoothstep(.66,.998,sin(wave))*(.24+.76*motion.w);
        tint = mix(vec3(.078,.288,.398),vec3(.103,.888,.863),.26+.63*motion.w);
        tint += vec3(.32,.228,.15)*ripple;
        rough = .29;
        emit = .22+.42*motion.w;
        polish = .214;
    } else if (material == 4 || material == 14 || material == 17 || material == 18 || material == 19) {
        emit = 1.09;
        if (material == 14) emit = .897+.26*cos(motion.x);
        if (material == 18) emit = .924+.346*sin(motion.x-12.*point.x);
        if (material == 17) emit = .88+motion.z*.312;
    } else if (material == 5 || material == 20) {
        tint *= 1.+wear*.315;
        emit = .252;
    } else {
        tint *= 1.+.158*wear+.141*nicks;
        polish = .096;
    }
    if (!OUTPUT_IS_SRGB) tint = tint*tint;
    else tint *= .923;
    float gleam = (.34*shine+.47*edge*edge)*polish;
    vec3 glint = mix(tint,vec3(1.,.89,.741),.47)*gleam;
    EMISSION = tint*emit + glint;
    ALBEDO = tint*(emit>.70 ? .132 : .945);
    ROUGHNESS = rough;
    METALLIC = steel;
    SPECULAR = .366;
}
