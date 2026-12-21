// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
#include "res://shaders/wayfarer_engine_environment.gdshaderinc"
render_mode vertex_lighting, diffuse_burley, specular_schlick_ggx;
// Geometry is finished and lit offline in each mechanical assembly's own
// frame. UV2 stores visibility and proximity to its real work lamps.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D veneer : source_color, repeat_enable, filter_linear_mipmap;
uniform bool exterior = false;
uniform bool shutter = false;
uniform int cargo = 0;
varying vec3 pigment;
varying vec3 point;
varying vec3 room;
varying flat int finish;

void vertex() {
    pigment = pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
    finish = int(round(COLOR.a*255.));
    point = VERTEX;
    room = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(0.,-2.65,.55);
}

// A soft reflection of two windows of light, warm overhead bounce and a
// narrow cool band. The bands stay in ship coordinates as the camera turns.
vec3 bounce(vec3 dir, float softness) {
    float h = dir.y;
    float d = abs(dir.x+.4*dir.z)-.31;
    float slit = (h-.63)*mix(13.,5.,softness);
    float wash = 1./(1.+slit*slit+d*d*12.);
    float bar = (dir.x-.55*dir.z-.35)*mix(21.,5.,softness);
    float side = 1./(1.+bar*bar+h*h*5.);
    float cove = 1./(1.+abs(h+.21)*9.);
    return vec3(.037,.056,.071) + vec3(.51,.69,.70)*wash
            + vec3(1.,.55,.27)*side + vec3(.19,.128,.094)*cove;
}

float imprint(vec2 relative, vec2 radius) {
    vec2 p=relative/radius;
    return 1.-smoothstep(.19,1.,dot(p,p));
}

void fragment() {
    vec2 p = vec2(point.x+.39*point.z,point.y+.821*point.z);
    vec4 marks = texture(grain,p*vec2(1.54,1.17));
    vec3 dust = texture(grain,p*3.48).rgb-.5;
    vec3 ink = pigment;
    float age = marks.r-.49;
    float bevel = smoothstep(3.1,39.,length(fwidth(NORMAL))/max(.0002,length(fwidth(VERTEX))));
    float scatter = .52;
    float metal = .0;
    float polish = .025;
    if (finish==0) {
        vec3 rings = texture(veneer,UV*vec2(1.15,1.97)).rgb;
        ink *= clamp(.51+dot(rings,vec3(1.2,1.9,.7))+age*.25,.41,1.5);
        scatter=.42+age*.17;
        polish=.064;
    } else if (finish==1) {
        float brushing = texture(grain,p*vec2(.47,5.67)).g-.5;
        ink *= max(.34,.987+.61*age+.29*brushing+.2*dust.x+.18*bevel);
        ink += .074*marks.a;
        metal=.75;
        scatter=.306+.242*age+.14*brushing-.053*bevel;
        polish=.604;
    } else if (finish==2 || finish==8) {
        ink *= max(.48,.983+age*.43+dust.x*.157);
        scatter=.347+.227*age+.084*dust.y;
        polish=.075;
        metal=.12;
        // Worn enamel reveals a brass primer only at sharp exposed lips.
        float wear = bevel*smoothstep(.151,.36,age+.36*dust.x+.22*marks.a);
        ink=mix(ink,vec3(.361,.224,.122),wear*.69);
        metal+=.58*wear;
        polish+=.21*wear;
    } else if (finish==3 || finish==6) {
        ink *= .96+.37*dust.z+.33*age;
        scatter=(finish==3?.61:.76)+dust.x*.21;
        polish=finish==3?.016:.006;
        RIM=.12;
        RIM_TINT=.4;
    } else if (finish==5) {
        ink *= 1.+age*.49;
        BACKLIGHT=ink*.49;
    } else if (finish==10) {
        ink *= .956+age*.42+dust.x*.22;
        scatter=.375+.22*age+dust.x*.091;
        metal=.46;
        polish=.135;
    }
    vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    reflected.xz += vec2(dust.x,age)*.044;
    float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
    float occ = pow(clamp(UV2.x,.067,1.),1.41);
    if (shutter && point.y<2.188) {
        // A narrow cool diffuser grazes each row of slats.
        float local=imprint(vec2(point.x,point.y-2.165),vec2(1.32,1.872));
        ink*=1.37+local*.34;
        occ=max(.57,occ);
    }
    if (cargo!=0 && point.y>.148) {
        vec2 pos=point.xz;
        float shade;
        if (cargo==1) {
            vec2 tires=abs(vec2(pos.x,pos.y+.025))-vec2(.75,.755);
            shade=.68*imprint(pos,vec2(.991,1.525));
            shade=max(shade,.93*imprint(tires,vec2(.247,.32)));
        } else {
            shade=.69*imprint(pos,vec2(.49,1.347));
            shade=max(shade,.53*imprint(pos+vec2(0.,.39),vec2(1.37,.591)));
        }
        occ*=1.-shade;
    }
    float halo = min(UV2.y*3.42,1.62);
    vec3 up = vec3(.26,.287,.284)*(.63+.38*max(n.y,0.));
    vec3 amber = vec3(.257,.145,.067)*max(dot(n,vec3(.735,.371,.57)),0.);
    vec3 echo = mix(up+amber,vec3(.092,.110,.136),float(exterior));
    vec3 shine = mix(vec3(1.),ink,metal)*(polish+(.14+.25*metal)*fresnel);
    vec3 lightbox = bounce(reflected,scatter);
    if (!exterior) {
        vec3 scene=bay_reflection(room,reflected,clamp(scatter*9.8-.91,1.26,4.25));
        lightbox=lightbox*.58+scene*1.51;
        // Pick up the two long diffusers on metal. A reflected strip
        // remains legible on a panel with only four corner vertices.
        vec3 delta=vec3(0.,2.26,room.z<0. ? -3.3 : 3.5)-room;
        float dist=dot(delta,delta)+.0001;
        vec3 fall=reflected-delta*inversesqrt(dist);
        fall.x*=.63;
        float width=.085+.68*scatter*scatter;
        float blur=1.+dot(fall,fall)/(width*width);
        vec3 lamp=room.z<0. ? vec3(.37,1.,.95) : vec3(1.,.64,.285);
        lightbox+=lamp*1.46/((.84+.55*dist)*blur*blur);
        // Exposed sides get a strip of light from each work locker.
        vec3 location=vec3(abs(room.x),room.y,room.z);
        vec3 edge=vec3(5.428,1.598,-2.654)-location;
        vec3 bulb=vec3(2.648,1.59,5.418)-location;
        vec3 facing=vec3(n.x*sign(room.x),n.y,n.z);
        float pool=max(dot(normalize(edge),facing),0.)/(1.+dot(edge,edge)*2.4);
        pool+=max(dot(normalize(bulb),facing),0.)/(1.+dot(bulb,bulb)*2.7);
        echo+=vec3(1.05,.55,.21)*pool;
        echo*=.88+.12*smoothstep(.03,.68,room.y);
    }
    ALBEDO = ink*occ;
    METALLIC=metal;
    SPECULAR=.45;
    ROUGHNESS=clamp(scatter,.185,.89);
    EMISSION = occ*(ink*(echo + vec3(1.,.524,.21)*halo)+lightbox*shine);
    if (finish==10 && point.y>2.41) {
        // Prevent the two near-grazing work lights from leaving a hard
        // pin-point reflection across an entire ceiling panel.
        SPECULAR=.16;
        ROUGHNESS=.56;
        EMISSION+=vec3(.023,.024,.026)*(.82+age*.72);
    }
    // Scuffed rubber strips between overhead panels stay dark even at
    // a grazing angle to a bright work lamp.
    if (finish==2 && point.y>2.46) {
        ROUGHNESS=.78;
        SPECULAR=.063;
        EMISSION*=.22;
    }
    if (shutter) {
        ROUGHNESS=max(ROUGHNESS,.467);
        SPECULAR=.31;
        float pool=imprint(vec2(point.x,point.y-2.125),vec2(1.16,1.302));
        EMISSION+=vec3(.006,.039,.036)*pool+ink*.094;
    }
    if (finish==4 || finish==11) {
        SPECULAR=.031;
        ROUGHNESS=.64;
        float lens = .74+.26*max(0.,dot(NORMAL,VIEW));
        ALBEDO=pigment*.064;
        EMISSION = pigment*(finish==4 ? 1.96 : .91)*lens;
    }
}
