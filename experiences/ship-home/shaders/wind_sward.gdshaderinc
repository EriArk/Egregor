// SPDX-License-Identifier: GPL-3.0-or-later
// In metres on the bed, never in screen space. Broad runs of bent grass
// flank the brighter dry comb. The second scale splits it at rock seams,
// so the long slopes have growth even when individual blades are culled.
vec3 wind_sward(vec3 turf, vec3 stone, vec3 n, vec2 p, float height, vec2 warp,
                float bed, float grain, float span, out float cliff) {
 float meadow=smoothstep(4.,21.,height);
 float lee=smoothstep(-.72,.71,dot(n.xz,vec2(-.72,.69))+.58*warp.y);
 vec2 axis=vec2(.872,.49);
 vec2 path=vec2(dot(axis,p),dot(vec2(-axis.y,axis.x),p));
 // The wind lays broad swathes across each bank. Fine growth varies
 // the value within a swathe without turning every tuft into dry straw.
 vec2 loam=path+warp*vec2(1.9,1.25)+vec2(bed*.7,height*.27);
 float comb=texture(eddies,loam*vec2(.014,.038)+warp.yx*.019).r;
 float tufts=texture(eddies,loam.yx*vec2(.153,.084)+.012*grain).r;
 float assembly=.40*bed+.13*grain+.37*comb+.10*tufts;
 float old=smoothstep(.29,.78,assembly+.08*warp.x+.12*(.45-lee));
 float dried=smoothstep(.52,.84,assembly+.09*meadow-.12*lee);
 vec3 green=turf*vec3(.60,.70,1.04);
 vec3 herb=turf*vec3(1.01,.91,1.10);
 vec3 lawn=mix(green,herb,old);
 lawn=mix(lawn,vec3(.46,.40,.22),dried*(.06+.24*meadow));
 lawn*=.949+.061*comb+.041*tufts;
 // Eroded stripes widen into scree higher up, breaking at the grain
 // boundaries instead of wrapping a contour all the way round a hill.
 float jointed=span*.092+.87*warp.x+.64*warp.y+.21*bed+.097*grain;
 float band=.43+.16*sin(6.28318*jointed)+.20*(bed-.5);
 float ribs=sin(.091*path.x+warp.y*2.6);
 float exposure=(.92-n.y)*2.33+.13*meadow+.16*(.36-lee)+.17*ribs;
 float seam=.54*(bed-.5)+.48*(comb-.5)+.26*(tufts-.5)+.22*(grain-.5);
 float cuts=smoothstep(.29,.93,exposure+seam);
 float gravel=smoothstep(.01,.28,exposure+.72*seam);
 vec3 rind=stone*mix(vec3(.66,.73,.88),vec3(1.12,1.06,.86),band+.35*(grain-.5));
 rind*=.74+.31*bed+.17*tufts;
 cliff=max(cuts,1.-smoothstep(.56,.82,n.y+.044*warp.y));
 lawn=mix(lawn,mix(rind,herb,.27),gravel*(.22+.23*meadow));
 return mix(lawn,rind,cliff);
}
