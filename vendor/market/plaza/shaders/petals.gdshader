// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// One deterministic batch per grove. Hide the wrap at both ends of each fall.
void vertex() {
    float seed = INSTANCE_CUSTOM.x;
    float phase = fract(INSTANCE_CUSTOM.y + TIME*(.068+.038*seed));
    float turn = 38.0*seed + TIME*(1.4+seed);
    float size = smoothstep(0.,.09,phase)*(1.-smoothstep(.89,1.,phase));
    vec3 p = VERTEX * size;
    VERTEX = vec3(p.x*cos(turn), p.y + p.x*sin(turn), p.y*.52);
    VERTEX += vec3(phase*4.3 + .66*sin(turn*.6), 5.8*(1.-phase), .9*sin(turn*.35+seed));
    COLOR.rgb = mix(vec3(1.,.62,.52), vec3(1.,.93,.81), seed);
}
void fragment() { ALBEDO = COLOR.rgb; }
