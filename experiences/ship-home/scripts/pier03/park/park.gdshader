// SPDX-License-Identifier: GPL-3.0-or-later
// An opaque, shared surface for repeated furniture. The high nibble of the
// colour alpha stores the finish, the low nibble the tether of each plant.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying flat int finish;
varying vec3 tint;

void vertex() {
    tint = pow(COLOR.rgb, vec3(2.2));
    int stamp = int(round(COLOR.a * 255.0));
    finish = stamp / 16;
    if (finish == 5) {
        float bend = float(stamp % 16) / 15.0;
        vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
        float wave = sin(1.6 * TIME + p.x * 1.43 - p.z * .81);
        float ripple = sin(2.94 * TIME + p.z * 2.23 + p.y * 1.71);
        VERTEX.xz += vec2(.024 * wave + .007 * ripple, .013 * ripple) * bend;
    }
}

void fragment() {
    vec4 s = texture(grain, UV) - .5;
    vec3 c = tint;
    float height = .0006 * s.a;
    float rough = .63;
    float metal = 0.;
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    if (finish == 0) {
        vec4 slow = texture(grain, UV * vec2(.69, .48)) - .5;
        c *= clamp(.925 + 1.48 * s.r + 1.25 * slow.r + .21 * s.b, .36, 1.43);
        height = .0043 * s.g + .0022 * slow.g;
        rough = .512 + .25 * s.b - .27 * s.r;
    } else if (finish == 1 || finish == 2) {
        float tarnish = smoothstep(.209, .441, s.b + .31 * s.a);
        c *= 1. + .16 * s.b + .141 * s.a;
        metal = finish == 1 ? .71 : .19;
        c = mix(c, vec3(.062, .127, .091), .51 * tarnish * metal);
        rough = .323 + .132 * s.b + .192 * tarnish;
    } else if (finish == 3) {
        c *= 1. + .118 * s.b + .186 * s.a;
        BACKLIGHT = c * .25;
        rough = .86;
    } else if (finish == 4) {
        EMISSION = c * (1.19 + 2.29 * max(dot(VIEW, n), 0.));
        rough = .24;
    } else if (finish == 5) {
        float vein = 1. - smoothstep(.01, .025 + fwidth(UV.y), abs(UV.y - .5));
        bool petal = UV.y > 1.5;
        c *= 1. + .136 * s.b + .22 * vein;
        height += .00072 * vein;
        BACKLIGHT = c * (petal ? .75 : .51);
        EMISSION = c * (petal ? .16 : .087);
    } else {
        c *= 1. + .204 * s.b + .164 * s.a;
        height += .00228 * s.b;
        rough = .76 + .219 * s.a;
    }
    vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
    vec3 u = cross(dy,n), v = cross(n,dx);
    float det = dot(dx,u);
    vec3 slope = (u*dFdx(height) + v*dFdy(height)) * sign(det) / max(abs(det),1.e-10);
    NORMAL = normalize(n - slope);
    ALBEDO = c;
    ROUGHNESS = clamp(rough, .19, .98);
    METALLIC = metal;
}
