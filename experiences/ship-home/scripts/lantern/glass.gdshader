// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
#include "res://scripts/lantern/panorama.gdshaderinc"
varying vec3 point;
varying vec3 eye;
varying vec3 norm;
void vertex(){
    eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
    point=VERTEX;
    norm=NORMAL;
}
void fragment(){
    vec3 n=normalize(norm);
    vec3 v=normalize(eye-point);
    float edge=pow(1.-abs(dot(v,n)),5.);
    vec2 film=texture(grain,(point.xz+point.y)*.59).ba-vec2(.5);
    vec3 ray=reflect(-v,n);
    ray.xz+=film*.012;
    ALBEDO=vec3(.012,.029,.038)+polish(point,normalize(ray),1.65)*.6;
    ALPHA=.058+.237*edge;
    // Warm scattering is visible only when looking into a lit room.
    // The reciprocal view from an armchair retains a clear, dark sky.
    if (anchored && point.z>9.) {
        float far_side=smoothstep(3.,13.,length(eye-point));
        float warmth=far_side*(.46+.54*abs(dot(v,n)));
        ALBEDO+=vec3(.63,.212,.044)*warmth;
        ALPHA+=.068*warmth;
    }
}
