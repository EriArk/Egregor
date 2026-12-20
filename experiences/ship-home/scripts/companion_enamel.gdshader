// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;

// Polished ivory, anodised bronze and gaskets share an indexed surface.
// The baked recess tint travels with the shell under mobile lighting.
uniform float charge = 0.0;
varying vec3 finish;

void vertex() {
    vec3 c = COLOR.rgb;
    float metal = smoothstep(0.21, 0.41, c.r-c.b);
    float glaze = (1.-metal)*smoothstep(0.42, 0.81, c.g);
    finish = vec3(metal, glaze, 1.0 - metal - glaze);
    if (!OUTPUT_IS_SRGB) {
        COLOR.rgb = c * (c * (c * 0.305306 + 0.682171) + 0.012523);
    }
}

void fragment() {
    float rim = 1.0-clamp(dot(NORMAL,VIEW), 0., 1.);
    vec3 refl = reflect(-VIEW,NORMAL);
    float band = max(1.0-abs(refl.y - refl.x*.23 - .49)*6.0,0.0);
    float edge = rim*rim*(.4+.6*rim);
    vec3 warmth = mix(vec3(.24,.56,.59),vec3(1.,.52,.24),smoothstep(-.1,.2,refl.x));
    ALBEDO = COLOR.rgb * vec3(1.,.984,.966);
    METALLIC = .108*finish.y + .61*finish.x + .24*finish.z;
    ROUGHNESS = .429*finish.y + .263*finish.x + .28*finish.z;
    SPECULAR = .42-.18*finish.y;
    EMISSION = COLOR.rgb * charge * COLOR.g * (.89 + .35*rim)
        + COLOR.rgb * vec3(.047,.036,.03)
        + warmth * edge * (.076+.075*finish.x)
        + vec3(.101,.073,.042) * band*band * (.13+.87*rim);
}
