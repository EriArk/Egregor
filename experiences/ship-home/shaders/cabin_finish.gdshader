// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled;

// The packed linear tile contains hide grain, tool lines, yarn and scratches.
// Keep the same materials when the lighting preset changes.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D veneer : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind=0;
uniform int light_detail=1;
uniform float pilot_dim=0.;

float stroke(float d, float width, float aa) {
    return 1.-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
    vec2 p=UV2;
    vec2 ab=abs(p);
    float cut=floor(COLOR.a*16.+.5);
    bool round_part=cut==3. || cut==4.;
    float edge=1.-(round_part ? length(p) : max(ab.x,ab.y));
    float aa=clamp(fwidth(edge),.002,.12);
    float rim=1.-smoothstep(.0,.13,edge);
    float grazing=1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.);
    vec3 base=COLOR.rgb;
    float relief=0.;
    float rough=.7;
    float metallic=0.;
    vec3 glow=vec3(0.);
    if(kind==0 || kind==1) {
        bool leather=kind==1;
        vec4 fibre=texture(grain,UV*(leather ? 3.55 : 2.25));
        float nap=(leather ? fibre.r : fibre.b)-.5;
        float mottling=texture(grain,UV*.58).r-.5;
        float yarn=cut==4. ? .62 : .33;
        base*=1.+yarn*nap+.11*mottling;
        rough=leather ? .53-.19*rim+.30*nap : .91+.16*nap;
        relief=nap*(leather ? .44 : .43);
        base*=1.-.22*rim;
        if(cut==1.) {
            // Four padded vertical flutes, tucked where the fabric is sewn.
            float x=fract((p.x+1.)*2.);
            float channel=4.*x*(1.-x);
            float roll=smoothstep(0.,.76,channel);
            base*=.47+.56*roll+.14*(.5-x);
            base*=.66+.34*smoothstep(.02,.38,1.-ab.y);
            relief+=roll*.65;
        } else if(cut==2. || cut==5. || cut==4.) {
            // Woven edge bands, independent of the seat's piping geometry.
            float band=cut==2. ? .22 : .115;
            float lines=stroke(edge-band,.016,aa)+.6*stroke(edge-band-.058,.009,aa);
            if(cut==5.) lines=stroke(p.y-.51,.036,aa)+.63*stroke(p.y-.63,.016,aa);
            vec3 trim=cut==2. ? vec3(.48,.21,.083) : vec3(.92,.62,.32);
            base=mix(base,trim,clamp(.73*lines,0.,1.));
        }
        if(cut==8.) {
            // Stitch pitch is measured in metres. Fade the dashed thread
            // before it becomes smaller than a pixel.
            float seam=stroke(edge-.124,.016,aa);
            float phase=(ab.x>ab.y ? UV.y : UV.x)*69.;
            float thread=1.-smoothstep(.22,.39,abs(fract(phase)-.5));
            float fade=1.-smoothstep(.12,.55,fwidth(phase));
            base*=1.-seam*.48;
            base+=seam*mix(.30,thread,fade)*vec3(.43,.215,.088);
            relief-=.28*seam;
        }
        base+=vec3(.065,.047,.033)*grazing*grazing;
        // Warm reflected fill on upholstery, with the centre left satin.
        glow=base*(leather ? .054 : .082);
        if(leather) {
            base*=mix(1.,.082,pilot_dim);
            glow*=1.-pilot_dim;
            rough=mix(rough,.86,pilot_dim);
        }
    } else if(kind==2) {
        vec3 wood=texture(veneer,UV*vec2(.70,1.32)).rgb;
        vec4 marks=texture(grain,UV*vec2(.92,1.34));
        float fibre=dot(wood,vec3(.3,.6,.1));
        float wear=rim*(.35+.65*marks.r);
        base=wood*vec3(1.07,1.00,.94)+wear*vec3(.061,.031,.012);
        rough=.49-.46*fibre-.10*wear+marks.a*.28;
        base+=marks.a*vec3(.044,.024,.013);
        relief=fibre*.26-marks.a*.42;
        // Double brass stringing on the saloon tabletop.
        if(cut==7.) {
            vec2 d=ab*vec2(.695,.285)-vec2(.647,.237);
            float rail=max(d.x,d.y);
            float w=clamp(fwidth(rail),.0007,.007);
            float line=max(stroke(rail,.0024,w),stroke(rail+.010,.0011,w));
            base=mix(base,vec3(.72,.42,.135),line);
            metallic=.66*line;
            float mark=length((p-vec2(-.26,.22))*vec2(.695,.285));
            float ring=stroke(mark-.054,.002,w)*smoothstep(.27,.62,marks.r);
            rough+=.16*ring;
            base*=1.-.14*ring;
        }
    } else {
        // Brushing follows the lathe on turned parts and the rolling
        // direction on sheet metal. A polished edge interrupts the topcoat.
        vec2 axis=UV;
        if(round_part) axis=vec2(UV.x+.27*UV.y,length(UV));
        bool coated=cut==6. || cut==9.;
        vec4 chips=texture(grain,axis*vec2(cut==9. ? 1.46 : 1.53,2.59));
        float tool=chips.g-.5;
        float wear=smoothstep(.14,.79,rim*(chips.r+.26)+chips.a*.36);
        float nick=chips.a*(.21+.79*rim);
        base*=.95+.37*tool+.10*chips.r;
        vec3 undercoat=coated ? vec3(.35,.39,.38) : min(vec3(1.),base*1.64+.08);
        base=mix(base,undercoat,wear*.67);
        base+=vec3(.19,.16,.12)*nick;
        rough=.44+.28*tool-.16*wear+.21*nick;
        metallic=coated ? .22+.48*wear : .56;
        relief=tool*.24-nick*.88;
        base+=vec3(.064,.081,.088)*grazing*grazing;
    }
    // Use filtered gradients of the actual pattern, never screen noise.
    if(light_detail>0) {
        vec2 slope=vec2(-dFdx(relief),dFdy(relief));
        NORMAL=normalize(NORMAL+vec3(clamp(slope,vec2(-.24),vec2(.24)),0.)*(light_detail==2 ? .83 : .53));
    }
    ALBEDO=base;
    ROUGHNESS=clamp(rough,.19,.98);
    METALLIC=metallic;
    EMISSION=glow;
}
