// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec4 channel : source_color;
uniform vec4 shallows : source_color;
uniform vec3 light_filter = vec3(1.);
uniform vec4 flow; // wind, rain, IslandCoast.clock
uniform float reach;
uniform float plunge;
uniform float spoke_length;
// One chord, its two elliptic radii and the matching sheet interval.
uniform vec4 window[39];
varying vec4 feed; // upstream metres, lateral metres, across sheet, sheet id
varying vec4 bank; // island position, signed travel phase, sheet fraction
varying vec3 look;
varying float volume;

vec3 pigment(vec3 c) {
	return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}

float apron(float u) {
	return smoothstep(.0,.09,min(u,1.-u));
}

// Keep the timing of island_falls through the first row. Negative travel
// continues onto the lagoon, with more widely spaced crests at the outlet.
float head(float u, float id, float drop, float travel) {
	float ripple = sin(22.*u+id*19.+.48*sin(drop*6.-flow.w*2.2));
	return .5+.5*cos(travel-flow.w*5.6+3.*ripple);
}

void vertex() {
	int j = 3*INSTANCE_ID;
	vec4 chord = window[j];
	vec4 axes = window[j+1];
	vec4 sheet = window[j+2];
	float u = VERTEX.x;
	float d = max(.0,VERTEX.z);
	float row = sheet.w > .0 ? max(.0,-VERTEX.z) : .0;
	float fall = sheet.x+u*sheet.y;
	vec2 axis = mix(normalize(axes.xy),normalize(axes.zw),u);
	// The original sheet is split on the upper-left/lower-right
	// diagonal. Interpolate on its two faces instead of extruding a
	// cylinder. The non-spilling rows fold flat at the precise rim.
	vec2 advance = plunge*(max(.0,row-u)*axes.xy+min(row,u)*axes.zw);
	vec2 p = chord.zw*u + advance - axis*d;
	vec2 at = p+chord.xy;
	float travel = 4.*row-d*(4./plunge+1.28*d/(6.+d));
	float power = head(fall,sheet.z,.2*row,travel);
	float spilling = apron(fall);
	float pressure = spilling*(1.-smoothstep(.28,5.,d))*(1.-smoothstep(.0,.81,row));
	float energy = .64+.23*length(flow.xy)+.26*flow.z+.15*dot(flow.xy,axis);
	float lift = pressure*(.018+.135*power*power)*energy;
	VERTEX = vec3(p.x,.008+lift-row*sheet.w,p.y);
	look = CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	feed = vec4(d,fall*spoke_length/max(.1,sheet.y),fall,sheet.z);
	bank = vec4(at,travel,row);
	volume = energy;
}

void fragment() {
	float d = feed.x;
	float x = feed.z;
	float row = bank.w;
	float fall = apron(x);
	float wet = (1.-smoothstep(.67*reach,reach,length(look)))*(1.-smoothstep(14.,24.,d));
	wet *= mix(1.,fall,step(.0001,row))*(1.-smoothstep(.21,1.,row));
	float t = flow.w;
	vec3 v = normalize(look);
	// Refracted water below the crests moves more slowly than the
	// surface. Both populations travel towards decreasing d. A fixed
	// windward patch changes their relative strengths, not the clock.
	vec2 shelf = bank.xy-v.xz*.32/max(.47,abs(v.y));
	vec4 bed = texture(ripples,shelf*.012+flow.xy*.01+t*vec2(.002,-.0013));
	float rough = smoothstep(.24,.76,bed.b+.17*(volume-.8));
	float along = feed.y+feed.w*48.;
	float bend = .46*sin(along*.57+.47*bed.b)+.7*(bed.b-.5);
	float twist = along + (.14+.41*rough)*sin(.44*along-.73*d+.69*t);
	vec2 lanes = vec2(twist,bank.z-5.6*t);
	vec4 streak = texture(ripples,lanes*vec2(.092,.008)+.035*bed.gr);
	vec4 curds = texture(ripples,lanes*vec2(.23,.065)+.058*streak.bg);
	vec4 surface = texture(ripples,bank.xy*.075+t*vec2(-.009,.017)+.04*bed.bg);
	float side = smoothstep(.08,.44,fall);
	float torn = mix(surface.b,streak.b,side)-.5;
	float curl = mix(surface.g,curds.b,side)-.5;
	float line = bend*side+.66*torn+.31*curl;
	float aa = clamp(fwidth(bank.z)*.19,.018,.22);
	float tilt = .5+.5*sin(.55*t+1.7*bed.b+dot(bank.xy,vec2(-.47,.23)));
	float toe = d-(.19+.36*rough+.24*tilt+.42*line);
	float lip = 1.-smoothstep(.047,.125+aa,abs(toe));
	float lace = 1.-smoothstep(.014,.05+aa,abs(toe-.19-.26*curl));
	float rush = 1.-smoothstep(1.1,6.5,d);
	float speed = head(x,feed.w,.2*row,bank.z);
	// Thin double scallops converge on broad runs of bright water.
	// Drop the trailing line across the smooth patches between runs.
	float wave = bank.z-5.6*t+2.7*line+1.35*sin(1.17*along+.23*d)+.56*streak.g;
	float front = .5+.5*cos(wave);
	float comb = smoothstep(.873-aa*.46,.985,front);
	float echo = smoothstep(.906-aa*.26,.998,.5+.5*cos(wave+1.15+.74*curl));
	float breaks = smoothstep(.25,.69,.64*curds.b+.36*streak.b+.16*rough);
	float veil = smoothstep(.17,.55,streak.b+.19*curl);
	float scalp = smoothstep(.27,.8,torn+.5+.14*surface.a+.13*tilt);
	float spill = fall*mix(.52,1.,rough);
	float ribbons = comb*(.16+.84*breaks)+.46*echo*breaks;
	float pressure = rush*speed*speed;
	float pearl = (lip+.38*lace)*(.29+.71*scalp)+.16*surface.a*rush;
	pearl += spill*(ribbons*(.65+.26*rush)+pressure*(.23+.71*breaks)+.45*curds.a*veil);
	pearl *= .85+.22*volume;
	float veil_depth = mix(.67,.36,fall)*rush+spill*(.22+.34*veil);
	float edge = 1.-smoothstep(.0,1.7,d);
	float glaze = (1.-smoothstep(2.,11.,d))*(.06+.26*rough);
	float shade = clamp(veil_depth+glaze+.17*edge-.21*pearl,.0,.88);
	vec3 deep = pigment(channel.rgb);
	vec3 pool = pigment(shallows.rgb);
	vec3 froth = mix(vec3(.84,.98,.97),pool,.12);
	vec3 jade = mix(deep*.64,pool,.31*rough+.17*tilt+.28*fall*speed);
	jade += vec3(.044,.18,.18)*(pressure*fall+.17*surface.a);
	float foam = clamp(pearl,.0,.97);
	float opacity = shade+(1.-shade)*foam;
	vec3 color = mix(jade,froth,foam/max(.001,opacity))*light_filter;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(.0),color)) : color;
	ALPHA = opacity*wet;
}
