// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode vertex_lighting, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D loose : filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;
uniform int light_detail = 1;
uniform float pilot_dim = 0.;
uniform float tank_gain = 1.;
uniform vec2 fixture_gain = vec2(1.);
varying flat int finish;
varying vec3 colour;
varying vec3 deck_p;
varying vec2 patina;

void vertex(){
    colour=pow(max(vec3(.0),COLOR.rgb),vec3(2.2));
    finish=int(round(COLOR.a*255.));
    deck_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    patina=vec2(VERTEX.x+.54*VERTEX.y,VERTEX.z+.72*VERTEX.y);
}

// Approximate the broad shapes reflected in polished rims. Lights in the
// ceiling are interrupted by the frames, the cold panorama by its sill.
vec3 room(vec3 ray,vec3 p,float rough) {
    vec2 wall=ray.xz+p.xz*.119;
    float k=ray.y+.105*(p.y-1.48);
    float blur=.029+rough*rough*.25;
    float stripe=1.-smoothstep(0.,blur*2.,abs(k-.23));
    float arch=1.-smoothstep(.0,.063+blur,abs(k-.66));
    float bow=1.-smoothstep(-.84,-.45,wall.y);
    float spots=.21+.79*smoothstep(.11,.59,cos((wall.x-wall.y*.67)*16.2));
    vec3 bounce=mix(vec3(.144,.069,.039),vec3(.079,.134,.16),smoothstep(-.46,.32,k));
    bounce+=vec3(.32,.75,.99)*bow*(1.-smoothstep(.12,.35,abs(k)));
    bounce+=vec3(1.68,1.26,.79)*(stripe*spots+arch*.35)*fixture_gain.y;
    vec3 origin=vec3(0.,1.47,1.7);
    float wall_dist=(6.-length(p.xz-vec2(0.,.60))*.44);
    float horizontal=abs(ray.y)>.001 ? ((ray.y>0.?2.74:.02)-p.y)/ray.y : 9.;
    vec3 probe=normalize(p-origin+ray*clamp(min(wall_dist,horizontal),.12,9.));
    vec2 at=vec2(atan(probe.z,probe.x+.00001)*.159155,asin(clamp(probe.y,-1.,1.))*.31831)+.5;
    vec3 room_colour=textureLod(panorama,at,1.4+4.7*rough).rgb;
    return .53*bounce+room_colour*room_colour*12.8*fixture_gain.y;
}

// Vertex lighting keeps the live spot and directional keys. A small
// angular lobe restores the sharp moving glints between the vertices.
float glint(vec3 ray,vec3 delta,float rough) {
    float d=dot(delta,delta)+.0001;
    vec3 offset=ray-delta*inversesqrt(d);
    float width=.039+rough*rough*.93;
    float k=1.+dot(offset,offset)/(width*width);
    return (1.-smoothstep(7.,18.,d))/((.68+.49*d)*k*k);
}

void fragment(){
    vec3 n=normalize(NORMAL);
    vec3 wn=mat3(INV_VIEW_MATRIX)*n;
    vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float facing=abs(dot(n,VIEW));
    float edge=pow(max(0.,1.-facing),4.);
    float occ=pow(clamp(UV2.x,.064,1.),1.36);
    // The rug receives the same four chair-foot shadows as the planks.
    if(finish==3 && deck_p.y<.046 && wn.y>.4){
        vec2 uv=deck_p.xz/16.+.5;
        occ*=(1.-.78*textureLod(loose,uv,.26).r)*(1.-.64*textureLod(loose,uv,2.89).r);
    }
    float warm=UV2.y;
    vec3 dye=colour;
    vec4 clouds=texture(grain,patina*.86)-.5;
    vec2 fine=texture(grain,patina*5.83).ab-.5;
    float rough=.55;
    float gloss=.022;
    float metal=0.;
    if(finish==0) {
        vec2 figure=texture(grain,UV*vec2(.62,.76)).rg-.5;
        vec2 ribbon=texture(grain,UV*vec2(1.92,.85)).rg-.5;
        dye*=clamp(1.+figure.x*1.46+ribbon.x*1.47,.32,1.56);
        rough=.373+ribbon.y*.13;
        gloss=.062;
    }else if(finish==1){
        dye*=.96+.36*clouds.a+.27*fine.x;
        metal=.78;
        rough=.278+clouds.b*.27+fine.x*.13;
        gloss=.49;
    }else if(finish==2 || finish==8){
        dye*=.984+clouds.a*.24+fine.x*.092;
        rough=.363+clouds.b*.22+fine.y*.09;
        gloss=.051;
        metal=finish==2 ? .136 : .02;
        if(light_detail>0){
            float lip=smoothstep(5.,50.,length(fwidth(n))/max(.0002,length(fwidth(VERTEX))));
            float worn=lip*smoothstep(.218,.464,clouds.a+fine.y*.36);
            dye=mix(dye,vec3(.26,.179,.091),worn*.66);
            metal+=worn*.44;
        }
    }else if(finish==3 || finish==6){
        vec2 weave=UV*vec2(460.,315.);
        float pattern=cos(weave.x)*cos(weave.y);
        dye*=1.+fine.x*.55+pattern*.18*(1.-smoothstep(.97,3.41,length(fwidth(weave))));
        rough=.776;
        gloss=.009;
        RIM=.14;
        RIM_TINT=.59;
    }else if(finish==5){
        dye*=1.+clouds.a*.66;
        rough=.41;
        BACKLIGHT=dye*.26;
    }else if(finish==7){
        rough=.827;
        gloss=.002;
        edge*=.19;
    }else if(finish==10){
        rough=.469+clouds.b*.22;
        dye*=1.+clouds.a*.42+fine.x*.14;
        gloss=.034;
    }
    vec3 tint=mix(vec3(.126,.072,.052),vec3(.122,.165,.209),.47+.43*wn.y);
    float distance_to_glass=length(vec2(deck_p.x*.46,deck_p.z+5.2));
    float return_light=1.-smoothstep(1.,5.,distance_to_glass);
    tint+=vec3(.083,.201,.302)*return_light*max(0.,-.78*wn.z+.22)*fixture_gain.x;
    vec3 foot=vec3(.077,.064,.055)*(.5+.5*wn.y);
    vec3 lamplight=vec3(1.,.493,.194)*min(2.,6.4*warm)*fixture_gain.y;
    vec3 reflection=vec3(0.);
    if(light_detail>0){
        ray.xz+=.034*clouds.ba+.043*fine;
        reflection=room(ray,deck_p,rough)*mix(vec3(1.),dye,metal)*(gloss+(.126+.48*metal)*edge);
        vec3 ring=vec3(0.,2.65,.6)-deck_p;
        vec3 sea=vec3(4.37,1.47,1.576)-deck_p;
        vec3 key=vec3(1.,.708,.44)*glint(ray,ring,rough)*fixture_gain.y;
        key+=vec3(.21,.84,.92)*glint(ray,sea,rough)*tank_gain*(1.-smoothstep(1.3,1.68,deck_p.y));
        vec3 window=vec3(0.,2.22,-3.24)-deck_p;
        key+=vec3(.36,.68,1.)*glint(ray,window,rough)*fixture_gain.x;
        reflection+=key*mix(vec3(1.),dye,metal)*(.053+gloss*5.42);
        // Broad cool pool under the reading lamp, picked up only on
        // polished furniture within reach of the tank.
        if(finish==0 && deck_p.y<.61) {
            float wash=1.-smoothstep(.9,3.8,dot(sea,sea));
            reflection+=vec3(.026,.116,.135)*wash*max(0.,wn.y)*tank_gain;
        }
    }
    float dim=pilot_dim*(1.-smoothstep(-3.69,-1.8,deck_p.z));
    vec3 blackout=mix(vec3(1.),vec3(.131,.179,.2),dim);
    ALBEDO=dye*blackout*mix(.31,1.,occ);
    if(deck_p.y<.04 && finish==0){
        rough=.54;
        SPECULAR=.19;
        ALBEDO*=.67;
    }
    METALLIC=metal;
    ROUGHNESS=rough+dim*.17;
    AO=occ;
    AO_LIGHT_AFFECT=.51;
    EMISSION=occ*blackout*(dye*(tint+foot+lamplight)+reflection);
    if(finish==4 || finish==11){
        ALBEDO=dye*.16;
        EMISSION=dye*(finish==4 ? 2.68 : .88)*fixture_gain.y*(1.-dim*.986);
    }
}
