// SPDX-License-Identifier: GPL-3.0-or-later
// The same vertex pigments and UV2 finish indices as the full-size structure.
// A key above the bench, cool rim and tiny lamp filaments. No scene lights.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float drive = 0.0;
varying flat int finish;

void vertex() {
    finish = int(round(UV2.x));
}

void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    vec3 key = normalize(vec3(-.46, .74, .57));
    float bright = max(0., dot(key, n));
    float edge = pow(1. - clamp(n.z, 0., 1.), 2.);
    vec3 lamp = vec3(1., .86, .63);
    vec3 pigment = COLOR.rgb;
    vec3 colour = pigment * (vec3(.53,.61,.69) + bright * vec3(.70,.66,.56));
    colour += edge * vec3(.07,.15,.18) * (.67 + drive);
    if (finish == 1 || finish == 2) {
        float shine = max(0., dot(normalize(key + vec3(0.,0.,1.)), n));
        colour += lamp * pow(shine, 15.) * (finish == 1 ? .59 : .29);
    } else if (finish == 4) {
        colour = mix(pigment * .55, pigment * 1.18 + .10 * lamp, drive);
    }
    colour *= .91 + .19 * drive;
    // Keep blue in the telescope glass and amber in the kiln at full drive.
    vec3 peak = max(vec3(0.), colour - .80);
    colour = min(colour, vec3(.80)) + peak / (1. + 5. * peak);
    ALBEDO = OUTPUT_IS_SRGB ? colour : pow(max(colour, vec3(0.)), vec3(2.2));
}
