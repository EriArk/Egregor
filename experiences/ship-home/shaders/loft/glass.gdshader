// SPDX-License-Identifier: GPL-3.0-or-later
// Additive edge of the laminated pressure pane. The central sight lines
// have no transparent surface at all. No blurred texture behind the seal.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 tint;
uniform float pulse;
varying vec3 point;
void vertex() {
    point = VERTEX;
}

void fragment() {
    vec2 gap = vec2(3.742,1.57)-abs(point.xy-vec2(0.,2.235));
    float d = min(gap.x,gap.y);
    float close = 1.-smoothstep(.008,.315,d);
    float seal = 1.-smoothstep(.001,.011,abs(d-.054));
    float second = 1.-smoothstep(.0,.004,abs(d-.087));
    float slope = clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.);
    vec3 edge = mix(vec3(.273,.639,1.),tint,.3+.5*pulse);
    ALBEDO = OUTPUT_IS_SRGB ? edge : edge*edge;
    ALPHA = (.089+.119*slope+.084*pulse)*close+.229*seal+.092*second;
}
