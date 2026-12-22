// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode vertex_lighting, diffuse_burley, specular_schlick_ggx;

// The coachbuilder exports sRGB thread colours and a material number per
// vertex, plus an accessibility / lamp spill pair ray-traced in each cabin.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D veneer : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool aquarium = false;
varying vec3 dye;
varying vec3 point;
varying flat int finish;

void vertex() {
    dye = pow(max(COLOR.rgb, vec3(0.)), vec3(2.2));
    finish = int(round(COLOR.a * 255.));
    point = VERTEX;
    if (aquarium && finish==5 && point.y<1.71) {
        // One current for both the stem and its individual leaves. The
        // hanging ivy lives outside the glass and stays fixed to its shelf.
        float weight = smoothstep(.823,1.68,point.y)*(1.-smoothstep(.293,.348,point.z));
        float sway = .011*sin(.61*TIME+point.x*3.4+point.y*4.1)+.004*cos(1.53*TIME+point.z*9.4);
        VERTEX.x += weight*sway;
    }
}

float thread(float distance, float half_width, float aa) {
    return 1. - smoothstep(half_width-aa, half_width+aa, abs(distance));
}

float cross_stitch(vec2 p, float aa) {
    float r = dot(abs(p),vec2(.11)) + min(abs(p.x),abs(p.y));
    return 1. - smoothstep(.013-aa,.013+aa,r);
}

float hem(vec2 uv) {
    // Gold embroidery. A sparse network of four-point stars and fine links.
    vec2 t = uv*vec2(2.,2.);
    float aa = clamp(length(fwidth(t))*.36,.002,.039);
    vec2 p = fract(t)-.5;
    float d = (abs(p.x)+abs(p.y)-.5)*.707;
    float link = thread(d,.003,aa);
    vec2 offset = vec2(abs(p.x),abs(p.y)) - vec2(.196,.304);
    float knots = cross_stitch(offset,aa);
    knots = max(knots, cross_stitch(vec2(abs(p.x),abs(p.y))-vec2(.37,.13),aa)*.71);
    knots = max(knots, cross_stitch(p*.65,aa));
    return max(.66*link,knots);
}

float plaid(vec2 uv) {
    vec2 p = abs(fract(uv*3.)-.5);
    vec2 aa = clamp(fwidth(uv)*1.4,vec2(.002),vec2(.19));
    vec2 ribbon = 1.-smoothstep(.112-aa,.112+aa,p);
    vec2 border = 1.-smoothstep(.029-aa,.029+aa,abs(p-.21));
    return .48*(ribbon.x+ribbon.y) + .29*(border.x+border.y);
}

float stocking_stitch(vec2 uv) {
    vec2 p = vec2(uv.x*49.,uv.y*119.);
    float fade = 1.-smoothstep(.36,1.24,length(fwidth(p)));
    float arc = abs(fract(p.x)-.5);
    float stitch = cos((p.y-arc)*6.283185);
    float ribs = cos(uv.x*94.248);
    float folded=cos(uv.y*55. + uv.x*19.);
    float raised=sin(uv.x*94.248+.45*folded);
    float braid=cos(uv.y*183.+raised*4.);
    float knit=(stitch*.21 + arc*.13)*fade + ribs*.146;
    return knit+.16*braid*smoothstep(.16,.86,raised);
}

void fragment() {
    vec2 patch = vec2(point.x+point.z*.43,point.y+point.z*.81);
    vec4 marks = texture(grain,patch*vec2(1.21,1.46));
    float age = marks.r-.48;
    float grazing = 1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
    float fresnel = grazing*grazing;
    vec3 base = dye;
    float relief = 0.;
    float rough = .71;
    float metal = 0.;
    float gloss = .008;
    if (finish==0) {
        vec3 wood = texture(veneer,UV*vec2(1.35,2.85)).rgb;
        float rings = dot(wood,vec3(.31,.51,.18));
        base *= clamp(.26 + rings*5.45 + age*.27,.38,1.67);
        rough = .528 + age*.21 - rings*.165;
        relief = rings*.48 - marks.a*.21;
        gloss = .047;
    } else if (finish==1) {
        float lines = texture(grain,UV*vec2(1.44,2.33)).g-.5;
        base *= 1.02 + lines*.38 + age*.17;
        base += .10*marks.a;
        rough = .318 + lines*.21 + age*.27;
        relief = .35*lines - marks.a*.37;
        metal = .72;
        gloss = .46;
    } else if (finish==2 || finish==8) {
        // Lacquer uses a sprayed undercoat. Glazed pots take a sharper glint.
        base *= .993 + age*.25 + (marks.b-.5)*.105;
        rough = (finish==2 ? .39 : .24) + age*.23;
        metal = finish==2 ? .16 : .02;
        gloss = finish==2 ? .052 : .088;
        relief = .085*age;
    } else if (finish==3 || finish==6 || finish==10) {
        float weave = texture(grain,patch*3.86).b-.5;
        base *= 1.01+.60*weave+.26*age;
        if (finish==3 && UV.x>15.) {
            float edge = abs(UV.x-16.5);
            float aa = clamp(fwidth(edge),.0005,.028);
            float band = thread(edge-.364,.013,aa)+thread(edge-.398,.004,aa);
            base = mix(base,vec3(.062,.117,.137),band*.91);
        } else if (finish==6) {
            float checkered = plaid(UV);
            base = mix(base*.58,vec3(.91,.72,.45),checkered*.67);
        }
        if (finish==10 && UV.x>3.) {
            float wool = stocking_stitch(UV);
            float binding=abs(UV.y-.945);
            float tick=thread(binding-.022,.004,.003)+thread(binding-.011,.002,.002);
            float check=thread(abs(UV.x-4.5)-.442,.004,.003);
            base = mix(base,vec3(.53,.405,.197),.51*(tick+check));
            base *= 1. + wool;
            relief += .87*wool;
        } else if (finish==10) {
            float stars = hem(UV);
            base = mix(base,vec3(.95,.54,.19),stars);
            relief += .23*stars;
        }
        relief += .45*weave;
        base += vec3(.059,.045,.029)*fresnel;
        rough = .871+.10*weave;
        gloss = .0021;
        RIM = .185;
        RIM_TINT = .36;
    } else if (finish==5) {
        float rib = abs(UV.x-.5);
        float veins = abs(fract(8.*UV.y-3.*rib)-.5);
        float midrib = 1.-smoothstep(.011,.036,rib);
        float fine = 1.-smoothstep(.018,.11,veins);
        float fade = 1.-smoothstep(.018,.089,length(fwidth(UV)));
        base *= 1.+age*.37+fade*(.68*midrib+.30*fine);
        if (aquarium && point.z<.352)base*=vec3(.90,1.16,.82);
        rough = .435 + .22*age;
        gloss = .051;
        BACKLIGHT = base*.45;
    }
    vec2 gradient = vec2(-dFdx(relief),dFdy(relief));
    NORMAL = normalize(NORMAL + vec3(clamp(gradient,vec2(-.19),vec2(.19)),0.));
    vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float access = pow(clamp(UV2.x,.055,1.),1.24);
    vec3 bounce = vec3(.153,.123,.107) + vec3(.115,.139,.195)*max(0.,n.y);
    vec3 lamp = vec3(1.,.512,.216)*min(1.58,UV2.y*3.82);
    if (aquarium && point.y<1.719) {
        vec2 p = point.xy + vec2(.47,-.86)*point.z;
        vec2 a = vec2(.46,-.69)*TIME;
        vec2 q = p*vec2(24.,32.) + 2.1*cos(p.yx*7.5+a) + cos(p.xy*13.4-a.yx);
        q += .84*cos(p.xy*21.1+p.yx*11.7-a);
        float net = abs(cos(q.x) + .81*sin(q.y));
        float ray = 1.-smoothstep(.021,.24+fwidth(net)*.44,net);
        if (point.y>.736 && point.z<.352) {
            lamp = vec3(.214,.654,.769)*(.63+ray*.67);
            bounce = vec3(.071,.129,.165);
        } else if (point.y<.798 && point.z>.31) {
            float k = .5+.5*sin(6.14*p.x+3.3*p.y+sin(a.x));
            lamp += vec3(.027,.36,.419)*ray*k;
        }
    }
    // Approximate the long overhead strips in the hand-polished brass.
    float ribbon = 1.-smoothstep(.02,.12+rough*.46,abs(reflected.y-.54));
    float bright = 1.-smoothstep(.018,.094+rough*.17,abs(reflected.y+.14));
    vec3 spec = mix(vec3(.12,.18,.24),vec3(1.02,.86,.68),ribbon);
    spec += bright*vec3(.75,.89,1.08);
    spec *= mix(vec3(1.),base,metal)*gloss*(.48+fresnel);
    ALBEDO = base*access;
    EMISSION = ((bounce+lamp)*base+spec)*access;
    ROUGHNESS = clamp(rough,.17,.97);
    METALLIC = metal;
    SPECULAR = finish==0 ? .19 : .42;
    if (finish==1 && UV.x>15.) {
        // Dark silvering on the wardrobe's convex inset. Reflected strips
        // travel with the viewer, leaving the centre clear during fitting.
        float band = reflected.y - point.x*.57 + point.y*.21;
        float glint = .14*thread(band-.48,.062,.048)+.056*thread(band-.61,.006,.01);
        ALBEDO = base*.49;
        ROUGHNESS = .18;
        METALLIC = .26;
        EMISSION = vec3(.016,.054,.062)*(.33+.53*band) + glint*vec3(.61,.84,1.);
    }
    if (finish==4 || finish==11) {
        vec3 lamp_color = dye*(finish==4 ? 1.41 : .85);
        EMISSION = lamp_color*(1.04-.29*fresnel);
        ALBEDO = base*.094;
    }
}
