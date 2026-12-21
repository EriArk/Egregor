// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;

// These two surfaces sit inside the tank. The existing moving water and
// its bubble columns show through, behind the real fish, glass and plants.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void fragment() {
    bool surface = UV.x>1.5;
    vec2 st = surface ? UV-vec2(2.,0.) : UV;
    vec2 p = st*vec2(6.43,2.8);
    vec2 a = vec2(.039,-.076)*TIME;
    vec2 ripple = texture(grain,p*.42+a*.23).rg-.5;
    p += ripple*.2;
    vec2 wave = cos(p.yx*3.27 + a*6.) + sin(p.xy*5.78 - a*5.);
    p += wave*.157;
    vec2 fine = p*8.42 + cos(p.yx*5.08-a*5.6)*1.24;
    float net = abs(sin(fine.x+a.x*4.) + .8*cos(fine.y+a.y*4.));
    float glint = 1.-smoothstep(.016,.12+max(.0,fwidth(net)*.39),net);
    if (surface) {
        ALBEDO = mix(vec3(.011,.099,.156),vec3(.148,.858,.892),glint);
        ALPHA = .66;
    } else {
        float swell = smoothstep(.13,1.,st.y);
        float arc = clamp(dot(cos(vec2(p.x*4.14,p.x*12.31+st.y)+a*3.),vec2(.27,.14))+.53,.0,1.);
        // Sunlight refracted through the top sheet narrows towards the
        // bottom. Keep the centre dark behind the moving fish and bubbles.
        float column = st.x*18. + st.y*1.45 + .51*sin(st.x*21.+a.y*4.);
        float fan = .5+.5*cos(column*2.+.4*sin(column*7. + a.x*12.));
        float beams = fan*fan*(.25+.75*fan)*(.52+.48*arc);
        float light = swell*swell*(.21+beams*.9);
        ALBEDO = vec3(.003,.096,.186)*light + vec3(.001,.003,.017);
        ALBEDO += vec3(.047,.69,.76)*glint*smoothstep(.755,1.,st.y);
        ALPHA = .973-.052*beams;
    }
}
