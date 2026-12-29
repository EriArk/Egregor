// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Both the coast and its outcrops are cut from the same bedding plane.
// Coordinates are island metres, independent of the ship's moving frame.
uniform sampler2D granite : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D joints : filter_linear_mipmap, repeat_enable;
uniform sampler2D sediment : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D turf : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D loam : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float shade_scale=0.;
uniform vec4 turf_tint : source_color;
uniform vec4 stone_tint : source_color;
uniform vec4 low_tint : source_color;
uniform vec4 sand_tint : source_color;
uniform vec4 mineral : source_color;
uniform vec4 lichen : source_color;
uniform vec3 bedding;
uniform vec3 light_filter=vec3(1.);
uniform float moisture=.5;
uniform float heat=0.;
uniform float crystal=0.;
uniform bool outcrop=false;
// xy in the local coordinates of the terrain. z is occlusion strength,
// w is the signed hull family and lift deployment. The orbit material
// never receives these values, even when the mesh is loaned to a field.
uniform vec4 parked=vec4(0.);
uniform vec3 apron=vec3(0.);
uniform vec2 starboard=vec2(1.,0.);
varying vec3 p;
varying vec3 face;
varying vec3 east;
varying vec3 north;
varying float near_weight;

// Source colours arrive in sRGB on GLES. Mix all pigments in linear light.
vec3 pigment(vec3 c){
 return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}
void vertex(){
 p=VERTEX;
 face=NORMAL;
 // Lighting lives in view space. The height field lives in island metres.
 // Undo the instanced bearing once, even if the ship or the camera turns.
 east=MODELVIEW_MATRIX[0].xyz;
 north=MODELVIEW_MATRIX[2].xyz;
 if(outcrop){
  float s=sin(INSTANCE_CUSTOM.a);
  float c=cos(INSTANCE_CUSTOM.a);
  mat2 yaw=mat2(vec2(c,-s),vec2(s,c));
  p*=length(MODEL_MATRIX[1].xyz);
  p.xz=yaw*p.xz;
  p+=INSTANCE_CUSTOM.xyz;
  face.xz=yaw*face.xz;
  east=c*MODELVIEW_MATRIX[0].xyz+s*MODELVIEW_MATRIX[2].xyz;
  north=c*MODELVIEW_MATRIX[2].xyz-s*MODELVIEW_MATRIX[0].xyz;
 }
 east=normalize(east);
 north=normalize(north);
 near_weight=1.-smoothstep(19.,115.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}

// Stresses open short, branching cooling joints across the old beds.
// The two cuts cross at different angles, with hot cores only in pockets.
// Island space keeps the deposit fixed during turns and on touchdown.
vec3 basalt(vec3 at, vec3 wash, vec3 flake, float slope, inout vec3 rock){
 vec2 strike=normalize(bedding.xz);
 vec2 span=mat2(strike,vec2(-strike.y,strike.x))*at.xz;
 vec2 shear=vec2(span.x+.41*span.y-.24*at.y,at.y*.78+.29*span.y+.16*span.x);
 vec2 crosscut=vec2(span.y-.31*span.x+.26*at.y,at.y+span.x*.39-.12*span.y);
 vec2 seed=bedding.xz*3.7;
 vec3 kiln=texture(ripples,(span+vec2(.41,-.69)*at.y)*.0028+seed).rgb;
 vec2 warp=.018*(wash.bg-.5)+.0047*(flake.gb-.5);
 float d=texture(joints,shear*.0033+warp+seed).r;
 float splinter=texture(joints,crosscut*.0064-warp.yx-seed).r;
 float pocket=smoothstep(.46,.72,kiln.b+.31*(wash.b-.5)+.24*(flake.g-.5));
 float pitch=smoothstep(.6,5.,at.y)*(1.-smoothstep(.55,.93,slope));
 float size=length(fwidth(at));
 float fracture=min(d,splinter+.108*(1.-pocket)+.024);
 float open=(1.-smoothstep(.019,.082,fracture))*(1.-smoothstep(.39,1.42,size));
 float halo=1.-smoothstep(.0,.176,fracture);
 rock*=mix(vec3(.56,.67,.93),vec3(1.49,1.18,.96),smoothstep(.26,.72,wash.b));
 rock*=1.-.42*halo;
 float active_zone=pocket*pitch;
 float core=open*active_zone;
 rock+=vec3(.31,.041,.009)*halo*active_zone;
 return vec3(.18,.013,.002)*halo*halo*active_zone
       +vec3(1.05,.116,.009)*core+vec3(.33,.42,.053)*core*core*core;
}

void fragment(){
 vec3 n=normalize(face);
 vec3 normal_geo=abs(cross(dFdx(p),dFdy(p)));
 normal_geo/=max(.0000001,length(normal_geo));
 float slope=outcrop ? mix(n.y,min(n.y,normal_geo.y+.076),.35) : n.y;
 float height=p.y+.95;
 float underside=outcrop ? 0. : smoothstep(.0,.16,UV.y);
 // A single oblique projection collapses to a line on windward cliffs.
 // Project the rock across the cut, keep plan-view detail on level soil.
 // The coarse radial fans taper towards their centre. Use the continuous
 // normal for the blend on natural slopes. A per-triangle dominant axis
 // otherwise shows through as a line of alternating dark wedges.
 vec3 project=outcrop ? normal_geo : abs(n);
 vec3 axis=project*project;
 axis*=axis;
 axis/=max(.001,axis.x+axis.y+axis.z);
 vec2 field=p.xz;
 vec3 wash=texture(ripples,field*.0107).rgb;
 vec3 flake=texture(ripples,field*.084+wash.rg*.127).rgb;
 if(axis.y<.94){
  vec2 u=vec2(p.z,p.y*.93);
  vec2 v=vec2(-p.x,p.y*.93);
  wash=axis.y*wash+axis.x*texture(ripples,u*.012).rgb+axis.z*texture(ripples,v*.012).rgb;
  flake=axis.y*flake+axis.x*texture(ripples,u*.094+wash.rg*.13).rgb+axis.z*texture(ripples,v*.094+wash.rg*.13).rgb;
 }
 float relief=.53*wash.b+.47*flake.g;
 float cut_face=slope;
 float exposed=1.-smoothstep(.62,.915,cut_face+.21*(relief-.5));
 // Leave low banks sandy right down to the water. Only cliffs and the
 // underside expose continuous stone there.
 float stone=outcrop ? 1. : max(exposed,1.-smoothstep(-.67,-.18,height));
 float spit=outcrop ? .5 : smoothstep(.21,.82,UV.x+.48*(wash.g-.5)+.22*(flake.r-.5));
 float bluff=outcrop ? 0. : smoothstep(.18,.81,-UV.y+.37*(wash.b-.5)+.21*(flake.r-.5));
 float cobble=(1.-spit)*(1.-smoothstep(.0,7.8,UV2.x))*smoothstep(-.18,.55,height);
 if(!outcrop)stone=max(stone,max(.74*cobble,bluff));
 // Let beds pinch out and slip beneath neighbouring blocks.
 float slip=smoothstep(.45,.56,wash.b+.15*(flake.g-.5));
 float seam=dot(p,bedding)+wash.b*1.22+flake.r*.21+slip*(.38+heat*.49);
 float exposure=mix(.23,1.,smoothstep(.19,.75,wash.b+.67*(flake.g-.5)));
 float detail=1.-smoothstep(.19,.71,fwidth(seam));
 float lip=fract(seam);
 float lamina=detail*(1.-smoothstep(.018,.085,abs(lip-.19)));
 float ledge=detail*smoothstep(.2,.24,lip)*(1.-smoothstep(.26,.47,lip));
 float bed=.53+.18*cos(seam*1.1)+.25*(wash.g-.5)+.22*(relief-.5);
 vec3 rock=pigment(stone_tint.rgb)*mix(vec3(.43,.46,.64),vec3(1.43,1.19,.97),bed);
 rock*=1.+(.19*ledge-.32*lamina)*exposure*(1.-.84*heat);
 float split=abs(fract(dot(p.xz,vec2(.084,.059))+wash.r*.68+.11*flake.g+p.y*.009)-.5);
 float joint=(1.-smoothstep(.011,.065,split))*detail*(1.-.56*slope);
 rock*=1.-.44*joint;
 rock=mix(rock,pigment(sand_tint.rgb),.13*exposure*(1.-heat)*smoothstep(.55,.78,bed));
 float fissure=abs(fract(.54*seam+.24*wash.r)-.54);
 float vein=(1.-smoothstep(.01,.064,fissure))*smoothstep(.55,.73,wash.r+.19*flake.b)*detail*exposure*(1.-heat);
 rock=mix(rock,pigment(mineral.rgb),vein*.38);
 float frost=0.;
 float scarp=0.;
 if(outcrop){
  // Vertex red carries the local recess. Blue marks exposed crystal planes.
  frost=COLOR.b*crystal;
  rock*=.54+.64*COLOR.r;
  rock=mix(rock,pigment(mineral.rgb),(.13-.105*heat)*COLOR.g);
 }else{
  // The sea strips soil from the riser, leaving the bench top intact.
  // Use the broad bed, actual bend and shelter even beyond the distance
  // where individual laminae fade. The darker lower course catches spray.
  float bank=smoothstep(1.6,4.3,height)*(1.-smoothstep(24.,68.,UV2.x));
  float worn=.62-.47*UV.x+.21*UV2.y+.23*bluff+.78*(bed-.5);
  scarp=bank*(1.-smoothstep(.81,.973,slope));
  scarp*=mix(.53,1.,smoothstep(.18,.71,worn-.09*moisture));
  stone=max(stone,smoothstep(.13,.60,scarp));
  // On an inland scarp the lower ledge outlasts its soil. Broad beds
  // keep their shadow at a distance. Fine seams die before they shimmer.
  float inland=smoothstep(8.,29.,UV2.x)*smoothstep(1.,3.9,height);
  float cutbank=inland*(1.-smoothstep(.54,.92,cut_face-.09*UV2.y));
  float crag=smoothstep(.23,.79,cutbank);
  scarp=max(scarp,.81*crag);
  stone=max(stone,crag);
  float stratum=smoothstep(.40,.64,bed+.11*UV2.y);
  rock*=mix(vec3(1.),mix(vec3(.59,.65,.76),vec3(1.24,1.13,.99),stratum),scarp);
  rock*=1.-.18*underside;
 }
 // A tougher course has a warm bevel, a narrow fissure and a cooler
 // recess beneath. Fade the line before it becomes sub-pixel. Break it
 // at the faults instead of running regular stripes across the hill.
 float course_window=smoothstep(.39,.75,.73*wash.r+.27*flake.b+.17*scarp);
 float face_grade=smoothstep(.068,.51,1.-slope+.11*scarp);
 float tier=.79*seam-.48*wash.b+.18*bed+.21*slip;
 float groove=fract(tier)-.38;
 float footprint=fwidth(tier);
 float ridge_fade=(1.-smoothstep(.059,.264,footprint))*face_grade*course_window;
 float fault=ridge_fade*(1.-smoothstep(.025,.107+footprint,abs(groove)));
 float ledge_light=ridge_fade*smoothstep(.0,.076,groove)*(1.-smoothstep(.08,.23,groove));
 float step_mask=smoothstep(.08,.39,fract(tier+.09))*(1.-smoothstep(.51,.88,fract(tier+.09)));
 rock*=1.-.53*fault+.39*ledge_light+.27*(step_mask-.44)*ridge_fade;
 vec3 grain=vec3(.5);
 vec2 mat_uv=field*.428+wash.gr*.196+flake.rg*.032;
 if(near_weight>.003){
  if(stone>.002){
   vec3 t=p*vec3(.18,.25,.18)+.029*wash;
   vec3 tile=texture(granite,t.zy).rgb*axis.x+texture(granite,t.xz).rgb*axis.y+texture(granite,t.xy).rgb*axis.z;
   rock*=mix(vec3(1.),.49+pigment(tile)*1.47,near_weight);
  }
  // Neither the grass path normal map nor its albedo belongs on a
  // cliff. Sample the same point on both maps without a projection seam.
  grain=texture(ripples,field*1.34+vec2(.72,-.83)*p.y+flake.rg*.06).rgb;
  vec3 up=cross(north,east);
  vec2 relief_xy=(grain.rb-.5)*.149;
  if(!outcrop && stone<.995){
   vec2 ridges=texture(loam,mat_uv).rg*2.-1.;
   relief_xy+=.39*(1.-stone)*smoothstep(.6,.84,slope)*ridges;
  }
  vec3 across=east*relief_xy.x+north*relief_xy.y;
  across+=up*(.17*stone*(ledge_light-fault)+.114*(grain.g-.5));
  NORMAL=normalize(NORMAL+near_weight*(across-NORMAL*dot(across,NORMAL)));
 }
 float seep=smoothstep(.12,.86,moisture);
 float moss=smoothstep(.59,.84,.51*slope+.28*wash.b+.27*flake.b+.12*grain.b);
 moss*=seep*smoothstep(-.1,.87,height)*(1.-.92*scarp);
 vec3 green=pigment(lichen.rgb)*mix(.58,1.2,relief);
 if(outcrop){
  // Retain growth in damp joints and sheltered fissures, not around
  // an entire flat ledge. Break the long line before the finer LOD.
  float grit=.58*flake.b+.24*wash.g+.18*grain.g;
  float trough=.20*joint+.13*fault+.089*(.78-COLOR.r);
  float pocket=smoothstep(.433,.69,grit+trough+.11*(moisture-.65));
  moss*=.11+.89*pocket;
  green=mix(rock,green,.81-.21*COLOR.r);
  float shift=smoothstep(.34,.665,wash.g+.45*(flake.b-.5));
  rock*=1.+.24*(shift-.48)*(.93-.69*heat);
 }
 rock=mix(rock,green,.79*moss);
 float mineral_edge=outcrop ? 1.-smoothstep(.005,.048,min(UV.x,1.-UV.x)) : 0.;
 float fresnel=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
 vec3 gleam=vec3(0.);
 if(frost>.01){
  float tip=clamp(UV.y,0.,1.);
  float band=clamp(.18+.67*tip+.24*(wash.g-.5),0.,1.);
  vec3 glass=mix(vec3(.038,.025,.18),pigment(mineral.rgb),band*band);
  rock=mix(rock,glass*(.32+.88*COLOR.r),frost);
  gleam+=pigment(mineral.rgb)*frost*(.4*fresnel+.43*tip*tip+.58*mineral_edge*detail+.09*flake.g);
 }
 if(heat>.5)gleam+=basalt(p,wash,flake,slope,rock)*stone;
 vec3 ground=rock;
 float shade=1.;
 if(!outcrop){
  // UV2 contains inland metres and signed convexity on the actual shelf.
  // Sheltered gullies retain low growth, dry ridges break into bare earth.
  float shoulder=UV2.y;
  float drift=.5+.49*(.5-UV.x)+.42*(wash.b-.5)+.31*(flake.b-.5)+.13*shoulder;
  vec3 sod_tint=pigment(turf_tint.rgb);
  vec3 grass=mix(pigment(low_tint.rgb),sod_tint,smoothstep(.08,.57,drift));
  vec3 earth=mix(pigment(stone_tint.rgb),sod_tint*vec3(1.21,.74,.42),.48);
  grass=mix(grass,earth,smoothstep(.551,.808,drift));
  grass*=.77+.25*flake.b+.104*grain.r+.144*wash.r;
  // Soil leaves the brow in runs. An exposed seam on a shoulder
  // breaks through earlier than the same bed in the lee of a crown.
  // Course is continuous over the main land and its surveyed rim.
  float incline=1.-smoothstep(.78,.989,n.y);
  float brow=smoothstep(.016,.108,1.-n.y+.022*shoulder);
  float bare=smoothstep(.34,.77,.55*wash.g+.45*flake.r+.21*shoulder+.38*(.5-UV.x));
  float toe=smoothstep(.78,3.1,height);
  float course=fract(.39*seam+.23*wash.g-.115*shoulder+.069*flake.b);
  float widthwise=abs(course-.49);
  float slab=1.-smoothstep(.082,.273,widthwise);
  float ledges=toe*max(incline,.86*brow)*bare*mix(.46,.16+.84*slab,detail);
  float dust=smoothstep(.027,.58,ledges);
  vec3 scree=mix(earth,rock,.18+.47*relief);
  grass=mix(grass,scree,dust);
  float cut=smoothstep(.26,.61,ledges);
  stone=max(stone,cut);
  // A slim dark line below the exposed slab. Pool grass and shale
  // into broader facets once the ledge itself projects to a pixel.
  float pocket=detail*(1.-smoothstep(.026,.117,abs(course-.31)));
  grass*=1.-.53*pocket*toe*brow*bare;
  float lee=smoothstep(.47,.89,UV.x+.24*(wash.r-.5)-.14*shoulder);
  grass*=1.-.26*lee*smoothstep(.04,.46,max(incline,brow))*(1.-dust);
  grass*=1.-.23*seep*max(0.,-shoulder)*lee;
  if(near_weight>.003 && stone<.995){
   float upright=smoothstep(.49,.78,slope);
   vec3 sod=texture(turf,mat_uv).rgb;
   grass*=mix(vec3(1.),.59+pigment(sod)*1.99,near_weight*upright);
  }
  float run=UV2.x+4.3*(wash.b-.5)+1.23*(flake.b-.5)+.32*(grain.r-.5);
  float width=mix(.95,12.6,spit)*(1.-.58*bluff);
  float beach=(1.-smoothstep(width*.58,width+.95,run))*(1.-smoothstep(.86,2.18,height));
  // Also catch inlets and streams cutting back through the inner rings.
  beach=max(beach,1.-smoothstep(.29,.91,height+.45*(flake.b-.5)));
  float swash=min(height*3.7,UV2.x)+1.03*(flake.b-.5)+.4*(grain.b-.5);
  float dry=smoothstep(.51,1.52,swash);
  vec3 sand=pigment(sand_tint.rgb);
  vec3 silt=mix(pigment(stone_tint.rgb),sand,.53)*vec3(.65,.71,.84);
  vec3 strand=mix(silt,sand,dry)*(.81+.24*flake.b+.14*grain.b);
  // A broken, pale high-water seam and darker lines of stranded shingle.
  float wrack=(1.-smoothstep(.19,.83,abs(run-.52*width)))*smoothstep(.22,.78,flake.g);
  strand*=1.+.19*(1.-smoothstep(.063,.28,abs(swash-1.47)))-.22*wrack;
  grass=mix(grass,strand,beach);
  ground=mix(grass,rock,stone);
  if(near_weight>.003 && underside<.5 && slope>.65){
   // Fine tidal bars, broken shell and worn plates, packed separately
   // from the cooling joints. Warp in centimetres. Never differentiate
   // the warped outlines on screen at a grazing angle.
   vec2 driftwood=normalize(bedding.xz);
   vec2 beach_axis=mat2(driftwood,vec2(-driftwood.y,driftwood.x))*field;
   vec2 pebble=beach_axis*.3125+wash.rg*.036+flake.gr*.006;
   vec3 grain_bed=texture(sediment,pebble).rgb;
   // A smaller deposit runs through the hollows of the first. Blend the
   // fields in broad patches to avoid a visible grid of identical stones.
   vec3 scatter=texture(sediment,vec2(pebble.y-.41*pebble.x,-pebble.x-.41*pebble.y)*1.71).rgb;
   float patching=smoothstep(.34,.69,.59*flake.g+.41*wash.g);
   vec3 chips=mix(grain_bed,scatter,patching);
   float loose=smoothstep(.34,.674,flake.b+.18*(wash.g-.5)+.23*wrack*beach+.16*exposed+.14*cobble);
   loose*=smoothstep(.65,.84,slope)*mix(.31+.39*drift,1.,beach);
   // Gravel settles at the actual deck and kerb. A trampled margin
   // expands by the junction then dissipates in the existing soil field.
   vec2 local=field-apron.xy;
   if(apron.z>0. && abs(local.x-4.)<18. && abs(local.y)<14. && abs(p.y)<.26){
    vec2 rail=abs(local-vec2(13.,0.))-vec2(5.5,4.5);
    float d=min(length(local)-apron.z,length(max(rail,vec2(0.)))+min(max(rail.x,rail.y),0.));
    float pressure=clamp(.46*wash.b+.33*flake.g+.21*grain.r,0.,1.);
    float margin=.26+.62*smoothstep(.27,.67,pressure)+.39*smoothstep(.18,.7,flake.b);
    float seal=1.-smoothstep(.03,.32,d);
    float roll=1.-smoothstep(.1,margin+.13,d+.13*(scatter.r-.5));
    float mix_in=roll*near_weight*(1.-smoothstep(.06,.22,abs(p.y)));
    vec3 pack=mix(earth,sand,.32+.23*pressure)*(.76+.43*scatter.r);
    ground=mix(ground,pack,mix_in*.90);
    ground*=1.-(.58*seal+.15*roll)*mix_in;
    loose=max(loose,roll*.97);
   }
   float island=clamp(loose*near_weight,0.,1.);
   vec3 pebble_tint=mix(pigment(stone_tint.rgb),sand,.27+.31*wash.b);
   float grains=.71*(grain_bed.r-.5)+.48*(scatter.r-.5);
   float grit=mix(.33,1.08,beach)*grains;
   float crown=chips.g-.5;
   ground=mix(ground,pebble_tint,.76*island*chips.b);
   ground*=1.+near_weight*(grit+.13*(flake.g-.5))+island*clamp(1.94*crown,-.69,.86);
  }
  ground*=1.+.21*shoulder+.16*dot(n.xz,vec2(-.76,-.65));
  shade=texture(occlusion,p.xz*shade_scale+.5).r;
  // Soft hull occlusion conforms to the same slopes as the shoes. Do
  // this on soil only, without another shadow map or floating quad.
  if(parked.z>0. && underside<.5){
   vec2 d=p.xz-parked.xy;
   if(dot(d,d)<169.){
    vec2 at=vec2(dot(d,starboard),dot(d,vec2(-starboard.y,starboard.x)));
    vec2 ab=abs(at-vec2(0.,.2));
    float radius=length(ab*vec2(1.,.94));
    float box=length(max(ab-vec2(3.3,4.1),vec2(0.)))+3.56;
    float extent=mix(radius,box,step(.0,parked.w));
    float fall=1.-smoothstep(3.95,9.5+1.5*(1.-parked.z),extent);
    float floor_mask=parked.z*max(0.,normal_geo.y)*(1.-underside);
    shade*=1.-.87*fall*floor_mask;
    // The cage carries blue work lights. A smaller amber pool sits
    // underneath the service panels. Both attenuate through lift-off.
    vec2 gate=(at-vec2(6.28,3.41))*vec2(.77,1.);
    float pool=1.-smoothstep(.32,7.,dot(gate,gate));
    float lamp=1.-smoothstep(.8,14.,dot(d,d));
    vec3 bounce=.27+.9*sqrt(max(ground,vec3(.0)));
    gleam+=floor_mask*bounce*(vec3(.018,.115,.151)*pool*abs(parked.w)
                  +vec3(.062,.025,.009)*lamp);
   }
  }
 }else{
  shade=.53+.47*smoothstep(-.04,.46,UV.y);
 }
 float wet=(1.-smoothstep(-.14,.48,height+.31*(flake.g-.5)))*smoothstep(-3.,-.85,height);
 gleam+=pigment(mineral.rgb)*(.14*underside*vein+.26*fresnel*wet);
 // Skylight reveals the silhouette even when the Source is behind the rock.
 float fill=clamp(.52+.48*n.y,0.,1.);
 vec3 sky=mix(vec3(.16,.19,.31),vec3(.54,.56,.59),fill);
 ALBEDO=max(ground,vec3(.0))*(1.-.39*wet)*mix(vec3(.32,.36,.46),vec3(1.),shade);
 EMISSION=ALBEDO*sky*light_filter+gleam;
 if(OUTPUT_IS_SRGB){
  ALBEDO=sqrt(ALBEDO);
  EMISSION=sqrt(EMISSION)*.87;
 }
}
void light(){
 float incidence=dot(NORMAL,LIGHT);
 float wrap=LIGHT_IS_DIRECTIONAL ? .032+.219*smoothstep(-.32,.94,incidence) : max(0.,incidence)/PI;
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
}
