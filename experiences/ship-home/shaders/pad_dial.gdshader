// SPDX-License-Identifier: GPL-3.0-or-later
// A single flush walking surface. The presswork repeats, the stamps and
// reflected hull use the actual landing frame. Maps carry linear weights.
shader_type spatial;
render_mode cull_back, shadows_disabled;

uniform sampler2D ink : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stamps : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 paint;
uniform vec3 trim;
uniform vec3 stock;
uniform vec4 digits;
uniform float letter;
uniform float crest;
uniform vec2 lift;
uniform vec3 footprint; // absolute emitter X, half separation in Z, centre Z
uniform bool freighter;
uniform float dock = 0.;

varying vec3 point;
varying flat int top;
varying float cover;
varying float brass;
varying vec3 sky;

void vertex() {
    point = VERTEX;
    top = int(NORMAL.y > .9);
}

float stripe(float d, float half_width, float aa) {
    return (1. - smoothstep(half_width-aa, half_width+aa, abs(d))) * min(1., 2.*half_width/aa);
}

// Return porcelain and gold coverage. Card faces each approach separately.
vec2 stamp(vec2 p) {
    vec2 q = abs(p.x)>abs(p.y) ? vec2(-p.y,p.x)*sign(p.x) : p*sign(p.y);
    q.y -= 6.992;
    vec2 press = vec2(0.);
    if (abs(q.x)<1.515 && abs(q.y)<.49) {
        if (q.y < .022) {
            vec2 uv = vec2(.5+q.x/3.03, (q.y+.49)/.512);
            press.x = texture(stamps, uv/vec2(1.,3.)).r;
        } else {
            vec2 fig = (q-vec2(-.722,.252))/.43+.5;
            if (abs(fig.x-.5)<.5) {
                press.y = texture(stamps, (fig+vec2(crest,2.))/vec2(8.,3.)).r;
            } else if (abs(q.x-.119)<.506) {
                float place = (q.x+.387)/.253;
                float code = digits[clamp(int(place),0,3)];
                vec2 uv = vec2(code+fract(place),1.+fig.y);
                // Mask the guard band where fract() jumps to the next punch.
                float margin = .5-abs(fract(place)-.5);
                press.x = texture(stamps, uv/vec2(16.,3.)).r*smoothstep(.038,.084,margin);
            } else if (abs(q.x-.885)<.127) {
                vec2 uv = vec2(10.+letter+(q.x-.758)/.254,1.+fig.y);
                press.y = texture(stamps, uv/vec2(16.,3.)).r;
            } else if (abs(q.x) > 1.086) {
                press.y = 1. - smoothstep(.009,.026,abs(q.y-.24));
            }
        }
    }
    return press;
}

float silhouette(vec2 p) {
    if (freighter) {
        // Bison's square panniers have a short stern beside the broad spine.
        vec2 d = abs(p)-vec2(4.63,4.9);
        return length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-1.05;
    }
    return length((p-vec2(0.,.26))*vec2(1.,.974))-6.23;
}

void fragment() {
    vec2 p = point.xz;
    vec2 xy = abs(p)/8.8;
    vec4 coat = texture(ink,xy);
    vec4 cut = texture(relief,xy);
    vec4 wear = texture(grain,p*.63);
    vec2 grit = texture(grain,p*2.46).ba-.5;
    vec2 scuff = wear.ba-.5;
    float pixel = max(.0008,max(length(dFdx(p)),length(dFdy(p))));
    float aa = .62*pixel;
    float timber = cut.b;
    float lamp = cut.a;
    float radius = length(p);
    float hot = .0;
    float halo = .0;
    float arrival = smoothstep(.816,1.,dock);
    vec3 metal = vec3(.432,.59,.69);
    vec3 gold = vec3(1.,.71,.37);
    vec3 pearl = vec3(1.,.934,.779);
    vec3 surface = metal*coat.r + gold*coat.g + paint*coat.b + pearl*coat.a;
    brass = clamp(coat.g-.62*timber,.0,1.);
    cover = 1.;
    float rough = .51-.24*brass-.12*coat.b;
    vec3 glow = vec3(0.);
    if (top==1) {
        // Cut along the radial grain. The reef sets faceted glass instead,
        // the caldera uses ribbed copper shoes either side of the escutcheon.
        float arc = atan(p.x,p.y+.00001);
        vec2 saw = vec2(radius,arc*7.);
        float thread = texture(grain, saw*vec2(.42,1.24)).r-.52;
        float knots = texture(grain, saw*vec2(.24,.73)).g-.52;
        vec3 insert = stock*coat.g*clamp(1.+thread*1.21+knots*.64,.49,1.39);
        if (crest == 4.) {
            vec2 facets = fract(saw*vec2(1.37,1.819));
            float light = step(facets.x,facets.y);
            insert = stock*coat.g*(.72+.226*light+.16*abs(facets.x-facets.y));
            brass += .392*timber;
            rough -= .195*timber;
        } else if (crest == 5.) {
            float rib = abs(fract(arc*(200./PI))-.5);
            float ribbed = (1.-smoothstep(.0,.09,rib))*(1.-smoothstep(.04,.114,pixel));
            insert = stock*coat.g*(.918-.273*ribbed+.27*thread);
            brass += .407*timber;
            rough -= .135*timber;
        } else if (crest < 2.) {
            rough -= .17*timber;
        }
        surface = mix(surface,insert,timber);
        // The underbell receives light reflected from the four ports.
        float spindle = 1.-smoothstep(2.41,4.54,radius);
        glow += spindle*(.136*brass*gold+.074*surface);
        glow += (.074*trim+.021)*stripe(radius-2.162,.018,aa);
        vec2 nameplate = stamp(p);
        surface = mix(surface,pearl,nameplate.x);
        surface = mix(surface,gold,nameplate.y);
        glow += vec3(.21,.17,.117)*nameplate.x + vec3(.232,.123,.051)*nameplate.y;

        // Four inlaid seats for the antigravity filaments. Housings are
        // fixed, but the pools of light meet the pads only on final descent.
        vec2 seat = vec2(abs(p.x),abs(p.y-footprint.z))-footprint.xy;
        float r = length(seat);
        float port = freighter ? .744 : .505;
        float well = 1.-smoothstep(port+.142,port+.18,r);
        surface *= 1.-.55*well;
        float ring = stripe(r-port-.129,.019,aa);
        surface = mix(surface,gold,ring);
        float key = stripe(r-port-.046,.032,aa);
        surface = mix(surface,trim,key);
        float touchdown = smoothstep(.919,1.,dock);
        float landing = length(vec2(abs(p.x),abs(p.y-footprint.z-15.*(1.-dock)))-footprint.xy);
        float bounce = 1./(1.+landing*landing*2.3);
        float glint = max(.0,1.-abs(landing-port)*3.5);
        glow += vec3(.076,.843,.744)*touchdown*(.41*bounce+.19*glint+.34*key);

        // Keep the five ivory bars and unbroken honey return circle in
        // the host's exact lift frame, even on the square freighter.
        vec2 delta = p-lift;
        float entrance = length(delta);
        if (entrance < 1.097) {
            float pool = 1.-smoothstep(.998,1.076,entrance);
            float edge = stripe(entrance-.992,.018,aa);
            hot = stripe(entrance-.88,.036,aa);
            vec2 bar = vec2(delta.x,delta.y+.277*delta.x);
            float bay = clamp(round(bar.x/.14),-2.,2.);
            float bars = stripe(bar.x-bay*.14,.045,aa) *
                         stripe(bar.y,.54-.07*abs(bay),aa);
            // On Bison the starboard aft pool meets the edge of the
            // boarding bezel. Protect the entire honey circle at that seam.
            glow *= 1.-pool;
            surface = mix(surface,metal*.279,pool);
            surface = mix(surface,gold,edge);
            surface = mix(surface,pearl,bars);
            glow += vec3(1.,.84,.514)*(.38*bars+.16*edge);
            halo = max(.0,1.-abs(entrance-.88)*3.);
            brass = mix(brass,.27,pool);
            cut.rg = mix(cut.rg,vec2(.5),pool);
            lamp *= 1.-pool;
        }
        float shadow = silhouette(p-vec2(0.,15.*(1.-dock)));
        cover = 1.-.65*arrival*(1.-smoothstep(-2.05,1.70,shadow));
        vec2 slopes = (cut.rg-.5)*sign(p)*1.36+.05*grit+.04*scuff;
        vec3 local_normal = normalize(vec3(slopes.x,1.,slopes.y));
        NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(local_normal,0.)).xyz);
        // Soft reflection of the underside interrupts the sheen from the sky.
        vec3 ray = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
        float opening = silhouette(p+ray.xz*3.43/max(.127,ray.y));
        float canopy = 1.-arrival*(1.-smoothstep(-1.77,1.57,opening));
        float varnish = .044+.208*brass+.037*timber;
        float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
        float band = 1.-smoothstep(.0,.33,abs(ray.y-.166));
        sky = mix(vec3(.288,.549,.797),vec3(.874,.935,1.),band);
        sky *= (varnish+.316*fresnel)*(.153+.847*canopy);
        sky *= mix(vec3(1.),surface,brass);
        glow += vec3(1.,.544,.132)*(1.24*hot+.137*halo);
        glow += vec3(.475,.987,.888)*(.83*lamp);
        // Warm reflected lens seats below the mechanically raised leaves.
        float rim = 1.-smoothstep(.0,.64,abs(radius-8.527));
        if (rim>0.) {
            float bay = abs(fract(arc*(8./PI))-.5);
            float hood = (1.-smoothstep(.11,.262,bay))*rim*step(p.x,abs(p.y));
            glow += mix(vec3(.67,.33,.091),vec3(.047,.277,.253),dock)*hood*hood*.76;
        }
    } else {
        surface = vec3(.618,.347,.197);
        brass = .76;
        sky = vec3(.035,.044,.062);
    }
    surface *= 1.+scuff.x*.246+grit.x*.156;
    surface *= 1.-.175*smoothstep(.184,.351,scuff.y+.54*grit.y);
    ROUGHNESS = clamp(rough+.106*scuff.y+.084*grit.y,.235,.773);
    vec3 pigment = OUTPUT_IS_SRGB ? .865*surface : pow(max(surface,vec3(0.)),vec3(2.2));
    ALBEDO = pigment*cover;
    EMISSION = glow + pigment*cover*vec3(.106,.114,.126);
}

// The field uses its local sky light with reflection probes disabled.
// Hue and brightness of the broad horizon reflection follow the real key.
void light() {
    float nl = max(.0,dot(NORMAL,LIGHT));
    float gloss = 1.-ROUGHNESS;
    float power = 11.+182.*gloss*gloss*gloss;
    float spec = pow(max(.0,dot(NORMAL,normalize(VIEW+LIGHT))),power);
    vec3 tint = LIGHT_COLOR*ATTENUATION;
    DIFFUSE_LIGHT += tint*(nl*.232);
    SPECULAR_LIGHT += cover*tint*mix(vec3(.028),ALBEDO*.157,brass)*
                      spec*min(nl*3.,1.)*(power*.021);
    if (LIGHT_IS_DIRECTIONAL) {
        SPECULAR_LIGHT += tint*cover*sky*.256;
    }
}
