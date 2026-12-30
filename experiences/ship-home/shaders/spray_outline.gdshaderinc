// SPDX-License-Identifier: GPL-3.0-or-later
// Keep the same folded outline when native groves meet the larger fen trees.
vec2 spray_core(vec2 tip){
  // A whole downsampled branch can lie below the leaf cutoff. Keep a
  // tapered core when only a handful of pixels represent its outline.
  vec2 footprint=fwidth(tip);
  float distant=smoothstep(.045,.27,max(footprint.x,footprint.y));
  float wedge=abs(2.*tip.x-1.)+.86*abs(1.84*tip.y-.82);
  float spine=1.-smoothstep(.64,1.02,wedge);
  return vec2(spine,distant);
}
float spray_outline(vec2 cleft,float green){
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
  float veil=(green-.5)*.83;
  if(bud>1.42+resolved*(veil-.47))return -1.;
  return .94+.22*at.y-.14*at.x+resolved*(.07-.153*bud+.26*veil);
}
