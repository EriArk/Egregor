// SPDX-License-Identifier: GPL-3.0-or-later
// Echo Orchard — sea-polished timber, enamel, woven sailcloth and orchard plants.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D material_field : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D contact_field : repeat_disable, filter_linear;
uniform int finish;
uniform bool cooperative = false;
uniform float breeze = 1.0;
// Offset from the foot to the projected crown in wharf space, strength in z.
uniform vec3 canopy = vec3(0.0);
uniform float lamp_power = 3.8;
varying vec3 base;
varying vec3 point;

void vertex(){
    base = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
    point = VERTEX;
    int tag=int(round(COLOR.a*255.));
    if (tag>=250 && tag<255 && finish!=8) {
        // Wind follows the cloth in the same direction as the apple canopy.
        float phase=float(tag-250);
        float height=max(0.,(tag==250 ? 2.673 : (tag<=252 ? 2.807 : 2.708))-point.y);
        float gust=sin(TIME*1.29+phase*1.17)+.33*sin(TIME*2.13+phase*.49);
        float turn=sin(TIME*1.92-phase*.743);
        float amp=tag==250 ? .047 : (tag<=252 ? .061 : .033);
        vec2 drift=vec2(gust,.57*turn)*amp*breeze;
        if(tag==251 || tag==252) {
            drift.y += .038*sin(point.x*5.1+TIME*2.23)*smoothstep(.17,.9,height);
        }
        VERTEX += height*vec3(drift.x,.5*dot(drift,drift),drift.y);
    } else if ((finish == 3 || finish == 5) && COLOR.a < 0.98) {
        // Independent gust and flutter phases, tethered at seams and roots.
        float gust = sin(TIME * 1.53 + point.x*.94 - point.z*.57);
        float flick = sin(TIME * 3.31 + point.x*2.41 + point.y*1.88);
        float flex = COLOR.a * COLOR.a * breeze;
        if (finish == 3) {
            VERTEX.z += (.033*gust+.011*flick)*flex;
            VERTEX.x += .011*gust*flex;
            VERTEX.y += .009*flick*flex;
        } else {
            VERTEX.x += (.037*gust+.010*flick)*flex;
            VERTEX.z += .021*flick*flex;
            VERTEX.y += .008*gust*flex;
        }
    }
}

// Surface gradients stay matched to the procedural UVs on curved bevels, too.
vec3 surface_gradient(vec3 n, vec3 p, vec2 slope){
    vec3 x = dFdx(p), y = dFdy(p);
    vec3 u = cross(y,n), v = cross(n,x);
    float det = dot(x,u);
    vec3 gradient = (u*slope.x + v*slope.y)*sign(det)/max(abs(det), 1.e-10);
    return normalize(n - gradient);
}

// Central differences retain the little specular streaks on the pier without
// a coarse 2x2 pixel derivative pattern when seen at grazing angles.
vec2 grain_slope(vec2 uv) {
    const vec2 dx=vec2(1./1024.,0.);
    float a=texture(material_field,uv+dx.xy).g-texture(material_field,uv-dx.xy).g;
    float b=texture(material_field,uv+dx.yx).g-texture(material_field,uv-dx.yx).g;
    return vec2(a,b)*512.;
}

// Worktops at four heights share a narrow atlas next to the boardwalk.
float contact(vec3 p){
    vec2 texel = (p.xz+vec2(14.0,21.0))*80.0;
    float delta = abs(p.y);
    float spread=.11;
    if(cooperative) {
        texel = vec2(1280.,1536.) + (p.xz+vec2(14.3,4.))*42.;
    } else if(p.y>.806 && p.y<1.39 && p.x< -5.35) {
        if(p.z < -13.27 && p.z > -18.13) {
            texel = vec2(1280.0,0.) + (p.xz+vec2(12.62,18.19))*100.0;
            delta = abs(p.y-.865);
            spread = .064;
        } else if(p.z > -12.16 && p.z < -9.64 && p.x> -10.35 && p.x< -6.66) {
            texel = vec2(1280.,512.)+(p.xz+vec2(10.48,12.22))*190.;
            delta = abs(p.y-.97);
            if(p.y>1.122) {
                texel.y += 512.;
                delta=abs(p.y-1.175);
            }
            spread=.054;
        }
    }
    if(delta >= spread) return 1.;
    float weight=1.-smoothstep(.013,spread,delta);
    return textureLod(contact_field,texel/2048.,0.).r*weight+(1.-weight);
}

void fragment(){
    vec4 s = texture(material_field,UV);
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    vec3 col = base;
    float rough=.68;
    float metal=.0;
    float h=.0;
    vec2 slope=vec2(0.);
    float wetness=0.;
    float ink=s.b-.5;
    float grit=s.a-.5;
    float lip = 0.;
    vec2 patina = vec2(0.);
    if(finish==1 || finish==2) {
        float curvature = length(fwidth(normalize(n))) / max(.00032,length(fwidth(VERTEX)));
        lip = smoothstep(6.,54.,curvature);
        vec2 agedUV = vec2(point.x*.81+point.y*.37,point.z*.59+point.y*.86);
        patina = texture(material_field, agedUV*.68).ba;
    }
    if(finish == 0){ // cedar / cherry / tea-stained oak
        vec4 rings = texture(material_field, UV*vec2(.69,.48));
        float grain = (s.r-.53)*1.41 + (rings.r-.53)*1.21 + ink*.21;
        float charred = smoothstep(.65,.87,1.0-rings.r*.83-s.r*.17);
        float dark_oil = smoothstep(.48,.79, 1.0-rings.b*.52-s.b*.48);
        float scratches = smoothstep(.70,.83,s.g*.28+rings.r*.41+s.r*.31);
        col *= clamp(1.0 + grain, .31, 1.41);
        col *= 1.0-.33*charred;
        rough = .506 + .24*ink - .31*(s.r-.53);
        if (point.y < .025) {
            float water_line = 1.0-smoothstep(-.44,-.29,point.y+ink*.08);
            col *= (.695-.245*dark_oil-.44*water_line);
            col *= vec3(.887,.928,.961);
            col += scratches*vec3(.126,.087,.043);
            // Tide spray dries in islands. The wet edges creep into fine
            // grain first, leaving a ridge of oil where the sun catches it.
            vec2 sprayUV = point.xz*vec2(.131,.217);
            float tide = texture(material_field,sprayUV).b;
            float beads = texture(material_field,sprayUV*vec2(.37,.52)+vec2(.11,.43)).b;
            float patch = .51*beads+.34*tide+.15*rings.b-.107*grain;
            wetness = smoothstep(.565,.719,patch);
            wetness = max(wetness,water_line);
            col *= 1.0-wetness*.22;
            rough = mix(clamp(.517 + .22*ink + .13*grit-.08*dark_oil,.33,.62),
                        .185+.062*grit,wetness);
            CLEARCOAT = .73*wetness;
            CLEARCOAT_ROUGHNESS = .19+.22*ink;
        }
        #if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
        vec2 orientation=vec2(.69,.48);
        vec2 grain_normal = .0044*grain_slope(UV)+.0022*orientation*grain_slope(UV*orientation);
        slope = vec2(dot(grain_normal,dFdx(UV)),dot(grain_normal,dFdy(UV))) * (1.0-wetness*.29);
        #else
        // Reuse the two filtered height samples on the handheld renderer.
        float fibre_height = (.0044*s.g + .0022*rings.g) * (1.-wetness*.29);
        slope = vec2(dFdx(fibre_height), dFdy(fibre_height));
        #endif
    } else if(finish == 1){ // cold bronze, spun brass and polished bolts
        vec2 f = texture(material_field,UV*vec2(2.7,.62)).ba;
        float tarnish = 1.0-smoothstep(.08,.28,f.x+.12*f.y);
        float rubbed = smoothstep(.582,.873,patina.x+.22*grit)*lip;
        float spots = smoothstep(.711,.841,patina.y+.19*ink+.088*lip);
        col *= 1.0+.14*grit+.15*ink+.53*rubbed;
        col = mix(col,vec3(.06,.115,.10),.42*tarnish);
        col = mix(col,vec3(.106,.08,.042),spots*.76);
        rough = clamp(.337 + .162*ink + .113*grit + .19*tarnish + .19*spots-.146*rubbed,.225,.64);
        metal = .78-.42*tarnish;
        h=.00045*grit+.00019*ink-.000286*spots;
    } else if(finish == 2){ // enamel, bare metal visible at tiny chips
        float chip = patina.y*.68+s.a*.32+.17*(patina.x-.5)+.083*lip;
        float worn = smoothstep(.808,.876,chip);
        float rim = smoothstep(.764,.849,chip)-worn;
        col*=1.0+.134*ink+.067*grit;
        col += vec3(.148,.116,.091)*rim;
        col = mix(col, vec3(.21,.117,.047), worn*.83);
        rough = .36 + .12*grit + .13*ink;
        metal = .135+.44*worn;
        h = .00031*(grit+ink-worn);
    } else if(finish == 3){ // cloth
        col *= 1.0 + .095*ink + .18*grit;
        h = .00048*s.a+.00022*s.g;
        rough = .86;
        BACKLIGHT=col*.29;
    } else if(finish == 4){ // opal lantern housings
        float pane = clamp(dot(normalize(n),normalize(VIEW)),0.,1.);
        float focus = smoothstep(.19,.956,pane);
        EMISSION = col * lamp_power * (.49+.64*focus+.07*ink);
        rough = .193;
    } else if(finish == 5){
        float centre = abs(fract(UV.y)-.5);
        float vein = 1.0-smoothstep(.006,.015+fwidth(centre),centre);
        float phase=UV.x*6.73-centre*.92;
        float branch=1.0-smoothstep(.02,.055,abs(fract(phase)-.5));
        branch*=(1.0-smoothstep(.08,.38,fwidth(phase)))*(1.0-1.6*centre);
        if(UV.y>1.5) {
            float streak=.5+.5*sin(UV.y*29.74+1.21*ink+UV.x*1.174);
            col*= 1.0+.084*streak+.14*ink;
            h=.00032*grit+.00023*streak;
            rough=.62;
            BACKLIGHT=col*.67;
            EMISSION=col*.136;
        } else {
            col*=vec3(1.15,1.12,.94) * (1.0+.26*vein+.187*branch+.154*ink);
            h=.00039*s.a+.00078*vein+.00036*branch;
            rough=.54+.14*grit;
            BACKLIGHT=col*vec3(.87,.73,.39);
            EMISSION=col*vec3(.088,.116,.044);
        }
    } else if(finish == 6){ // twisted hawser
        float angle = 6.283185*(UV.y*3.0-UV.x*13.0);
        float filter_width = 1.0-smoothstep(1.5,4.5,fwidth(angle));
        float strand = (0.5 + 0.5*cos(angle));
        float wrap = (.5-sqrt(strand)) * filter_width;
        col *= .98 - .47*wrap + .2*grit + .1*ink;
        rough = .83;
        h = -.0038*wrap+.00054*grit;
    } else if(finish == 8) {  // flecked terracotta with hand-daubed borders
        float theta=UV.y*6.283185;
        float level=UV.x+.006*sin(3.*theta+4.*COLOR.a)+.003*grit;
        float turns=sin(level*154.0+1.1*sin(2.*theta)+ink*.62);
        float stripe=1.-smoothstep(.009,.019,abs(level-.596));
        float wave=1.-smoothstep(.008,.021,abs(level-.484-.051*cos(theta*12.)));
        vec2 brush=vec2(fract(UV.y*12.+.5)-.5,(level-.419)*4.);
        float dots=1.-smoothstep(.094,.14,length(brush));
        float paint=max(stripe,max(wave,dots)*smoothstep(.26,.33,COLOR.a));
        float glaze=1.-smoothstep(.795,.934,s.a+.2*ink);
        float spot=smoothstep(.753,.817,s.a+.205*ink);
        col*= (1.+.176*ink+.092*grit+.023*turns);
        col=mix(col,vec3(.70,.404,.143),paint*glaze*.79);
        col*=1.-spot*.43;
        h=.00046*grit+.00064*ink+.00022*turns;
        rough=.658+.136*grit-.149*paint;
    } else {
        rough = .68+.2*ink;
        h = .00024*grit;
        col *= 1.+.085*ink+.064*grit;
    }
    if(finish!=0) slope=vec2(dFdx(h),dFdy(h));
    NORMAL = surface_gradient(n,VERTEX,slope);
    float shade = contact(point);
    // A broad penumbra and moving gaps in the crown. Still works when
    // small leaves drop out of the handheld's directional shadow cascade.
    if(finish==0 && !cooperative && canopy.z>.001 && point.y<1.1){
        vec2 q=point.xz+vec2(7.52,8.66)-canopy.xy*(1.-point.y*.21);
        vec2 sway=.047*vec2(sin(TIME*.8+q.x),sin(TIME*1.09+q.y));
        vec2 leaves=texture(material_field,(q+sway)*.14).ba;
        float sunspots=texture(material_field,(q+sway.yx)*.045+vec2(.64,.14)).b;
        float light=smoothstep(.39,.62,.41*leaves.x+.33*leaves.y+.26*sunspots);
        float penumbra=1.-smoothstep(.46,1.16,length(q*vec2(.19,.23))+.36*(sunspots-.5));
        col*=1.-canopy.z*penumbra*(.68-.64*light)*vec3(.92,.86,.68);
    }
    ALBEDO = col*mix(.34,1.,shade);
    AO = mix(.52,1.,shade);
    SPECULAR = (.50+.35*wetness)*mix(.28,1.,shade);
    METALLIC = metal;
    ROUGHNESS = clamp(rough, .15,.98);
}
