// SPDX-License-Identifier: GPL-3.0-or-later
// Lantern vertex layout. UV2 stores baked visibility and lamp spill. Project
// the painted glass onto the parquet once at bake time, even on Low.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D parquet : repeat_disable, filter_linear;
uniform sampler2D benches : repeat_disable, filter_linear;
uniform float tray_z = -1.951;
uniform mat4 from_world;
uniform vec3 trim;
uniform vec3 trade;
uniform vec3 sky;
uniform vec3 hill;
uniform float day = 1.;
uniform float reply;
uniform float flame = -1.;
uniform vec3 feet;
varying vec3 dye;
varying vec3 point;
varying vec3 facing;
varying flat int finish;

void vertex() {
    mat4 pose = from_world * MODEL_MATRIX;
    point = (pose * vec4(VERTEX, 1.)).xyz;
    facing = mat3(pose) * NORMAL;
    finish = int(round(COLOR.a * 255.));
    dye = COLOR.rgb;
    if (finish == 6) dye *= trim;
    if (finish == 10) dye *= trade;
    if (flame >= 0. && finish == 4 && point.x < -1.73 && point.z < -3.07) {
        float h = max(0., point.y-.913);
        float sway = sin(flame*6.6 + point.x*13.);
        VERTEX.x += h*h*(.19*sway+.096);
        VERTEX.y += h*(.17*cos(flame*8.+point.x*31.)+.17*sway);
        dye.gb *= vec2(1.04-.38*h+.079*sway,.68);
    }
    dye *= dye;
}

// Frosted landscape in the glass. Keep the island's own horizon colours
// in the panes even below the shore and when the pilot turns at the door.
vec3 pane(vec3 p, vec3 n, vec3 v) {
    vec2 uv = vec2(abs(n.x) > .5 ? p.z : p.x, p.y);
    if (p.z < -4.) uv.y -= .47;
    uv -= v.xy * .093;
    float ripple = texture(grain, uv*.24).b - .5;
    float phase = dot(hill, vec3(8.2,-6.5,2.5));
    float ridge = .143*sin(uv.x*4.2+phase) + .124*sin(uv.x*8.2-phase) + .043*ripple;
    ridge += .051*sin(uv.x*17.2+phase);
    float y = uv.y - 1.44;
    vec3 cloud = mix(vec3(1.,.689,.346),sky*vec3(.50,.77,.96),smoothstep(-.11,.77,y));
    cloud += vec3(.211,.192,.144) * smoothstep(.057,.25,ripple+.081*y);
    vec3 night = mix(vec3(.16,.37,.56),vec3(.047,.089,.29),smoothstep(-.1,.92,y));
    vec3 c = mix(night, cloud, day);
    vec2 d = vec2(uv.x+.361, y-.429);
    float moon = (p.z < -4. ? 1. : 0.) * (1.-smoothstep(.119,.133,length(d)));
    c += mix(vec3(.68,.87,.94),vec3(.39,.22,.097),day) * moon;
    // Pin lights in the upper glass fade with the same sky as the field.
    vec2 cell = uv*10.;
    float seed = fract(41.57*sin(dot(floor(cell),vec2(13.52,29.13))));
    float spark = 1.-smoothstep(.035,.135,length(fract(cell)-.5));
    c += (1.-day)*spark*step(.92,seed)*smoothstep(.11,.46,y);
    c = mix(mix(vec3(.029,.092,.134),hill*hill,day)*.623 + .127*c, c,
            smoothstep(ridge-.076, ridge+.013, y));
    c *= .748 + .252*smoothstep(-.45,-.18,y) + .13*ripple;
    float sweep = .193*sin(uv.x*2.76+.52-phase) + .11*sin(uv.x*6.8+phase) + .07*ripple;
    float bank = .93*smoothstep(sweep-.26,sweep-.222,y);
    return mix(mix(vec3(.015,.04,.092),hill*hill*.387,day),c,bank);
}

void fragment() {
    vec3 n = normalize(facing);
    vec3 eye = (from_world * vec4(CAMERA_POSITION_WORLD, 1.)).xyz;
    vec3 v = normalize(eye-point);
    vec3 base = dye;
    vec3 lit;
    if (finish == 12) {
        // Coloured crown glass, glazed roof tiles and high clerestories.
        // The moving sky and daylight are the workshop's existing ones.
        vec2 glass_uv = vec2(point.x + point.z*.31,point.y-point.z*.66);
        float ripple = texture(grain,glass_uv*.37).b-.5;
        float glint = 1.-abs(dot(n,v));
        vec3 vault = mix(vec3(.116,.22,.46),vec3(1.01,.98,.855)+.24*sky,day);
        lit = dye*vault*(1.+.32*ripple)+(.026+.108*glint*glint)*sky;
    } else if (finish == 9) {
        lit = dot(dye,dye)>2.82 ? pane(point, n, v) : dye;
    } else if (finish == 4 || finish == 11) {
        float response = 1. - smoothstep(.245,.72,length(point-vec3(-.329,.78,-1.586)));
        lit = dye * (finish == 4 ? 1.46 : 1.01) + .066;
        lit += .34*response*reply;
    } else {
        vec3 brush = texture(grain, UV).rgb - .5;
        float rim = 1.-clamp(abs(dot(v,n)),0.,1.);
        rim *= rim;
        float metal = float(finish == 1);
        float shine = .033;
        if (finish == 0) {
            float rings = texture(grain, UV * vec2(.81,.54)).g-.5;
            base *= clamp(1.+brush.g*.91+brush.b*.37+rings*.56,.49,1.53);
        } else if (finish == 1 || finish == 2 || finish == 8) {
            base *= 1.+brush.b*.28+brush.r*.17;
            shine = .094+metal*.29;
        } else {
            base *= 1.+brush.b*.33+brush.g*.21;
            shine = .017;
        }
        vec3 warm = vec3(1.,.552,.221);
        vec3 blue = mix(vec3(.292,.518,1.),sky,day*.58);
        vec3 air = mix(vec3(.071,.089,.159),vec3(.219,.227,.304),day);
        float key = max(.0,dot(n,vec3(.288,.704,.647)));
        float window = max(.0,dot(n,vec3(-.828,.475,-.296)));
        vec3 fill = air + vec3(.99,.783,.516)*(.119+.422*key)*(.58+.42*day);
        fill += blue * (.138+.764*day) * (window+.23*max(n.y,0.));
        float contact = UV2.x;
        float spill = UV2.y;
        if (point.y < .038 && n.y > .72) {
            vec4 tile = texture(parquet, point.xz*.1+.5);
            contact = tile.r;
            spill = tile.g*tile.g;
            fill *= .562;
            fill += vec3(1.,.843,.526) * (1.026*day*tile.b);
            fill += blue*(.22+.38*day)*tile.a;
            vec3 gap = (point-feet)*vec3(1.,1.6,1.);
            contact *= .49+.51*smoothstep(.012,.286,dot(gap,gap));
        }
        // Same texel centres as benches() in light.cpp. Keep this off the
        // goods themselves, the hanging tools and the bevels of the counter.
        if (n.y > .92 && abs(point.y-.467)<.007 && abs(abs(point.x)-2.388)<1.21 && abs(point.z+2.921)<1.1) {
            vec2 bay = vec2(point.x-sign(point.x)*2.388,point.z+2.921);
            vec2 uv = bay/vec2(5.12,3.2)+vec2(point.x<0. ? .25:.75,.35);
            contact = texture(benches, uv).r;
        }
        if (n.y > .92 && abs(point.y-.686)<.009 && abs(point.x)<1.3 && abs(point.z+1.749)<.407) {
            vec2 uv = (point.xz+vec2(0.,1.749))/vec2(2.688,3.2)+vec2(.5,.85);
            contact = texture(benches, uv).r;
            vec2 edge = max(vec2(0.),abs(point.xz-vec2(.426,tray_z))-vec2(.184,.114));
            contact *= .45+.55*smoothstep(.001,.063,length(edge));
        }
        if (point.z < -3.5 && abs(point.y-.8665)<.002 && n.y > .98) {
            vec2 pot = (point.xz-vec2(-.781,-3.784))*vec2(1.,1.81);
            contact *= .25+.75*smoothstep(.22,.448,length(pot));
        }
        vec3 bell = (point-vec3(-.329,.849,-1.586))*vec3(1.51,2.4,1.86);
        fill += vec3(.18,.91,.76)*reply*max(0.,1.-dot(bell,bell));
        float eave = 1.-smoothstep(1.85,3.71,point.y);
        vec2 ledge = vec2(3.75,4.2)-abs(point.xz);
        float corner = smoothstep(-.1,.814,min(ledge.x,ledge.y));
        fill *= (.648+.352*eave)*(.693+.307*corner);
        vec2 lamp = vec2(abs(point.x)-1.12,point.z+1.51);
        float pool = max(0.,1.-.34*dot(lamp,lamp));
        fill += warm*(min(1.49,3.16*spill)+.34*pool*pool);
        if (finish == 7 && corner < .5) base *= mix(vec3(1.),sky,.38);
        vec3 ray = reflect(-v,n);
        float strip = smoothstep(.72,.954,abs(ray.x)-.155*abs(ray.y));
        float band = smoothstep(.846,.989,1.-abs(ray.y+.158*ray.x-.43));
        vec3 gloss = blue*(.108+.559*strip) + warm*(.15+.598*band);
        fill *= mix(vec3(.711,.736,.882),vec3(1.),day);
        lit = base*fill*(1.-.106*metal);
        lit += gloss*mix(vec3(1.),base,.744*metal)*(shine+(.06+.373*metal)*rim);
        lit *= .154+.846*pow(clamp(contact,.04,1.),1.46);
        lit /= 1.+.693*max(vec3(0.),lit-.44);
    }
    ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(lit,vec3(0.))) : lit;
}
