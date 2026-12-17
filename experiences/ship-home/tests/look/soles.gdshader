// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 left_sole;
uniform vec4 right_sole;
uniform vec2 sun;
uniform float pavement;
varying vec2 local;
void vertex() {
    local = VERTEX.xz;
    VERTEX.y += pavement;
}
float footprint(vec2 p, vec4 sole) {
    vec2 segment = sole.zw - sole.xy;
    float t = clamp(dot(p - sole.xy, segment) / max(.0001,dot(segment,segment)),0.,1.);
    vec2 d = p - sole.xy - t * segment;
    float r2 = dot(d,d);
    return .45*exp(-125.*r2)+.21*exp(-32.*r2);
}
void fragment() {
    vec2 p = local;
    vec2 middle = (left_sole.xy+right_sole.xy+left_sole.zw+right_sole.zw)*.25;
    vec2 offset = p - middle;
    float cover = .26*exp(-8.*dot(offset,offset));
    vec2 tail = offset - sun;
    cover += .17*exp(-10.*dot(tail,tail));
    float contact = max(footprint(p,left_sole),footprint(p,right_sole));
    float border = max(abs(p.x),abs(p.y));
    ALPHA = min(.86,cover+contact)*(1.-smoothstep(.49,.67,border));
    ALBEDO = vec3(.010,.014,.031);
}
