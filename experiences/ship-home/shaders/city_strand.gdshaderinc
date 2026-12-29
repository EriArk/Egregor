// SPDX-License-Identifier: GPL-3.0-or-later
// Threshold only, inside the weathered land branch. All distances follow
// the existing triangles. Negative offset is inland along a survey spoke.
vec3 city_strand(vec3 ground, vec3 n, vec2 p, float height, vec2 shore,
                 vec2 warp, float bed, float grain, float cliff, float eye2,
                 out float cover) {
 cover=0.;
 if(shore.x< -48. || height>7.5 || height< -.4 || shore.y<.5) return ground;
 // Keep the old apron, channel, deeds and their banks. Round the setback
 // outside their bounds so a headland never ends at a rectangle corner.
 vec2 gap=max(abs(p-vec2(-13.,9.))-vec2(148.,116.),vec2(0.));
 float outside=smoothstep(0.,169.,dot(gap,gap));
 float channel=smoothstep(40.,60.,p.y)*(1.-smoothstep(40.,53.,abs(p.x+24.)));
 float open_coast=outside*(1.-channel)*smoothstep(-48.,-34.,shore.x);
 if(open_coast<.001) return ground;

 // The same lee as Headland.soundings and the same set as the skerries.
 // A broad fan can run up a gentle hollow. At a nose it pinches out,
 // leaving pebble ribbons between the projecting beds of slate.
 float lee=.51+.21*sin(dot(p,vec2(.037,.042)))+.28*cos(dot(p,vec2(-.017,.028)));
 float drift=sin(dot(p,vec2(.058,-.031)));
 float fines=bed-.5;
 float flecks=grain-.5;
 float shelter=lee-.135*drift+.28*warp.y+.18*fines;
 float fan=smoothstep(.14,.84,shelter);
 float steep=1.-smoothstep(.77,.982,n.y);
 float reach=mix(7.,34.,fan)+9.*warp.x+5.*fines;
 float runup=mix(1.16,5.65,fan)+1.55*warp.y+.95*fines;
 float nose=(-shore.x-reach)*.16;
 float grade=height-max(.56,runup*(1.-.54*steep));
 float margin=max(nose,grade)+.64*flecks+.36*fines;
 float toe=1.-smoothstep(.11,.94,height+.2*flecks);
 cover=open_coast*max(toe,1.-smoothstep(-.91,1.27,margin))*(1.-.78*cliff);
 if(cover<.001) return ground;

 // Pale shell sand, an iron-rich fan and cool rolled stone. The outgoing
 // tide leaves a darker, broken seam along the foot of each pocket.
 float iron=smoothstep(-.5,.64,drift+.63*warp.x+.57*fines);
 vec3 sand=mix(vec3(.925,.868,.69),vec3(.79,.504,.234),iron);
 float slate=smoothstep(.24,.74,.48-.39*drift+.46*fines+.51*warp.y);
 vec3 gravel=mix(vec3(.486,.424,.345),vec3(.209,.277,.286),slate);
 float washed=height+.29*flecks+.51*fines+.35*warp.y;
 float wet=1.-smoothstep(.02,.84,washed);
 float sorting=shelter-.24*steep-.17*wet+.32*flecks;
 float shingle=1.-smoothstep(.16,.54,sorting);
 vec3 colour=mix(sand,gravel,shingle);
 colour*=.94+.21*fines+.19*flecks+.115*warp.x;
 colour=mix(colour,colour*vec3(.56,.65,.74),wet);
 // Old wrack under the saltbush breaks up the landward edge. No decal,
 // displaced vertices, animation or unfiltered distant stone pattern.
 float wrack=smoothstep(-1.67,-.36,margin)*(1.-toe)*smoothstep(.22,.69,bed+.26*warp.x);
 colour=mix(colour,vec3(.326,.347,.152),wrack*.54);
 if(light_detail>0 && eye2<3025.) {
  vec2 q=vec2(.87*p.x+.49*p.y,.87*p.y-.49*p.x);
  float chips=texture(pebbles,q*vec2(.234,.347)+warp*.21+fines*.051).r;
  float gap_line=1.-smoothstep(.012,.117,chips);
  float lip=smoothstep(.035,.139,chips)*(1.-smoothstep(.15,.31,chips));
  float close=1.-smoothstep(144.,3025.,eye2);
  colour*=1.+close*(.04+.78*shingle)*(.14*lip-.29*gap_line);
  // Low ridges left by the receding swash. Use screen derivatives to
  // retire the smallest grains without stippling a distant beach.
  vec2 footprint=fwidth(q);
  float resolve=1.-smoothstep(.018,.105,footprint.x+footprint.y);
  float ripple=dot(q,vec2(11.,6.7))+6.2*grain+4.1*warp.x;
  float crest=sin(ripple+sin(q.y*1.43+drift)*2.);
  float grains=texture(eddies,q*vec2(.91,1.68)+warp*.51).r;
  float shell=smoothstep(.75,.89,grains+.14*lip);
  float line=1.-smoothstep(.05,.16,abs(washed-.56+.12*grains));
  colour*=1.+close*resolve*((1.-shingle)*.096*crest+.51*(grains-.5)+.044*lip);
  colour=mix(colour,vec3(.944,.82,.61),shell*close*resolve*(.4+.34*line));
  colour*=1.-.16*line*close*(.47+.53*shingle);
 }
 return mix(ground,colour,cover);
}
