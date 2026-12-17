// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled;

// One family of diffuse responses for the pilot, residents and scenery.
// role 0 = scenery, 1 = fabric, 2 = skin, 3 = hair.
uniform int role;
uniform vec4 dye : source_color = vec4(1.);
uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D detail : hint_normal, filter_linear_mipmap;
uniform float normal_strength;
uniform bool painted;
uniform float strength : hint_range(0., 1.) = .5;
varying float top;
varying float contour;

void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    NORMAL = n;
    if (normal_strength > .0) {
        NORMAL_MAP = texture(detail, UV).rgb;
        NORMAL_MAP_DEPTH = normal_strength * .62;
    }
    top = (INV_VIEW_MATRIX * vec4(n,0.)).y;
    contour = 1. - clamp(dot(n,VIEW),0.,1.);
    vec3 base = dye.rgb * texture(paint,UV).rgb;
    if (painted) base *= COLOR.rgb;
    float lift = smoothstep(-.58,.68,top);
    vec3 wash = mix(vec3(.74,.81,.98), vec3(1.06,1.022,.97),lift);
    float weight = role==0 ? .66 : 1.;
    ALBEDO = base * mix(vec3(1.), wash, weight * (.51 + .49*strength));
    // Broad painted sky reflection instead of isolated white hot spots.
    float luma = dot(ALBEDO,vec3(.25,.66,.09));
    ALBEDO = mix(ALBEDO,vec3(luma),role==3 ? .089 : .023);

    if (role==3) ALBEDO *= vec3(.915,1.0,1.054);
    ROUGHNESS = .9;
    SPECULAR = 0.;
}

// Shade in light space, including the game's existing light, range and shadow.
// Leave outlines to the silhouettes. At grazing incidence the finish takes
// on a little of the source colour, never a constant white emission.
void light() {
    float nl = dot(NORMAL,LIGHT);
    float edge = contour*contour;
    float width = mix(.54,role==2 ? .21 : .055,strength);
    float band = smoothstep(.12-width,.12+width,nl);
    float light_side = smoothstep(.67-width*.60,.67+width*.60,nl);
    float terminator = smoothstep(-.64,.35,nl);
    float weight = role==0 ? .72 : 1.;
    float wrap = role==2 ? .146 : .05;
    float tone = mix(max(nl,0.),.59*band+.29*light_side+.12*terminator,weight*(.34+.66*strength));
    float bounce = wrap * smoothstep(-.8,.13,nl);
    float rim = edge * smoothstep(-.32,.42,nl)*(.055+.105*strength);
    vec3 warmth = mix(vec3(.68,.81,1.07),vec3(1.05,1.,.91),terminator);
    vec3 ink = mix(vec3(1.),warmth,.83*weight);
    if (role==2) {
        ink += vec3(.25,.035,.012) * (1.-band)*terminator;
    } else if (role==3) {
        float lock = smoothstep(.19,.39,top)*(1.-smoothstep(.44,.59,top));
        ink += vec3(.16,.18,.20)*lock*band;
        rim *= 1.55;
    }
    vec3 light = LIGHT_COLOR * ATTENUATION;
    vec3 sheen = (role==3 ? vec3(.014,.020,.026) : vec3(.006)) * band;
    DIFFUSE_LIGHT += light * (ink*(tone+bounce)+rim)/PI;
    SPECULAR_LIGHT += light * sheen * (.15 + .85*smoothstep(-.6,.75,top)) / PI;
}
