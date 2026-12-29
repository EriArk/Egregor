// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

// Surface and machine part occupy the low and high nibbles of vertex alpha.
uniform vec3 pigment;
uniform vec4 season; // local breeze, daylight, lamp, dry / ready
uniform vec4 travel; // shade arc, bell lift, ring travel, tray
uniform vec4 force;  // primer depth, pressure dial, handwheel, growth
uniform float pulse;
varying flat float finish;
varying flat float part;
varying vec3 point;

mat2 turn(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	float tag = round(COLOR.a*255.);
	finish = mod(tag,16.);
	part = floor(tag/16.);
	point = VERTEX;
	float t = season.x;
	if (part == 1. || part == 2.) {
		vec2 hub = vec2(1.08,-.035);
		mat2 arc = turn(part==1. ? travel.x : -travel.x);
		VERTEX.xz = hub+arc*(point.xz-hub);
		NORMAL.xz = arc*NORMAL.xz;
	} else if (part == 3.) {
		VERTEX.y += travel.y;
	} else if (part == 4.) {
		VERTEX.y += travel.z;
	} else if (part == 5. || part == 6.) {
		vec2 axis = part==5. ? vec2(.318,1.542) : vec2(.312,1.086);
		mat2 arc = turn(part==5. ? force.z : force.y);
		VERTEX.xy = axis+arc*(point.xy-axis);
		NORMAL.xy = arc*NORMAL.xy;
	} else if (part == 7.) {
		VERTEX.y -= force.x;
	} else if (part == 8.) {
		// The apex bends with the stem. During watering the extra
		// displacement grows from zero at each leaf's attachment.
		float crown = smoothstep(.0,.56,point.y);
		float leaf = finish==5. ? UV.y*UV.y : 0.;
		float reach = .27+.73*force.w;
		float breathe = sin(2.4*t-7.*point.y+3.*point.x);
		VERTEX.xz *= reach*(1.+leaf*(.086*pulse-.112*(1.-force.w)));
		VERTEX.y += leaf*(.079*(1.-force.w)+.021*pulse+.004*breathe);
		VERTEX.y *= force.w;
		VERTEX.x += crown*(.012*breathe+.012*pulse)*force.w;
	} else if (part == 10.) {
		float tip = smoothstep(.15,.371,point.y);
		VERTEX.x += tip*.008*sin(2.2*t+10.*point.x+float(INSTANCE_ID));
	} else if (part == 11.) {
		VERTEX.z += travel.w;
	} else if (part == 12.) {
		// A travelling ripple across both tied trunks, stronger at the tips.
		float leaf = (finish==5. || finish==7.) ? clamp(UV.y,.0,1.) : .0;
		float flex = smoothstep(.99,1.69,point.y)*(.007+.013*leaf*leaf);
		float wind = sin(1.9*t-3.3*point.x+point.y);
		VERTEX.x += flex*wind;
		VERTEX.z += flex*sin(1.1*t+2.1*point.y-2.*point.x);
		VERTEX.y += flex*leaf*.61*wind;
	} else if (part == 15.) {
		// Mechanical sight glass. The real water line falls under load.
		float level = clamp(.124+.831*season.z+.296*travel.z-.98*force.x,.1,1.);
		VERTEX.y = 1.037+(point.y-1.037)*level;
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 n = NORMAL;
	if (!FRONT_FACING) {
		n = -n;
		NORMAL = n;
	}
	float rim = 1.-clamp(abs(dot(n,VIEW)),.0,1.);
	float edge = rim*rim;
	float night = 1.-season.y;
	float lamp = season.z;
	float rough = .61;
	float shine = .17;
	float glow = .096+.086*night;
	vec3 spec = vec3(.0);
	vec3 ray = reflect(-VIEW,n);
	float footprint = max(length(dFdx(point)),length(dFdy(point)));
	float detail = 1.-smoothstep(.002,.008,footprint);
	float strip = smoothstep(.33,.68,ray.y)*(1.-smoothstep(.72,.92,ray.y));
	float blue = smoothstep(.55,.83,ray.x)*smoothstep(-.28,.514,ray.y);
	float gold = smoothstep(.356,.793,-ray.x)*smoothstep(-.381,.523,ray.y);
	vec3 window = (.68*strip+.52*blue)*vec3(.633,.889,1.)+.594*gold*vec3(1.,.61,.28);
	if (finish==1. || finish==15.) {
		float polish = finish==1. ? 1. : .64;
		rough = .287;
		shine = .29;
		c *= .902+.091*ray.y+.036*detail*sin(1062.*point.y);
		spec = c*polish*(.57*window+.225*edge);
	} else if (finish==0.) {
		float grain = point.y*195.+point.z*83.+1.3*sin(point.x*9.+point.z*18.);
		c *= .976+.059*detail*sin(grain)+.056*sin(.179*grain);
		rough = .54;
		spec = c*.071*edge;
	} else if (finish==2. || finish==13. || finish==8.) {
		if (finish==13.) {
			c = pigment*vec3(1.09,1.02,1.02)*(.16+c.g*.924);
		}
		rough = .26;
		shine = .31;
		spec = (.166+.19*edge)*window+.093*edge;
		if (finish==8.) {
			float wet = .5+.5*sin(158.*point.y+8.*season.x+51.*point.x);
			spec += .142*c*wet*edge;
			glow += .143+.103*lamp;
			if (part==15.) spec += smoothstep(1.621,1.646,point.y)*vec3(.35,.88,.93);
		}
	} else if (finish==3. || finish==12. || finish==14.) {
		float weave = sin(763.*(point.y+point.z))*sin(784.*(point.x+.34*point.z));
		c *= 1.+.099*detail*weave;
		rough = .89;
		if (part==9.) glow += .058;
	} else if (finish==5. || finish==7.) {
		// Folded leaves carry a pale centre vein, fine angled nerves and
		// a brighter growing edge. The fine comb fades before it aliases.
		float u = abs(UV.x);
		float tip = clamp(UV.y,.0,1.);
		float mid = 1.-smoothstep(.0,.108,u);
		float angle = abs(fract(5.*tip-.691*u)-.5);
		float fine = 1.-smoothstep(.0,.12,angle);
		float leaf = finish==5. ? 1. : .26;
		c *= 1.+leaf*(.173*mid+.143*fine*detail+.16*u*u*u);
		c += vec3(.075,.084,.025)*leaf*mid*detail;
		rough = .52;
		shine = .15;
		glow += .052+.13*edge;
		spec = (.079+.091*edge)*window*c;
	} else if (finish==9. || finish==11.) {
		float crystal = finish==9. ? 1. : .0;
		rough = .324-.09*crystal;
		shine = .35;
		glow += .098+.17*crystal;
		spec = (.22+.26*crystal)*window+c*edge*.227;
	} else if (finish==6.) {
		c *= .71+.18*night+.15*lamp;
		glow += .43+.32*night+.31*lamp;
		spec = vec3(.18,.099,.01)*edge;
	} else if (finish==10.) {
		vec3 lit = mix(vec3(.28,1.,.913),vec3(1.,.84,.281),max(season.w,.0));
		lit = mix(lit,vec3(1.,.353,.062),max(-season.w,.0));
		c = mix(vec3(.159,.285,.26),lit,min(1.,1.42*lamp));
		glow += lamp*(.417+.43*pulse+.177*night);
		spec = .132*edge*lit;
	}
	if (part==8.) {
		// A soft moving band follows the inspection ring around the plant.
		float gap = point.y*force.w-(.606+travel.z);
		float glow_band = 1.-smoothstep(.0,.159,abs(gap));
		spec += (.29*glow_band+.153*pulse)*lamp*c*vec3(.704,1.,.93);
		glow += .12*lamp;
	}
	vec3 light = c*glow+spec;
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
	EMISSION = OUTPUT_IS_SRGB ? light : light*light;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
