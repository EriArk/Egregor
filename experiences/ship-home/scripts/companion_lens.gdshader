// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec2 gaze;
varying vec2 optic;

void vertex() {
    optic = VERTEX.xy;
}

void fragment() {
    vec2 pt = (optic - gaze) / vec2(0.142, 0.146);
    float r = length(pt);
    float aa = clamp(fwidth(r), 0.008, 0.25);
    float v = clamp(0.47 - 0.54 * pt.y, 0., 1.);
    float a = atan(pt.y, pt.x + 0.00001);
    float etch = (sin(a * 53.0 + r) + sin(a * 97.0 - 2.0*r)) * max(0.0, 1.0 - 13.0*aa);
    vec3 iris = mix(vec3(.012,.093,.058), vec3(.25,.92,.51),v);
    iris *= 0.89 + 0.21*etch;
    iris *= 1.0 - 0.53*smoothstep(.78, 1.,r);
    vec3 pupil = mix(vec3(.003,.006,.008),vec3(.008,.021,.018),v);
    vec3 glass = mix(pupil,iris,smoothstep(.546-aa,.55+aa,r));
    glass *= 1.0 - .38 * smoothstep(.73, .74+aa, r)*(1.-smoothstep(.77,.78+aa,r));
    vec3 reflector = mix(vec3(.003,.009,.008),vec3(.67,.64,.36),v)*.72;
    glass = mix(glass,reflector,smoothstep(.97-aa,1.+aa,r));
    float star = 1.-smoothstep(.143-aa,.15+aa,length(pt-vec2(-.34,.24)));
    star += 1.-smoothstep(.091-aa,.11+aa,length(pt-vec2(-.07,.31)));
    ALBEDO = glass * .29;
    EMISSION = glass * .51 + star*vec3(1.8,1.35,.83);
    METALLIC = 0.08;
    ROUGHNESS = .26;
    SPECULAR = .22;
}
