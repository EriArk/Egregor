// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
varying vec2 ground;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;}
void fragment(){
    vec2 tile=ground/vec2(1.2,0.72);
    float aa=max(fwidth(tile.x),fwidth(tile.y));
    tile.x+=0.5*mod(floor(tile.y),2.0);
    vec2 edge=min(fract(tile),1.0-fract(tile));
    float mortar=(1.0-smoothstep(0.008,0.02+aa,min(edge.x,edge.y)))*(1.0-smoothstep(0.2,0.6,aa));
    vec2 id=floor(tile);
    float shade=fract(sin(dot(id,vec2(12.9898,78.233)))*43758.5453);
    vec3 stone=mix(vec3(0.56,0.51,0.46),vec3(0.69,0.62,0.52),shade);
    float r=length(ground);
    float border=abs(r-4.95);
    float inner=1.-smoothstep(.082,.10+fwidth(r),abs(r-3.83));
    float trim=1.0-smoothstep(0.19,0.21+fwidth(r),border);
    float lozenge=1.;
    if (border<.3) lozenge=abs(fract(atan(ground.y,ground.x)*12.0/PI+0.5)-0.5)*2.0+border*6.0;
    vec3 inlay=mix(vec3(0.19,0.45,0.45),vec3(0.90,0.69,0.40),1.0-smoothstep(0.70,0.82,lozenge));
    vec2 stall=abs(ground)-vec2(5.7,10.55);
    float contact=1.0-smoothstep(.0,1.08,length(max(abs(stall)-vec2(.9,4.45),0.0)));
    float basin=1.0-smoothstep(2.78,3.5,r);
    float bevel=1.-smoothstep(.02,.048+aa,min(edge.x,edge.y));
    ALBEDO=mix(stone,inlay,trim)*(1.-.23*mortar+.055*bevel)*(1.-.32*contact-.4*basin);
    ALBEDO=mix(ALBEDO,vec3(.84,.65,.39),inner);
    // Warm spill from the two strings of lanterns, with no local light pass.
    vec2 pool=vec2(mod(ground.x+.68,1.36)-.68,abs(ground.y)-17.);
    float lamp=max(0.,1.-dot(pool,pool)*.48)*(1.-smoothstep(6.8,7.9,abs(ground.x)));
    EMISSION=vec3(.085,.039,.009)*lamp*lamp;
    float cloud=sin(ground.x*.32+ground.y*.15+TIME*.085)*sin(ground.y*.36-TIME*.056);
    ALBEDO*=.93+.07*cloud;
    ROUGHNESS=0.86;
}
