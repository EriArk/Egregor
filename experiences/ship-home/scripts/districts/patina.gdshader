// SPDX-License-Identifier: GPL-3.0-or-later
// The Pier 03 UV2 finish selectors, with a street-local daylight and contact map.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D wood : repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : hint_default_black, repeat_disable, filter_linear;
uniform float daylight = 1.0;
uniform float wet = 0.;
uniform vec3 sun;
uniform vec3 grain_tint = vec3(1.);
uniform mat4 from_world;
uniform vec3 feet = vec3(0.0, -77.0, 0.0);
varying vec3 pigment;
varying vec3 block;
varying float height;
varying flat int finish;

void vertex() {
    block = (from_world * MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    finish = int(round(UV2.x));
    // The compatibility renderer works in display space.
    pigment = OUTPUT_IS_SRGB ? COLOR.rgb * .91 : pow(COLOR.rgb, vec3(2.2));
    height = VERTEX.y;
}

void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    NORMAL = n;
    float up = (mat3(INV_VIEW_MATRIX) * n).y;
    float bevel = pow(1. - clamp(dot(n, VIEW), 0., 1.), 3.);
    vec3 grain = texture(wood, UV).rgb - .5;
    vec3 colour = pigment;
    vec3 glow = vec3(0.);
    float rough = .66;
    float metal = .0;
    if (finish == 0) {
        float rings = texture(wood, UV * vec2(.8, .51)).g - .5;
        colour *= clamp(1. + grain.g * .66 + grain.b * .23 + rings * .42, .61, 1.33);
        rough = .58 + grain.b * .18;
    } else if (finish == 1) {
        rough = .31 + .12 * grain.b;
        metal = .52;
        glow = colour * (.078 + .14 * bevel);
    } else if (finish == 2) {
        colour *= 1. + .21 * grain.g + .134 * grain.b;
        rough = .4 + .09 * grain.b;
        metal = .12;
        glow = colour * bevel * .085;
    } else if (finish == 4) {
        // A lit pane and a flame stay legible without a light per bulb.
        colour *= .38;
        glow = pigment * mix(vec3(1.49,1.22,.89),vec3(.84,.73,.57),daylight);
        rough = .25;
    } else if (finish == 6) {
        vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
        float horizon = smoothstep(-.09, .39, ray.y + .21 * grain.b);
        vec3 skylight = mix(vec3(.054,.112,.172), vec3(.57,.82,.91), horizon);
        float transom = smoothstep(.08, 1.81, height);
        float gleam = smoothstep(.88,.99,cos(17.2*ray.x+7.9*ray.y+.74*grain.g));
        float shade = .83 + .17*cos(5.65*block.x + 3.12*block.z + 2.42*height);
        vec3 warm = vec3(.82,.412,.154) * shade;
        colour = pigment * (.21 + daylight * (.32 + .21 * horizon));
        vec3 evening = warm * (.61 + .25 * grain.g + .32 * transom);
        glow = mix(evening, skylight * (.152 + .193 * bevel + .09 * transom + .18 * gleam),daylight);
        rough = .26;
    } else {
        colour *= 1. + .27 * grain.b + .11 * grain.r;
        rough = finish == 8 ? .41 : .81;
    }
    float shade = mix(.68,1.,smoothstep(-.93,.13,up));
    if (finish == 0 && up > .5 && height < .10) {
        // An apron outside each door and contact under the moving resident.
        vec2 sample_point = (block.xz - vec2(4.,-14.)) / vec2(40.,24.);
        float porch = texture(contacts,sample_point).g;
        vec4 roof = texture(contacts,sample_point+sun.xy);
        float eave = texture(contacts,sample_point+sun.xy*.5).b;
        float overhang = max(max(roof.b,eave),roof.a) * sun.z;
        // The same shower that darkens the native shore wets the open walk.
        float rain = wet * (.65 + grain.g * .59) * (1. - porch);
        colour *= grain_tint * mix(vec3(1.),vec3(.61,.678,.71),rain);
        rough = mix(rough,.178,rain);
        float shoe = length((block-feet) * vec3(1.,2.,1.));
        shade *= 1. - max(.46*porch,.38*overhang);
        shade *= .44 + .56*smoothstep(.08,.431,shoe);
    }
    ALBEDO = colour * max(.27,shade);
    METALLIC = metal;
    ROUGHNESS = rough;
    EMISSION = glow + colour * (.031 + .027 * daylight);
}
