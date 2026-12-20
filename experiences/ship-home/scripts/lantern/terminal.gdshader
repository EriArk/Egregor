// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/lantern/panorama.gdshaderinc"
uniform sampler2D contacts : repeat_disable, filter_linear;
varying vec3 base;
varying vec3 point;
varying vec3 local_eye;
varying vec3 normal;
varying flat int finish;
varying float shelter;
varying float metalness;
varying float visibility_power;

void vertex() {
    base=pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
    finish=int(round(COLOR.a*255.));
    local_eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
    point=VERTEX;
    normal=NORMAL;
}

void fragment() {
    vec3 albedo=base;
    vec3 n=normalize(normal);
    if (anchored && finish==10 && n.y>.973) {
        n=vec3(0.,1.,0.);
        NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*n);
    }
    vec3 v=normalize(local_eye-point);
    float grazing=pow(1.-clamp(abs(dot(n,v)),0.,1.),4.);
    vec2 patch=vec2(point.x+point.y*.36,point.z*.84+point.y*.817);
    vec4 enamel=texture(grain,patch*.85);
    vec3 dust=texture(grain,patch*3.74).bga-.5;
    vec2 aged=enamel.ba-.5;
    float lip=smoothstep(4.,60.,length(fwidth(n))/max(.0003,length(fwidth(VERTEX))));
    float gloss=.022;
    float metal=.0;
    float rough=.59;
    float contact=UV2.x;
    float lamp=UV2.y;
    bool deck=anchored && abs(point.y)<.063 && n.y>.76;
    bool upper=anchored && abs(point.y-3.348)<.055 && n.y>.76 &&
        abs(point.x+1.)<5.98 && abs(point.z-17.33)<7.09;
    if(deck || upper){
        vec2 xy=(point.xz+(upper ? vec2(8.,-10.):vec2(26.,10.)))*(48./2048.);
        vec2 baked=textureLod(contacts,xy,0.).rg;
        contact=baked.x;
        lamp=baked.y*baked.y;
    }
    if(finish==0){
        vec4 rings=texture(grain, UV*vec2(.69,.48));
        vec4 ribbon=texture(grain,UV);
        albedo*=clamp(1.+(rings.r-.53)*1.54+(ribbon.r-.53)*1.25,.29,1.49);
        rough=.415+(ribbon.g-.5)*.16;
        gloss=.065;
    } else if(finish==1) {
        // Buffed edges, brushed alloy and small flecks of verdigris.
        albedo*=max(.41, .98+aged.x*.53+dust.x*.22+lip*.13);
        albedo=mix(albedo,vec3(.057,.171,.123),.4*smoothstep(.262,.447,aged.y+aged.x*.2));
        metal=.73;
        rough=.27+aged.y*.225+dust.x*.11-lip*.055;
        gloss=.38;
    } else if(finish==2 || finish==8) {
        albedo*=.983+aged.x*.4+dust.x*.105;
        rough=.328+aged.y*.23+dust.y*.08;
        gloss=.056;
        if (finish==2) {
            float chips=lip*smoothstep(.211,.39,aged.x+aged.y*.48+dust.x*.27);
            albedo=mix(albedo,vec3(.31,.175,.064),chips*.73);
            metal=.11+.51*chips;
        }
    } else if(finish==3 || finish==6){
        vec2 thread=UV*vec2(440.,280.);
        float weave=cos(thread.x)*cos(thread.y);
        albedo*=1.+.135*weave*(1.-smoothstep(1.2,3.4,length(fwidth(thread))))+.42*dust.x;
        rough=.77;
        RIM=.17;
        RIM_TINT=.41;
    } else if(finish==5) {
        albedo*=1.02+aged.x*.57;
        rough=.49;
        BACKLIGHT=albedo*.44;
    } else if(finish==10) {
        albedo*=.92+aged.x*.46+aged.y*.29+dust.x*.26;
        rough=.342+aged.y*.18+dust.y*.07;
        metal=.36;
        gloss=.128;
    }
    float occ=clamp(contact,.08,1.);
    occ=pow(occ,1.43);
    vec3 diffuse=albedo*occ;
    bool inside=anchored && point.z>9.15 && point.z<28.5 && point.y>-.04 &&
        (abs(point.x)<4.22 || (point.x<-4. && point.z>(point.x< -15.81 ? 14.52 : 15.28))) && point.y<2.76;
    inside=inside || (anchored && point.y>3.33 && point.y<5.6 &&
        abs(point.x+1.)<6. && abs(point.z-17.33)<7.07);
    vec3 echo=inside ? vec3(.187,.066,.029):vec3(.070,.080,.12);
    vec3 spill=vec3(1.,.397,.093)*min(1.96,6.4*lamp);
    vec3 ray=reflect(-v,n);
    ray.xz+=.023*aged+.034*dust.xy;
    vec3 reflected=polish(point,normalize(ray),clamp(rough*9.5-1.,1.1,4.05));
    float visibility=gloss+(.31+.37*metal)*grazing;
    shelter=inside ? 1. : 0.;
    metalness=metal;
    visibility_power=occ;
    EMISSION=diffuse*(echo+spill) + reflected*mix(vec3(1.),albedo,metal)*visibility*occ;
    // The glazed terminal gets cooler reflected light on the upper armour,
    // a low warm bounce on the apron and a long soft highlight on the rim.
    // Work in port coordinates: the local environment stays put in a turn.
    if (anchored && !inside) {
        vec3 port_key=normalize(vec3(.78,.71,-.82));
        float key=max(dot(n,port_key),0.);
        float rim=pow(max(.0,dot(ray,port_key)),9.);
        float band=pow(1.-abs(ray.y-.08)*.76,7.);
        float roof=smoothstep(2.15,5.85,point.y);
        vec3 tint=mix(vec3(.62,.306,.177),vec3(.65,.91,1.10),roof);
        EMISSION+=occ*(albedo*(.097+key*.82)*tint
            + mix(albedo,vec3(1.),.37)*(rim*.63+band*.053)*tint);
        if (deck && point.z<9.19) {
            // The lens seats are just above the contact map. Their real
            // angular spacing determines the falloff of light on the plates.
            vec2 p=point.xz;
            float radius=length(p);
            float distance=abs(radius-8.395);
            float falloff=1./(1.+distance*distance*13.);
            float wave=cos(20.*atan(p.x,p.y+.0001));
            float edge_light=falloff*(.14+.86*smoothstep(-.86,.58,wave));
            float threshold=smoothstep(3.,8.6,point.z)*max(0.,1.-.185*abs(point.x));
            EMISSION+=occ*vec3(1.,.44,.137)*(.245*edge_light+.039*threshold)
                +diffuse*vec3(.21,.146,.125);
        }
    }
    ALBEDO=diffuse*mix(1.,.84,metal);
    METALLIC=metal;
    SPECULAR=.44;
    ROUGHNESS=clamp(rough,.15,.9);
    if(finish==4 || finish==11) {
        bool mint=base.g>base.r*1.47;
        vec3 ink=mint ? vec3(.276,1.,.678):vec3(1.,.614,.232);
        EMISSION=mix(base,ink,mint?.4:.12)*(finish==4 ? (mint?1.14:2.13):.78);
        if(finish==4 && !mint && base.b<.68) EMISSION*=vec3(1.,.74,.46);
        if (finish==11) EMISSION=base*.95;
        // The two milk-glass harbour lamps surround the pads. Internal
        // light fades at the foot and grazing edge rather than blowing out.
        if (anchored && mint && abs(point.z)<1.14 && abs(abs(point.x)-11.85)<1.08 && point.y>1.18) {
            float milk=.67+.26*abs(dot(n,v))-.12*abs(point.y-1.82);
            EMISSION=vec3(.365,1.,.635)*milk*1.026;
        }
        if (anchored && point.y>7.65 && abs(point.x-.721)<1. && abs(point.z-13.278)<1.) {
            float centre=clamp(1.-abs(point.y-8.43),0.,1.);
            EMISSION=vec3(1.,.461,.087)*(1.41+.84*centre+.66*abs(dot(n,v)));
        }
        ALBEDO=base*.072;
    }
}
// Interior panels receive the room lights and only a little blue light from
// glazing. A sun specular lobe on every tile would shine through the roof.
void light(){
    float facing=max(0.,dot(NORMAL,LIGHT));
    vec3 h=normalize(VIEW+LIGHT);
    float hdot=max(0.,dot(h,NORMAL));
    float r2=max(.036,ROUGHNESS*ROUGHNESS);
    float power=max(4.,1.6/(r2*r2));
    float glint=pow(hdot,power)*min((power+8.)*.028,12.);
    vec3 tint=LIGHT_COLOR*ATTENUATION;
    float mask=1.;
    if(LIGHT_IS_DIRECTIONAL) {
        mask=1.-.946*shelter;
        tint*=vec3(1.,.963,.932);
    }
    DIFFUSE_LIGHT+=tint*(mask*facing*.232)*(1.-metalness*.53);
    vec3 spec=mix(vec3(.117),ALBEDO*.81,metalness);
    SPECULAR_LIGHT+=mask*visibility_power*tint*glint*spec*min(facing*4.,1.);
}
