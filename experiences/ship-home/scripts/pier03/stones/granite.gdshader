// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Coordinates stay on the rock even when the flight frame turns.
uniform sampler2D granite: source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D fault: filter_linear_mipmap,repeat_enable;
uniform sampler2D ripples: filter_linear_mipmap,repeat_enable;
varying vec3 shore;
varying vec3 face;
varying float close_up;

void vertex(){
 shore=VERTEX;
 face=NORMAL;
 close_up=1.-smoothstep(14.,77.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}

// Keep the stipple round on every side, including faces nearly parallel
// to the shear of the broader, lower-frequency strata.
vec3 stipple(vec3 p, vec3 w) {
 return texture(ripples,p.zy).rgb*w.x + texture(ripples,p.xz).rgb*w.y + texture(ripples,p.xy).rgb*w.z;
}
void fragment(){
 vec3 n=normalize(face);
 vec3 axis=n*n;
 vec3 area=abs(cross(dFdx(shore),dFdy(shore)));
 area/=max(.0000001,area.x+area.y+area.z);
 axis*=axis*(.12+area);
 axis/=max(.001,axis.x+axis.y+axis.z);
 vec3 p=shore*vec3(.214,.317,.214);
 vec2 plane=shore.xz+shore.y*vec2(.73,.83);
 vec3 deep=stipple(shore*.076,axis);
 vec3 stain=stipple(shore*.286+.048*deep,axis);
 vec3 tile=texture(granite,p.zy).rgb*axis.x
          +texture(granite,p.xz).rgb*axis.y
          +texture(granite,p.xy).rgb*axis.z;
 float waterline=1.-smoothstep(-.95,-.59,shore.y+.085*(stain.r-.5));
 float bed=shore.y*.74-.078*shore.x+.043*shore.z+.42*deep.y+.14*stain.b;
 float seam=1.-smoothstep(.016,.07,abs(fract(bed)-.5));
 float light_seam=smoothstep(.84,.96,fract(bed+.04))*.31;
 float grain=stain.r;
 if(close_up>.015){
  vec3 vein=texture(fault,plane*.245).xyz*2.-1.;
  vec3 grit=stipple(shore*2.82,axis);
  float oblique=smoothstep(.04,.55,abs(dot(n,vec3(-.73,1.,-.83))));
  vec3 edge=vec3(vein.x,-vein.y,.71*vein.x)*oblique+.245*(grit-.5);
  n=normalize(n+(edge-n*dot(edge,n))*close_up*.78);
  grain=mix(grain,grit.g,close_up);
 }
 vec3 mineral=COLOR.rgb*(.25+1.53*tile)*(.76+.38*stain.b+.17*grain);
 mineral*=1.-.25*seam-.34*UV.y;
 mineral+=vec3(.25,.218,.158)*light_seam*(.24+.73*stain.r);
 // Patina collects in the upward-facing cracks. The shadowed undersides
 // keep a plum tint and the tide line exposes smooth, darkened stone.
 float layer=.47*n.y+.29*deep.g+.51*stain.b+.21*grain+.16*UV.y;
 float moss=min(1.,COLOR.a*1.13)*smoothstep(.687,.885,layer)*(1.-.85*waterline);
 vec3 turf=mix(vec3(.037,.089,.012),vec3(.239,.319,.044),smoothstep(.18,.85,.6*grain+.4*stain.g));
 float lichen=smoothstep(.681,.772,.51*stain.g+.32*grain+.17*deep.r)*smoothstep(-.2,.58,n.y);
 vec3 flora=mix(mineral,turf,moss);
 vec3 base=mix(flora,vec3(.56,.572,.282),lichen*.74);
 vec3 shadow=mix(vec3(.194,.176,.247),vec3(1.),smoothstep(.13,.99,UV.x));
 base*=shadow*(1.-.48*waterline);
 NORMAL=normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
 ALBEDO=base;
 ROUGHNESS=mix(.84+.11*moss,.31,waterline);
 SPECULAR=.24+.22*waterline;
}
