// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Local illumination follows the craft through the same dark approach as
// Crown's lanterns. Small sky occluders are baked into the enamel at source.
uniform vec4 registry; // yard, side looking at us, phase, district number
uniform vec3 stripe;
uniform vec4 engine;   // supplied seconds, thrust, brake, shaft angle
uniform vec4 orders;   // run, clamp, door, transfer
uniform vec4 banks;    // three real lamp voltages and highlighted bank
uniform float stage;
varying vec3 paint;
varying vec3 point;
varying vec3 wash;
varying flat float finish;
varying flat float part;

mat2 rot(float a) {
	float c=cos(a), s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	float mark = round(COLOR.a*255.);
	part = floor(mark/16.);
	finish = mod(mark,16.);
	point = VERTEX;
	float side = sign(point.x);
	float door = orders.z;
	float lock = orders.y;
	if (part>=1. && part<=3. && side==registry.y) {
		if (part==1.) {
			VERTEX.z += sign(point.z+2.35)*.711*smoothstep(.17,.78,door);
		} else {
			// First turn the second tread about the moving book hinge,
			// then carry both halves around the sill. Axes parallel to Z.
			if (part==3.) {
				vec2 knuckle = vec2(side*2.637,-.056);
				mat2 toe = rot(side*PI*smoothstep(.42,1.,door));
				VERTEX.xy = knuckle + toe*(VERTEX.xy-knuckle);
				NORMAL.xy = toe*NORMAL.xy;
			}
			vec2 pivot = vec2(side*2.584,-.912);
			mat2 leaf = rot(-side*1.77*smoothstep(0.,.57,door));
			VERTEX.xy = pivot + leaf*(VERTEX.xy-pivot);
			NORMAL.xy = leaf*NORMAL.xy;
		}
	} else if (part==9. || part==14.) {
		float travel = .27*sin(.2*engine.w)*(1.-lock)+.26*lock;
		mat2 slew = rot(part==14. ? -.4*engine.w : travel);
		vec2 pivot = vec2(0.,part==14. ? -1.98 : 2.68);
		VERTEX.xz = pivot + slew*(VERTEX.xz-pivot);
		NORMAL.xz = slew*NORMAL.xz;
	} else if (part==10.) {
		mat2 spin = rot(-engine.w);
		VERTEX.xy = UV + spin*(VERTEX.xy-UV);
		NORMAL.xy = spin*NORMAL.xy;
	} else if (part==11.) {
		bool tender = registry.x<.5;
		vec2 hinge = tender ? vec2(side*3.402,.076) : vec2(side*2.04,.10);
		float fold = tender ? .27*lock+.105*engine.y : -.104*engine.y+.122*lock;
		mat2 wing = rot(side*fold);
		VERTEX.xy = hinge + wing*(VERTEX.xy-hinge);
		NORMAL.xy = wing*NORMAL.xy;
	} else if (part==12.) {
		mat2 reel = rot(.3*engine.w);
		vec2 axle = vec2(2.158,2.68);
		VERTEX.yz = axle + reel*(VERTEX.yz-axle);
		NORMAL.yz = reel*NORMAL.yz;
	}
	// Broad warm key, cool bay on the reverse face, bounce from the apron.
	vec3 n = NORMAL;
	float sun = max(dot(n,normalize(vec3(.376,.86,-.492))),0.);
	float sky = max(dot(n,normalize(vec3(-.664,.32,.671))),0.);
	float floor_light = max(-n.y,0.);
	wash = vec3(.448,.532,.665)+vec3(.686,.522,.351)*sun
		+ vec3(.172,.242,.301)*sky+vec3(.204,.131,.064)*floor_light;
	paint = COLOR.rgb;
	if (finish==2.) {
		paint *= vec3(1.+.067*sin(registry.z),.982+.085*cos(registry.z),.98+.093*sin(registry.z));
	} else if (finish==5.) {
		paint = stripe*(.21+.83*max(max(paint.b,paint.g),paint.r));
	} else if (finish==15.) {
		paint = mix(paint,paint*stripe,.24);
	}
}

void fragment() {
	float t = engine.x;
	vec3 ref = reflect(-VIEW,NORMAL);
	float rim = 1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float frost = rim*rim;
	float high = smoothstep(.10,.57,ref.y)*(1.-smoothstep(.62,.96,ref.y));
	float pane = smoothstep(.48,.76,ref.x)*smoothstep(-.06,.55,ref.y);
	vec3 reflection = vec3(.36,.64,.84)*(.77*high+pane);
	reflection += vec3(1.,.635,.263)*smoothstep(.38,.82,-ref.x)*smoothstep(-.78,.24,ref.y);
	vec3 c = paint*wash;
	float scale = max(length(dFdx(point)),length(dFdy(point)));
	float detail = 1.-smoothstep(.008,.036,scale);
	float fleck = sin(274.*point.x+31.*point.z)*sin(201.*point.y+107.*point.z);
	float brush = sin(91.*point.z+2.2*sin(41.*point.x+11.*point.y));
	float grain = (.025*brush+.048*fleck)*detail;
	if (finish==1.) {
		// Hammered brightwork has warm highlights even in space.
		c *= .95+grain+.12*ref.y;
		c += paint*(.492*reflection+.143*frost);
	} else if (finish==3. || finish==15.) {
		c *= .69-.18*ref.y;
		c += reflection*.447+vec3(.123,.254,.368)*frost;
		if (finish==15.) {
			float cells = abs(fract((point.y+point.z)*6.)-.5);
			c *= .892+.108*smoothstep(.02,.069,cells);
		}
	} else if (finish==2. || finish==4. || finish==5.) {
		c *= .97+grain;
		c += (.113+.126*frost)*reflection + vec3(.038,.073,.093)*frost;
		// A few rows of small paint checks on the tool hatches.
		if (finish==5.) {
			float lines = point.z*4.+point.y*2.2+registry.w;
			float sash = smoothstep(.18,.245,point.y)*(1.-smoothstep(.294,.311,point.y));
			c = mix(c,vec3(.98,.825,.512),sash*step(.55,fract(lines*.7)));
		}
	} else if (finish==6.) {
		float flux = .963;
		if (part==7.) {
			float beat = fract(t*.71+registry.z*.159);
			flux = .59+.83*(1.-smoothstep(.025,.131,abs(beat-.278)));
		} else if (part==8.) {
			flux = .515+.164*stage+.333*orders.z+.34*orders.w;
		} else if (part==13.) {
			flux = .713+.417*sin(t*3.26+registry.z);
		}
		c = paint*flux+vec3(.121,.087,.062)*flux*frost;
	} else if (finish==7.) {
		// Square vestibule windows and lit ends of the berry bins.
		float shade = smoothstep(-.3,.701,point.y);
		float bay = .76+.08*sin(point.z*4.83+registry.z)+.11*stage;
		c = paint*(.496+.532*shade)*bay+vec3(.156,.131,.058)*shade;
		c += reflection*.292+vec3(.135,.055,.021)*orders.w;
	} else if (finish==14.) {
		// A lit deck on the far side of the pressure glass. The lamp
		// shifts behind the sill as the visitor walks by the porthole.
		vec2 uv = UV;
		float radius2 = dot(uv,uv);
		float bevel = smoothstep(.57,1.,radius2);
		vec2 bay = uv+.29*ref.xy;
		float table = smoothstep(-.56,-.46,bay.y);
		float glow = smoothstep(-.67,.49,bay.y);
		float cabin = .716+.082*sin(point.z*3.67+registry.z)+.099*stage;
		float line = 1.-smoothstep(.037,.108,abs(bay.y-.419));
		float warm = step(.69,paint.r);
		vec3 bunk = paint*(.349+.268*table+.477*glow)*cabin;
		bunk += vec3(.136,.218,.112)*glow+vec3(.088,.072,.036)*line;
		bunk += vec3(.101,.057,.018)*orders.w;
		c = mix(paint*(.42+.422*glow),bunk,warm)*(1.-.438*bevel);
		c += reflection*(.498-.313*warm)+vec3(.061,.133,.18)*frost;
		float glint = 1.-smoothstep(.034,.113,abs(uv.x+.552*uv.y-.834));
		c += vec3(.144,.174,.18)*glint*detail;
	} else if (finish==12.) {
		// Bonded rubber target with two shallow machined rings.
		vec2 local = part==5. ? point.xz : point.yz-vec2(.0,.70);
		float r = length(local);
		float turned = smoothstep(.219,.226,r)*(1.-smoothstep(.235,.243,r));
		turned += smoothstep(.331,.34,r)*(1.-smoothstep(.36,.372,r));
		c = paint*(.684+.316*turned+grain)+reflection*(.061+.086*turned);
		c += vec3(.044,.082,.101)*frost;
	} else if (finish==8. || finish==9.) {
		float power = finish==8. ? engine.y : engine.z;
		c = mix(vec3(.048,.109,.154),paint,.137+.957*power);
		c += paint*(.071+.059*sin(t*14.+point.x*11.))*power+.174*frost*power;
	} else if (finish==10.) {
		float voltage = part==4. ? banks.x : (part==5. ? banks.y : banks.z);
		float chosen = 1.-step(.5,abs((part-4.)-banks.w));
		vec3 lamp = part==4. ? vec3(1.,.21,.129) :
			(part==5. ? vec3(1.,.701,.174) : vec3(.131,1.,.713));
		float flash = chosen*(.249+.211*sin(t*5.));
		lamp = mix(lamp,vec3(1.,.91,.668),orders.w*.77);
		c = lamp*(.24+.82*voltage+flash+.14*orders.y)+.11*frost;
	} else {
		c *= .924+grain;
		c += reflection*(finish==11. ? .025 : .103);
		c += vec3(.069,.103,.141)*frost;
	}
	c = clamp(c,vec3(.0),vec3(1.));
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
}
