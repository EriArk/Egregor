// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D pressure : filter_linear_mipmap, repeat_disable;
uniform vec4 fit[96]; // Four vec4s per visible boot, fifteen offsets.
uniform vec4 earth : source_color;
uniform vec4 rock : source_color;
uniform vec4 foam : source_color;
uniform float day = 1.;
uniform vec2 breeze = vec2(0.);
uniform vec3 field_origin;
uniform float sea = -0.978;

varying flat vec4 stroke;
varying flat vec3 side;
varying flat vec3 back;
varying flat vec3 top;
varying flat vec2 island;
varying flat vec2 flow;
varying float height;

void vertex() {
	stroke = INSTANCE_CUSTOM;
	UV = VERTEX.xz+.5;
	vec3 local_origin = MODEL_MATRIX[3].xyz-field_origin;
	island = local_origin.xz;
	flow = vec2(dot(normalize(MODEL_MATRIX[0].xyz).xz,breeze),
		dot(normalize(MODEL_MATRIX[2].xyz).xz,breeze));
	if (stroke.x < 5.5 || stroke.x > 6.5) {
		int spot = int(UV.x*2.+.5)+3*int(UV.y*4.+.5);
		VERTEX.y += fit[4*INSTANCE_ID+spot/4][spot%4];
		if (stroke.z < 0.) { UV.x = 1.-UV.x; }
	}
	side = normalize(MODELVIEW_MATRIX[0].xyz);
	back = normalize(MODELVIEW_MATRIX[2].xyz);
	top = normalize(cross(back,side));
	height = local_origin.y-sea+(MODEL_MATRIX*vec4(VERTEX,0.)).y;
}

void fragment() {
	float family = stroke.x;
	float t = stroke.y;
	float grip = abs(stroke.z);
	float wet = stroke.w;
	float ambient = mix(.43,1.,day);
	if (family > 5.5) {
		// Broken double meniscus. The outer crest spreads fast, then
		// loses cohesion. A smaller receding sheet follows the lifted heel.
		vec2 q = (UV-.5)*2.;
		float phi = dot(island,vec2(.83,.67));
		// Short waves break the rim into irregular arcs. Wind travels
		// in the same field direction whichever way the pilot faces.
		q -= .086*flow*t;
		vec2 drift = q+vec2(.011,-.058)*(1.-t);
		drift += vec2(.012*sin(16.*q.y+phi),.008*sin(21.*q.x-phi));
		vec2 axis = drift / max(.018,length(drift));
		float sheet = sin(dot(q,vec2(18.,11.))+phi+2.*t)
			+ .76*sin(dot(q,vec2(5.,-24.))-phi+5.*t);
		float fleck = sin(93.*q.x-46.*q.y+sheet)+sin(q.y*96.+phi+sheet);
		float run = length(drift)+.006*sheet+.002*fleck+.026*q.x*q.y;
		float reach = .147+.715*(1.-(1.-t)*(1.-t));
		float width = clamp(fwidth(run),.003,.04);
		float lip = 1.-smoothstep(.002,.017+width,abs(run-reach));
		float echo = length(q-vec2(.043,.023))-.69*reach+.014*sheet;
		float return_lip = 1.-smoothstep(.003,.01+width,abs(echo));
		float trough = 1.-smoothstep(.007,.034+width,abs(run-reach+.026));
		float foil = smoothstep(-1.13,1.,sheet+.39*fleck+.27-t*.68);
		float frost = max(lip*(.19+.81*foil),return_lip*(.07+.52*foil));
		float lace = 1.-smoothstep(.015,.049+width,abs(run-reach+.018));
		frost = max(frost,lace*smoothstep(.78,1.97,fleck+.43*sheet)*.79);
		float bloom = (1.-smoothstep(.03,.26,t))*(1.-smoothstep(.09,.31,run));
		float energy = grip*(1.-smoothstep(.19,1.,t));
		if (family > 6.5) {
			frost *= .3+.7*foil;
			bloom *= .21;
			energy *= smoothstep(-.003,.019,height);
		}
		ALPHA = min(.68,energy*(.65*frost+.23*trough+.21*bloom));
		if (ALPHA < .008) { discard; }
		NORMAL = normalize(top+(.18*trough-.23*lip)*(axis.x*side+axis.y*back));
		ALBEDO = mix(vec3(.19,.48,.47),foam.rgb,clamp(frost*1.76+bloom,0.,1.));
		EMISSION = ALBEDO*ambient*(.26+.24*frost);
		ROUGHNESS = .24;
		SPECULAR = .61;
	} else {
		vec4 relief = texture(pressure,UV);
		float heel = smoothstep(.45,.92,UV.y);
		float pit = relief.b;
		float lip = relief.a;
		float pressure_age = smoothstep(.12,1.,t);
		float broken = sin(34.*UV.x+island.x)+sin(51.*UV.y+21.*UV.x+island.y);
		float fade = 1.-smoothstep(.36,1.,t+.072*t*broken+.035*t*heel);
		float loam = float(family > .5 && family < 2.5);
		float frost = float(family > 3.5 && family < 4.5);
		float gravel = float(family > 2.5 && family < 3.5);
		float hard = float(family > 4.5);
		// A scuffed leaf springs back in narrow blades across the tread.
		float blade = .5+.5*sin(57.*UV.x-19.*UV.y+broken+dot(flow,UV)*14.);
		float crush = mix(1.,.28+.68*blade,loam);
		float cover = (pit*(.75+.11*wet)+lip*.68)*crush;
		float bank = smoothstep(-.008,.017,height);
		ALPHA = min(.91,cover*grip*fade*(1.-.47*hard)*bank);
		if (ALPHA < .008) { discard; }
		vec2 slope = relief.rg*2.-1.;
		slope.x *= sign(stroke.z);
		vec3 ridge = side*slope.x+back*slope.y;
		NORMAL = normalize(top+ridge*(1.42-.86*pressure_age)*(.74+.26*grip));
		vec3 floor_ink = mix(vec3(.29,.174,.093),rock.rgb,.23);
		floor_ink = mix(floor_ink,earth.rgb*vec3(.46,.6,.39),loam);
		floor_ink = mix(floor_ink,rock.rgb*vec3(.41,.36,.46),gravel+hard);
		floor_ink = mix(floor_ink,vec3(.38,.72,.81),frost);
		vec3 bank_ink = mix(vec3(.82,.665,.452)*(.94+.075*broken),earth.rgb*1.27,loam);
		bank_ink = mix(bank_ink,vec3(.73,.54,.43),gravel+hard);
		bank_ink = mix(bank_ink,vec3(.87,.99,1.),frost);
		float bead = lip/(lip+pit+.019);
		vec3 stain = floor_ink*(.93-.29*wet)*(.87+.13*broken);
		ALBEDO = mix(stain, bank_ink,bead);
		float shine = pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),3.);
		EMISSION = ambient*(.15*ALBEDO+vec3(.088,.148,.17)*wet*shine*(.3+.7*bead));
		ROUGHNESS = clamp(.92-.54*wet-.21*bead-.18*frost+.16*pressure_age,.18,1.);
		SPECULAR = .23+.26*wet+.15*bead;
	}
}
