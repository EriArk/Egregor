// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
#include "res://shaders/wayfarer_engine_environment.gdshaderinc"
// The work deck uses the same contact map and two real diffuser levels as
// the original ship. Coordinates are in metres from the lower room's centre.
uniform int light_detail = 1;
uniform vec2 fixture_gain = vec2(1.);
uniform vec2 circuit_gain = vec2(0.);
uniform vec2 apertures = vec2(0.);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D footings : repeat_disable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform vec3 origin;
varying vec2 deck;
varying float level;

void vertex() {
    deck = VERTEX.xz;
    level = VERTEX.y;
}

float stripe(float edge, float width, float aa) {
    return 1.0 - smoothstep(max(width-aa,0.), width+aa, abs(edge));
}

float pool(vec2 point, vec2 size) {
    vec2 offset = point * size;
    return 1.0 / (1.0 + dot(offset,offset));
}

float coil(vec2 centre, vec2 point, vec3 eye, vec2 slope) {
    // Project a vertical length of live coil onto the satin tread. The
    // floor gets darker as either real circuit loses power.
    vec2 axis=point-eye.xz;
    float distance=max(length(axis),.08);
    vec2 path=axis/distance;
    vec2 offset=centre-point+slope*.84;
    float side=dot(path,vec2(offset.y,-offset.x));
    float above=dot(path,offset)*eye.y/distance;
    float line=smoothstep(.14,.66,above)*(1.-smoothstep(1.39,2.32,above));
    float width=1./(1.+side*side*8.5);
    return line*width*width*(.71+.29*cos(above*44.9))
        +.163*pool(offset,vec2(.92));
}

void fragment() {
    vec2 p = deck + origin.xz;
    // Two doors slide apart as a loader descends. Cut the underside too.
    if (p.y>-3.91 && p.y<-.92 && (
        abs(p.x+3.05)<1.34*apertures.x || abs(p.x)<1.34*apertures.y)) {
        discard;
    }
    float aa=clamp(max(fwidth(deck.x),fwidth(deck.y)),.0006,.072);
    float close=1.-smoothstep(.009,.034,aa);
    vec2 size=vec2(1.86,1.16);
    vec2 cell=deck/size;
    vec2 inward=vec2(.5)-fract(cell);
    vec2 corner=(.5-abs(inward))*size;
    float panel=fract(dot(floor(cell),vec2(.57,.293)));
    float dist=min(min(corner.x,corner.y),dot(corner,vec2(.707))-.042);
    float seam=stripe(dist,.0047,aa);
    float lip=stripe(dist-.011,.0028,aa);
    vec2 hub=corner-.060;
    float pin=length(hub);
    float bolt=stripe(pin,.017,aa);
    float slot=stripe(hub.x+hub.y*(.6-panel),.003,aa)*stripe(pin,.011,aa);
    float milled=stripe(pin-.014,.0031,aa);
    float light=clamp(fixture_gain.x*.64+fixture_gain.y*.36,0.,1.);
    vec2 uv=p/16.+.5;
    float base=textureLod(contacts,uv,1.1).r;
    float shade=textureLod(contacts,uv,2.94).r;
    vec2 cast=textureLod(footings,deck/13.+.5,1.23).rg;
    float clear=(1.-.52*base)*(1.-.45*shade)*pow(max(cast.x,.11),1.39);

    vec2 grime=texture(grain,deck*vec2(1.74,3.15)).rg-.935;
    float sweep=texture(grain,deck*vec2(.64,11.8)).r-.93;
    vec2 slope=vec2(0.);
    float polished=0.;
    float stud=0.;
    float ring=length(deck-vec2(0.,1.26));
    // A shallow sweep marks the three loading thresholds. The circular
    // service line stops short of the stations on either side of the room.
    float threshold = deck.y + 1.018 - .016*deck.x*deck.x;
    float opening = smoothstep(.21,.25,deck.y);
    float paint=stripe(ring-3.31,.039,aa)*opening;
    float route=stripe(ring-3.411,.008,aa)*opening;
    float loading=stripe(threshold,.062,aa)*(1.-smoothstep(4.91,4.99,abs(deck.x)));
    paint*=smoothstep(-.047,.009,grime.x+.022);
    loading*=smoothstep(-.028,.012,grime.x+.46*grime.y+.008+sweep*.36);
    float plate=1.-smoothstep(3.16,3.29,ring);
    float grip=0.;
    vec2 landing=p-vec2(-1.6,3.65);
    float radius=length(landing);
    if(light_detail>0) {
        // Studded soft tread in the central walkway. Clean metal around
        // every screw, panel seam, loading well and both lift collars.
        vec2 tread=(fract(deck/.052)-.5)*.052;
        float rib=length(tread);
        float mask=plate*close*smoothstep(.023,.045,dist)*smoothstep(.028,.052,pin);
        mask*=smoothstep(.83,.91,length(p-vec2(.56,1.14)));
        mask*=smoothstep(.96,1.06,radius);
        mask*=smoothstep(-1.18,-1.09,deck.y);
        stud=mask*stripe(rib-.016,.0028,aa);
        grip=mask*stripe(rib,.016,aa);
        slope+=tread*(stud*11.);
        slope+=close*(-.48*sign(inward)*lip+21.*hub*milled);
        slope.y+=sweep*.54;
        if(light_detail>1) {
            slope+=grime*.48;
            polished=.15*texture(grain,deck*vec2(3.,17.)).r-.14;
        }
    }
    // Stationary receiver under the passenger car. Keep the service
    // deck level while the lift travels and its central bearing seats.
    bool receiver=radius<.854;
    if (receiver) {
        vec2 q=abs(landing);
        q=vec2(max(q.x,q.y),min(q.x,q.y));
        vec2 shoe=vec2(q.x-.648,max(q.y-.272,0.));
        float relief=length(shoe);
        grip=1.-smoothstep(.069-aa,.069+aa,relief);
        stud=stripe(relief-.041,.010,aa);
        seam=max(stripe(radius-.777,.008,aa),stripe(radius-.491,.007,aa));
        seam=max(seam,max(stripe(radius-.268,.009,aa),stripe(relief-.069,.006,aa)));
        lip=max(stripe(radius-.764,.003,aa),stripe(radius-.478,.003,aa));
        paint=max(stripe(radius-.287,.005,aa),stripe(radius-.525,.004,aa));
        route=stripe(radius-.736,.005,aa);
        bolt=stripe(length(q-vec2(.661,.354)),.016,aa);
        slot=stripe(length(q-vec2(.661,.354))-.021,.004,aa);
        milled=stripe(radius-.161,.004,aa);
        plate=1.-smoothstep(.485,.50,radius);
        panel=.63;
        slope=vec2(grime.x,sweep)*.55+landing*lip*.32;
    }
    float edge=lip*.49 + .65*milled+.16*bolt;
    float substrate=1.0+.16*panel+grime.x*1.36+sweep*.91+edge-.23*stud+.07*grip;
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
    vec3 ink=mix(vec3(.042,.056,.063),vec3(.030,.041,.048),plate);
    if (receiver) {
        ink=mix(vec3(.045,.093,.105),vec3(.087,.088,.081),plate);
        ink=mix(ink,vec3(.015,.025,.029),grip);
        ink+=vec3(.164,.134,.083)*bolt;
    }
    ink=mix(ink,vec3(.49,.388,.248),.75*paint+.21*route);
    ink=mix(ink,vec3(.56,.457,.326),.9*loading);
    float relief=clear*(1.-.89*seam)*(1.-.95*slot);
    ALBEDO=ink*max(substrate,.08)*relief;
    ROUGHNESS=clamp(.38+.067*panel+sweep*.83+grime.x+.063*grip+.29*seam+polished-.32*edge,.17,.86);
    METALLIC=clamp(.48+.53*edge-.11*plate-.22*grip-.16*(paint+loading),.13,.93);

    // A pair of long specular pools under the service lights, four
    // shorter reflections from the caged lights at the machine hatches.
    vec3 eye = INV_VIEW_MATRIX[3].xyz - origin;
    vec2 hit = deck + (deck-eye.xz)*(2.42/max(eye.y,.12)) + slope*1.74;
    vec2 front=vec2(max(abs(hit.x)-.76,0.),hit.y+3.3);
    vec2 back=vec2(max(abs(hit.x)-.495,0.),hit.y-3.5);
    float cool=pool(front,vec2(2.21,1.32))*fixture_gain.x;
    float warm=pool(back,vec2(2.07,1.57))*fixture_gain.y;
    vec2 mirror=deck+(deck-eye.xz)*(1.63/max(eye.y,.12))+slope*1.18;
    float lamps=pool(vec2(abs(mirror.x)-2.48,mirror.y-5.64),vec2(3.8,1.33));
    lamps+=pool(vec2(abs(mirror.x)-4.53,mirror.y+3.56),vec2(3.8,1.38));
    vec3 reflection=vec3(.23,.81,.76)*cool*(.13+.32*cool)
                    +vec3(1.,.61,.35)*(warm*(.12+.24*warm)+lamps*lamps*.69*light);
    if (light_detail>0) {
        vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        reflected.xz+=grime*1.254;
        vec3 scene=bay_reflection(vec3(deck.x,0.,deck.y),reflected,clamp(ROUGHNESS*6.5,1.61,4.21));
        float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
        reflection+=scene*(.182+.281*fresnel)+vec3(.291,.137,.062)*cast.y*cast.y;
        vec2 ripple=slope+grime*1.93+vec2(sweep*2.83);
        reflection+=vec3(.061,.461,.256)*circuit_gain.x*
            coil(vec2(-4.032,3.756),deck,eye,ripple);
        reflection+=vec3(.291,.108,.551)*circuit_gain.y*
            coil(vec2(-4.986,2.327),deck,eye,ripple);
    }
    EMISSION=reflection*relief*(1.-ROUGHNESS)*step(0.,eye.y)*step(-.01,level);
}
