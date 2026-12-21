// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;
uniform float pilot_dim=0.;
uniform int light_detail=1;
uniform vec2 fixture_gain=vec2(1.);
varying vec3 pos;

void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
    vec3 n=normalize(NORMAL);
    vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float grazing=1.-clamp(abs(dot(n,VIEW)),0.,1.);
    bool bow=pos.z< -3.41;
    float frame=1.-smoothstep(.017,.267,min(pos.y-.57,2.192-pos.y));
    float film=(bow ? .009 : .058)+.16*grazing*grazing+.071*frame;
    float line=abs(ray.y+.049*ray.x-.083*ray.z-.246);
    float streak=(1.-smoothstep(.015,.032,line))+.37*(1.-smoothstep(.008,.024,abs(line-.06)));
    streak*=.32+.68*smoothstep(.14,.84,sin(ray.x*15.45));
    float bounce=light_detail>0 ? streak*.113*fixture_gain.y : 0.;
    // Keep the centre of the windshield optically clear while flying.
    ALPHA=(film+bounce)*(bow ? 1.-pilot_dim*.98 : 1.);
    ALBEDO=mix(vec3(.08,.207,.299),vec3(.99,.835,.669),bounce/(film+bounce));
}
