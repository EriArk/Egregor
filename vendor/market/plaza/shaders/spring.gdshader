// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The eight jets and the two pools use the same azimuth and landing radius.
uniform bool stream = false;
varying vec2 pool;

void vertex() {
    pool = VERTEX.xz;
    if (stream) {
        float t = UV.y * 2.; // CylinderMesh reserves the other half for end caps.
        float a = UV.x * TAU;
        vec2 tangent = normalize(vec2(1.51, 3.62 - 9.38*t));
        vec2 side = vec2(-tangent.y, tangent.x);
        vec2 arc = vec2(.21 + 1.51*t, 1.77 + t*(3.62-4.69*t));
        float rad = .029 + .005*sin(47.0*t - TIME*9.0) + .012*t*t;
        arc += side * (sin(a)*rad);
        VERTEX = vec3(cos(a)*rad, arc.y, arc.x);
    }
}

void fragment() {
    if (stream) {
        float flash = sin(59.0*UV.y - TIME*12.0 + 1.3*sin(23.0*UV.y - TIME*4.0));
        float edge = abs(dot(NORMAL,VIEW));
        ALBEDO = mix(vec3(.24,.73,.79),vec3(.96,1.0,.96),
                     smoothstep(.15,1.0, .39 + .21*flash + .32*(1.0-edge)));
    } else {
        float r = length(pool);
        vec2 p = abs(pool);
        float along = max(max(p.x,p.y), (p.x+p.y)*.707107);
        float d = sqrt(max(0.0, dot(p,p) + 1.72*1.72 - 3.44*along));
        float wake = sin(44.0*d - TIME*8.0);
        float wave = sin(pool.y*12.0 + TIME*2.1 + 2.0*sin(pool.x*9.0 - TIME))
                   + sin(pool.x*15.0 - TIME*1.7 + pool.y*4.0);
        vec3 water = mix(vec3(.06,.41,.51), vec3(.24,.78,.76), .5+.21*wave);
        float foam = (1.0-smoothstep(.04,.18,d)) + .57*smoothstep(.6,1.,wake)*(1.-smoothstep(.1,.48,d));
        ALBEDO = mix(water, vec3(.83,.99,.93), clamp(foam+.48*smoothstep(1.72,2.0,wave),0.,1.));
    }
}
