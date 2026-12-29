// SPDX-License-Identifier: GPL-3.0-or-later
// One opaque surface per moving assembly. The finish byte follows tools/frontier/kit.py.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D deck_shade : repeat_disable, filter_linear;
uniform vec3 paint;
uniform vec3 piping;
uniform vec3 stage_channel;
uniform float phase = 0.0;

varying vec3 dye;
varying vec3 point;
varying flat int finish;

void vertex() {
    finish = int(round(COLOR.a * 255.0));
    point = VERTEX;
    dye = COLOR.rgb;
    if (finish == 9 || finish == 11) {
        dye *= paint;
    } else if (finish == 10 || finish == 12) {
        dye *= piping;
    } else if (finish == 13 || finish == 19) {
        // The luff and stitched top of each flag stay attached to the rope.
        float loose = UV.x;
        float flap = sin(TIME * 3.16 + point.x * 5.46 + point.z * 3.1 + phase);
        VERTEX.z += .045 * loose * flap;
        VERTEX.y += .018 * loose * sin(TIME * 4.37 + point.x * 3.0 + phase);
        dye *= finish == 19 ? paint : vec3(1.);
    }
    if (!OUTPUT_IS_SRGB) {
        dye = pow(dye, vec3(2.2));
    } else {
        dye *= .86;
    }
}

void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    NORMAL = n;
    float eye = clamp(dot(n, VIEW), .0, 1.);
    vec3 reflection = reflect(-VIEW, n);
    float lip = pow(1. - eye, 3.);
    float gleam = smoothstep(.26, .62, reflection.y) * (1. - smoothstep(.62, .91, reflection.y));
    vec2 patch = vec2(point.x + point.y * .51, point.z + point.y * .86);
    vec4 noise = texture(grain, patch * .73);
    vec3 colour = dye;
    float rough = .52;
    float metal = .0;
    float buff = .0;
    float contact = 1.;
    float weave = noise.b - .5;
    float grit = noise.a - .5;
    if (finish == 0 || finish == 16) {
        // The boardwalk runs along X. The bottom and end grain are cut
        // separately, so the shadow atlas cannot bleed up inclined posts.
        vec2 rings = texture(grain, UV * vec2(.69, .48)).rg;
        float wood = (rings.x - .53) * 1.48 + (texture(grain, UV).r - .53) * 1.23;
        colour *= clamp(1. + wood * (OUTPUT_IS_SRGB ? .36 : .75) + .085 * weave, .53, 1.32);
        if (finish == 16 && point.y > -.017) {
            vec2 xy = (point.xz + vec2(.0, 4.5)) / vec2(11., 9.);
            contact = .15 + .85 * dot(texture(deck_shade, xy).rgb, stage_channel);
        }
        rough = .56 + .12 * weave - .09 * wood;
        buff = .05;
    } else if (finish == 1) {
        colour *= 1. + .47 * weave + .31 * grit;
        rough = .32 + .11 * weave + .07 * grit;
        metal = .65;
        buff = .45;
    } else if (finish == 3 || finish == 11 || finish == 12 || finish == 13 || finish == 19 || finish == 6) {
        vec2 uv = patch * 405.;
        float width = max(fwidth(uv.x), fwidth(uv.y));
        colour *= 1. + .088 * cos(uv.x) * sin(uv.y) * (1. - smoothstep(1.4, 3., width))
                  + .24 * grit + .15 * weave;
        rough = .81;
        RIM = .12;
        RIM_TINT = .36;
    } else if (finish == 15) {
        // A low horizon band reflected in the sealed lookout.
        colour += vec3(.07, .21, .22) * smoothstep(-.45, .09, reflection.y);
        colour += vec3(.11, .39, .37) * (1. - smoothstep(.01, .09, abs(reflection.y - .15)));
        rough = .21;
        buff = .46;
    } else {
        float rubbed = smoothstep(.28, .46, .78 * grit + .44 * weave);
        colour *= 1. + .24 * weave + .14 * grit;
        rough = .42 + .13 * grit - .15 * rubbed;
        buff = .084 + .125 * rubbed;
        metal = .085;
    }
    vec3 lacquer = mix(colour, vec3(1.), .46) * buff * (.41 * gleam + lip * .39);
    ALBEDO = colour * contact;
    METALLIC = metal;
    ROUGHNESS = clamp(rough, .14, .93);
    SPECULAR = .41;
    AO = contact;
    EMISSION = contact * (colour * vec3(.147, .154, .168) + lacquer);
    if (finish == 18) {
        // The painted scope is tilted with the console. Keep the returning
        // trace inside its brass reticle and out of the neighbouring bars.
        vec2 p = vec2(point.x + .091, dot(point.yz - vec2(1.027, -.092), vec2(.9711, .2387)) - .025);
        float bearing = atan(p.y, p.x + .00001);
        float lag = mod(TIME * 1.73 + phase - bearing, 6.283185);
        float pulse = (1. - smoothstep(.088, .096, length(p))) * exp(-2.22 * lag);
        EMISSION = dye * .58 + vec3(.03, .81, .54) * pulse;
        ALBEDO = dye * .18;
        SPECULAR = .09;
    } else if (finish == 20) {
        // Radio scope. The tuning trace and cursor remain inside the bezel.
        float t = TIME * 1.62 + phase;
        float span = UV.y * 6.283185;
        float signal = sin(span * 4.0 + t) * (.17 + .13 * sin(span + t)) + .067 * sin(span * 11.0);
        float trace = 1. - smoothstep(.008, .034 + min(fwidth(UV.x), .09), abs(UV.x - .5 - signal));
        float cursor = exp(-4. * fract(.35 * t - UV.y));
        vec2 grid = step(vec2(.94), fract(UV * 8.));
        ALBEDO = vec3(.008, .024, .04);
        EMISSION = vec3(.02, .59, .43) * (.068 + .13 * max(grid.x, grid.y) + .27 * cursor + trace);
        SPECULAR = .08;
    } else if (finish == 4 || finish == 14 || finish == 17) {
        float power = finish == 4 ? 1.7 : .98;
        if (finish == 17) {
            power = 1.08 + .91 * pow(.5 + .5 * sin(TIME * 3.82 + phase), 4.);
        }
        power *= OUTPUT_IS_SRGB ? .78 : 1.;
        ALBEDO = dye * .09;
        EMISSION = dye * power * (.59 + .52 * eye) + vec3(.136 * gleam);
    }
}
