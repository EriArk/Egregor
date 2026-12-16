// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform vec3 observer;
uniform float field_time=0.;
uniform float current_rate;
uniform float visibility=1.;
uniform float field_intensity=1.;
uniform bool simple_field=false;
varying float phase;
varying float weight;
varying flat float fibre;

void vertex(){
 // Tangent faces along the stream, not the screen. Widen only across
 // the line of sight, fading end-on folds and close crossings.
 vec3 point=VERTEX-observer;
 float dist=max(length(point),.001);
 vec3 side=cross(point/dist,NORMAL);
 float aspect=length(side);
 fibre=CUSTOM0.a;
 phase=UV2.y;
 float width=UV2.x;
 side/=max(aspect,.001);
 // The apparent curvature increases as the line turns end-on. Keep
 // the inner edge inside its local radius of curvature so it can't fold.
 float radius=aspect*aspect/max(abs(dot(CUSTOM0.xyz,side)),.0001);
 float cap=min(dist*.72,.70*radius);
 float half_span=cap*width/sqrt(width*width+cap*cap);
 weight=smoothstep(.095,.41,aspect)*smoothstep(.065,.64,half_span/width)*COLOR.a;
 if(fibre>.5){
  weight*=smoothstep(.14,.94,dist)*(1.-smoothstep(5.,14.,dist));
  if(dist>=16. || (simple_field && fibre>2.5))half_span=0.;
 }
 point+=side*UV.y*half_span*.74;
 // Match the depth of nearby objects. Extend the outer reaches of each
 // arch beyond the normal cockpit far plane without changing its near clip.
 vec3 view=mat3(MODELVIEW_MATRIX)*point*1000.;
 POSITION=PROJECTION_MATRIX*vec4(view,1.);
 POSITION.z=max(POSITION.z,CLIP_SPACE_FAR*POSITION.w);
}
void fragment(){
 float u=UV.x;
 float y=UV.y;
 float t=field_time*current_rate;
 float energy;
 vec3 tint=COLOR.rgb;
 if(fibre>.5){
  // Along is in kilometres here. A travelling pulse passes over the
  // fixed wisp. Filter the thin core to keep subpixel features stable.
  float run=u-.37*t;
  float pulse=.5+.5*sin(.74*run+phase);
  float n=texture(eddies,vec2(run*.074,phase)).r;
  float offset=.29*sin(1.46*u+phase)+.25*(n-.5);
  float v=y+offset;
  float width=max(.044,.63*fwidth(v));
  float thread=exp2(-v*v/(width*width))*(.034/width);
  float split=v-.23*sin(.95*u+phase+n);
  float plume=.26*exp2(-v*v*51.)+.057*exp2(-v*v*6.)+.18*exp2(-split*split*180.);
  energy=(thread+plume)*(.055+.47*pulse)*(.07+smoothstep(.33,.80,n));
  tint=mix(tint,vec3(.84,.94,1.),.23*thread);
 }else{
  float speed=.48+.12*sin(phase*2.);
  float run=u-t*speed;
  float bend=.185*sin(u*.73-t*.57+phase)+.096*sin(1.36*u-t*.78+phase*4.);
  float v=y-bend;
  // Shear multiple soft waves along the arch. All travel outward, including
  // when the player stops moving. The source and distant stars stay sharp.
  float n=texture(eddies,vec2(.064*run,phase+.31*v+.03*u)).r;
  float m=texture(eddies,vec2(.084*run-.021*t+phase,.67*v+.09*n)).r;
  v+=(n-.5)*.13+(m-.5)*.064;
  float wisp=v+.19*sin(1.14*u-.55*t+phase+1.75*n);
  float curl=v-.23*cos(u*1.08-.44*t+phase+1.4*m);
  float wave=.5+.5*sin(2.6*run+phase+1.6*n+1.9*v);
  float veil=exp2(-4.1*v*v)*(.09+.95*n*n);
  float body=exp2(-27.*v*v)*(.21+.86*m)+.57*exp2(-46.*wisp*wisp);
  float fine=exp2(-127.*curl*curl)+.63*exp2(-238.*wisp*wisp);
  float dust=m;
  if(!simple_field){
   dust=texture(eddies,vec2(run*.39,1.35*v+.23*n+phase)).r;
   float ripple=sin(32.*v+8.*n+3.2*dust+1.4*run);
   fine+=exp2(-8.*v*v)*(.5+.5*ripple)*smoothstep(.36,.84,dust);
  }
  // Keep moving highlights, leave space between the layers transparent.
  float opening=smoothstep(.25,.76,.52*n+.29*m+.19*dust);
  energy=(.018*veil+.075*body+.045*fine)*(.22+1.13*wave+.25*dust);
  energy*=.15+.85*opening;
  float crest=v+.084*sin(1.77*run+phase+2.4*dust);
  float streak=exp2(-580.*crest*crest)+.65*exp2(-330.*wisp*wisp);
  energy+=.126*streak*(.16+.84*wave)*(.22+.97*dust);
  tint=mix(COLOR.rgb,vec3(.89,.95,1.),smoothstep(.61,1.,wave)*.09);
 }
 vec3 light=tint*energy*field_intensity;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 light=pow(max(light,vec3(0.)),vec3(.72));
 #endif
 ALBEDO=light;
 ALPHA=visibility*weight*(1.-smoothstep(.52,1.,abs(y)));
}
