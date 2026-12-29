// SPDX-License-Identifier: GPL-3.0-or-later
// One opaque material per room. Vertex alpha carries a finish from studio.py.
// UV2 holds occlusion and short lamp bounce, in the Lantern mesh layout.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D wool : repeat_disable, filter_linear_mipmap;
uniform sampler2D parquet : repeat_disable, filter_linear;
uniform vec3 sky;
uniform vec3 bank;
uniform vec3 trim;
uniform vec3 trade;
uniform vec3 fabric;
uniform float phase;
uniform float pattern;
uniform vec4 time_light; // host clock, daylight, stove, family stage
uniform vec4 sitting; // served, occupied seats, toast, speaker

varying vec3 paint;
varying vec3 point;
varying vec3 normal_local;
varying flat vec3 observer;
varying flat int finish;

vec2 turn(vec2 q, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c*q.x-s*q.y,s*q.x+c*q.y);
}

void vertex() {
	observer = transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	finish = int(round(COLOR.a*255.));
	float t = time_light.x;
	float heat = time_light.z;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	vec3 dye = COLOR.rgb;
	if (finish == 6) dye *= trim;
	if (finish == 10) dye *= trade;
	if (finish == 17 || finish == 22) dye *= fabric;
	if (finish == 14) {
		float k = max(0.,p.y-.227);
		float wave = sin(t*9.+p.z*33.)+.64*sin(t*13.+p.z*17.);
		p.y = .226+k*(.19+.79*heat+.115*wave);
		p.z += k*k*.47*wave;
		dye.g *= 1.+.17*wave;
	} else if (finish == 15 || finish == 16 || finish == 19) {
		// The stove reads heat. The regulator reads the actual daylight ratio.
		// Its slow pendulum runs only while the host advances the room.
		float side = sign(p.x);
		float centre = finish==15 ? 1.852 : (finish==16 ? 1.665 : 1.746);
		float angle = finish==19 ? .174*sin(t*3.+phase)
			: 1.806-3.612*(finish==15 ? time_light.y : heat);
		vec2 q = turn(vec2((p.z-.8)*side,p.y-centre),angle);
		p.yz = vec2(q.y+centre,.8+q.x*side);
		vec2 j = turn(vec2(n.z*side,n.y),angle);
		n.yz = vec2(j.y,j.x*side);
	} else if (finish == 5 && p.z < -4.48) {
		float weight = smoothstep(.8,2.92,p.y);
		p.x += weight*(.043*sin(t*.875+p.z)+.019*sin(t*1.65+p.y*3.));
		p.z += weight*.027*cos(t*1.25+p.x);
	} else if (finish == 20) {
		p.x += .111*sin(p.y+2.*p.z+.45*t);
		p.y += .086*sin(p.x*2.+.7*t+phase);
		dye *= .77+.23*sin(1.25*t+p.z*5.+phase);
	} else if (finish == 22) {
		p.x += .019*sin(2.*p.z+1.375*t);
	}
	VERTEX = p;
	point = p;
	normal_local = n;
	paint = dye*dye;
}

// Continuously lit back of the open court. The foreground channel, posts,
// trellis, beds and trees are separate pieces with real walking parallax.
vec3 horizon(vec3 p, vec3 v, float day) {
	vec2 q = vec2(p.x+p.z*.216,p.y) - .54*v.xy;
	float ripple = texture(grain,q*.081).b-.5;
	float h = q.y-1.29;
	float ridge = .192*sin(2.1*q.x+phase)+.087*sin(4.1*q.x)+.12*ripple;
	float mist = smoothstep(-.35,2.43,h+.15*ripple);
	vec3 light = mix(vec3(1.24,.76,.417),sky*vec3(.741,.91,1.14),mist);
	vec3 dark = mix(vec3(.126,.298,.449),vec3(.019,.047,.179),mist);
	vec3 field = mix(dark,light,day);
	field += (vec3(.154,.131,.099)+.21*day)*smoothstep(.011,.27,ripple+.084*sin(4.58*h));
	vec2 cell = q*6.;
	float star = fract(sin(dot(floor(cell),vec2(11.75,63.87)))*356.41);
	float pin = (1.-smoothstep(.021,.128,length(fract(cell)-.5)))*step(.896,star);
	field += (1.-day)*pin*smoothstep(.18,.86,h);
	vec2 orb = vec2(p.x-1.337-.487*cos(phase),h-1.923);
	float radius = length(orb);
	field += mix(vec3(.54,.79,.95),vec3(.76,.419,.17),day)
		*(1.-smoothstep(.427,.452,radius)+.21/(.48+radius*radius));
	vec3 distance_tint = mix(vec3(.024,.095,.168),.65*bank*bank,day);
	field = mix(.29*field+distance_tint,field,smoothstep(.22+ridge,.289+ridge,h));
	float shore = .105*sin(3.42*q.x)+.171*sin(1.25*q.x+phase)+.144*ripple;
	return mix(.084*field+.721*distance_tint,field,smoothstep(shore-.1,shore+.026,h));
}

vec3 stained(vec3 p, vec3 v, float day) {
	vec2 q = vec2(abs(p.x)>4.15 ? p.z : p.x,p.y)-v.xy*.14;
	vec2 glass = texture(grain,q*vec2(.39,.19)).rb-.5;
	float stripe = .5+.5*cos(q.x*18.+glass.y*2.);
	vec3 outside = mix(vec3(.094,.212,.369),.81*sky,day);
	outside *= .724+.285*smoothstep(.98,2.4,q.y+.35*glass.y);
	vec3 wash = mix(vec3(.964,.443,.117),outside,smoothstep(.99,1.494,q.y));
	if (p.z>4.) wash = vec3(.966,.464,.136);
	return wash*(.96+.163*stripe+.306*glass.x)+.091*glass.y;
}

vec3 yarn(vec2 uv) {
	vec3 pick = texture(wool,vec2(uv.x,(uv.y+pattern)/3.)).rgb;
	vec3 local = mix(trade,trim,.74);
	vec3 border = mix(vec3(.582,.207,.087),vec3(1.,.799,.459),
			smoothstep(.653,.84,pick.b));
	vec3 base = mix(vec3(.049,.018,.024),local*local*1.19,clamp(pick.r*2.37,0.,1.));
	base = mix(base,fabric*fabric*1.15,clamp(pick.g*2.32,0.,1.));
	return mix(base,border,clamp(pick.b*1.51,0.,1.));
}

float pool(vec3 d, float radius) {
	float q = max(0.,1.-dot(d,d)/(radius*radius));
	return q*q;
}

void fragment() {
	vec3 p = point;
	vec3 n = normalize(normal_local);
	vec3 v = normalize(observer-p);
	float day = time_light.y;
	float heat = time_light.z;
	float t = time_light.x;
	vec3 light;
	vec3 warm = vec3(1.,.542,.214);
	vec3 cool = mix(vec3(.257,.564,1.),sky,.63*day);
	if (finish == 12) {
		light = horizon(p,v,day);
	} else if (finish == 23) {
		light = stained(p,v,day);
	} else if (finish == 13) {
		float r = texture(grain,p.xz*.29+vec2(.012,.023)*t).b-.5;
		float ripple = sin(p.z*38.+p.x*2.7+t*1.5+r*2.);
		light = mix(vec3(.024,.103,.158),sky*vec3(.133,.429,.418),day);
		light += (.146+.182*day)*cool*smoothstep(.79,1.,ripple+.313*r);
	} else if (finish==4 || finish==11 || finish==20) {
		float strength = finish==4 ? 1.417 : (finish==11 ? .784 : .466);
		light = strength*paint+.083;
		if (finish==20) light *= .871-.426*day;
	} else if (finish==14 || finish==21) {
		float fire = heat*(.881+.119*sin(7.*t+33.*p.z));
		light = paint*(finish==14 ? .143+1.803*fire : .053+1.536*fire);
	} else {
		vec3 grain_at = texture(grain,UV).rgb-.5;
		vec3 base = paint;
		float metal = float(finish==1 || finish==19);
		float polish = .021;
		if (finish==0) {
			float knots = texture(grain,UV*vec2(.624,.511)).g-.5;
			base *= clamp(1.+.853*grain_at.g+.43*grain_at.b+.66*knots,.52,1.61);
			polish = .029;
		} else if (finish==1 || finish==2 || finish==8 || finish==19) {
			base *= 1.+.296*grain_at.b+.212*grain_at.r;
			polish = .063+.206*metal;
		} else if (finish==18 || finish==24) {
			base = yarn(finish==24 ? UV.yx : UV);
			base *= .982+.46*grain_at.b;
			polish = .009;
		} else {
			base *= 1.+.412*grain_at.b+.236*grain_at.g;
			if (finish==17 || finish==10) {
				float line = abs(fract(5.*UV.y)-.5);
				base *= .881+.253*smoothstep(.292,.479,line);
			}
		}

		float rim = 1.-clamp(abs(dot(n,v)),0.,1.);
		rim *= rim;
		float high = smoothstep(2.371,4.624,p.y);
		vec2 wall = vec2(4.4,4.)-abs(p.xz);
		float side = smoothstep(-.15,.904,min(wall.x,wall.y));
		float up = max(0.,n.y);
		float skyward = max(0.,dot(n,vec3(-.298,.492,-.818)));
		float key = max(0.,dot(n,vec3(.403,.777,.48)));
		float sill = max(0.,dot(n,vec3(-sign(p.x)*.794,.477,-.314)));
		vec3 air = mix(vec3(.09,.112,.192),vec3(.231,.247,.317),day);
		vec3 bounce = vec3(1.,.783,.529)*(.118+.354*key)*(.69+.31*day);
		vec3 fill = air+bounce+cool*(.189+.981*day)*(.76*skyward+.412*sill+.09*up);
		fill *= (1.-.387*high)*(.747+.253*side);
		float contact = UV2.x;
		bool floor_plane = p.y<.026 && n.y>.716 && p.z>=-4.02;
		bool plank = abs(p.y-.761)<.003 && n.y>.84 && abs(p.x)<1.49 && abs(p.z+1.38)<.841;
		bool service = abs(p.y-.884)<.022 && n.y>.898 && abs(p.x)>3.071 && abs(p.z-.8)<1.216;
		if (floor_plane || plank || service) {
			vec2 at = vec2(144.,128.)+32.*p.xz;
			if (plank) at = vec2(56.,288.)+35.*vec2(p.x,p.z+1.38);
			if (service) {
				at = vec2(p.x<0. ? 156. : 244.,288.)+vec2(34.*(p.z-.8),40.*(abs(p.x)-3.52));
			}
			vec3 baked = texture(parquet,at/vec2(288.,320.)).rgb;
			contact = baked.r;
			fill *= floor_plane ? .562 : .789;
			fill += vec3(1.46,1.098,.61)*baked.g*day+cool*baked.b*(.106+.285*day);
			if (service && p.x<0.) {
				float hob = 1.-smoothstep(.303,.478,length(p.xz-vec2(-3.52,.8)));
				fill += heat*hob*vec3(1.,.257,.041);
			}
		}

		vec3 table = p-vec3(0,1.327,-1.38);
		table.x *= .745;
		float supper = pool(table,2.982)*(.271+.458*max(up,-n.z*.361)+.15*sitting.x+.094*sitting.z);
		float porch = pool(p-vec3(0,1.536,3.37),2.709);
		float lamp = pool(vec3(abs(p.x)-3.867,p.y-1.857,abs(p.z-.8)-.966),1.918);
		float stories = pool(vec3(abs(p.x)-3.687,p.y-2.32,p.z+2.245),1.836);
		float grate = pool(p-vec3(-3.086,.771,.8),2.237);
		float fire = heat*(.942+.058*sin(9.*t+p.x*2.));
		fill += warm*((.588-.151*day)*porch+supper+.718*lamp+2.649*UV2.y);
		fill += warm*(.16*stories*time_light.w+.027*sitting.y);
		fill += grate*vec3(1.,.349,.079)*(.138+1.077*fire);
		if (p.z< -4.441 || finish==5) {
			// The warming wall-facing sides of the leaves pick up transmitted light.
			fill += cool*(.163+.477*day)+vec3(.172,.123,.067);
			if (finish==5) fill += vec3(.732,.528,.247)*rim*(.426+.574*day);
		}

		vec3 ray = reflect(-v,n);
		float gleam = smoothstep(.724,.966,abs(ray.x)-.182*abs(ray.y));
		float hoop = smoothstep(.818,.984,1.-abs(ray.y+.176*ray.x-.368));
		vec3 gloss = cool*(.082+.519*gleam)+warm*(.122+.793*hoop);
		light = base*fill;
		light += gloss*mix(vec3(1.),base,.707*metal)*(polish+(.039+.258*metal)*rim);
		light *= .149+.851*pow(clamp(contact,.039,1.),1.546);
		light /= 1.+.681*max(vec3(0.),light-.498);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(light,vec3(0.))) : light;
}
