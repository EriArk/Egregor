// SPDX-License-Identifier: GPL-3.0-or-later
// The relief map wraps the sphere. The higher, sunlit cloud deck moves
// separately from the coasts. The satellites use the same three fields.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D tides : repeat_enable, filter_linear_mipmap;
uniform vec3 surface;
uniform float seed;
uniform float spin;
uniform bool moon;
varying vec3 normal_at;

void vertex() {
    normal_at = normalize(VERTEX);
}

void fragment() {
    vec3 n = normalize(normal_at);
    vec3 sun = normalize(vec3(.86,.61,.236));
    float incidence = dot(n,sun);
    float daylight = smoothstep(-.23,.61,incidence);
    float angle = max(.0,dot(VIEW,NORMAL));
    float air = 1.-angle;
    vec2 uv = UV + vec2(seed + spin,.0);
    vec3 field = texture(tides,uv).rgb;
    float h = field.r;
    float relief = field.b;
    vec3 lit;
    if (moon) {
        float mantle = .26+.61*h+.27*relief;
        lit = surface * mantle * (.32+.87*daylight);
        lit += vec3(.28,.175,.134)*air*air;
    } else {
        float beach = smoothstep(.51,.556,h);
        vec3 shelf = mix(vec3(.035,.165,.361),vec3(.08,.791,.785),smoothstep(.204,.524,h));
        vec3 forest = mix(surface,vec3(.158,.392,.357),smoothstep(.569,.851,h));
        vec3 land = mix(shelf,forest,beach);
        land += vec3(.384,.235,.072)*max(.0,1.-33.*abs(h-.547));
        land *= .702+.572*relief;
        float temp = smoothstep(.875,.987,abs(n.y)+field.b*.128);
        land = mix(land,vec3(.881,.977,.952),temp);
        vec2 drift = uv + vec2(.016+spin*.46+.013*sin(19.*uv.y),.0);
        float shroud = texture(tides,drift).g;
        float clouds = smoothstep(.443,.856,shroud);
        float shade = texture(tides,drift+vec2(.004,.009)).g;
        land *= 1.-.246*shade;
        land = mix(land,vec3(1.,.988,.894)*(.64+.46*shroud),clouds);
        lit = mix(vec3(.052,.079,.19)+land*.16,land*(.896+.25*incidence),daylight);
        lit += vec3(.11,.32,.52)*air*air;
        lit += vec3(.44,.31,.18)*smoothstep(.63,.997,air)*daylight;
        lit += vec3(.98,.598,.172)*smoothstep(.778,.917,relief)*beach*(1.-daylight);
    }
    ALBEDO = OUTPUT_IS_SRGB ? lit : lit*lit;
}
