// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
// Signed travel (96 m), secondary clock (48 s), head lift, relief valve.
uniform vec4 run;
uniform float direction;
varying vec3 water; // lateral, travel, channel
varying vec3 seam;  // signed roller, airborne, bank
const float CYCLE = 6.28318530718;

void vertex() {
	float kind = UV2.x;
	float main_channel = 1.0-step(.5,kind);
	float race = step(.5,kind)*(1.0-step(1.5,kind));
	float glass = step(1.5,kind);
	float phase = mix(run.x,2.*run.y,race);
	float speed = mix(direction,1.,race);
	float x = UV.x;
	float body = .80+.20*run.z-.31*run.w;
	float width = mix(1.,body,main_channel);
	float s = UV.y;
	float fall = COLOR.r;
	float loop = (s+speed*.23*abs(x)-phase)/1.5;
	float wave = sin(CYCLE*loop+1.11*sin(x*5.2+run.y*CYCLE*.125));
	float swirl = sin(CYCLE*((s-.75*phase)*.5+x*1.29));
	float toe = UV2.y;
	float bank = COLOR.b;
	float roller = toe*toe*(.66-.34*speed*sign(toe));
	float lift = roller*(.123+.069*wave+.023*swirl);
	lift += (.016+.025*fall)*wave+.013*swirl;
	float alive = (1.-glass)*(1.-COLOR.g);
	float pour = race*run.w+1.-race;
	VERTEX.x += x*(width*pour-1.)+.041*wave*bank*alive;
	VERTEX.y += lift*alive-.124*race*(1.-run.w);
	VERTEX.z += (.070*swirl+.073*wave*roller)*fall*alive;
	water = vec3(x,s,kind);
	seam = vec3(toe,fall,bank);
}

void fragment() {
	float glass = step(1.5,water.z);
	float race = step(.5,water.z)*(1.-glass);
	float speed = mix(direction,1.,race);
	float phase = mix(run.x,2.*run.y,race);
	float clock = run.y;
	float x = water.x*(1.+glass*5.);
	float y = water.y*(1.+glass*3.);
	float toe = seam.x;
	float fall = seam.y;
	// Long streams separate as they accelerate. Fixed ridges steer the
	// same moving ribbons through the three drops and receiving pools.
	vec2 shore = vec2(.102*x,.049*y);
	vec4 bed = texture(ripples,shore+vec2(clock/48.,0.));
	float bend = (.111+.31*(1.-fall))*(bed.b-.5);
	float axis = x+bend+.047*sin(4.*x+clock*CYCLE*.125);
	vec4 stripe = texture(ripples,vec2(axis*.157,(y-phase)*.03125)+.029*bed.bg);
	vec4 jet = texture(ripples,vec2(axis*.41,(y-phase)*.0625)+.064*stripe.gr);
	vec4 cells = texture(ripples,vec2(axis*.16,(y-phase*.75)*.125)+.10*stripe.gb);
	float long_line = smoothstep(.27,.77,.69*stripe.b+.31*jet.g);
	float edge = smoothstep(.84,1.,seam.z);
	float side = speed*toe;
	float roller = smoothstep(.0,1.,abs(toe))*(.73-.30*side);
	float scour = smoothstep(.0,.8,abs(toe))*(.68+.23*side);
	float veils = smoothstep(.55,.83,.58*stripe.g+.42*jet.b);
	float curve = abs(x)*(.21+.15*fall)+.17*(bed.g-.5);
	float drift = .23*(stripe.b-.5)+.163*(cells.g-.5);
	float comb = (y-phase+speed*curve+drift)/1.5;
	float aa = clamp(fwidth(comb),.008,.14);
	float crest = .5+.5*cos(CYCLE*comb);
	float shell = .5+.5*cos(CYCLE*(comb+.127*speed+.107*(jet.b-.5)));
	float line = smoothstep(.955-aa,.998,crest);
	float lace = smoothstep(.971-aa,1.,shell);
	float brash = smoothstep(.27,.65,.66*cells.b+.34*jet.g);
	float peaks = line*(.17+.63*brash)+.37*lace*brash;
	float foam = roller*(.38+brash*.41+.58*cells.a)+.20*scour*veils;
	foam += peaks*(.69-.35*fall+.46*roller)+.23*veils+.24*cells.a*(.33+scour);
	foam += edge*(.13+.25*brash);
	float light = .245*fall+.395*long_line+.18*stripe.g+.22*scour;
	vec3 deep = mix(vec3(.015,.178,.295),vec3(.028,.265,.40),run.z);
	vec3 sun = mix(vec3(.062,.795,.841),vec3(.21,.884,.74),run.z);
	vec3 color = mix(deep,sun,clamp(light,0.,1.));
	color += vec3(.111,.148,.181)*smoothstep(.37,.72,jet.b);
	color *= 1.-.29*COLOR.g-.17*edge;
	vec3 pearl = mix(vec3(.94,1.,.96),vec3(1.,.93,.69),.26*race);
	color = mix(color,pearl,clamp(foam,0.,1.));
	// The glass witness is close enough to see the paired arrow fletches
	// carried with the current even when the gate is outside the lens.
	float flight = abs(fract((y-phase+speed*abs(x)*.66)/1.50+.50)-.50);
	float mark = 1.-smoothstep(.093,.12,flight);
	color = mix(color,mix(color*.69,pearl,mark),glass);
	ALBEDO = OUTPUT_IS_SRGB ? color : color*color;
}
