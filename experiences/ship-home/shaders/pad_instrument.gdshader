// SPDX-License-Identifier: GPL-3.0-or-later
// Vertex alpha indexes an opaque finish in tools/pad/machinery.py.
// No scene reads, transparent passes, local lights or shadow maps.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D stamps : repeat_disable, filter_linear_mipmap;
uniform vec3 paint;
uniform vec3 trim;
uniform float crest;
uniform bool matched;
uniform float travel;
uniform float time;
uniform float dock;
varying vec3 point;
varying vec3 dye;
varying flat int finish;

void vertex() {
    finish = int(round(COLOR.a*255.));
    point = VERTEX;
    dye = COLOR.rgb;
    if (finish == 9 || finish == 11) {
        dye *= paint;
    } else if (finish == 10) {
        dye *= trim;
    }
    if (finish >= 11 && finish <= 13) {
        // Exact axis of the brass pin on each instance, in shoe coordinates.
        // Amber leaves are propped open during approach and settle on arrival.
        float angle = mix(.47,.106,smoothstep(.71,.995,dock));
        float s = sin(angle);
        float c = cos(angle);
        mat2 swivel = mat2(vec2(c,s),vec2(-s,c));
        VERTEX.yz = swivel*(VERTEX.yz-vec2(.038,.081))+vec2(.038,.081);
        NORMAL.yz = swivel*NORMAL.yz;
    }
}

float wire(vec2 p, vec2 a, vec2 b) {
    vec2 d = b-a;
    return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}

void fragment() {
    vec2 uv = vec2(point.x+.44*point.y,point.z-.78*point.y);
    vec4 flecks = texture(grain,uv*1.22);
    vec2 dirt = flecks.ba-.5;
    vec3 colour = dye;
    float metal = .08;
    float rough = .414;
    float buff = .087;
    float eye = clamp(dot(NORMAL,VIEW),.0,1.);
    float lip = pow(1.-eye,3.);
    vec3 ray = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
    float horizon = 1.-smoothstep(.02,.36,abs(ray.y-.19));
    float cloud = smoothstep(.0,.84,ray.y);
    vec3 sky = mix(vec3(.24,.143,.101),vec3(.17,.39,.64),cloud);
    sky += horizon*vec3(.438,.629,.691);
    vec3 signal_tint = matched ? vec3(.153,1.,.794) : vec3(1.,.537,.104);
    float pending = matched ? 1. : .88+.114*sin(time*3.03);
    float response = 1.+.49*travel;
    if (finish==0) {
        colour *= clamp(1.+1.67*(texture(grain, UV*vec2(.79,.56)).r-.53),.56,1.35);
        rough = .56;
    } else if (finish==1 || finish==13) {
        colour *= 1.+.388*dirt.x+.216*dirt.y;
        metal = .62;
        rough = .31+.11*dirt.x+.083*dirt.y;
        buff = .55;
    } else if (finish==15) {
        colour *= .68;
        buff = .64;
        rough = .196;
        metal = .18;
    } else {
        float rub = smoothstep(.174,.38,dirt.x+.62*dirt.y);
        colour *= 1.+.213*dirt.y+.132*dirt.x;
        rough += .138*dirt.y-.143*rub;
        buff += .164*rub;
    }
    vec3 pigment = OUTPUT_IS_SRGB ? colour*.866 : pow(max(vec3(0.),colour),vec3(2.2));
    vec3 glaze = sky*(buff+.218*lip)*mix(vec3(1.),colour,metal);
    ALBEDO = pigment;
    METALLIC = metal;
    ROUGHNESS = clamp(rough,.16,.79);
    SPECULAR = .398;
    EMISSION = pigment*vec3(.138,.146,.159)+glaze;
    // The tiny opal insert can collapse in a distant LOD. Let the
    // surrounding collar pick up its colour from across the landing.
    if (point.y > .995) {
        float collar = 1.-smoothstep(.032,.088,abs(point.y-1.088));
        float reach = smoothstep(4.1,11.,-VERTEX.z);
        EMISSION += signal_tint*pending*collar*reach*1.23;
    }
    if (finish == 4 || finish == 12) {
        ALBEDO = pigment*.082;
        vec3 light_tint = finish==12 ? mix(vec3(1.,.546,.167),dye,dock) : dye;
        EMISSION = light_tint*(.87+.463*eye);
        if (finish==12) {
            // Six bevelled opal windows. Their baffles merge into one
            // unbroken line as the ship climbs beyond resolving distance.
            float cell = (point.x+.2335)*(6./.467);
            float gap = abs(fract(cell)-.5);
            float pixel = fwidth(cell);
            float near_lens = 1.-smoothstep(.067,.243,pixel);
            float pane = 1.-smoothstep(.44-.5*pixel,.48+.5*pixel,gap);
            float edge = smoothstep(.316,.466,gap);
            bool upper = point.y>.062;
            float v = upper ? (point.z+.064)/.085 : (point.y-.046)/.028;
            float rim = smoothstep(.275,.475,abs(v));
            float streak = 1.-smoothstep(.0,.085,abs(v-.262));
            vec3 glass = light_tint*(1.22+.19*eye-.42*rim-.28*edge);
            glass += vec3(.39,.385,.35)*(.55*streak+.36*(1.-edge)*(1.-rim));
            vec3 rail = vec3(.251,.136,.046)+.21*sky;
            EMISSION = mix(EMISSION,mix(rail,glass,pane),near_lens);
        }
    } else if (finish==14 || finish==17) {
        ALBEDO = pigment*.042;
        float power = finish == 17 ? 1.22 : 1.04;
        EMISSION = signal_tint*dye*pending*response*power*(.503+.744*eye)+.294*glaze;
        if (finish==17) {
            float core = pow(eye,4.);
            EMISSION += vec3(.523,.434,.292)*core+vec3(.25,.384,.417)*horizon*eye;
        }
    } else if (finish==16) {
        vec2 p = vec2(UV.x,1.-UV.y);
        float edge = max(abs(p.x-.5),abs(p.y-.5));
        float seal = texture(stamps, (p+vec2(crest,2.))/vec2(8.,3.)).r;
        seal *= 1.-smoothstep(.476,.5,edge);
        ALBEDO = vec3(.052,.079,.104);
        EMISSION = mix(vec3(.019,.031,.046),vec3(1.,.773,.454),seal)+.062*sky;
        SPECULAR = .095;
    } else if (finish==18) {
        // An idle sample trace becomes a steady tick on the saved reading.
        vec2 p = UV;
        vec2 grid = abs(fract(p*vec2(10.,6.)+.5)-.5);
        float f = min(.098,max(fwidth(p.x),fwidth(p.y)));
        float trace;
        if (matched) {
            float key = min(wire(p,vec2(.251,.497),vec2(.427,.258)),
                            wire(p,vec2(.427,.258),vec2(.76,.76)));
            trace = 1.-smoothstep(.043,.06+f,key);
        } else {
            float wave = sin(p.x*13.+time*2.7)*(.132+.098*sin(time+.4*p.x))
                       + .049*sin(p.x*26.+time);
            trace = 1.-smoothstep(.022,.057+f,abs(p.y-.5-wave));
        }
        ALBEDO = vec3(.006,.016,.023);
        SPECULAR = .06;
        float marks = (1.-smoothstep(.012,.057,min(grid.x,grid.y)))*.084;
        EMISSION = signal_tint*(trace*response+marks+.034)+vec3(.01,.031,.058);
    }
}
