// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://shaders/pools/tides.gdshaderinc"
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec3 bowl;
uniform vec3 shallows;
varying vec2 at;
varying vec2 wind;
varying float fade;
varying float draft;

// Evaluate at the 44 samples around each rim. Keep the same origin for
// the shell, the water level and the listening camera. Flow only bends
// toward the edges. A different geology therefore also changes the surf.
uniform int formation;
varying float contour_delta;

float profile(vec2 p, float seed) {
	vec2 q = p * vec2(1.37,2.13);
	float r = length(q);
	vec2 u = q / max(.001,r);
	float sin2 = 2. * u.x * u.y;
	float cos2 = u.x*u.x - u.y*u.y;
	float cos3 = cos2*u.x - sin2*u.y;
	float sin3 = sin2*u.x + cos2*u.y;
	float width = .06*(seed-.5);
	float d;
	if (formation==0) {
		// Orchard: five shallow flutes in a scallop of chalk.
		d = r*(.98+.122*(sin3*cos2+cos3*sin2)+.071*u.y);
	} else if (formation==1) {
		// Autumn shale: an oblique, pointed leaf.
		q.y += q.x*.20;
		d = mix(length(q),abs(q.x)+abs(q.y),.62)*(.93+u.x*.135);
	} else if (formation==2) {
		// Prism: refraction breaks sharply across a six-sided seam.
		q.x += q.y*.19;
		d = max(abs(q.y),.866*abs(q.x)+.50*abs(q.y))*1.09;
	} else if (formation==3) {
		// Peat: four lobes and a notch at the head.
		d = r*(.99+.157*(cos2*cos2-sin2*sin2)-.090*sin3);
	} else if (formation==4) {
		// Reeds: a sinuous cut with an open inlet on one bank.
		q.y += .44*q.x*(1.-1.85*q.x*q.x);
		d = length(q*vec2(1.12,.96))*(1.+.12*u.x);
	} else if (formation==5) {
		// Steppe sandstone: the wind wears out a long horseshoe.
		q.y += .59*q.x*q.x;
		d = length(q*vec2(.87,1.21));
	} else {
		// Ember: offset angular seams between basalt heads.
		q = vec2(.92*q.x-.39*q.y,.92*q.y+.39*q.x);
		d = max(abs(q.x),abs(q.y))+max(.0,(abs(q.x)+abs(q.y))*.73-.60)*.35;
	}
	return (clamp(d,.73*r,1.43*r)-r+width*sin2)*smoothstep(.14,.47,r);
}

uniform vec4 strand[5]; // left bank, inland left, right bank, inland right

// Interpolate the local profile to feather the advancing edge of the tide.
float sand(vec2 p, vec4 properties) {
	vec4 edge = strand[int(properties.g*5.)];
	vec2 side = mix(edge.xy,edge.zw,step(0.,p.x));
	vec2 ends = mix(vec2(.0,.33*properties.a),side,abs(p.x)/.88);
	return mix(ends.x,ends.y,(p.y-.68)/.33);
}

void vertex() {
	mood = attention(INSTANCE_CUSTOM);
	vec2 p = VERTEX.xz;
	wind = vec2(dot(weather.xy,MODEL_MATRIX[0].xz),dot(weather.xy,MODEL_MATRIX[2].xz));
	float energy = .45+.56*length(wind)+.44*weather.z;
	float t = cycle.x;
	float slope = smoothstep(.50,.72,length(p));
	float crest = sin(13.*p.y+4.*p.x-3.19*t+mood.x*6.)+.47*cos(21.*p.x+12.*p.y+1.83*t);
	// Still at the animal's feet. The exposed edge returns into the
	// old wash above the opaque sea instead of forming a vertical step.
	float outside = smoothstep(.73,.997,UV.x);
	float ground = sand(p,INSTANCE_CUSTOM);
	float surface = mix(level()+.0055*energy*slope*crest,.0061,outside);
	float apron = smoothstep(.48,.66,p.y);
	draft = mix(.22,surface-ground,apron);
	VERTEX.y = mix(surface,min(.111,max(surface,ground+.004)),apron);
	contour_delta = profile(p,mood.x);
	at = p;
	glance = CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz-mat3(MODEL_MATRIX)*VERTEX;
	fade = view_fade(length(MODELVIEW_MATRIX[3].xyz));
}

float rain_ring(vec2 p, float t) {
	vec2 cell = floor(p);
	float q = fract(.574*cell.x+.762*cell.y);
	vec2 d = fract(p)-.5+.19*sin(cell.yx*4.71);
	float age = fract(t+q);
	float line = abs(length(d)-age*.41);
	return (1.-smoothstep(.008,.041+fwidth(p.x),line))*(1.-age)*smoothstep(.56,.78,q);
}

void fragment() {
	float t = cycle.x;
	float id = mood.x;
	float night = 1.-cycle.y;
	vec2 p = at;
	float distance_to_shell = length(p);
	float skirt = smoothstep(.219,.459,distance_to_shell);
	vec3 v = normalize(glance);
	// Different depths move at different speeds in the same inlet.
	vec2 run = vec2(.018*wind.x,.031+.019*wind.y);
	vec4 tide = texture(ripples,p*.193+vec2(id,-t*.013));
	vec4 ripple = texture(ripples,p*vec2(.378,.294)-t*run+.052*tide.gr);
	vec4 shine = texture(ripples,p*.54+.041*ripple.gb+vec2(.016*t,-.027*t));
	float bend = .103*(ripple.b-.5)+.052*(tide.g-.5);
	float r = length((p+vec2(.59*bend,bend))*vec2(1.37,2.13)) + contour_delta;
	float rise = .5+.5*sin(6.7*p.y-2.3*t+.57*tide.g+6.28*id);
	float bank = r-.749-.068*cycle.z-bend;
	float shallows_depth = smoothstep(.21,1.29,r+.28*(tide.b-.49));
	float lip = 1.-smoothstep(.003,.048,abs(bank+.043*rise));
	float ridge = .83+.137*rise+.104*(ripple.g-.5);
	float comb = 1.-smoothstep(.004,.021+fwidth(r),abs(r-ridge-bend));
	float net = smoothstep(.32,.71,.59*shine.g+.41*shine.b);
	float air = .34+.45*length(wind)+weather.z*.3;
	float shimmer = smoothstep(.33,.74,.62*ripple.b+.38*shine.g);
	vec2 slope = air*(.39*(ripple.rg-.5)+.21*(shine.gr-.5));
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	float fresnel = pow(1.-min(1.,abs(dot(n,v))),3.);
	float gleam = smoothstep(.44,.91,shine.b+fresnel*.11);
	vec3 deep = mix(bowl*.67,bowl*1.21,tide.g);
	vec3 color = mix(deep,shallows,.64*shallows_depth+.16*shimmer);
	color += vec3(.12,.27,.29)*(.15*rise+.22*ripple.a+.51*shine.a);
	// The living fringe is brighter on the outer flank. Keep the dark
	// centre quiet enough to read a small conch at every phase.
	float veil = 1.-smoothstep(.03,.36,abs(bank));
	float crest = lip*(.17+.83*shimmer)+comb*(.35+.74*shimmer);
	float listen = mood.y*(.53+.47*cos(21.*r-4.6*t));
	float visor = 14.3*r+3.18*shine.g+dot(n,v)*7.25+id*6.+1.48*rise;
	vec3 opal = .59+.37*cos(visor+vec3(.0,2.01,4.34));
	float rim = skirt*(.16+.84*veil);
	float pearl = rim*(.41+.27*net+.28*fresnel+.18*listen);
	color = mix(color,opal*vec3(.85,.96,1.13),pearl);
	float nursery = step(2.5,cycle.w);
	float pulse = .5+.5*sin(2.77*p.x+5.3*p.y-2.07*t);
	color += tip*veil*(.108+night*.13+.16*nursery*pulse);
	color += vec3(.27,.51,.56)*net*rim*(.3+.54*shimmer);
	color += vec3(.77,.96,1.)*gleam*(.055+.24*fresnel);
	float drops = rain_ring(p*2.93,t*1.27)*weather.z;
	// Broken ribbons reach different heights along the actual sand slope.
	float depth = draft+.014*(rise-.47)+.031*(ripple.b-.48);
	float runup = 1.-smoothstep(.001,.016+fwidth(depth),abs(depth-.021));
	float froth = skirt*(.28+.32*air+.24*listen)*crest+.26*drops;
	froth += runup*(.23+.64*shimmer);
	color = mix(color,nacre,min(.79,froth));
	float glimmer = veil*(night*.34+.46*mood.y+.23*mood.z);
	ALBEDO = daylight(color,glimmer);
	// Low shells show through the clear film until the incoming tide
	// fills the hollows. The perimeter feathers into the host lagoon.
	float opacity = mix(.93,.49+.19*cycle.z,skirt)+.39*froth+.28*rim;
	opacity = max(opacity,.91*(1.-smoothstep(.01,.15,abs(p.y-.68))));
	ALPHA = fade*(1.-smoothstep(.80,1.,UV.x))*clamp(opacity,.0,.98)*smoothstep(.0,.027,depth);
}
