// SPDX-License-Identifier: GPL-3.0-or-later
uniform sampler2D bast : filter_linear_mipmap, repeat_enable;
uniform sampler2D cuticle : filter_linear_mipmap, repeat_enable;
uniform vec3 bark_surface=vec3(2.,1.,.5);
uniform vec3 bark_cut=vec3(.86,.74,.64);
uniform sampler2D sprays : filter_linear_mipmap, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float shade_scale=0.;
uniform vec4 leaf_tint : source_color;
uniform bool orchard=false;
uniform bool small=false;
uniform bool brush=false;
uniform bool shale=false;
uniform sampler2D grit : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 downdraft=vec3(0.);
uniform vec3 light_filter=vec3(1.);
varying vec3 dye;
varying vec2 fibre;
varying float warmth;
varying float shade;
varying vec2 cleft;
// Source colours arrive in sRGB on GLES. Mix all pigments in linear light.
vec3 pigment(vec3 c){
 return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}
void vertex(){
 // Local phase and wind. Rotating the ship must never recolour a tree.
 vec2 root=INSTANCE_CUSTOM.xz;
 float phase=dot(root,vec2(.73,.37));
 float gust=sin(TIME*1.43+phase+VERTEX.z*2.)+.53*cos(phase*.54-TIME*2.07);
 float yaw=INSTANCE_CUSTOM.a+.38;
 vec2 wind=vec2(cos(yaw),sin(yaw));
 float scale=length(MODEL_MATRIX[1].xyz);
 VERTEX.xz+=wind*(.081*gust*UV.x/max(.23,scale));
 if(brush && downdraft.z>.0){
  float press=smoothstep(downdraft.z-.4,downdraft.z+1.54,distance(root,downdraft.xy));
  VERTEX*=vec3(mix(.19,1.,press),press,mix(.19,1.,press));
  VERTEX.y-=.25*(1.-press);
 }
 bool spray=UV2.x>.5;
 bool crown=!small && (spray || UV.y>.99);
 dye=COLOR.rgb;
 float top=smoothstep(.31,1.21,VERTEX.y);
 if(orchard && crown){
  vec3 light=mix(vec3(.043,.166,.129),pigment(leaf_tint.rgb),.13+.78*top);
  dye=light*(.23+1.03*COLOR.rgb);
 }
 float warm=.5+.5*sin(phase*.42);
 dye*=mix(vec3(.79,.95,1.06),vec3(1.18,.93,.76),warm);
 dye*=.92+.17*sin(phase*2.63);
 fibre=vec2(VERTEX.x+.61*VERTEX.z,VERTEX.y-.23*VERTEX.z)*vec2(1.21,.26)*scale;
 cleft=vec2(0.);
 if(small && !shale && UV2.y< -4.5){
  // Axial grain. End grain has its own cross section; neither needs
  // an extra texture nor a material switch on the foreshore.
  cleft.x=smoothstep(-.018,.075,VERTEX.y);
  if(UV2.y> -6.8){
   float along=-UV2.y-5.;
   fibre=vec2(-UV2.x+.037*sin(9.*along+phase),along*.37)+fract(root*.164);
  }else{
   fibre=vec2(UV2.x,UV2.y)*.33+fract(root*.37);
  }
 }
 if(shale){
  // Flats use their uncompressed width. Tide caps use the same fissure
  // even when their long axis has been stretched by water depth.
  float chip=length(MODEL_MATRIX[0].xyz);
  vec2 plane=vec2(VERTEX.x+.45*VERTEX.z,VERTEX.z+.66*VERTEX.y);
  float scale_chip=.63+.38*min(1.,chip);
  if(!brush){
   // A flat normal selects one chart per facet. Never project a steep
   // edge into a thin streak on the top plane. Keep a single dipping
   // vein across the different charts, including wet vertical faces.
   vec3 axis=abs(NORMAL);
   plane=axis.y>=max(axis.x,axis.z) ? VERTEX.xz :
              (axis.x>=axis.z ? VERTEX.zy : VERTEX.xy);
   UV2.y=dot(VERTEX,vec3(.79,.44,-.53))*scale_chip+fract(dot(root,vec2(.37,.53)));
  }
  fibre=plane*scale_chip+fract(root*.314);
  cleft.x=brush ? VERTEX.y*.52 : VERTEX.y;
  cleft.y=1.-smoothstep(3.,26.,length(MODELVIEW_MATRIX[3].xyz));
 }
 if(!small && !spray && UV.y<.08){
  if(UV2.x<-.5){
   bool roots=UV2.x< -4.5;
   float turn=-UV2.x-(roots ? 5. : 1.);
   // Shear each growth ring around the bole, never around the camera.
   // Position and surface normal agree at both ends of the closed seam.
   // Leave the number of turns integral. Side branches differ in phase
   // from the leader even at the same distance from their socket.
   float run=dot(VERTEX,vec3(2.71,2.24,-2.28));
   float side=dot(NORMAL,vec3(.48,.31,-.32));
   vec2 curls=vec2(.048*run+.045*sin(1.76*run+phase),
                   .24*side+.045*run+VERTEX.z*.63);
   fibre=vec2(turn,UV2.y)*bark_surface.xy+fract(root*.347)+bark_cut.x*curls;
   cleft=vec2(VERTEX.y,1.-smoothstep(13.,48.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz)));
   if(roots){
    // Reach the lowest ground under this tree, even at the lip of a
    // terrace. The knee and the origin stay fixed. Only the toe dives.
    VERTEX.y-=INSTANCE_CUSTOM.y*smoothstep(.02,.08,-VERTEX.y);
   }
  }else{
   fibre=vec2(.52*COLOR.a,dot(VERTEX,vec3(.28,.72,.22)))*clamp(.09*scale,.53,1.35);
  }
 }else if(!small && !crown){
  cleft=vec2(NORMAL.y,1.-smoothstep(5.,24.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz)));
  // Only seed coats have both a constant fruit warmth and unused UV2.
  // Carry their pigment mask in the existing interpolator. Blade, bark,
  // stencil and wind coordinates stay exactly as supplied by the mesh.
  if(UV2.x==0. && (abs(UV.y-.112)<.0015 || abs(UV.y-.36)<.0015)){
   UV2.y=-1.-COLOR.a;
   if(orchard){
    // Two transverse directions, independent of tree scale and camera.
    // Combine each with height below so the spots don't stretch into
    // vertical streaks on the side facing along one projection.
    fibre=vec2(dot(VERTEX.xz,vec2(.81,.59)),dot(VERTEX.xz,vec2(-.59,.81)));
    fibre=fibre*17.3+fract(root*.347);
    // At the poles the two views blend evenly. At the equator prefer
    // the one facing the surface. No seams or UV cuts in either mesh.
    vec2 planar=vec2(dot(NORMAL.xz,vec2(.81,.59)),dot(NORMAL.xz,vec2(-.59,.81)));
    UV2.x=-.5-.5*(planar.x*planar.x-planar.y*planar.y);
   }
  }
 }
 if(!small && UV.y>1.5)cleft=vec2(2.*COLOR.a-1.,UV.y-2.);
 warmth=crown?.025:UV.y;
 shade=1.;
 if(small)shade=.58+.42*textureLod(occlusion,.5+root*shade_scale,0.).r;
}
void fragment(){
 vec3 base=dye;
 vec2 fleck=texture(ripples,fibre).gb;
 if(small && !shale && UV2.y<-.55){
  // Below the swash line the same ground-cover batches carry cockles.
  // Veins and the hinge use the mesh's own growth direction, with a
  // pixel-wide cut-off before a rib can turn into a moving stripe.
  float u=-UV2.x;
  float progress=-UV2.y;
  float reach=1.-smoothstep(.025,.156,fwidth(progress)+fwidth(u));
  if(progress>6.8){
   float ring=2.*length(vec2(u-.5,progress-7.5));
   float ripple=abs(fract(3.*ring+fleck.r*.52)-.5);
   float worn=1.-smoothstep(.035,.218,ripple);
   base*=1.+reach*(.35*ring-.48*worn);
  }else if(progress>4.5){
   float side=fibre.x+.093*fleck.x+.036*fleck.y;
   float split=abs(fract(side*5.)-.5);
   float scab=1.-smoothstep(.045,.18,split);
   float exposed=smoothstep(.41,.65,fleck.y+.17*cleft.x);
   base*=mix(.45,1.06,cleft.x);
   base*=1.+reach*((fleck.x-.44)*.92-.51*scab);
   base=mix(base,vec3(.72,.51,.285),(.09+.23*reach)*cleft.x*exposed);
  }else if(progress>2.5){
   float r=progress-3.;
   float b=smoothstep(.03,.42,r);
   float line=abs(fract(u*10.+.5)-.5);
   float lamella=(1.-smoothstep(.01,.18,abs(fract(r*5.+.13*fleck.r)-.5)));
   float vein=1.-smoothstep(.022,.19,line);
   float rim=smoothstep(.85,.997,r)*(1.-smoothstep(1.,1.08,r));
   base*=mix(.23,1.,b)*(1.-.74*smoothstep(1.,1.17,r));
   base*=1.+reach*(.44*vein-.21*lamella-.31*(1.-smoothstep(.012,.128,abs(line-.25))));
   base=mix(base,vec3(.99,.84,.63),reach*rim*.63);
   base+=vec3(.052,.070,.102)*reach*b*pow(1.-abs(dot(NORMAL,VIEW)),3.);
  }else{
   float run=progress-1.;
   float side=abs(2.*u-1.);
   float branch=abs(fract(run*5.3-.64*side)-.5);
   float ribs=1.-smoothstep(.012,.078,branch);
   float vein=1.-smoothstep(.02,.093,side);
   float edge=smoothstep(.81,1.,side);
   base*=mix(.27,1.,smoothstep(.0,.47,run));
   base*=1.+reach*(.47*vein+.19*ribs-.18*edge);
   base+=vec3(.044,.031,.007)*vein*reach*smoothstep(.18,.92,run);
  }
 }else if(shale){
  float root=smoothstep(-.04,.095,cleft.x+.079*(fleck.x-.5));
  base*=.63+.56*root;
  if(cleft.y>.001){
   vec3 grit_dye=pigment(texture(grit,fibre*.88+fleck*.037).rgb);
   float bed=brush ? fibre.x-.41*fibre.y+.52*cleft.x : UV2.y;
   bed+=fleck.x*.094+.037*fleck.y;
   float seam=abs(fract(bed*1.91)-.5);
   float detail=cleft.y*(1.-smoothstep(.014,.092,fwidth(bed)));
   float lip=1.-smoothstep(.013,.041,seam);
   float margin=1.-smoothstep(.017,.082,abs(seam-.061));
   base*=mix(vec3(1.),.45+grit_dye*1.82,cleft.y);
   base*=1.-.58*detail*lip;
   base=mix(base,pigment(leaf_tint.rgb),detail*margin*root*(.18+.37*fleck.y));
  }
#ifndef FRUIT_SOLID
 }else if(UV2.x>.5){
  vec2 tip=UV2-vec2(1.,0.);
  vec4 stencil=texture(sprays,tip);
  // A whole downsampled branch can lie below the leaf cutoff. Keep a
  // tapered core when only a handful of pixels represent its outline.
  vec2 footprint=fwidth(tip);
  float distant=smoothstep(.045,.27,max(footprint.x,footprint.y));
  float wedge=abs(2.*tip.x-1.)+.86*abs(1.84*tip.y-.82);
  float spine=1.-smoothstep(.64,1.02,wedge);
  // Mid-range foliage folds several near shoots into one spray.
  // Retain the dense heart before its leaflets become sub-pixel.
  float stout=(!small && UV.y>.4) ? .139 : 0.;
  if(stencil.a+spine*(distant*(brush ? .42 : .29)+stout)<.43-.37*stout)discard;
  base*=.36+.92*stencil.r;
 }else if(!small && UV.y>1.5){
  // Round the open shoulders of horizon foliage in fan coordinates.
  // Broad overlapping lobes survive minification. Drop the notches
  // once sub-pixel, with no additional texture or transparency pass.
  vec2 foot=fwidth(cleft);
  float resolved=1.-smoothstep(.12,.48,max(foot.x,foot.y));
  vec2 at=vec2(abs(cleft.x),cleft.y);
  vec2 heart=(at-vec2(.08,.38))*vec2(1.82,2.12);
  vec2 wing=(at-vec2(.56,.53))*vec2(2.98,4.05);
  vec2 tip=(at-vec2(.27,.754))*vec2(3.41,4.77);
  float bud=min(dot(heart,heart),min(dot(wing,wing),dot(tip,tip)));
  float veil=(fleck.g-.5)*.83;
  if(bud>1.42+resolved*(veil-.47))discard;
  base*=.94+.22*at.y-.14*at.x+resolved*(.07-.153*bud+.26*veil);
#endif
 }else if(!small && UV2.x>=-4. && UV2.x<=-3.){
  // Folded leaf at an apple stem. Its central rib and side veins follow
  // the blade, with the fine edges fading out before distance shimmer.
  float blade=abs(UV2.x+3.5)*2.;
  float lengthwise=UV2.y;
  float fade=1.-smoothstep(.054,.25,fwidth(lengthwise));
  float vein=abs(fract(6.2*lengthwise-blade*1.28)-.5);
  base*=.76+.34*lengthwise+.15*fleck.x;
  base+=vec3(.21,.29,.044)*fade*((1.-smoothstep(.006,.041,blade))
          +.38*(1.-smoothstep(.01,.07,vein))*(1.-blade));
 }else if(!small && UV.y<.08){
  if(UV2.x<-.5 && cleft.y>.001){
   // The same two texture reads provide the scales and their worn tips.
   // Vary the length of each furrow. Suppress fine edges before they
   // become single-pixel stripes on a receding twig.
   vec3 grain=texture(bast,fibre).rgb;
   float footprint=max(fwidth(fibre.x),fwidth(fibre.y));
   float detail=1.-smoothstep(.012,.067,footprint);
   float under=1.-smoothstep(.009,.33,cleft.x);
   float damp=bark_surface.z*under;
   float soft=smoothstep(.27,.68,fleck.y+.083*fleck.x);
   float split=(1.-smoothstep(.205,.485,grain.r))*(.52+.48*soft);
   float scar=smoothstep(.57,.83,grain.b)*detail;
   float ledge=clamp(.55*(grain.g-.5)-.27*split,-.39,.31);
   float value=.55+(grain.r-.55)*mix(.59,.98,soft);
   vec3 timber=base*mix(vec3(.51,.44,.43),vec3(1.63,1.59,1.36),value);
   timber*=1.+bark_cut.y*ledge*(.42+.58*detail);
   timber+=vec3(.104,.075,.039)*scar;
   float moss=smoothstep(.59,.834,grain.b*.36+fleck.x*.51+soft*.22+grain.r*.14);
   float stripe=.22*(1.-smoothstep(.29,.78,cleft.x))*bark_cut.z;
   vec3 growth=mix(vec3(.182,.25,.097),vec3(.283,.342,.168),soft);
   timber=mix(timber,growth*(.42+grain.r),min(.83,stripe+.69*damp)*moss);
   base=mix(base,timber,cleft.y);
  }else{
   base*=.79+.36*smoothstep(.23,.81,dot(fleck,vec2(.61,.39)));
  }
 }else if(!small && (abs(warmth-.112)<.0015 || abs(warmth-.36)<.0015)){
  // Fruit alone carries a negative second coordinate. A flower or
  // mushroom can interpolate through the same warmth on a single face.
  float top=smoothstep(-.44,.97,cleft.x);
  float wax=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
  vec3 skin=base*mix(vec3(.73,.58,.61),vec3(1.17,1.26,1.04),top);
  if(cleft.y>.001){
   float mark=clamp(-UV2.y-1.,0.,1.);
   if(orchard && UV2.y<-.5){
    // Apple pigment, wax bloom and tiny pale lenticels. Two filtered
    // views of the same field keep the fruit clear of cambium knots.
    vec3 favour=texture(cuticle,vec2(fibre.x,.59*mark+.053*fibre.y)).rgb;
    vec3 crosswise=texture(cuticle,vec2(fibre.y,.59*mark+.064*fibre.x)).rgb;
    vec3 peel=mix(favour,crosswise,smoothstep(.13,.87,-UV2.x));
    float cheek=smoothstep(.04,.27,mark)*(1.-smoothstep(.58,.93,mark));
    float fine=1.-smoothstep(.011,.074,fwidth(mark));
    float blush=smoothstep(.21,.83,peel.r);
    skin*=mix(vec3(1.),mix(vec3(1.08,1.12,.89),vec3(.79,.52,.74),smoothstep(.12,.91,mark)),cleft.y);
    skin*=1.+cleft.y*cheek*(.17*blush-.085+.11*(peel.g-.5));
    skin+=cleft.y*cheek*(vec3(.066,.032,.006)*blush
           +vec3(.016,.022,.029)*peel.g*wax+fine*vec3(.49,.285,.111)*peel.b);
   }else if(UV2.y<-.5){
    float mottling=texture(ripples,fibre*1.36).g;
    // Broad shadow at the join, a narrower rim on the raised edge.
    // Fade the narrowest highlight first as the fold becomes subpixel.
    float rim=smoothstep(.62,.98,mark);
    float fine=1.-smoothstep(.055,.29,fwidth(mark));
    float line=fine*smoothstep(.82,.97,mark);
    float valley=1.-smoothstep(.06,.48,mark);
    skin*=1.+cleft.y*(.18*rim-.34*valley+.09*(mottling-.5));
    vec3 glow=mix(vec3(.45,.92,1.),vec3(1.,.62,.19),smoothstep(-.08,.23,base.r-base.b));
    float energy=warmth>.3 ? 1. : 0.;
    skin+=cleft.y*glow*((.044+.089*energy)*rim+(.13+.14*energy)*line+.053*wax*rim);
   }else{
    float freckles=smoothstep(.67,.86,texture(ripples,fibre*1.36).g);
    skin+=cleft.y*vec3(.174,.093,.027)*freckles;
   }
   // The soft sky reflection belongs to the world. Only the actual
   // specular response to the sun follows the viewing direction.
   vec3 normal_world=mat3(INV_VIEW_MATRIX)*NORMAL;
   float bloom=smoothstep(.935,1.,dot(normal_world,vec3(-.42,.61,.67)));
   skin+=cleft.y*top*((.016+.052*top)*wax+.082*bloom*bloom)*vec3(.86,.9,1.);
  }
  base=skin;
 }
 base*=small ? .72+.49*fleck.x : .89+.16*fleck.x;
 ALBEDO=base*shade;
 EMISSION=ALBEDO*light_filter*(vec3(.41,.48,.52)+warmth);
 if(OUTPUT_IS_SRGB){
  ALBEDO=sqrt(ALBEDO);
  EMISSION=sqrt(EMISSION)*.87;
 }
}
void light(){
 float incidence=dot(NORMAL,LIGHT);
 float wrap=LIGHT_IS_DIRECTIONAL ? .035+.238*smoothstep(-.52,.91,incidence) : max(incidence,0.)/PI;
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
 // The waxy apple skin alone catches the broad reflection of the sun.
 if(orchard && LIGHT_IS_DIRECTIONAL && abs(warmth-.112)<.0015){
  float glint=smoothstep(.71,1.,dot(reflect(-LIGHT,NORMAL),VIEW));
  DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*vec3(1.,.86,.72)*max(incidence,0.)*glint*(.035+.052*glint);
 }
}
