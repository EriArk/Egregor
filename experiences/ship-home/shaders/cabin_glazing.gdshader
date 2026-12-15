// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool tank=false;
uniform int light_detail=1;
uniform float lamp_gain=1.;

void fragment(){
    vec2 p=UV*2.-1.;
    float rim=tank ? max(abs(p.x),abs(p.y)) : length(p);
    float edge=smoothstep(.88,1.,rim);
    float rake=1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.);
    float fresnel=rake*rake*(.45+.55*rake);
    vec3 tint=tank ? vec3(.038,.38,.44) : vec3(.12,.25,.34);
    float opacity=(tank ? .071 : .018)+.13*edge+.17*fresnel;
    float reflected=0.;
    if(light_detail>0){
        // Reflect the long cabin lights in the grazing edge of the pane.
        // No screen copy or refraction of fish, subtitles or navigation marks.
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
        float band=ray.y+.065*ray.x-.045*ray.z;
        float strip=abs(band-.36);
        reflected=.16*(1.-smoothstep(.0,.135,strip));
        if(light_detail>1){
            float lip=1.-smoothstep(.004,.027,abs(rim-.94));
            reflected+=.18*lip*(.5+.5*ray.x);
            reflected+=.25*(1.-smoothstep(.004,.021,abs(strip-.062)));
        }
        reflected*=lamp_gain*(.27+.73*edge+.4*fresnel);
    }
    ALBEDO=mix(tint,vec3(.81,.96,1.),reflected/max(opacity+reflected,.001));
    ALPHA=min(.48,opacity+reflected);
}
