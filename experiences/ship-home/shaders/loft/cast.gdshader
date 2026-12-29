// SPDX-License-Identifier: GPL-3.0-or-later
// Loft opaque stream. The original Pier grain, baked contact and opal spill
// are independent of the ship's sun. No screen reads, glow or shadow passes.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D floor_shade : repeat_disable, filter_linear_mipmap;
uniform vec3 house;
uniform vec3 leaf;
uniform vec3 flag;
uniform vec3 runner;
uniform vec4 berth; // run, lock, pulse, door
uniform float busy;
uniform float service;
uniform float side;
varying vec3 point;
varying vec3 facing;
varying vec3 eye;
varying vec3 dye;
varying flat int finish;

void vertex() {
    finish = int(round(COLOR.a*255.));
    dye = COLOR.rgb;
    if (finish == 5) dye *= leaf;
    if (finish == 6) dye *= house;
    if (finish == 10) dye *= flag;
    // Two barometers on the window jambs follow approach and latch stroke.
    // At rest the pointers stay still even when the field clock advances.
    if (finish == 15) {
        float a = VERTEX.x < 0. ? (1.97-3.94*berth.x) : (1.97-3.94*berth.y);
        vec2 axis = vec2(sign(VERTEX.x)*3.888,2.044);
        mat2 rot = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        VERTEX.xy = axis+rot*(VERTEX.xy-axis);
        NORMAL.xy = rot*NORMAL.xy;
    }
    // The actual pressure equalisation opens the lift's two inspection
    // irises. A stamped vane can travel only 54 mm under its own collar.
    if (finish == 16) {
        VERTEX.xy += UV*(.012*berth.y+.042*berth.w);
    }
    if (finish == 19) dye *= mix(vec3(1.,.52,.16),vec3(.26,.99,.85),berth.y);
    // Brass kite traverses the same side of the meridian as the real ship.
    if (finish == 21) {
        float a = side*(1.-berth.x)*1.49;
        vec2 offset = VERTEX.zy-vec2(3.20,1.84);
        VERTEX.zy = vec2(3.20,1.84)+mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*offset;
        dye = runner;
    }
    point = VERTEX;
    facing = NORMAL;
    eye = -(transpose(mat3(MODELVIEW_MATRIX))*MODELVIEW_MATRIX[3].xyz);
    dye *= dye;
}

float line(float x,float half_width,float aa) {
    return 1.-smoothstep(max(.0,half_width-aa),half_width+aa,abs(x));
}

vec3 parquet(vec2 p,vec3 brush,vec3 wood,vec3 look) {
    // Two brass wire runs from the lift. The pair turns around a compass
    // in the deck and fans out into two short landing marks at either wing.
    vec2 r = p-vec2(0.,3.20);
    float a = min(.054,.52*max(fwidth(p.x),fwidth(p.y)));
    vec2 q = abs(r);
    float d = length(r);
    vec2 spacing = vec2(.321,1.67);
    vec2 uv = p;
    uv.y += .563*floor(p.x/spacing.x);
    vec2 seam = abs(fract(uv/spacing)-.5)*spacing;
    vec2 peg = seam-vec2(.044,.066);
    float dot_radius = length(peg);
    vec3 cedar = mix(vec3(.156,.060,.035),vec3(.319,.131,.051),clamp(wood.y+.58,0.,1.));
    cedar *= 1.+wood.y*.76+brush.z*.31+brush.r*.19;
    float plank = min(seam.x,seam.y);
    cedar *= 1.-.73*line(plank,.0053,a);
    cedar += vec3(.074,.033,.012)*line(plank-.011,.005,a);
    float fade = 1.-smoothstep(.012,.026,a);
    cedar *= 1.-.59*fade*line(dot_radius,.012,a);
    cedar += vec3(.399,.226,.064)*fade*line(dot_radius,.007,a);
    float groove = min(abs(q.x-.869),abs(q.y-.566)+max(q.x-3.42,0.));
    float edge = max(1.-smoothstep(.02,.061,groove),smoothstep(3.454,3.59,q.x));
    float ring = abs(d-.995);
    float rail = max(line(groove,.018,a),line(q.x-3.579,.021,a));
    vec3 color = mix(cedar,house*house*.28+.011,.85*edge);
    color = mix(color,vec3(.019,.049,.062),.93*(1.-smoothstep(.96,1.02,d)));
    rail *= smoothstep(.986,1.036,d);
    rail = max(rail,line(ring-.036,.011,a));
    rail = max(rail,line(d-.646,.014,a));
    // Nested wind rose. Four short teeth around the longer docking axis.
    vec2 u = abs(vec2(r.x+r.y,r.y-r.x)*.7071);
    float crosswise = min(q.x,q.y)*.862+max(q.x,q.y)*.155;
    float diagonal = min(u.x,u.y)*.736+max(u.x,u.y)*.197;
    float tooth = min(crosswise,diagonal);
    float rose = 1.-smoothstep(.121-a,.121+a,tooth);
    rail = max(rail,line(tooth-.121,.009,a));
    color = mix(color,flag*flag*.54,rose*(.58+.32*step(u.y,u.x)));
    float studs = min(abs(d-.834),.33*abs(fract(p.x/.298)-.5));
    float axis = max(line(q.x-.927,.011,a),line(q.y-.502,.012,a));
    axis *= (1.-smoothstep(.026,.045,studs))*smoothstep(1.04,1.22,d);
    vec3 brass = vec3(.81,.475,.149)*(1.07+.33*brush.z);
    color = mix(color,brass,max(rail,axis));
    // Broad reflection of the actual port, soft enough for small displays.
    vec2 aperture = p+vec2(.0,-.213)-look.xz*1.49/max(look.y,.24);
    float stripe = 1.-smoothstep(1.8,4.32,abs(aperture.x));
    float glint = 1.-smoothstep(.058,.57,abs(aperture.y+.52));
    float soft = 1.-smoothstep(1.18,4.41,abs(aperture.y+.63));
    // The reflected brass rail ends at the case. Two amber bands on the
    // far side of each bay line up with the long diffusers under the eaves.
    vec2 lamp = p-look.xz*3.2/max(look.y,.18);
    float pool = 1.-smoothstep(.087,.92,abs(abs(lamp.x)-3.76));
    pool *= 1.-smoothstep(.07,.819,abs(mod(lamp.y-.31,1.988)-.994));
    vec2 drop = vec2(max(0.,q.x-.857),max(.0,abs(p.y-1.246)-.497));
    float shadow = 1.-.436*(1.-smoothstep(.027,.617,length(drop)));
    float fall = smoothstep(.46,3.14,p.y);
    float amber = .519+berth.y*.292+berth.z*.37;
    color += vec3(.277,.119,.029)*pool*amber+vec3(.051,.023,.007)*rail;
    color += vec3(.081,.193,.31)*stripe*(soft*.51+glint*.46);
    return color*shadow*(1.-.26*fall);
}

void fragment() {
    vec3 n = normalize(facing);
    vec3 v = normalize(eye-point);
    float cos_v = clamp(abs(dot(n,v)),0.,1.);
    float rim = (1.-cos_v)*(1.-cos_v);
    vec3 warm = vec3(1.,.532,.201);
    vec3 glow = vec3(.201,.671,1.);
    vec3 lit;
    if (finish == 4 || finish == 11 || finish == 15 || finish == 19 || finish == 21) {
        float response = finish==21 ? berth.y*.55+berth.z : 0.;
        lit = dye*(finish==4 ? 1.48 : .887+.30*cos_v)+.041+response*.33;
        if (point.z<.58) lit *= .76+.22*berth.y+.29*berth.z;
    } else if (finish == 13) {
        float along = -side*point.x;
        float index = (along+3.59)*.136;
        float ready = step(index,berth.x)*busy;
        vec3 color = mix(vec3(1.,.38,.071),vec3(.119,1.,.645),berth.y);
        lit = color*(.076+ready*(.94+.36*berth.z)+.11*service);
    } else {
        vec3 brush = texture(grain,UV).rgb-.5;
        vec3 base = dye;
        float ao = UV2.x;
        float shine = .039;
        float metal = float(finish==1 || finish==8 || finish==16);
        if (finish == 12) {
            vec3 oil = texture(grain,point.xz*vec2(1.42,.275)).rgb-.5;
            base = parquet(point.xz,brush,oil,v);
            ao = texture(floor_shade,point.xz/vec2(10.,7.)+vec2(.5,0.)).r;
            shine = .084;
        } else if (finish == 0) {
            float grain_line = texture(grain,UV*vec2(.719,.45)).g-.5;
            base *= clamp(1.+brush.g*.801+brush.b*.282+grain_line*.452,.48,1.69);
            shine = .046;
        } else {
            base *= 1.+brush.b*.321+brush.r*.182;
            shine = .058+.31*metal;
        }
        // The warm roof and blue pressure light pull apart the major planes.
        float window = 1.-smoothstep(.39,6.9,point.z);
        float key = max(0.,dot(n,vec3(-.38,.76,-.526)));
        float wash = max(0.,dot(n,vec3(.494,.611,.599)));
        vec3 fill = vec3(.209,.203,.26)+vec3(.836,.677,.473)*(.162+.564*wash);
        fill += glow*(.181+.556*window)*(.169+key);
        fill *= 1.-.34*smoothstep(2.59,4.85,point.y);
        vec2 gap = vec2(abs(point.x)-3.86,point.y-3.11);
        vec2 lamp = vec2(gap.x,mod(point.z- .314,1.993)-1.);
        float halo = max(0.,1.-.47*(dot(lamp,lamp)+gap.y*gap.y));
        vec3 chart = (point-vec3(3.681,1.451,3.20))*vec3(.76,1.04,.873);
        float pool = max(0.,1.-dot(chart,chart)*.52);
        fill += warm*(halo*halo*.706+min(1.22,3.16*UV2.y)+.083*pool);
        fill += mix(vec3(.192,.735,1.),flag,.38)*pool*pool*.52;
        vec3 frame = vec3(1.027,.434,.153);
        vec3 gate = vec3(abs(point.x)-1.19,point.y-1.167,point.z-6.498);
        fill += vec3(.212,.991,.703)*(.36+.19*berth.w)/(1.+4.4*dot(gate,gate));
        if (point.z>5.83 && point.y<2.88) fill += frame*.181;
        // The castings sit within short pools of light. Keep a darker
        // line under the lip of the closed cabinets and on each foot.
        float skirt = max(smoothstep(3.32,4.07,abs(point.x)),smoothstep(5.93,6.51,point.z));
        float lip = 1.-smoothstep(.01,.344,abs(point.y-.717));
        float foot = 1.-smoothstep(.02,.342,point.y);
        fill *= 1.-skirt*(.194*lip+.29*foot);
        float under = 1.-smoothstep(.031,.592,abs(point.y-2.781));
        fill += warm*under*skirt*(.21+.113*berth.y);
        vec3 ray = reflect(-v,n);
        float strand = smoothstep(.795,.975,abs(ray.x)-.15*abs(ray.z));
        float strip = smoothstep(.848,.987,1.-abs(ray.y-.47+.14*ray.x));
        vec3 sheen = glow*(.078+.516*strand)+warm*(.103+.744*strip);
        sheen += vec3(.152,.256,.429)*smoothstep(.58,.958,-ray.z);
        float filament = smoothstep(.914,.991,1.-abs(ray.y+.19*ray.z-.165));
        sheen += metal*vec3(1.,.827,.49)*filament*(.47+brush.g*.401);
        sheen += warm*metal*berth.z*.08;
        lit = base*fill*(1.-.109*metal);
        lit += sheen*mix(vec3(1.),base,.664*metal)*(shine+rim*(.052+.327*metal));
        lit *= .114+.886*pow(clamp(ao,.041,1.),1.66);
        lit /= 1.+.667*max(vec3(0.),lit-.44);
    }
    ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(0.),lit)) : lit;
}
