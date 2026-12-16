// SPDX-License-Identifier: GPL-3.0-or-later
// A shell outside the hull, inside the flight scene. The opening reveals
// actual geometry as well as the sky. Nothing is composited over the helm.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform vec3 departure_axis=vec3(0.,0.,-1.);
uniform vec4 departure : source_color;
uniform vec4 arrival : source_color;
uniform float transit_intensity=1.;
uniform bool simple_field=false;
uniform float elapsed=0.;
uniform float charge=0.;
uniform float progress=0.;
uniform float cover=0.;

void fragment(){
 vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*VERTEX);
 vec3 axis=normalize(mix(departure_axis,vec3(0.,0.,-1.),smoothstep(.0,.48,progress)));
 vec3 side=normalize(cross(axis,vec3(0.,1.,0.)));
 vec2 p=vec2(dot(ray,side),dot(ray,cross(side,axis)));
 float r=length(ray-axis);
 float a=atan(p.y,p.x+.000001);
 float t=elapsed;
 float transfer=smoothstep(.12,.88,progress);
 vec3 dye=mix(departure.rgb,arrival.rgb,transfer);
 float opening=1.-cover;
 float mouth=.035+1.40*opening*opening;
 // Project long folds down the walls. Increasing travel moves detail
 // outward even while progress waits for the destination.
 float z=1./(.115+r);
 float travel=z+1.37*t;
 float curve=a+.26*r+.095*sin(3.*a+.74*z+.54*t);
 vec2 circle=vec2(cos(curve),sin(curve));
 float n=texture(eddies,circle*.54+vec2(.051*travel,.09)).r;
 float m=texture(eddies,circle*.94+vec2(.19*n,.115*travel)).r;
 float fold=curve+.064*(n-.5)+.021*(m-.5);
 float lobe=.5+.5*cos(7.*fold+1.24*sin(3.*fold+.26*z));
 float fine=.5+.5*cos(39.*fold+1.85*sin(5.*a-.4*z));
 float wake=smoothstep(.23,.76,.64*n+.36*m);
 float filaments=pow(fine,9.)*(.08+.92*wake);
 if(!simple_field){
  float grain=texture(eddies,vec2(1.72*sin(4.*fold),.22*travel+.46*m)).r;
  float threads=pow(.5+.5*cos(113.*fold+grain*3.+n),8.);
  filaments+=.53*threads*grain*smoothstep(.38,.79,m);
 }
 // Successive depths share a horizon, with a few broken crests passing
 // the canopy. No repeating full-screen flashes.
 float swell=.5+.5*cos(travel*3.5+2.3*n+.65*sin(2.*a));
 float crest=pow(swell,13.);
 float rays=(.007+.67*filaments)*(.18+.82*lobe)*(.41+.59*swell);
 float cloud=(.039*wake+.32*wake*wake)*(.035+.965*lobe*lobe);
 vec3 pearl=vec3(.78,.92,1.);
 vec3 mist=mix(vec3(.12,.052,.47),dye,smoothstep(.18,.68,m));
 float front=1.-smoothstep(1.,1.81,r);
 float horizon=exp(-r*7.);
 vec3 space=vec3(.002,.003,.012)+dye*.007;
 vec3 light=mist*(cloud+rays+.065*crest*wake)+pearl*.15*filaments*crest;
 // Thin curved highlights mark successive layers of the field.
 float thread=abs(sin(4.*fold+.53*z+.48*n+.19*t));
 float ridge=exp(-58.*thread);
 light+=mix(dye,pearl,.56)*ridge*(.13+.78*wake)*(.09+.91*swell);
 light*=mix(.32,1.,front)*smoothstep(.031,.24,r);
 light+=dye*(.26*horizon+.43*exp(-abs(r-.064)*73.));
 light+=pearl*exp(-r*43.)*.77;
 float edge=r-mouth-.054*(n-.5)-.034*(m-.5);
 float lip=exp(-abs(edge)*33.)*(.22+.67*wake);
 light+=mix(dye,pearl,.36)*lip;
 float opacity=mix(smoothstep(-.13,.15,edge),1.,smoothstep(.58,1.,cover));
 opacity*=smoothstep(0.,.33,cover);
 if(charge>0.){
  // Only a few faint threads gather ahead while the pilot can still abort.
  opacity+=(1.-opacity)*charge*charge*front*(.06+.34*wake)*(.23+.77*lobe);
  light+=dye*charge*exp(-abs(r-.08-.33*(1.-charge))*66.);
 }
 vec3 colour=space+transit_intensity*light;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 colour=pow(max(colour,vec3(0.)),vec3(.65));
 #endif
 ALBEDO=colour;
 ALPHA=opacity;
}
